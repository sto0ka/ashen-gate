extends SceneTree

## Standalone headless regression for Chapter XI — the Drowned Cathedral nave
## (scripts/chapters/cathedral_nave.gd).
##
## Run with an isolated XDG_DATA_HOME:
##   XDG_DATA_HOME=$(mktemp -d) ./run.sh --headless --script tests/cathedral_nave.gd
## The nave is mounted alone with a stub hub floor south of z -17.

const L = preload("res://scripts/level_builder.gd")
const Hesk = preload("res://scripts/hesk_vigil.gd")
const Nave = preload("res://scripts/chapters/cathedral_nave.gd")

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
var checks := 0


func _initialize() -> void:
	create_timer(180.0).timeout.connect(func() -> void:
		printerr("CATHEDRAL NAVE TEST TIMEOUT")
		quit(1)
	)
	call_deferred("_run")


func _check(ok: bool, msg: String) -> void:
	checks += 1
	if not ok:
		failures.append(msg)
		printerr("FAIL: ", msg)


func _frames(n: int) -> void:
	for _i in n:
		await physics_frame


func _mount(state: Dictionary, heart := "", flags: Array = [], crown := "", lock := "") -> Dictionary:
	if is_instance_valid(game.level_root):
		game.remove_child(game.level_root)
		game.level_root.free()
	game.story_flags.clear()
	for f: String in flags:
		game.story_flags.append(f)
	game.journal_entries.clear()
	game.level_root = Node3D.new()
	game.level_root.name = "LevelRoot"
	game.add_child(game.level_root)
	game.chapter_id = CH
	game.level_states[CH] = state
	game.level_states["ch5_orchard"] = {"heart_choice": heart}
	game.level_states["ch9_glass"] = {"crown_choice": crown}
	game.level_states["ch4_hollow"] = {"lk_choice": lock}
	game.camera_shake = 0.0
	# Stub hub floor south of the nave (the parent owns it).
	L.slab(game.level_root, "stub_hub", Rect2(-20.0, -17.0, 40.0, 8.0), 0.0, game.mats.stone, 0.6)
	var st: Dictionary = game._state()
	Nave.build(game, game.level_root, st)
	_place(Nave.HUB)
	await _frames(3)
	return st


func _place(pos: Vector3) -> void:
	game.player.global_position = Vector3(pos.x, pos.y + 0.1, pos.z)
	game.player.velocity = Vector3.ZERO


func _pos() -> Vector3:
	return game.player.global_position


func _tick(st: Dictionary, seconds: float) -> void:
	var n := int(ceil(seconds / DT))
	for _i in n:
		game.elapsed += DT
		Nave.step(game, st, DT)


func _use(at: Vector3) -> String:
	_place(at)
	preload("res://tests/smoke.gd").hear_out(game)
	var prompt := Nave.interact(game, false)
	Nave.interact(game, true)
	return prompt


func _ray(a: Vector3, b: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(a, b, L.LAYER_WORLD)
	q.exclude = [game.player.get_rid()]
	return game.get_world_3d().direct_space_state.intersect_ray(q)


func _floor_y(x: float, z: float, from_y := 13.0) -> float:
	var hit := _ray(Vector3(x, from_y, z), Vector3(x, -3, z))
	return (hit.position as Vector3).y if not hit.is_empty() else -99.0


func _journal(id: String) -> String:
	for j: Dictionary in game.journal_entries:
		if str(j.id) == id:
			return str(j.body)
	return ""


func _all_text() -> String:
	var out := ""
	for j: Dictionary in game.journal_entries:
		out += str(j.title) + " " + str(j.body) + "\n"
	for s: Array in Nave.runtime(game).said:
		out += str(s[0]) + ": " + str(s[1]) + "\n"
	return out


func _speakers() -> Array:
	var out: Array = []
	for s: Array in Nave.runtime(game).said:
		out.append(str(s[0]))
	return out


func _json(st: Dictionary) -> Dictionary:
	return JSON.parse_string(JSON.stringify(st))


func _guide_ok(st: Dictionary, stage: String) -> void:
	var g := Nave.guide(st)
	_check(g.has("text") and g.has("target") and g.target is Vector3, "guide malformed at %s" % stage)
	_check(str(g.text).length() <= 42, "guide too long at %s: '%s' (%d)" % [stage, g.text, str(g.text).length()])


func _bounds_ok() -> bool:
	var rt: Dictionary = Nave.runtime(game)
	var ok := true
	var stack: Array = [rt.holder]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children():
			stack.append(c)
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			var box: AABB = mi.global_transform * mi.mesh.get_aabb()
			if box.position.x < -17.05 or box.end.x > 17.05 or box.position.z < -65.05 or box.end.z > -16.95 or box.position.y < -45.0:
				printerr("out of bounds: ", mi.get_parent().name, " ", box)
				ok = false
	return ok


## Walk the real player body with move_and_slide toward a point.
func _walk(to: Vector3, seconds: float) -> void:
	var body: CharacterBody3D = game.player
	var n := int(seconds / DT)
	for _i in n:
		var d := Vector3(to.x - body.global_position.x, 0, to.z - body.global_position.z)
		if d.length() < 0.2:
			break
		var v := d.normalized() * 4.0
		body.velocity.x = v.x
		body.velocity.z = v.z
		body.velocity.y = body.velocity.y - 18.0 * DT if not body.is_on_floor() else -0.5
		body.move_and_slide()
		await physics_frame
	body.velocity = Vector3.ZERO


func _draw_all_stops(st: Dictionary) -> void:
	for id: String in Nave.STOP_ORDER:
		_use(Nave.STOPS[id].use)
	_check(Nave._stops(st).size() == 3, "drawing all stops failed: %s" % str(st.cathedral_stops))


func _wait_round(st: Dictionary) -> void:
	_place(Nave.CANTOR_USE)
	_tick(st, Nave.ROUND_TIME + 0.2)


func _run() -> void:
	game = TestGame.new()
	root.add_child(game)
	game.set_physics_process(false)
	await _frames(3)
	game.set_physics_process(false)
	game.set_process(false)

	# ---------------------------------------------------------------------
	# 1. Build, footprint, shell, opening, routes.
	# ---------------------------------------------------------------------
	var st := await _mount({})
	_check(st.has("cathedral_done") and not bool(st.cathedral_done) and str(st.cathedral_choice) == "", "defaults wrong")
	_check(not Nave.runtime(game).is_empty() and game.level_root.has_meta(Nave.META_KEY), "runtime missing from level_root metadata")
	_check(_bounds_ok(), "geometry escapes x -17..17 z -65..-17")
	_check(absf(_floor_y(0, -18.5)) < 0.05 and absf(_floor_y(0, -40)) < 0.05 and absf(_floor_y(-5, -25)) < 0.05, "nave floor not at y 0")
	_check(absf(_floor_y(12, -30, 2.5) - Nave.AISLE_Y) < 0.05 and absf(_floor_y(-12, -40, 2.5) - Nave.AISLE_Y) < 0.05, "aisles not at y 0.45")
	_check(absf(_floor_y(14.5, -40) - Nave.GALLERY_Y) < 0.05 and absf(_floor_y(-14.5, -44) - Nave.GALLERY_Y) < 0.05, "galleries not at y 3.2")
	var stair_mid := _floor_y(-14.5, -26.0)
	_check(absf(stair_mid - (Nave.AISLE_Y + Nave.GALLERY_Y) * 0.5) < 0.25, "gallery stair not walkable midway (%.2f)" % stair_mid)
	_check(absf(_floor_y(0, -52.0) - Nave.DAIS_Y) < 0.05, "dais not at y 1.2")
	_check(absf(_floor_y(0, -46.0) - 0.6) < 0.2, "dais ramp not walkable midway (%.2f)" % _floor_y(0, -46.0))
	_check(absf(_floor_y(0, -58.0, 1.15) - Nave.DAIS_Y) < 0.05 or absf(_floor_y(2.0, -57.0) - Nave.DAIS_Y) < 0.05, "glass apse floor not solid at y 1.2")
	_check(absf(_floor_y(13.3, -58.0) - 0.0) < 0.05 and absf(_floor_y(-13.3, -60.0) - 0.0) < 0.05, "chapel floors not at y 0")
	_check(absf(_floor_y(13.3, -48.3, 2.5) - 0.2) < 0.25, "chapel step not walkable (%.2f)" % _floor_y(13.3, -48.3, 2.5))
	# South opening on z -17, x -3.5..3.5, and closed walls elsewhere.
	_check(_ray(Vector3(0, 1.2, -15.0), Vector3(0, 1.2, -20.0)).is_empty(), "south opening blocked on x 0")
	_check(_ray(Vector3(3.2, 1.2, -15.0), Vector3(3.2, 1.2, -20.0)).is_empty() and _ray(Vector3(-3.2, 1.2, -15.0), Vector3(-3.2, 1.2, -20.0)).is_empty(), "south opening narrower than ±3.5")
	_check(not _ray(Vector3(6, 1.2, -15.0), Vector3(6, 1.2, -20.0)).is_empty() and not _ray(Vector3(-10, 1.2, -15.0), Vector3(-10, 1.2, -20.0)).is_empty(), "south wall missing beside the opening")
	_check(not _ray(Vector3(0, 7.0, -15.0), Vector3(0, 7.0, -20.0)).is_empty(), "no lintel above the opening")
	_check(not _ray(Vector3(14, 1.2, -30), Vector3(19, 1.2, -30)).is_empty() and not _ray(Vector3(-14, 6, -50), Vector3(-19, 6, -50)).is_empty(), "side walls missing")
	_check(not _ray(Vector3(13, 2, -60), Vector3(13, 2, -68)).is_empty(), "north wall missing")
	_check(not _ray(Vector3(0, 5, -30), Vector3(0, 20, -30)).is_empty() and not _ray(Vector3(0, 5, -62), Vector3(0, 20, -62)).is_empty(), "roof missing")
	_check(not _ray(Vector3(0, 3, -58), Vector3(0, 3, -63)).is_empty(), "apse glass screen should be solid")
	_check(not _ray(Vector3(12, 3, -62), Vector3(7, 3, -62)).is_empty(), "chapel window into the column should be solid glass")
	_check(_ray(Vector3(-11, 1.5, -37), Vector3(11, 1.5, -37)).is_empty(), "nave cross-route blocked")
	_check(_ray(Vector3(0, 1.0, -20), Vector3(0, 1.0, -43.5)).is_empty(), "channel blocked on the way to the dais")
	_check(_ray(Vector3(14.5, 4.5, -32), Vector3(14.5, 4.5, -46)).is_empty(), "east gallery blocked")
	_guide_ok(st, "fresh")
	_check(str(Nave.guide(st).text).contains("PRESSURE"), "guide should ask for the pressure works first")
	# Real body walks: hub -> channel -> aisle -> up the gallery stair; dais ramp.
	_place(Vector3(0, 0, -15.5))
	await _walk(Vector3(0, 0, -24), 4.0)
	_check(_pos().z < -23.0 and absf(_pos().y) < 0.2, "player could not walk in through the opening (%s)" % str(_pos()))
	await _walk(Vector3(-14.5, 0, -19.6), 5.0)
	_check(absf(_pos().y - Nave.AISLE_Y) < 0.15 and _pos().x < -14.0, "player could not walk up onto the aisle (%s)" % str(_pos()))
	await _walk(Vector3(-14.5, 0, -40), 6.0)
	_check(absf(_pos().y - Nave.GALLERY_Y) < 0.2 and _pos().z < -38.0, "player could not climb to the west gallery (%s)" % str(_pos()))
	_place(Vector3(0, 0, -40))
	await _frames(2)
	await _walk(Vector3(0, 0, -51), 4.0)
	_check(absf(_pos().y - Nave.DAIS_Y) < 0.2 and _pos().z < -50.0, "player could not climb the dais ramp (%s)" % str(_pos()))
	await _walk(Vector3(1.6, 0, -58.8), 4.0)
	_check(absf(_pos().y - Nave.DAIS_Y) < 0.2 and _pos().z < -58.0, "player could not walk onto the glass apse (%s)" % str(_pos()))
	_place(Vector3(13, 0.45, -44))
	await _frames(2)
	await _walk(Vector3(13, 0, -56), 4.0)
	_check(_pos().z < -55.0 and absf(_pos().y) < 0.15, "player could not walk into the east chapel (%s)" % str(_pos()))

	# ---------------------------------------------------------------------
	# 2. Gates: no pressure, arrival, optional lore.
	# ---------------------------------------------------------------------
	st = await _mount({}, "", [], "remember", "mark")
	_check(_use(Nave.MOON_USE).contains("NO PRESSURE"), "moon stop should need the pressure works")
	_check(Nave._stops(st).is_empty(), "stop drawn without pressure")
	st.works_done = true
	_guide_ok(st, "unseen")
	_check(str(Nave.guide(st).text).contains("ENTER"), "guide should lead inside")
	_place(Nave.ENTRY + Vector3(0, 0, -1.0))
	_tick(st, 0.1)
	_check(bool(st.cathedral_seen) and _journal("cathedral_arrival").contains("Merrow is still here"), "arrival beat missing")
	_check(_speakers().has("CAELEN"), "Caelen should speak by default")
	_check(_use(Nave.VOW_USE).contains("VOW") and _journal("cathedral_vow").contains("We will not be chosen"), "founders' vow missing")
	_check(_use(Nave.MARK_USE).contains("SIGN") and _journal("cathedral_mark").contains("vote") and _journal("cathedral_mark").contains("filed this sign"), "Key-and-Fork / lk mark missing")
	_check(_use(Nave.CANTOR_USE).contains("SPEAK WITH THE CANTOR") and _journal("cathedral_cantor") != "", "cantor missing")
	_check(_all_text().contains("board in the rain"), "remember Crown not reflected by the Cantor")
	_check(int(st.cathedral_cantor) == 1, "cantor counter wrong")
	_guide_ok(st, "seen")
	_check(str(Nave.guide(st).text).contains("MOON"), "guide should send to the moon stop")

	# ---------------------------------------------------------------------
	# 3. Stops in the order of the rhyme; surges and sweeps.
	# ---------------------------------------------------------------------
	_check(_use(Nave.CROWN_USE).contains("BEGINS WITH THE MOON"), "out-of-order crown prompt wrong")
	_check(_use(Nave.SKULL_USE).contains("BEGINS WITH THE MOON"), "out-of-order skull prompt wrong")
	_check(Nave._stops(st).is_empty(), "out-of-order stop drawn")
	_check(not Nave.surges_active(st), "surges before the drum wakes")
	_check(_use(Nave.MOON_USE).contains("[ E ] DRAW THE MOON STOP"), "moon prompt wrong")
	_check(Nave._stops(st) == ["moon"] and _journal("cathedral_moon").contains("Roll"), "moon verse missing")
	_check(_use(Nave.MOON_USE).contains("DRAWN"), "drawn stop should read drawn")
	_check(Nave.surges_active(st), "surges should start with the moon stop")
	_guide_ok(st, "moon")
	_check(str(Nave.guide(st).text).contains("CROWN"), "guide should send to the crown stop")
	var rt: Dictionary = Nave.runtime(game)
	# Standing on the channel floor is swept onto an aisle by the next surge.
	_place(Nave.SKULL_USE + Vector3(2.0, 0, 0))
	var swept := false
	for _i in int(Nave.SURGE_PERIOD / DT) + 30:
		_tick(st, DT)
		if int(st.cathedral_swept) >= 1:
			swept = true
			break
	_check(swept, "the surge never swept the player off the channel floor")
	_check(absf(_pos().y - Nave.AISLE_Y) < 0.3 and absf(_pos().x) > 9.6, "swept player not set on an aisle (%s)" % str(_pos()))
	_check(_pos().x > 0.0, "swept player should land on the nearest aisle")
	_check(_journal("cathedral_swept") != "", "first sweep journal missing")
	_check((rt.sheet as Node3D).visible, "surge sheet not visible while running")
	# On the aisle, the gallery and the dais the sea never reaches you.
	for at: Vector3 in [Vector3(-12, Nave.AISLE_Y, -30), Vector3(0, Nave.DAIS_Y, -52), Vector3(14, Nave.GALLERY_Y, -40)]:
		_place(at)
		var before := int(st.cathedral_swept)
		_tick(st, Nave.SURGE_PERIOD + 0.2)
		_check(int(st.cathedral_swept) == before, "swept off a safe place %s" % str(at))
	# Draw the crown, then the skull out on the channel floor.
	_check(_use(Nave.CROWN_USE).contains("DRAW THE CROWN"), "crown prompt wrong")
	_check(_journal("cathedral_crown").contains("rope"), "crown verse missing")
	_guide_ok(st, "crown")
	_check(str(Nave.guide(st).text).contains("SKULL"), "guide should send to the skull stop")
	_check(_use(Nave.SKULL_USE).contains("DRAW THE SKULL"), "skull prompt wrong")
	_check(Nave._stops(st) == ["moon", "crown", "skull"], "stops not complete")
	var skull := _journal("cathedral_skull")
	_check(skull.contains("Resonance Lock") and skull.contains("given"), "skull verse should reveal the lock and the consent")
	_check(Nave.surges_active(st), "surges should run until the pin is set")
	_guide_ok(st, "stops, no consent")
	_check(str(Nave.guide(st).text).contains("CONSENT"), "guide should ask for the gillwrights' consent")

	# ---------------------------------------------------------------------
	# 4. The drum: consent, waking, double tap, reload mid-choice.
	# ---------------------------------------------------------------------
	_check(_use(Nave.DRUM_USE).contains("NOT CONSENTED"), "drum should need the gillwrights' consent")
	_check(not bool(st.cathedral_cradle), "drum woke without consent")
	_check(_use(Nave.NAME_USE).contains("WAKE THE UNDERTOLL FIRST"), "name plate armed before waking")
	st.quarter_done = true
	_guide_ok(st, "consent")
	_check(str(Nave.guide(st).text).contains("WAKE"), "guide should send to the drum")
	_check(_use(Nave.DRUM_USE).contains("WAKE THE UNDERTOLL") and bool(st.cathedral_cradle), "drum did not wake")
	_check(_journal("cathedral_pin").contains("LEFT FOR WHOEVER COMES DOWN TO ASK"), "empty pin beat missing")
	_check(not Nave.interact(game, true).contains("[ E ]") and str(st.cathedral_offer) == "", "second Use at the drum chose")
	_place(Nave.NAME_USE)
	_check(Nave.interact(game, false).contains("STEP OFF") or str(st.cathedral_offer) == "", "plate armed instantly")
	Nave.interact(game, true)
	_check(str(st.cathedral_offer) == "", "double tap at the drum pinned a name")
	_tick(st, 0.5)
	preload("res://tests/smoke.gd").hear_out(game)
	var p := Nave.interact(game, false)
	_check(p.contains("PIN YOUR NAME") and p.contains("CANNOT BE UNDONE"), "name prompt wrong: %s" % p)
	_place(Nave.ROLL_USE)
	p = Nave.interact(game, false)
	_check(p.contains("TITHE ROLL") and p.contains("CANNOT BE UNDONE"), "roll prompt wrong: %s" % p)
	_check(_use(Nave.KEEP_USE).contains("EMPTY PIN COMES FIRST"), "tide before the pin")
	_guide_ok(st, "cradle")
	var saved := _json(st)
	st = await _mount(saved, "", [], "remember", "mark")
	rt = Nave.runtime(game)
	_check(bool(st.cathedral_cradle) and Nave._stops(st).size() == 3 and str(st.cathedral_offer) == "", "progress lost on reload")
	_check(_use(Nave.NAME_USE).contains("PIN YOUR NAME"), "name plate not armed after reload")

	# ---------------------------------------------------------------------
	# 5. NAME, then the round, then KEEP (default voice, remember, mark).
	# ---------------------------------------------------------------------
	_check(str(st.cathedral_offer) == "name" and float(st.cathedral_round) > 0.0, "name not pinned")
	_check(not Nave.surges_active(st) and not (rt.sheet as Node3D).visible, "surges after the pin")
	var offer_body := _journal("cathedral_offer_name")
	_check(offer_body.contains("can't be taken") and offer_body.contains("Great Lock"), "name offer journal missing consequences")
	_check(_use(Nave.ROLL_USE).contains("FILLED"), "second offer possible")
	_check(str(st.cathedral_offer) == "name", "offer changed")
	_check(_use(Nave.NAME_USE).contains("YOUR NAME IS IN THE DRUM"), "name plate should read set")
	_check(_use(Nave.KEEP_USE).contains("STILL SINGING") and not bool(st.cathedral_done), "tide chosen during the round")
	_guide_ok(st, "round")
	_check(str(Nave.guide(st).text).contains("SINGING"), "round guide wrong")
	# Lanterns gather at the glass for the round.
	_tick(st, 3.0)
	var near_glass := 0
	for lan: Node3D in rt.lanterns:
		if lan.position.distance_to(lan.get_meta("witness")) < 1.5:
			near_glass += 1
	_check(near_glass > 40, "Merrow did not come to the glass (%d)" % near_glass)
	# Save mid-round keeps the round.
	var mid := _json(st)
	_check(float(mid.cathedral_round) > 0.0 and float(mid.cathedral_round) < Nave.ROUND_TIME, "round time not saved")
	_wait_round(st)
	_check(float(st.cathedral_round) == 0.0 and _all_text().contains("Keep us under, or let us go"), "round did not finish")
	_guide_ok(st, "tide")
	_check(str(Nave.guide(st).text).contains("KEEP OR RISE"), "tide guide wrong")
	p = Nave.interact(game, false)
	_place(Nave.KEEP_USE)
	preload("res://tests/smoke.gd").hear_out(game)
	p = Nave.interact(game, false)
	_check(p.contains("KEEP") and p.contains("CANNOT BE UNDONE"), "keep prompt wrong: %s" % p)
	_place(Nave.RISE_USE)
	_check(Nave.interact(game, false).contains("RISE"), "rise prompt wrong")
	_use(Nave.KEEP_USE)
	_check(bool(st.cathedral_done) and str(st.cathedral_choice) == "name_keep" and str(st.cathedral_tide) == "keep", "keep outcome wrong")
	var body := _journal("cathedral_name_keep")
	_check(body.contains("KEEP") and body.contains("My name holds"), "name_keep journal wrong")
	_check(body.contains("aisle once"), "sweep not remembered")
	_check(_journal("cathedral_yesterday").contains("House of Yesterday") and _journal("cathedral_yesterday").contains("can't see the house"), "House of Yesterday thread missing (name)")
	_check(_all_text().contains("Put ours there too"), "Crown decision not reflected at the end")
	_use(Nave.RISE_USE)
	_check(str(st.cathedral_choice) == "name_keep", "second tide changed the outcome")
	_check(_use(Nave.KEEP_USE).contains("KEEPS ITS VOW"), "chosen tide plate should read settled")
	_check((rt.sign as Label3D).text == "MERROW KEEPS", "sign did not change")
	_check(not (rt.dawn as SpotLight3D).visible, "dawn visible after keep")
	_guide_ok(st, "done")
	_check(str(Nave.guide(st).text).contains("DIVING BELL"), "done guide should send to the diving bell")
	_check((Nave.guide(st).target as Vector3).z > -17.0, "done guide should point out of the nave")
	_check(Nave.interact(game, false) != "" , "plates silent after the finale")
	var reload := await _mount(_json(st))
	_check(bool(reload.cathedral_done) and str(reload.cathedral_choice) == "name_keep" and str(reload.cathedral_offer) == "name", "done state lost on reload")
	_check((Nave.runtime(game).name_pin as Node3D).visible and not (Nave.runtime(game).roll_pins as Node3D).visible, "name pin not shown after reload")
	_check(not Nave.surges_active(reload), "surges after the finale")

	# ---------------------------------------------------------------------
	# 6. ROLL + RISE: mute Caelen, private Hesk, forgive, barge.
	# ---------------------------------------------------------------------
	st = await _mount({"works_done": true, "quarter_done": true, "cathedral_stops": ["moon", "crown", "skull"], "cathedral_cradle": true},
		"caelen", [Hesk.PRIVATE], "forgive", "barge")
	_place(Nave.ENTRY + Vector3(0, 0, -1.0))
	_tick(st, 0.1)
	_check(_use(Nave.CANTOR_USE).contains("SIGN TO THE CANTOR"), "mute Caelen should sign to the Cantor")
	_check(_journal("cathedral_cantor").contains("reads hands"), "mute cantor beat missing")
	_use(Nave.ROLL_USE)
	_check(str(st.cathedral_offer) == "roll", "roll not pinned")
	_check(_journal("cathedral_offer_roll").contains("three thousand and eleven") and _journal("cathedral_offer_roll").contains("only Merrow can read"), "roll journal missing private family")
	_check((Nave.runtime(game).roll_pins as Node3D).visible, "roll pins not shown")
	_wait_round(st)
	_use(Nave.RISE_USE)
	_check(bool(st.cathedral_done) and str(st.cathedral_choice) == "roll_rise", "roll_rise outcome wrong")
	body = _journal("cathedral_roll_rise")
	_check(body.contains("RISE") and body.contains("nothing left to sing") and body.contains("with my hands"), "roll_rise journal wrong")
	_check(_journal("cathedral_yesterday").contains("wrote himself onto a list"), "House of Yesterday thread missing (roll)")
	_check(_all_text().contains("go unwritten"), "forgive Crown not reflected")
	_check(not _all_text().contains("Hesk") and not _all_text().contains("Pip") and not _all_text().contains("HESK"), "private Hesk name leaked")
	_check(not _speakers().has("CAELEN") and _speakers().has("ILSE"), "mute Caelen should not speak; Ilse speaks")
	rt = Nave.runtime(game)
	_tick(st, 30.0)
	var shown := 0
	for lan: Node3D in rt.lanterns:
		if lan.visible:
			shown += 1
	_check(shown == 0, "Merrow's lanterns did not rise away (%d left)" % shown)
	_check((rt.dawn as SpotLight3D).visible and (rt.sign as Label3D).text == "MERROW RISES", "rise visuals missing")
	_check(_bounds_ok(), "lanterns left the footprint")

	# ---------------------------------------------------------------------
	# 7. ROLL + KEEP with public Hesk; NAME + RISE with Ilse in the roots.
	# ---------------------------------------------------------------------
	st = await _mount({"works_done": true, "quarter_done": true, "cathedral_stops": ["moon", "crown", "skull"], "cathedral_cradle": true},
		"", [Hesk.PUBLIC], "hold")
	_use(Nave.ROLL_USE)
	_check(_journal("cathedral_offer_roll").contains("PIP HESK"), "public Hesk should be named")
	_tick(st, 0.1)
	_check(_all_text().contains("Hesk, Pip"), "public Hesk not sung in the round")
	_wait_round(st)
	_use(Nave.KEEP_USE)
	_check(str(st.cathedral_choice) == "roll_keep" and _journal("cathedral_roll_keep").contains("stopped pulling"), "roll_keep outcome wrong")
	_check(_all_text().contains("crown of debts"), "hold Crown not reflected")
	st = await _mount({"works_done": true, "quarter_done": true, "cathedral_stops": ["moon", "crown", "skull"], "cathedral_cradle": true}, "ilse")
	_use(Nave.NAME_USE)
	_wait_round(st)
	_use(Nave.RISE_USE)
	_check(str(st.cathedral_choice) == "name_rise" and _journal("cathedral_name_rise").contains("pulls on me"), "name_rise outcome wrong")
	_check(_journal("cathedral_name_rise").contains("Ilse's roots"), "Ilse in the roots not reflected")
	_check(_speakers().has("CAELEN"), "Caelen should speak when Ilse took the root")

	# ---------------------------------------------------------------------
	# 8. Save hygiene, suspension, guide limits.
	# ---------------------------------------------------------------------
	var dirty := {"cathedral_stops": ["skull", "moon", "bogus", "moon"], "cathedral_choice": "bogus", "cathedral_offer": "crown",
		"cathedral_round": 99.0, "cathedral_swept": 2.0, "cathedral_cantor": "3"}
	Nave._defaults(dirty)
	_check(dirty.cathedral_stops == ["moon"], "stops not sanitised to the rhyme prefix: %s" % str(dirty.cathedral_stops))
	_check(str(dirty.cathedral_choice) == "" and str(dirty.cathedral_offer) == "", "bad choice/offer kept")
	_check(float(dirty.cathedral_round) <= Nave.ROUND_TIME and dirty.cathedral_swept is int and int(dirty.cathedral_cantor) == 3, "numbers not normalised")
	var legacy := {"cathedral_done": true, "cathedral_offer": "roll", "cathedral_tide": "keep"}
	Nave._defaults(legacy)
	_check(str(legacy.cathedral_choice) == "roll_keep", "done record not completed from offer and tide")
	var only_choice := {"cathedral_done": true, "cathedral_choice": "name_rise"}
	Nave._defaults(only_choice)
	_check(str(only_choice.cathedral_offer) == "name" and str(only_choice.cathedral_tide) == "rise", "offer/tide not restored from the choice")
	st = await _mount({"works_done": true})
	rt = Nave.runtime(game)
	game.chapter_id = "ch10_breach"
	var t0 := float(rt.time)
	_tick(st, 0.5)
	_check(is_equal_approx(float(rt.time), t0), "nave stepped outside its chapter")
	_place(Nave.MOON_USE)
	_check(Nave.interact(game, true) == "" and Nave._stops(st).is_empty(), "interact worked outside the chapter")
	game.chapter_id = CH
	var states: Array = [
		{}, {"works_done": true}, {"works_done": true, "cathedral_seen": true},
		{"works_done": true, "cathedral_seen": true, "cathedral_stops": ["moon"]},
		{"works_done": true, "cathedral_seen": true, "cathedral_stops": ["moon", "crown"]},
		{"works_done": true, "cathedral_seen": true, "cathedral_stops": ["moon", "crown", "skull"]},
		{"works_done": true, "quarter_done": true, "cathedral_seen": true, "cathedral_stops": ["moon", "crown", "skull"]},
		{"works_done": true, "quarter_done": true, "cathedral_seen": true, "cathedral_stops": ["moon", "crown", "skull"], "cathedral_cradle": true},
		{"works_done": true, "quarter_done": true, "cathedral_seen": true, "cathedral_offer": "roll", "cathedral_round": 3.0},
		{"works_done": true, "quarter_done": true, "cathedral_seen": true, "cathedral_offer": "roll"},
		{"cathedral_done": true, "cathedral_choice": "roll_rise"},
	]
	for i in states.size():
		_guide_ok(states[i], "table %d" % i)
	_check(_json(st) is Dictionary, "state not JSON-safe")

	# ---------------------------------------------------------------------
	print("CATHEDRAL NAVE TEST: %d checks, %d failures" % [checks, failures.size()])
	if failures.is_empty():
		print("CATHEDRAL NAVE TEST PASSED")
		quit(0)
	else:
		for f in failures:
			printerr("  - ", f)
		quit(1)
