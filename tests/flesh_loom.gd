extends SceneTree

## Standalone headless regression for Chapter XIV — The Fleshworks: the EAST
## nerve loom (scripts/chapters/flesh_loom.gd).
##
## Run with an isolated XDG_DATA_HOME so save files never touch a real profile:
##   XDG_DATA_HOME=$(mktemp -d) ./run.sh --headless --script tests/flesh_loom.gd
## (run-tests.sh already provides this isolation.)
##
## The loom hall is mounted alone with a stub hub floor west of the west door
## (x < 12). Real traversal walks the room and climbs the south catwalk; saves
## are exercised through a JSON round-trip and the real SaveSystem on disk.

const L = preload("res://scripts/level_builder.gd")
const Save = preload("res://scripts/save_system.gd")
const FleshLoom = preload("res://scripts/chapters/flesh_loom.gd")

const TICK := 1.0 / 60.0
const CID := "ch14_flesh"


class TestAudio extends "res://scripts/audio_3d.gd":
	var cues: Array[String] = []

	func set_chapter(_id: String, _acoustics: String = "", _crossfade: float = 0.60) -> void:
		pass

	func play_2d(cue: String, _pitch: float = 1.0, _volume: float = -6.0) -> void:
		cues.append(cue)

	func play_at(_parent: Node3D, cue: String, _pos: Vector3, _pitch: float = 1.0, _distance: float = 30.0, _volume: float = -6.0) -> void:
		cues.append(cue)

	func play_speaker_cue(_cue: String, _parent: Node3D = null, _origin: Variant = null, _channel: String = "", _syllables: int = 8) -> void:
		pass


class TestGame extends "res://scripts/main.gd":
	func _setup_audio() -> void:
		audio_3d = TestAudio.new()
		add_child(audio_3d)


var game: TestGame
var failures: Array[String] = []
var checks := 0


func _initialize() -> void:
	create_timer(180.0).timeout.connect(func() -> void:
		printerr("FLESH LOOM TEST TIMEOUT")
		quit(1)
	)
	call_deferred("_run")


func _check(ok: bool, msg: String) -> void:
	checks += 1
	if not ok:
		failures.append(msg)
		printerr("FAIL: ", msg)


func _frames(count: int) -> void:
	for _i in count:
		await physics_frame


func _mount(initial_st: Dictionary, engine := "ride") -> Dictionary:
	if is_instance_valid(game.level_root):
		game.remove_child(game.level_root)
		game.level_root.free()
	game.enemies.clear()
	game.breakables.clear()
	game.pushable_blocks.clear()
	game.fonts.clear()
	game.pickups.clear()
	game.noise_events.clear()
	game.wet_zones.clear()
	game.bolts.clear()
	game.enemy_bolts.clear()
	game.voltaic_conduits.clear()
	game.shootable_targets.clear()
	game.checkpoint_triggers.clear()
	game.story_flags.clear()
	game.journal_entries.clear()
	game.held_body = null

	var level := Node3D.new()
	level.name = "FleshLoomTestRoot"
	game.add_child(level)
	game.level_root = level
	game.chapter_id = CID
	game.level_states[CID] = initial_st
	game.level_states["ch13_iron"] = {"engine_choice": engine, "engine_done": true}
	game.camera_shake = 0.0
	game.hp = game.max_hp
	game.mana = game.max_mana
	# Parent hub floor west of the west door, connecting onto the loom floor.
	L.slab(level, "hub_floor", Rect2(-6, -6, 18, 12), 0.0, game.mats.floor, 0.7)
	FleshLoom.build(game, level, initial_st)
	return initial_st


func _place(pos: Vector3) -> void:
	game.player.global_position = pos
	game.player.velocity = Vector3.ZERO


func _pos() -> Vector3:
	return game.player.global_position


func _use(at: Vector3) -> String:
	_place(at)
	var prompt := FleshLoom.interact(game, false)
	FleshLoom.interact(game, true)
	return prompt


func _ray(a: Vector3, b: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(a, b, L.LAYER_WORLD)
	q.exclude = [game.player.get_rid()]
	return game.get_world_3d().direct_space_state.intersect_ray(q)


func _floor_y(x: float, z: float, from_y := 5.0) -> float:
	var hit := _ray(Vector3(x, from_y, z), Vector3(x, -3, z))
	return (hit.position as Vector3).y if not hit.is_empty() else -99.0


func _journal(id: String) -> String:
	for j: Dictionary in game.journal_entries:
		if str(j.get("id", "")) == id:
			return str(j.get("body", ""))
	return ""


func _walk(to: Vector3, seconds: float) -> void:
	var body: CharacterBody3D = game.player
	for _i in int(seconds / TICK):
		var d := Vector3(to.x - body.global_position.x, 0, to.z - body.global_position.z)
		if d.length() < 0.2:
			break
		body.velocity = d.normalized() * 7.0 + Vector3.UP * maxf(-8.0, body.velocity.y - 0.3)
		body.move_and_slide()
		await physics_frame
	body.velocity = Vector3.ZERO


func _guide_ok(st: Dictionary, stage: String) -> void:
	var g := FleshLoom.guide(st)
	_check(g.has("text") and g.has("target") and g.target is Vector3, "guide malformed at %s" % stage)
	_check(str(g.text).length() <= 42, "guide too long at %s: '%s'" % [stage, g.text])


func _check_no_cycles(rt: Dictionary) -> void:
	for k: Variant in rt.keys():
		var v: Variant = rt[k]
		if v is Object:
			_check(v != game and v != game.level_root, "runtime key '%s' holds a live root/game ref" % str(k))
		elif v is Dictionary:
			_check(v != game._state(), "runtime key '%s' references state" % str(k))


func _check_footprint(holder: Node3D) -> void:
	var ok := true
	for node in holder.find_children("*", "StaticBody3D", true, false):
		var sb := node as StaticBody3D
		for child in sb.get_children():
			if not child is CollisionShape3D:
				continue
			var cs := child as CollisionShape3D
			var shape := cs.shape
			var half := Vector3.ZERO
			if shape is BoxShape3D:
				half = (shape as BoxShape3D).size * 0.5
			elif shape is CylinderShape3D:
				var cyl := shape as CylinderShape3D
				half = Vector3(cyl.radius, cyl.height * 0.5, cyl.radius)
			else:
				continue
			var xf := cs.global_transform
			var min_x := INF
			var max_x := -INF
			var min_z := INF
			var max_z := -INF
			for sx: float in [-1.0, 1.0]:
				for sy: float in [-1.0, 1.0]:
					for sz: float in [-1.0, 1.0]:
						var corner := xf * Vector3(half.x * sx, half.y * sy, half.z * sz)
						min_x = minf(min_x, corner.x)
						max_x = maxf(max_x, corner.x)
						min_z = minf(min_z, corner.z)
						max_z = maxf(max_z, corner.z)
			if min_x < FleshLoom.X_MIN - 0.03 or max_x > FleshLoom.X_MAX + 0.03 or min_z < FleshLoom.Z_MIN - 0.03 or max_z > FleshLoom.Z_MAX + 0.03:
				ok = false
				printerr("  Solid body outside footprint x 12..52 z -16..16: ", sb.name, " x=[%.2f..%.2f] z=[%.2f..%.2f]" % [min_x, max_x, min_z, max_z])
	_check(ok, "All StaticBody3D solids must stay strictly inside x 12..52, z -16..16")


func _run() -> void:
	game = TestGame.new()
	root.add_child(game)
	game.set_physics_process(false)
	game.set_process(false)
	await _frames(3)

	# =========================================================================
	# 1. Contract: defaults, guide, footprint, shell geometry, no cycles
	# =========================================================================
	var st := await _mount({}, "burn")
	await _frames(2)
	var rt := FleshLoom.runtime(game)
	_check(not rt.is_empty(), "runtime metadata missing after build")
	_check_no_cycles(rt)
	_check_footprint(rt.holder)

	_check(not bool(st.loom_done) and str(st.loom_route) == "", "loom_done/route defaults wrong")
	_check(st.loom_ganglia is Array and (st.loom_ganglia as Array).size() == 4, "loom_ganglia must be a 4-array")
	_check(st.loom_ganglia == [0, 0, 0, 0], "burn should leave ganglia scrambled (got %s)" % str(st.loom_ganglia))
	_check(not bool(st.loom_secret) and not bool(st.loom_ledger) and not bool(st.loom_seen), "loom flags default wrong")

	var g0 := FleshLoom.guide({})
	_check(g0.has("text") and g0.has("target") and g0.target is Vector3, "guide({}) must return {text, target}")
	_check(str(g0.text).length() <= 42, "guide({}) too long")
	_guide_ok(st, "fresh")
	_check(str(FleshLoom.guide(st).text).contains("ENTER"), "fresh guide should send the player to the entry")

	# Shell: floor at y 0, west door open, east gate solid, north wall solid.
	_check(absf(_floor_y(20, 4)) < 0.05 and absf(_floor_y(30, 0)) < 0.05, "floor not at y 0")
	_check(_ray(Vector3(11.0, 1.2, 0), Vector3(13.0, 1.2, 0)).is_empty(), "west door blocked")
	_check(_ray(Vector3(11.0, 1.2, 3.0), Vector3(13.0, 1.2, 3.0)).is_empty(), "west door narrower than z ±3.5")
	_check(not _ray(Vector3(11.0, 1.2, 6.0), Vector3(13.0, 1.2, 6.0)).is_empty(), "west wall missing south of the door")
	_check(not _ray(Vector3(49.0, 1.2, 0), Vector3(52.5, 1.2, 0)).is_empty(), "east gate should be solid before completion")
	_check(not _ray(Vector3(20.0, 1.2, 14.0), Vector3(20.0, 1.2, 17.0)).is_empty(), "north wall missing")
	_place(Vector3(60, 0, 0))
	_check(FleshLoom.interact(game, false) == "", "interact() outside the hall must be empty")

	# =========================================================================
	# 2. Entry and the sight ledger (lore: how the City rents its sight)
	# =========================================================================
	st = await _mount({}, "burn")
	await _frames(2)
	_place(Vector3(16, 0.1, 0))
	FleshLoom.step(game, st, TICK)
	_check(bool(st.loom_seen), "entering should register loom_seen")
	_check(_journal("flesh_loom_enter").contains("expecting anyone"), "burn entry lore missing")
	_place(FleshLoom.LEDGER_POS + Vector3(0, 0.1, 0))
	_check(FleshLoom.interact(game, false).contains("LEDGER"), "ledger prompt missing")
	FleshLoom.interact(game, true)
	_check(bool(st.loom_ledger), "ledger not read")
	_check(_journal("flesh_loom_ledger").contains("leased") and _journal("flesh_loom_ledger").contains("wine"), "ledger lore about rented sight missing")
	_guide_ok(st, "ledger read")

	# =========================================================================
	# 3. Nerve conduction route: turn the four ganglia to the solution
	# =========================================================================
	st = await _mount({}, "burn")
	await _frames(2)
	# SOLUTION is [1, 3, 0, 2]: turn I once, II thrice, III none, IV twice.
	_use(FleshLoom.GANGLIA[0] + Vector3(0, 0.1, 0))
	for _k in 3:
		_use(FleshLoom.GANGLIA[1] + Vector3(0, 0.1, 0))
	for _k in 2:
		_use(FleshLoom.GANGLIA[3] + Vector3(0, 0.1, 0))
	_check((st.loom_ganglia as Array) == [1, 3, 0, 2], "ganglia not set to the solution (%s)" % str(st.loom_ganglia))
	var directions := [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]
	for i in 4:
		var prong: Node3D = FleshLoom.runtime(game)["ganglion_%d" % i]
		_check(prong.global_basis.z.is_equal_approx(directions[i]), "pointer disagrees with ledger: %d" % i)
	_check(bool(st.loom_done) and str(st.loom_route) == "nerves", "conduction did not open the loom")
	_check(_journal("flesh_loom_nerves").contains("rented sight"), "nerves ending lore missing")
	_check(not (FleshLoom.runtime(game).eye_gate as Node3D).visible, "eye gate should open after conduction")
	_check((FleshLoom.runtime(game).eye_gate as StaticBody3D).collision_layer == 0, "eye gate collision should clear")
	_check(_ray(Vector3(49.0, 1.2, 0), Vector3(52.5, 1.2, 0)).is_empty(), "east gate should open after conduction")

	# =========================================================================
	# 4. Physical route: climb the south catwalk and pull the chymic shunt
	# =========================================================================
	st = await _mount({}, "burn")
	await _frames(2)
	_place(Vector3(14, 0.1, 0))
	await _walk(Vector3(14, 0, 1.0), 1.5)
	await _walk(Vector3(43, 0, 1.0), 8.0)
	await _walk(Vector3(43, 0, 8.85), 5.0)
	await _walk(Vector3(46, 0, 11), 3.0)
	_check(_pos().y > 2.0, "could not climb to the shunt catwalk (y=%s)" % str(_pos()))
	_check(_pos().distance_to(FleshLoom.SHUNT_LEVER) < 2.5, "not near the shunt lever after climbing (%s)" % str(_pos()))
	_check(FleshLoom.interact(game, false).contains("SHUNT"), "shunt prompt missing after climb")
	FleshLoom.interact(game, true)
	_check(bool(st.loom_done) and str(st.loom_route) == "shunt", "shunt did not open the loom")
	_check(_journal("flesh_loom_shunt").contains("wine"), "shunt ending lore missing")
	_check(_ray(Vector3(49.0, 1.2, 0), Vector3(52.5, 1.2, 0)).is_empty(), "east gate should clear after the shunt")

	# =========================================================================
	# 5. Optional secret: the wine of sight
	# =========================================================================
	st = await _mount({}, "burn")
	await _frames(2)
	var flasks_before := int(game.flasks)
	_place(FleshLoom.SECRET_POS + Vector3(0, 0.1, 0))
	_check(FleshLoom.interact(game, false).contains("WINE"), "secret prompt missing")
	FleshLoom.interact(game, true)
	_check(bool(st.loom_secret), "secret not claimed")
	_check(int(game.flasks) == flasks_before + 1, "secret should grant +1 flask")
	_check(_journal("flesh_loom_secret").contains("borrows"), "secret lore missing")

	# =========================================================================
	# 6. Stealth: the warden hunts only on a burn, and only through its beams
	# =========================================================================
	st = await _mount({}, "burn")
	await _frames(2)
	var warden: Node3D = FleshLoom.runtime(game).warden
	_check(warden is Node3D and is_instance_valid(warden), "burn should spawn the warden")
	_check(not bool((warden as Node3D).get_meta("dormant", false)), "burn warden should hunt")

	# In the beam with a clear line of sight, the warden's rented eye turns.
	st = await _mount({}, "burn")
	await _frames(2)
	var rt2 := FleshLoom.runtime(game)
	for b: Dictionary in rt2.beams:
		b.speed = 0.0
		b.arc = 0.0
	rt2.beams[1].base = 0.0  # beam 1 (origin 46,5.2,-8) points north
	_place(Vector3(46, 0.1, 2.0))
	for _i in 15:
		FleshLoom.step(game, st, 0.1)
	_check(bool(st.loom_warden_seen), "warden should see a player standing in its beam")

	# Hidden behind an ivory screen, the same sweep stays blind.
	st = await _mount({}, "burn")
	await _frames(2)
	var rt3 := FleshLoom.runtime(game)
	for b: Dictionary in rt3.beams:
		b.speed = 0.0
		b.arc = 0.0
	rt3.beams[0].base = PI * 1.5
	rt3.beams[1].base = PI * 1.5  # both point west; screen_c blocks beam 1
	_place(Vector3(38, 0.1, -8))
	for _i in 15:
		FleshLoom.step(game, st, 0.1)
	_check(not bool(st.loom_warden_seen), "warden should not see a player hidden behind a screen")

	# =========================================================================
	# 7. engine_choice variation: ride is recognized, burn is unregistered
	# =========================================================================
	st = await _mount({}, "ride")
	await _frames(2)
	_check((st.loom_ganglia as Array)[0] == FleshLoom.SOLUTION[0], "ride should pre-set ganglion I")
	var rw: Node3D = FleshLoom.runtime(game).warden
	_check(rw is Node3D and is_instance_valid(rw) and bool((rw as Node3D).get_meta("dormant", false)), "ride warden should stand down")

	# =========================================================================
	# 8. Pulse breathing: the loom inflates at the inhale crest
	# =========================================================================
	st = await _mount({}, "burn")
	await _frames(2)
	var frame: Node3D = FleshLoom.runtime(game).rib_frame
	st.pulse = 0.5
	FleshLoom.step(game, st, TICK)
	var s_peak := (frame as Node3D).scale.x
	st.pulse = 0.0
	FleshLoom.step(game, st, TICK)
	var s_lo := (frame as Node3D).scale.x
	st.pulse = 1.0
	FleshLoom.step(game, st, TICK)
	var s_hi := (frame as Node3D).scale.x
	_check(s_peak > s_lo and s_peak > s_hi, "loom should inflate at pulse 0.5 (peak %.3f vs %.3f/%.3f)" % [s_peak, s_lo, s_hi])

	# =========================================================================
	# 9. Saves: JSON round-trip and a real on-disk save with the SaveSystem
	# =========================================================================
	var saved_state := {
		"loom_done": true, "loom_route": "nerves", "loom_ganglia": [1, 3, 0, 2],
		"loom_ledger": true, "loom_secret": true, "loom_seen": true,
		"loom_warden_seen": true, "loom_ride_boost": false,
		"dead": [], "taken": [], "broken": [],
	}
	var encoded := JSON.stringify(saved_state)
	var parsed: Variant = JSON.parse_string(encoded)
	_check(parsed is Dictionary, "state failed JSON round-trip")
	st = await _mount(parsed, "burn")
	await _frames(2)
	_check(bool(st.loom_done) and str(st.loom_route) == "nerves" and bool(st.loom_secret), "reload lost progress")
	_check(not (FleshLoom.runtime(game).eye_gate as Node3D).visible, "reloaded eye gate should stay open")

	st = await _mount({}, "burn")
	st.loom_done = true
	st.loom_route = "shunt"
	_check(Save.write_save(game, false), "save file not written")
	var data := Save.read_save(false)
	_check(not data.is_empty(), "save file not readable")
	_check(bool(data.level_states["ch14_flesh"].loom_done) and str(data.level_states["ch14_flesh"].loom_route) == "shunt", "SaveSystem lost loom progress")

	if failures.is_empty():
		print("FLESH LOOM PASS (%d checks): contract, footprint, lore, both routes, secret, stealth, pulse, saves" % checks)
		quit(0)
	else:
		printerr("FLESH LOOM FAILED %d/%d" % [failures.size(), checks])
		quit(1)
