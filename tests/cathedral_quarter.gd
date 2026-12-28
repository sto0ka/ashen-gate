extends SceneTree

## Standalone headless regression for Chapter XI — the east district: the
## Gillwrights' Quarter (scripts/chapters/cathedral_quarter.gd).
##
## Run with an isolated XDG_DATA_HOME:
##   XDG_DATA_HOME=$(mktemp -d) ./run.sh --headless --script tests/cathedral_quarter.gd
## The district is mounted alone; it owns its own floor, walls and glass roof.

const L = preload("res://scripts/level_builder.gd")
const Quarter = preload("res://scripts/chapters/cathedral_quarter.gd")

const DT := 1.0 / 60.0
const CH := "ch11_cathedral"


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


func _initialize() -> void:
	create_timer(180.0).timeout.connect(func() -> void:
		printerr("CATHEDRAL QUARTER TEST TIMEOUT")
		quit(1)
	)
	call_deferred("_run")


func _check(ok: bool, msg: String) -> void:
	if not ok:
		failures.append(msg)
		printerr("FAIL: ", msg)


func _frames(n: int) -> void:
	for _i in n:
		await physics_frame


func _mount(state: Dictionary, heart := "", hesks: Array = []) -> Dictionary:
	if is_instance_valid(game.level_root):
		game.remove_child(game.level_root)
		game.level_root.free()
	game.story_flags.clear()
	for f: String in hesks:
		game.story_flags.append(f)
	game.journal_entries.clear()
	game.level_root = Node3D.new()
	game.level_root.name = "LevelRoot"
	game.add_child(game.level_root)
	game.chapter_id = CH
	game.level_states[CH] = state
	game.level_states["ch5_orchard"] = {"heart_choice": heart}
	game.camera_shake = 0.0
	var st: Dictionary = game._state()
	Quarter.build(game, game.level_root, st)
	_place(Quarter.ENTRY)
	await _frames(3)
	return st


func _rt() -> Dictionary:
	return Quarter.runtime(game)


func _place(pos: Vector3) -> void:
	game.player.global_position = Vector3(pos.x, pos.y + 0.1, pos.z)
	game.player.velocity = Vector3.ZERO


func _tick(st: Dictionary, seconds: float) -> void:
	var n := int(ceil(seconds / DT))
	for _i in n:
		game.elapsed += DT
		Quarter.step(game, st, DT)


func _use(at: Vector3) -> String:
	_place(at)
	var prompt := Quarter.interact(game, false)
	Quarter.interact(game, true)
	return prompt


func _ray(a: Vector3, b: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(a, b)
	q.exclude = [game.player.get_rid()]
	return game.get_world_3d().direct_space_state.intersect_ray(q)


func _clear(a: Vector3, b: Vector3) -> bool:
	return _ray(a, b).is_empty()


# A floor ray alone can pass under a roof that blocks the player's head.
func _walk_clear(a: Vector3, b: Vector3) -> bool:
	var start := Transform3D(Basis.IDENTITY, a + Vector3.UP * 0.04)
	return not game.player.test_move(start, b - a, null, 0.001, true)


func _floor_y(x: float, z: float, top := 4.5, bottom := -3.0) -> float:
	var hit := _ray(Vector3(x, top, z), Vector3(x, bottom, z))
	if hit.is_empty():
		return -99.0
	return (hit.position as Vector3).y


func _journal(id: String) -> String:
	for j: Dictionary in game.journal_entries:
		if str(j.id) == id:
			return str(j.body)
	return ""


func _all_text() -> String:
	var out := ""
	for j: Dictionary in game.journal_entries:
		out += str(j.body) + "\n"
	for s: Array in _rt().said:
		out += str(s[0]) + ": " + str(s[1]) + "\n"
	return out


func _speakers() -> Array:
	var out: Array = []
	for s: Array in _rt().said:
		out.append(str(s[0]))
	return out


func _json(st: Dictionary) -> Dictionary:
	return JSON.parse_string(JSON.stringify(st))


func _guide_ok(st: Dictionary) -> void:
	var g := Quarter.guide(st)
	_check(g.has("text") and g.has("target"), "guide missing keys")
	_check(str(g.text).length() <= 42, "guide text too long (%d): %s" % [str(g.text).length(), g.text])
	_check(g.target is Vector3, "guide target not a Vector3")


func _set_gills(st: Dictionary, pattern: Array) -> void:
	for i in pattern.size():
		while int(st.quarter_gills[i]) != int(pattern[i]):
			_use(Quarter.GILLS[i] + Vector3(0, 0, 0.6))


func _run() -> void:
	game = TestGame.new()
	root.add_child(game)
	game.set_physics_process(false)
	await _frames(3)
	game.set_physics_process(false)
	game.set_process(false)

	# ---------------------------------------------------------------------
	# 1. Build: shell, footprint, walkways, lockhouse, sealed door & hatch.
	# ---------------------------------------------------------------------
	var st := await _mount({}, "", ["hesk_home"])
	var rt := _rt()
	_check(not rt.is_empty(), "runtime missing from root meta")
	_check(bool(st.quarter_done) == false and str(st.quarter_choice) == "" and bool(st.quarter_secret) == false, "defaults missing")
	_check(_json(st) is Dictionary and _json(st).size() == st.size(), "state not JSON-safe")
	_check(absf(_floor_y(30, 0, 2.0)) < 0.1, "floor should be at y 0")
	_check(absf(_floor_y(40, -14, 2.0)) < 0.1, "floor under the walkway should be walkable at y 0")
	_check(absf(_floor_y(28, -14, 5.0) - Quarter.WALK_Y) < 0.25, "north walkway not walkable at y 3")
	_check(absf(_floor_y(45, -13, 7.2) - Quarter.GANTRY_Y) < 0.25, "roof gantry not walkable at y 6.5")
	_check(_floor_y(30, 0, 9.0) > 7.0, "glass roof missing")
	# West opening clear at z 0, west wall present at z 5.
	_check(_clear(Vector3(17.3, 1, 0), Vector3(16.4, 1, 0)), "west opening blocked")
	_check(not _clear(Vector3(17.3, 1, 5), Vector3(16.4, 1, 5)), "west wall segment missing")
	_check(not _clear(Vector3(30, 1, -16.5), Vector3(30, 1, -17.6)), "north wall missing")
	_check(not _clear(Vector3(60.8, 1, 0), Vector3(61.6, 1, 0)), "east wall missing")
	_check(not _clear(Vector3(30, 1, 16.5), Vector3(30, 1, 17.6)), "south wall missing")
	# Pressure door shut, hatch shut, scuttle low gap in the lockhouse south wall.
	_check(not _clear(Vector3(47.4, 1.5, 0), Vector3(48.6, 1.5, 0)), "pressure door should start shut")
	_check(not _clear(Vector3(54.9, 6.8, -12.6), Vector3(55.1, 6.8, -11.4)), "hatch should start shut")
	_check(_clear(Vector3(49.5, 0.5, 12.5), Vector3(49.5, 0.5, 11.4)), "scuttle low gap missing")
	_check(not _clear(Vector3(49.5, 3.0, 12.5), Vector3(49.5, 3.0, 11.4)), "scuttle should be sealed above head height")
	_check((rt.gills as Array).size() == 3, "three gill levers missing")
	for gill in rt.gills:
		_check(not gill.lamp.visible, "shut gill shows an open lamp")
	_check(rt.get("ysabel") is Node3D and rt.get("fenn") is Node3D, "family NPCs missing")

	# ---------------------------------------------------------------------
	# 2. Arrival, the rhyme, and the primary valve puzzle.
	# ---------------------------------------------------------------------
	_place(Quarter.ENTRY)
	_tick(st, 0.2)
	_check(bool(st.quarter_seen) and _journal("quarter_arrival") != "", "arrival beat missing")
	_check(not _all_text().contains("Pip") and not _all_text().contains("Hesk"), "private Hesk name leaked")
	_guide_ok(st)
	_check(str(Quarter.guide(st).text).contains("RHYME"), "first guide should point at the tide rhyme")
	_check(_use(Quarter.YSABEL_USE).contains("YSABEL"), "Ysabel prompt wrong")
	_check(_use(Quarter.RHYME_USE).contains("RHYME") and bool(st.quarter_clue), "tide rhyme not read")
	_check(str(Quarter.guide(st).text).contains("TUNE"), "guide should advance to tuning")
	# Wrong pattern: bell rings flat.
	_use(Quarter.BELL_USE)
	_check(int(st.quarter_bell_rung) == 1 and not bool(st.quarter_door_open), "empty gills should not open the door")
	# Correct pattern [1, 0, 1] opens the door.
	_set_gills(st, [1, 0, 1])
	_check(rt.gills[0].lamp.visible and not rt.gills[1].lamp.visible and rt.gills[2].lamp.visible, "gill lamps disagree with the levers")
	_use(Quarter.BELL_USE)
	_check(bool(st.quarter_door_open), "tide chord did not free the family")
	_check(_journal("quarter_rescued") != "", "rescue beat missing")
	_check(str(Quarter.guide(st).text).contains("FENN"), "guide should point to Fenn after the rescue")
	await _frames(2)
	_check(_clear(Vector3(47.4, 1.5, 0), Vector3(48.6, 1.5, 0)), "open pressure door still blocks")

	# ---------------------------------------------------------------------
	# 3. Consent and the choice (spoken vs written).
	# ---------------------------------------------------------------------
	_check(_use(Quarter.FENN_USE).contains("SPEAK"), "Fenn consent speech missing")
	_check(bool(st.quarter_asked), "Fenn did not set the question")
	_check(_use(Quarter.FENN_USE).contains("SPEAK") and bool(st.quarter_done) and str(st.quarter_choice) == "spoken", "spoken choice wrong")
	_check(_journal("quarter_consent").contains("Loras"), "consent journal missing the name")
	_check(str(Quarter.guide(st).text).contains("CROSSING"), "done guide should send the player back west")
	_guide_ok(st)
	_use(Quarter.FENN_USE)
	_check(str(st.quarter_choice) == "spoken", "second consent changed the choice")

	# ---------------------------------------------------------------------
	# 4. Alternate solution: the roof gantry and the salt-garden hatch.
	# ---------------------------------------------------------------------
	st = await _mount({}, "", [])
	rt = _rt()
	_check(str(Quarter.guide(st).text).contains("RHYME"), "fresh guide wrong")
	_check(_walk_clear(Quarter.STAIR2_TOP + Vector3.RIGHT * 0.5, Quarter.HATCH_USE), "roof blocks the gantry")
	_use(Quarter.HATCH_USE)
	_check(bool(st.quarter_hatch_open), "hatch did not open")
	await _frames(2)
	_check(_clear(Vector3(54.9, 6.8, -12.6), Vector3(55.1, 6.8, -11.4)), "open hatch still blocks")
	_check(_walk_clear(Quarter.HATCH_USE, Vector3(55, Quarter.GANTRY_Y, -11)), "cannot walk through open hatch")
	# Drop into the lockhouse and pull the release lever.
	_place(Vector3(55, 0, -9))
	_check(_use(Quarter.LEVER_USE).contains("LEVER") and bool(st.quarter_door_open), "release lever did not free the family")
	_check(str(Quarter.guide(st).text).contains("FENN"), "guide should point to Fenn after the hatch route")
	_use(Quarter.FENN_USE)
	_check(bool(st.quarter_asked), "Fenn consent question missing on the hatch route")
	_use(Quarter.SLATE_USE)
	_check(str(st.quarter_choice) == "written" and bool(st.quarter_done), "written choice wrong")

	# ---------------------------------------------------------------------
	# 5. Secret + shortcut: the salt crate, the niche and the breath duct.
	# ---------------------------------------------------------------------
	st = await _mount({}, "caelen", ["hesk_home"])
	rt = _rt()
	_check(_use(Quarter.CRATE_USE).contains("CRATE") and bool(st.quarter_crate), "salt crate did not shift")
	await _frames(3)
	_check(_clear(Vector3(24, 0.9, 13.2), Vector3(24, 0.9, 14.0)), "niche gap still sealed after the crate")
	_check(_walk_clear(Quarter.CRATE_USE, Vector3(23.75, 0, 14.4)), "cannot enter the open niche")
	_check(_walk_clear(Vector3(25, 0, 15.4), Vector3(48, 0, 15.4)), "duct lacks headroom")
	_check(_walk_clear(Vector3(49.5, 0, 13), Vector3(49.5, 0, 11)), "cannot walk through scuttle")
	_place(Vector3(23, 0, 14.4))
	_check(_use(Quarter.NICHE_RELIC_USE).contains("NICHE") and bool(st.quarter_secret), "secret niche missing")
	_check(_journal("quarter_secret") != "", "secret journal missing")
	# The duct: low ceiling, walkable floor, opens into the south aisle.
	_check(absf(_floor_y(30, 15.4, 1.2)) < 0.1, "duct floor missing")
	_check(not _clear(Vector3(30, 0.75, 15.4), Vector3(30, 0.75, 14.2)), "duct north wall missing")
	_check(_clear(Vector3(48, 0.9, 15.3), Vector3(48, 0.9, 13.0)), "duct east end should open to the aisle")
	# Mute Caelen never speaks; Ilse does.
	_check(not _speakers().has("CAELEN") and _speakers().has("ILSE"), "mute Caelen should not speak; Ilse speaks for him")

	# ---------------------------------------------------------------------
	# 6. Reload safety, sanitisation, and chapter isolation.
	# ---------------------------------------------------------------------
	var saved := _json(st)
	st = await _mount(saved, "caelen", ["hesk_home"])
	_check(bool(st.quarter_secret) and bool(st.quarter_crate), "secret state lost on reload")
	_check(_clear(Vector3(24, 0.9, 13.2), Vector3(24, 0.9, 14.0)), "niche re-sealed after reload")
	_guide_ok(st)
	_guide_ok({})
	_check(str(Quarter.guide({}).text).length() > 0, "empty guide")
	game.chapter_id = "ch8_reach"
	var t0 := float(_rt().time)
	_tick(st, 0.5)
	_check(is_equal_approx(float(_rt().time), t0), "quarter stepped outside its chapter")
	game.chapter_id = CH
	var bad := await _mount({"quarter_choice": "steal", "quarter_gills": [9, 2, -1], "quarter_bell_rung": -3}, "caelen")
	_check(str(bad.quarter_choice) == "", "bad choice not sanitised")
	_check(int(bad.quarter_gills[0]) == 1 and int(bad.quarter_gills[1]) == 1 and int(bad.quarter_gills[2]) == 0, "bad gills not sanitised")
	_check(int(bad.quarter_bell_rung) == 0, "negative bell count not sanitised")
	_guide_ok(bad)

	if failures.is_empty():
		print("CATHEDRAL QUARTER TEST PASSED")
		quit(0)
	else:
		printerr("CATHEDRAL QUARTER TEST FAILED: %d" % failures.size())
		quit(1)
