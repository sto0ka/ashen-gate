extends SceneTree
## The Choir Loft's two Watch bells, in the real Tower with the real hunter AI.
## Works whether or not the chapter already builds the module itself.

const Bell = preload("res://scripts/chapters/tower_false_bell.gd")
const Tower = preload("res://scripts/chapters/chapter_2_tower.gd")
const AI = preload("res://scripts/enemy_ai.gd")
const Physics = preload("res://scripts/physics_sandbox.gd")
const DT := 1.0 / 60.0
const HOME := Vector3(-4.4, 6, -25.6)
const FOOT := Vector3(0, 6, -21.6)
const SAFE := Vector3(6, 6.1, -14)

class Ear extends "res://tests/smoke.gd".TestAudio:
	var heard: Array = []
	func play_at(_parent: Node3D, sname: String, pos: Vector3, _pitch: float = 1.0, _max_dist: float = 30.0, _vol_db: float = -6.0) -> void:
		heard.append([sname, pos])

var g
var ear: Ear
var failures := 0


func _initialize() -> void:
	create_timer(150.0, true, false, true).timeout.connect(func() -> void:
		print("FAIL timeout")
		quit(1))
	call_deferred("run")


func check(ok: bool, label: String) -> void:
	if not ok:
		print("FAIL ", label)
		failures += 1


func load_tower(st: Dictionary) -> void:
	g.level_states["ch2_tower"] = st
	g._load_chapter("ch2_tower", true, false)
	if not g.level_root.has_meta("tower_false_bell"):
		Bell.build(g, g.level_root, g._state())
	await physics_frame


func room() -> Dictionary:
	return g.level_root.get_meta("tower_false_bell")


func stand(id: String) -> void:
	g.player.global_position = Bell.BELLS[id].pos + Vector3(0, 0.1, 1.2)


func strikes(seconds: float) -> Dictionary:
	ear.heard.clear()
	g.noise_events.clear()
	var times := {}
	var noises := 0
	var clock: float = room().clock
	for i in roundi(seconds / DT):
		var had: int = ear.heard.size()
		var events: int = g.noise_events.size()
		Bell.step(g, g._state(), DT)
		noises += g.noise_events.size() - events
		for sound: Array in ear.heard.slice(had):
			var id: String = "corner" if sound[1].x < -10 else "stair"
			times.get_or_add(id + ":" + sound[0], []).append(clock + (i + 1) * DT)
	times.noises = noises
	return times


## Runs the live hunter. Returns its closest approach to the stair foot once drawn,
## its last distance to each bell and the damage taken.
func hunt(held: String, crossing := false) -> Dictionary:
	for enemy: Node in g.enemies.duplicate():
		enemy.free()
	g.enemies.clear()
	g.noise_events.clear()
	g._state()[Bell.KEY] = held
	g._enemy(HOME, false, "tower_choir_stalker", false, "stalker")
	var hunter: CharacterBody3D = g.enemies.back()
	g.player.global_position = SAFE
	g.hp = 100
	var nearest := INF
	for i in 1200:
		await physics_frame
		g.elapsed += DT
		if crossing and i > 480:
			var target := FOOT if g.player.global_position.z > -21.5 else Vector3(0, 9.6, -29.6)
			g.player.global_position = g.player.global_position.move_toward(target, 4.0 * DT)
		Physics.tick_noises(g.noise_events, DT)
		AI.update_all(g, DT)
		Bell.step(g, g._state(), DT)
		if i > 480:
			nearest = minf(nearest, hunter.global_position.distance_to(FOOT))
	return {"foot": nearest, "hp": g.hp,
		"corner": hunter.global_position.distance_to(Bell.BELLS.corner.pos),
		"stair": hunter.global_position.distance_to(Bell.BELLS.stair.pos)}


func run() -> void:
	# Four times real time at the game's own 1/60 step.
	Engine.physics_ticks_per_second = 240
	Engine.time_scale = 4.0
	Engine.max_physics_steps_per_frame = 32
	g = load("res://main.tscn").instantiate()
	root.add_child(g)
	g.set_physics_process(false)
	g.audio_3d.stop_all()
	g.audio_3d.queue_free()
	ear = Ear.new()
	g.audio_3d = ear
	g.add_child(ear)
	await load_tower(Tower.default_state())
	var st: Dictionary = g._state()

	# The frames stand on clear floor.
	var space: PhysicsDirectSpaceState3D = g.get_world_3d().direct_space_state
	for id: String in Bell.BELLS:
		var foot: Vector3 = Bell.BELLS[id].pos
		check(not space.intersect_ray(PhysicsRayQueryParameters3D.create(foot + Vector3.UP, foot - Vector3.UP, 1)).is_empty(), id + " stands on the loft")
		check(room().bells[id].frame.is_inside_tree(), id + " frame built")

	# Ear: chain before bell on the honest one, bell before chain on the other.
	g.player.global_position = Vector3(-9, 6.1, -18)
	var times := strikes(Bell.PERIOD * 3)
	for key: String in ["corner:chain_strain", "corner:cue_malcor", "stair:chain_strain", "stair:cue_malcor"]:
		check(times.get(key, []).size() == 3, key + " sounds once a count")
	check(absf(times["corner:cue_malcor"][0] - times["corner:chain_strain"][0] - 0.6) < 0.03, "corner: chain then bell")
	check(absf(times["stair:chain_strain"][0] - times["stair:cue_malcor"][0] - 0.55) < 0.03, "stair: bell then chain")
	check(times.noises == 0, "untouched bells leave the hunter alone")
	# Eye: the clapper meets the lip on the toll and the weight sits on the chain beat.
	for id: String in Bell.BELLS:
		var spec: Dictionary = Bell.BELLS[id]
		room().clock = spec.strike
		Bell._pose(room(), st)
		check(is_equal_approx(room().bells[id].clapper.rotation.z, Bell.CONTACT), id + " clapper lands on its toll")
		var raised: float = room().bells[id].weight.position.y
		room().clock = spec.chain
		Bell._pose(room(), st)
		check(is_equal_approx(room().bells[id].weight.position.y, 0.62), id + " weight lands on its chain")
		check((raised < 0.8) == (id == Bell.TRUE_BELL), id + " weight shows the order")

	# Quiet everywhere else, while paused and after death.
	g.player.global_position = Vector3(0, 0.1, 10)
	check(strikes(5).size() == 1, "silent from the Nave")
	g.player.global_position = Vector3(-9, 6.1, -18)
	g.pause_menu.visible = true
	check(strikes(5).size() == 1, "silent while paused")
	g.pause_menu.visible = false
	g.hp = 0
	stand("stair")
	check(strikes(5).size() == 1 and Bell.interact(g, true).is_empty(), "nothing after death")
	g.hp = 100

	# Prompts never name the answer, looking changes nothing, and either choice can be undone.
	g.player.global_position = SAFE
	check(Bell.interact(g, true).is_empty() and not st.has(Bell.KEY), "out of reach")
	stand("corner")
	var plain := Bell.interact(g)
	check(not st.has(Bell.KEY), "a prompt is not a press")
	stand("stair")
	check(Bell.interact(g) == plain, "both bells offer the same prompt")
	stand("corner")
	Bell.interact(g, true)
	check(st[Bell.KEY] == "corner" and room().bells.corner.wedge.visible, "the honest bell can be wedged")
	check(not g.story_flags.has(Bell.TAG) and not room().bells.stair.tag.visible, "a wrong guess gives nothing away")
	g.player.global_position = Vector3(-9, 6.1, -18)
	times = strikes(Bell.PERIOD * 2)
	check(not times.has("corner:cue_malcor") and times.noises == 2, "one lone bell, one call a count")
	stand("corner")
	Bell.interact(g, true)
	check(st[Bell.KEY] == "", "the wedge comes out")
	Bell.interact(g, true)
	stand("stair")
	Bell.interact(g, true)
	check(st[Bell.KEY] == "stair" and not room().bells.corner.wedge.visible and room().bells.stair.tag.visible, "there is one wedge")

	# The tag waits for the fight, then reads once.
	g._enemy(Bell.BELLS.stair.pos + Vector3(3, 0, 0), false, "bell_test", false, "shrieker")
	check(Bell.interact(g) == "[ E ] PULL THE WEDGE", "no reading under attack")
	g.enemies.back().free()
	g.enemies.clear()
	var entries: int = g.journal_entries.size()
	for outcome: Variant in ["passed", "braced", "unseen", "nonsense", null]:
		g.story_flags.erase(Bell.TAG)
		g.level_states["ch1_court"] = {} if outcome == null else {"ware_outcome": outcome}
		check(Bell.interact(g, true).contains("TAG"), "the tag is offered")
		check(g.journal_entries.back().body.ends_with(Bell.ENDINGS.get(outcome, Bell.ENDINGS.unseen)), "ending for %s" % outcome)
	check(g.journal_entries.size() == entries + 5 and st[Bell.KEY] == "stair", "reading keeps the wedge in")
	check(Bell.interact(g) == "[ E ] PULL THE WEDGE", "the tag reads once")

	# Save, reload, and survive junk.
	var saved: Dictionary = JSON.parse_string(JSON.stringify(st))
	await load_tower(saved)
	check(room().bells.stair.wedge.visible and room().bells.stair.tag.visible, "the wedge survives a reload")
	for junk: Variant in [null, 3, "moon", []]:
		check(Bell.wedge({Bell.KEY: junk}) == "", "junk state reads as no wedge")

	# The point of it: where the hunter goes.
	var clear: Dictionary = await hunt("stair")
	print("wedged false bell ", clear)
	check(clear.corner < 5.0 and clear.foot > 9.0, "the honest bell holds the hunter in the corner")
	var wrong: Dictionary = await hunt("corner")
	print("wedged honest bell ", wrong)
	check(wrong.stair < 4.0 and wrong.foot < 6.0, "the false bell keeps it at the stair")
	var crossed: Dictionary = await hunt("stair", true)
	print("crossing ", crossed, " at ", g.player.global_position)
	check(crossed.hp == 100 and g.player.global_position.y > 9.0, "a walker reaches the belfry untouched")

	g.audio_3d.stop_all()
	g.free()
	await process_frame
	if failures == 0:
		print("TOWER FALSE BELL PASS")
	quit(failures)
