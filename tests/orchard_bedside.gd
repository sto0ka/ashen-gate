extends SceneTree

## Marlow's count at bed III, played through the real Orchard: walking up to it, his
## refusal, the tree that keeps time, both returns, old and saved games, and a
## hospital that is unchanged for anyone who walks past.
const TestAudio = preload("res://tests/smoke.gd").TestAudio
const Registry = preload("res://scripts/chapters/chapter_registry.gd")
const Save = preload("res://scripts/save_system.gd")
const Orchard = preload("res://scripts/chapters/chapter_5_orchard.gd")
const Hospital = preload("res://scripts/chapters/orchard_hospital.gd")
const B = preload("res://scripts/chapters/orchard_bedside.gd")
const KEYS := [B.STRAP, B.REFUSED, B.HOME, B.KEPT]
const OPEN := {"hosp_met": true, "hosp_open": true, "hosp_way": "matched"}

var game
var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		print("FAIL: ", what)


func _run() -> void:
	create_timer(150).timeout.connect(func() -> void:
		print("FAIL: timed out")
		quit(1))
	game = preload("res://main.tscn").instantiate()
	game.ready.connect(func() -> void: game.set_physics_process(false))
	root.add_child(game)
	await physics_frame
	TestAudio.install(game)
	await _reach()
	_refusal()
	_quiet()
	_free()
	_keep()
	_late_arrivals()
	_saves()
	_routes()
	game.audio_3d.stop_all()
	for i in 6:
		await process_frame
	game.free()
	await process_frame
	if failures == 0:
		print("BEDSIDE PASS: approach, refusal, one tree keeps time, no noise, free and keep returns, late arrivals, saves, three routes untouched")
	quit(1 if failures else 0)


func _reach() -> void:
	_mount()
	await physics_frame
	await physics_frame
	game.player.global_position = Vector3(-36, .05, 0)
	await _walk(Vector3(-40.6, 0, 8.6))
	await _walk(Vector3(-41.7, 0, 10.5))
	game._update_prompt()
	_check(game.labels.prompt.text.contains("STRAP"), "prompt on foot: " + game.labels.prompt.text)
	_check(KEYS.all(func(k): return not game._state().has(k)), "a prompt never acts")
	# The neighbours keep their own ground.
	await _walk(Vector3(-41.4, 0, 8.7))
	await _walk(Vector3(-43, 0, 8.6))
	_check(Hospital.interact(game).contains("BED III"), "chart still reachable")
	_room().ilse.position = Hospital.BEDS[3][1]
	_at(Vector3(-45, .05, 10.6))
	_check(Hospital.interact(game).contains("ILSE"), "Ilse still reachable by bed III")
	_at(Hospital.TREES.b[1])
	_check(Hospital.interact(game).contains("DIAL"), "dial still reachable")
	_at(Vector3(-41.65, 3.25, 10.5))
	_check(B.interact(game, game._state(), _room()).is_empty(), "out of reach from above")


func _refusal() -> void:
	_mount()
	var st: Dictionary = game._state()
	var rig: Dictionary = _room().bedside
	_stand()
	game._use()
	_check(st.get(B.STRAP) == true, "live use loosens the strap")
	_tick(.1)
	_check(rig.hand.position.is_equal_approx(B.HAND), "his hand goes to the line")
	_check(Hospital.interact(game).contains("RAFT 4"), "raft prompt")
	Hospital.interact(game, true)
	_tick(.7)
	_check(rig.raft.position.z > B.FLOAT_IN - .02, "the player really moves it")
	_check(not st.has(B.REFUSED), "nothing explained before it happens")
	Hospital.interact(game, true)
	_tick(1.1)
	_check(rig.raft.position.z < B.FLOAT_OUT + .02, "he takes it back")
	_check(rig.answers == 0 and rig.t > 1.5, "a second press does not restart him")
	var lit := _flashes(2.4)
	_check(lit == {"a": 4, "b": 0, "c": 0}, "only one tree keeps his time: %s" % lit)
	_check(st.get(B.REFUSED) == true and _journals("RAFT FOUR") == 1, "witnessed once")
	# It shows the match without stating it.
	var told: String = str(game.journal_entries.back()) + game.labels.message.text
	for word: String in ["dial", "graft", "bed ", " iii", "tree"]:
		_check(not told.to_lower().contains(word), "no answer in the text: " + word)
	_check(game.labels.message.text.length() <= 90, "short message")
	_check(Hospital.interact(game).contains("KNOCK"), "can ask again")
	Hospital.interact(game, true)
	_check(_flashes(3.2) == {"a": 4, "b": 0, "c": 0}, "the clue repeats")
	_check(_puffs("a", _room().mats.blossom), "the tree goes back to its own colour")
	_check(_journals("RAFT FOUR") == 1 and Hospital._match_count(st) == 0, "no repeat journal, no dial turned")
	_check(Hospital.TREES[B.TREE][2] == 3, "the tree that answers is the one that belongs to bed III")


func _quiet() -> void:
	# Even in the chorus, a knock is not a loud sound.
	_mount({"hosp_met": true, B.STRAP: true})
	_room().spawned = {"warning": true, "chorus": true, "cut": true}
	_stand()
	game.noise_events.clear()
	var before: int = game.enemies.size()
	_tick(.2, "chorus")
	Hospital.interact(game, true)
	_tick(5.0, "chorus")
	_check(game.noise_events.is_empty() and _room().heard.is_empty(), "no noise, no echo")
	_check(game.enemies.size() == before and not game._state().get("hosp_open", false), "nothing drawn, knot shut")
	_check(_room().queue.is_empty(), "nobody has to talk")


func _free() -> void:
	_mount(OPEN.merged({B.STRAP: true, B.REFUSED: true}))
	var st: Dictionary = game._state()
	Hospital._complete(game, st, "free")
	_tick(.1)
	var rig: Dictionary = _room().bedside
	_check(rig.raft.position.z < B.FLOAT_OUT + .02 and not game.story_flags.has("bedside_free"), "waits for a return")
	_stand()
	_check(Hospital.interact(game).contains("RAFT 4"), "same gesture after free")
	Hospital.interact(game, true)
	_check(_flashes(5.0) == {"a": 0, "b": 0, "c": 0}, "no tree answers")
	_check(_puffs("a", _room().mats.withered), "the freed tree stays withered")
	_check(rig.raft.position.z > B.FLOAT_IN - .02 and st.get(B.HOME) == true, "the raft stays in")
	_check(_journals("RAFT FOUR, IN") == 1 and _journals("RAFT FOUR, STILL OUT") == 0, "free consequence")
	_check(B.interact(game, st, _room()).is_empty(), "then leaves him in peace")


func _keep() -> void:
	_mount(OPEN.merged({B.STRAP: true, B.REFUSED: true}))
	var st: Dictionary = game._state()
	Hospital._complete(game, st, "keep")
	var rig: Dictionary = _room().bedside
	_stand()
	Hospital.interact(game, true)
	_tick(2.2)
	_check(_puffs("a", _room().mats.blossom), "no light before its beat")
	_check(rig.beats == 1 and rig.answers == 0, "the tree is late now")
	_check(_flashes(3.0) == {"a": 4, "b": 0, "c": 0}, "it still says his words")
	_check(rig.raft.position.z < B.FLOAT_OUT + .02 and st.get(B.KEPT) == true, "he still keeps raft four out")
	_check(_journals("RAFT FOUR, STILL OUT") == 1 and _journals("RAFT FOUR, IN") == 0, "keep consequence")
	_check(Hospital.interact(game).contains("KNOCK"), "he still answers")
	_tick(.2)
	_check(_room().trees.a.whisper.text == Hospital.TREES.a[3], "the whisper settles again")


func _late_arrivals() -> void:
	# Finished hospitals, including old saves with no bedside keys at all.
	for choice: String in ["free", "keep"]:
		_mount(OPEN.merged({"graft_choice": choice, "hospital_done": true, "heart_met": true}))
		var st: Dictionary = game._state()
		_check(KEYS.all(func(k): return not st.has(k)), "old save has no keys")
		_stand()
		for i in 2:
			Hospital.interact(game, true)
			_tick(6.0)
		_check(st.get(B.HOME if choice == "free" else B.KEPT) == true, "a first visit after %s still lands" % choice)
		_check(st.get(B.REFUSED) == null and st.graft_choice == choice, "nothing rewritten after " + choice)


func _saves() -> void:
	_mount({"hosp_met": true})
	_stand()
	Hospital.interact(game, true)
	Hospital.interact(game, true)
	_tick(1.0)
	_check(Save.write_save(game), "save mid-gesture")
	game._load_game()
	var st: Dictionary = game._state()
	_check(st.get(B.STRAP) == true and st.get(B.REFUSED) == null, "an unfinished gesture can be repeated")
	_stand()
	Hospital.interact(game, true)
	_tick(6.0)
	_check(Save.write_save(game), "save")
	game._load_game()
	_check(game._state().get(B.REFUSED) == true and _room().bedside.act == "", "refusal survives JSON")
	Hospital._complete(game, game._state(), "free")
	_stand()
	Hospital.interact(game, true)
	_tick(2.0)
	_check(Save.write_save(game), "save")
	game._load_game()
	_check(_room().bedside.raft.position.z > B.FLOAT_IN - .02, "raft four is in after a reload")
	for key: String in KEYS:
		_check(not Registry.default_state("ch5_orchard").has(key), "no migration for " + key)
		_mount({key: null})
		_check(not B._is(game._state(), key), "damaged value reads as false")


func _routes() -> void:
	# With or without Marlow, all three ways in work, and the guide never sends you to him.
	for visited: bool in [false, true]:
		var extra := {"hosp_met": true}
		if visited:
			extra.merge({B.STRAP: true, B.REFUSED: true})
		_mount(extra)
		var st: Dictionary = game._state()
		_check(Hospital.guide(st).target.distance_to(B.STAND) > 2.0, "guide ignores the bedside")
		for turn: Array in [["a", 3], ["b", 2], ["c", 1]]:
			_at(Hospital.TREES[turn[0]][1])
			for i in turn[1]:
				Hospital.interact(game, true)
		_check(st.get("hosp_way") == "matched", "matched, visited %s" % visited)
		_mount(extra)
		_at(Hospital.BELL)
		_tick(.2, "chorus")
		Hospital.interact(game, true)
		game.noise_events.back().erase("hosp_seen")
		_tick(2.5, "chorus")
		_check(game._state().get("hosp_way") == "echo", "echo, visited %s" % visited)
		_mount(extra)
		game._state().broken.append(Hospital.BAR)
		_tick(.2)
		_check(game._state().get("hosp_way") == "cut", "cut, visited %s" % visited)


# --- Helpers -----------------------------------------------------------------

func _mount(extra := {}) -> void:
	game.story_flags.clear()
	game.journal_entries.clear()
	var st: Dictionary = Registry.default_state("ch5_orchard")
	st.merge(extra, true)
	game.level_states["ch5_orchard"] = st
	game._load_chapter("ch5_orchard", true, false)
	game.level_states["ch5_orchard"].merge(extra, true)


func _room() -> Dictionary:
	return game.level_root.get_meta(Hospital.META)


func _at(pos: Vector3) -> void:
	game.player.global_position = pos


func _stand() -> void:
	_at(B.STAND + Vector3.UP * .05)


func _tick(seconds: float, phase := "calm") -> void:
	for i in roundi(seconds / .05):
		Hospital.step(game, game._state(), .05, phase)


## Counts knocks of light per tree.
func _flashes(seconds: float) -> Dictionary:
	var count := {"a": 0, "b": 0, "c": 0}
	for i in roundi(seconds / .05):
		var before := {}
		for id: String in count:
			before[id] = _room().trees[id].glow.light_energy
		_tick(.05)
		for id: String in count:
			if _room().trees[id].glow.light_energy > before[id] + 1.0:
				count[id] += 1
	return count


func _puffs(id: String, mat: Material) -> bool:
	return _room().trees[id].canopy.all(func(p): return p.material_override == mat)


func _journals(title: String) -> int:
	return game.journal_entries.filter(func(e): return e.title == title).size()


func _walk(target: Vector3) -> void:
	var player: CharacterBody3D = game.player
	for tick in 300:
		await physics_frame
		var offset := target - player.global_position
		offset.y = 0
		if offset.length() < .12:
			return
		player.velocity = offset.normalized() * 5 + Vector3.UP * (-.5 if player.is_on_floor() else player.velocity.y - .32)
		player.move_and_slide()
	_check(false, "blocked at %s going to %s" % [player.global_position, target])
