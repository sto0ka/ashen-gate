extends SceneTree

## Standalone headless regression for Chapter IX — the Glass Parish west
## district: the Mending House heist (scripts/chapters/glass_clinic.gd).
##
## Run with an isolated XDG_DATA_HOME:
##   XDG_DATA_HOME=$(mktemp -d) ./run.sh --headless --script tests/glass_clinic.gd
## The district is mounted alone on a stub floor covering its footprint.

const L = preload("res://scripts/level_builder.gd")
const Hesk = preload("res://scripts/hesk_vigil.gd")
const Clinic = preload("res://scripts/chapters/glass_clinic.gd")

const DT := 1.0 / 60.0
const CH := "ch9_glass"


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
		printerr("GLASS CLINIC TEST TIMEOUT")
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


func _mount(state: Dictionary, station := "", heart := "", flags: Array = []) -> Dictionary:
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
	game.level_states["ch8_reach"] = {"station_choice": station, "station_done": station != ""}
	game.level_states["ch5_orchard"] = {"heart_choice": heart}
	game.camera_shake = 0.0
	L.slab(game.level_root, "stub_floor", Rect2(-62.0, -30.0, 48.0, 52.0), 0.0, game.mats.stone, 0.8)
	var st: Dictionary = game._state()
	Clinic.build(game, game.level_root, st)
	_place(Vector3(-10, 0, 0))
	await _frames(3)
	return st


func _rt() -> Dictionary:
	return Clinic.runtime(game)


func _place(pos: Vector3) -> void:
	game.player.global_position = Vector3(pos.x, pos.y + 0.1, pos.z)
	game.player.velocity = Vector3.ZERO


func _tick(st: Dictionary, seconds: float, phase := "live") -> void:
	var n := int(ceil(seconds / DT))
	for _i in n:
		game.elapsed += DT
		Clinic.step(game, st, DT, phase)


func _use(at: Vector3) -> String:
	_place(at)
	var prompt := Clinic.interact(game, false)
	Clinic.interact(game, true)
	return prompt


func _ray(a: Vector3, b: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(a, b)
	q.exclude = [game.player.get_rid()]
	return game.get_world_3d().direct_space_state.intersect_ray(q)


func _clear(a: Vector3, b: Vector3) -> bool:
	return _ray(a, b).is_empty()


func _floor_y(x: float, z: float, top := 12.0) -> float:
	var hit := _ray(Vector3(x, top, z), Vector3(x, -3, z))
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
	var g := Clinic.guide(st)
	_check(g.has("text") and g.has("target"), "guide missing keys")
	_check(str(g.text).length() <= 42, "guide text too long (%d): %s" % [str(g.text).length(), g.text])
	_check(g.target is Vector3, "guide target not a Vector3")


func _bounds_ok() -> bool:
	var ok := true
	var stack: Array = [_rt().holder]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n.name.begins_with("lens_beam") or n.name.begins_with("lens_") and n is Node3D and not (n is StaticBody3D) and n.get_child_count() > 2:
			# Lens pivot: head inside, beam may reach past the footprint.
			for c in n.get_children():
				if not str(c.name).begins_with("@") and c is Node3D and not (c.get_child_count() > 0 and c.get_child(0).name.begins_with("lens_beam")):
					stack.append(c)
			continue
		for c in n.get_children():
			stack.append(c)
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			var box: AABB = mi.global_transform * mi.mesh.get_aabb()
			if box.position.x < -56.3 or box.end.x > -18.7 or box.position.z < -26.3 or box.end.z > 18.3 or box.position.y < -0.5:
				printerr("out of bounds: ", mi.get_parent().name, " ", box)
				ok = false
	return ok


func _knock(st: Dictionary, pattern: Array) -> void:
	_place(Clinic.MIRROR_BOOTH)
	for g in pattern.size():
		for k in int(pattern[g]):
			Clinic.interact(game, true)
			_tick(st, 0.2)
		_tick(st, 0.5)
	_tick(st, Clinic.KNOCK_END + 0.2)


func _run() -> void:
	game = TestGame.new()
	root.add_child(game)
	game.set_physics_process(false)
	await _frames(3)
	game.set_physics_process(false)
	game.set_process(false)

	# ---------------------------------------------------------------------
	# 1. Build, footprint, open approaches, the house and its roof.
	# ---------------------------------------------------------------------
	var st := await _mount({}, "private", "caelen", [Hesk.PRIVATE])
	var rt := _rt()
	_check(not rt.is_empty(), "runtime missing from root meta")
	_check(st.has("clinic_done") and not bool(st.clinic_done) and str(st.clinic_choice) == "", "defaults missing")
	_check(_json(st) is Dictionary and _json(st).size() == st.size(), "state not JSON-safe")
	_check(_bounds_ok(), "geometry escapes the x -56..-19 z -26..18 footprint")
	_check(absf(_floor_y(-30, 0)) < 0.05, "street floor should be the parent's y 0")
	_check(_clear(Vector3(-19.5, 1.2, 0), Vector3(-36, 1.2, 0)), "east approach at z 0 blocked")
	_check(_clear(Vector3(-36, 1.2, 17.8), Vector3(-36, 1.2, -2)), "south approach blocked")
	_check(_clear(Vector3(-19.5, 1.2, -2), Vector3(-53.4, 1.2, -2)), "lane to the market's west end blocked")
	_check(_clear(Vector3(-19.5, 1.2, -16), Vector3(-36.5, 1.2, -16)), "Lamp Square not open from the east")
	_check(_clear(Vector3(-32, 1.2, -17), Vector3(-40, 1.2, -17)), "front door blocked")
	_check(not _clear(Vector3(-36, 1.2, -22), Vector3(-40, 1.2, -22)), "clinic east wall missing")
	_check(_clear(Vector3(-39, 1.2, -12.8), Vector3(-44, 1.2, -12.8)), "counter gate blocked")
	_check(_clear(Vector3(-44.4, 1.2, -16), Vector3(-44.4, 1.2, -18.5)), "ward to fitting doorway blocked")
	_check(_clear(Vector3(-36, 1.2, -25), Vector3(-53.5, 1.2, -25)), "Wire Alley blocked")
	_check(not _clear(Vector3(-48.8, 1.2, -8), Vector3(-48.8, 1.2, -12)), "back door should start shut")
	_check(not _clear(Vector3(-48.5, 1.2, -20.8), Vector3(-51.5, 1.2, -20.8)), "vault door should start shut")
	_check(not _clear(Vector3(-55, 1.2, -15.2), Vector3(-52.5, 1.2, -15.2)), "hidden panel should start shut")
	_check(not _clear(Vector3(-52.5, 1.2, 4.3), Vector3(-55.2, 1.2, 4.3)), "mirror should start shut")
	_check(not _clear(Vector3(-46, 1.5, -16), Vector3(-46, 8, -16)), "clinic has no roof")
	_check(absf(_floor_y(-45, -16) - Clinic.ROOF_Y) < 0.05, "roof not walkable at y 5")
	var stair_mid := _floor_y(-40, -6.65)
	_check(stair_mid > 1.8 and stair_mid < 3.3, "roof stair not walkable midway (%.2f)" % stair_mid)
	_check(absf(_floor_y(-52, -19) - (Clinic.ROOF_Y + 0.16)) < 0.1, "skylight shutter should cover the hole")
	_check(_clear(Vector3(-54.6, 1.2, 5.5), Vector3(-54.6, 1.2, -23.5)), "Needle passage not walkable")
	_check((rt.lenses as Array).size() == 2, "private road should have two lenses")
	_check(rt.get("wenna") == null, "Wenna should not be in the parish on the sealed road")

	# ---------------------------------------------------------------------
	# 2. Arrival, Kett's tips, the board (sealed road, private Hesk).
	# ---------------------------------------------------------------------
	_place(Clinic.ENTRY)
	_tick(st, 0.2)
	_check(bool(st.clinic_seen) and _journal("clinic_arrival") != "", "arrival beat missing")
	_check(_journal("clinic_arrival").contains("old and bored"), "sealed road arrival should note the bored lenses")
	_check(not _speakers().has("CAELEN") and _speakers().has("ILSE"), "mute Caelen should not speak; Ilse speaks for him")
	_check(str(Clinic.guide(st).text).contains("KETT"), "first guide should send to Kett")
	_guide_ok(st)
	_check(Clinic.interact(game, false) == "", "prompt where none should be")
	_check(_use(Clinic.WENNA_USE) == "", "no Wenna prompt on the sealed road")
	_check(_use(Clinic.BOARD_USE).contains("BOARD"), "board prompt wrong")
	_check(_journal("clinic_board").contains("W. CROFT") and _journal("clinic_board").contains("PRESUMED"), "Wenna's dead seal should hang on the sealed road")

	# ---------------------------------------------------------------------
	# 3. Trespass without a chit: Imre sees, the player is walked out.
	# ---------------------------------------------------------------------
	rt.vey_t = 0.0
	_place(Vector3(-43.4, 0, -12.8))
	_tick(st, 0.3)
	_check(str(rt.seen_by) == "imre" and float(st.clinic_alarm) > 0.2, "Imre should see a trespasser past the gate")
	_tick(st, 1.0)
	_check(int(st.clinic_caught) == 1, "trespasser not caught")
	_check(game.player.global_position.distance_to(Clinic.SQUARE_OUT) < 0.5, "caught player not walked out to Lamp Square")
	_check(_journal("clinic_caught") != "" and float(st.clinic_alarm) == 0.0, "caught beat/alarm reset wrong")
	# Splice the sign: Imre goes out to it, the gate is unwatched.
	_check(not Clinic.splice(game, Vector3(-30, 0, -12)), "splice on bare ground should not count")
	_place(Vector3(-20, 0, 15))
	_check(not Clinic.splice(game, Clinic.LOCK_JUNCTION), "splice past 30 m should fail")
	_place(Vector3(-30, 0, -17))
	_check(Clinic.splice(game, Clinic.SIGN_JUNCTION + Vector3(0.11, 0, 0)), "sign junction splice missed")
	_check(float(rt.clerk_away) > 0.0 and str(rt.clerk_by) == "sign", "Imre not distracted by the sign")
	rt.vey_t = 0.0
	_place(Vector3(-43.4, 0, -12.8))
	_tick(st, 1.0)
	_check(float(st.clinic_alarm) == 0.0, "distracted Imre still saw the trespasser")
	_tick(st, Clinic.DISTRACT_SIGN)
	_check(float(rt.clerk_away) == 0.0, "sign distraction never ended")

	# ---------------------------------------------------------------------
	# 4. The secret: wrong knock, family knock, the passage, the drawer.
	# ---------------------------------------------------------------------
	_place(Clinic.SQUARE_OUT)
	_tick(st, 4.0)
	_check(_use(Clinic.CHALK_USE).contains("CHALK") and bool(st.clinic_hint), "chalk hint missing")
	_knock(st, [1])
	_check(not bool(st.clinic_mirror_open) and int(st.clinic_knock_fail) == 1, "a stranger's knock should fail")
	_knock(st, [1, 2, 1])
	_check(bool(st.clinic_mirror_open), "family knock did not open the mirror")
	_check(_journal("clinic_mirror").contains("sealed band"), "sealed road not echoed at the mirror")
	await _frames(2)
	_check(_clear(Vector3(-52.5, 1.2, 4.3), Vector3(-55.2, 1.2, 4.3)), "open mirror still blocks")
	_check(str(Clinic.guide(st).text).contains("NEEDLE"), "guide should follow the passage")
	_guide_ok(st)
	_check(_use(Clinic.DRAWER_USE).contains("DRAWER") and bool(st.clinic_secret), "drawer of names missing")
	_check(_journal("clinic_secret").contains("drowned"), "secret journal wrong")
	_check(_use(Clinic.PANEL_PASSAGE).contains("PANEL") and bool(st.clinic_panel_open), "panel did not slide")
	await _frames(2)
	_check(_clear(Vector3(-55, 1.2, -15.2), Vector3(-52.5, 1.2, -15.2)), "open panel still blocks")
	_check(str(Clinic.guide(st).text).contains("COPY"), "vault guide wrong")
	_guide_ok(st)
	_check(_use(Clinic.CRADLE_USE).contains("NOT YOURS"), "cradle should refuse without a lender")
	_check(not bool(st.clinic_done), "cradle took the seal without a lender")
	# Standing in the vault in the live phase is trespass, but no one sees it.
	_place(Clinic.LATHE_USE)
	_tick(st, 1.0)
	_check(float(st.clinic_alarm) == 0.0, "vault should be unwatched from outside")
	var prompt := Clinic.interact(game, false)
	_check(prompt.contains("COPY") and not prompt.contains("AGAIN"), "lathe prompt wrong: %s" % prompt)
	_use(Clinic.LATHE_USE)
	_check(not bool(st.clinic_done) and _all_text().contains("wrong one"), "the price is said before it is paid")
	_check(Clinic.interact(game, false).contains("CANNOT BE UNDONE"), "the second press is final")
	_rt().time += 20.0
	_check(not Clinic.interact(game, false).contains("AGAIN"), "walking off lets it go")
	var mid := _json(st)
	st = await _mount(mid, "private", "caelen", [Hesk.PRIVATE])
	rt = _rt()
	await _frames(2)
	_check(bool(st.clinic_mirror_open) and _clear(Vector3(-55, 1.2, -15.2), Vector3(-52.5, 1.2, -15.2)), "secret doors lost on reload")
	_use(Clinic.LATHE_USE)
	_use(Clinic.LATHE_USE)
	_check(bool(st.clinic_done) and str(st.clinic_choice) == "copy", "copy outcome wrong")
	var body := _journal("clinic_copy")
	_check(body.contains("two of him") and body.contains("Wenna"), "copy journal missing consequences")
	_check(body.contains("drowned names"), "secret not reflected in the finale")
	_check(body.contains("I did the work with my hands"), "mute Caelen not reflected in the finale")
	_check(not _speakers().has("CAELEN"), "mute Caelen spoke at the end")
	_check(not _all_text().contains("Hesk") and not _all_text().contains("Pip"), "private Hesk name leaked")
	_check(str(Clinic.guide(st).text).contains("BACK TO THE STREET") and not str(Clinic.guide(st).text).contains("PARISH"), "done guide should send back to the street, not out of the Parish")
	_guide_ok(st)
	_use(Clinic.CRADLE_USE)
	_check(str(st.clinic_choice) == "copy", "second finale changed the choice")
	_check((rt.seal_node as Node3D).visible, "copied seal should stay in its cradle")
	_place(Clinic.LATHE_USE)
	_tick(st, 1.0, "free")
	_check(float(st.clinic_alarm) == 0.0, "alarm after the finale")
	await _frames(2)
	_check(_clear(Vector3(-48.5, 1.2, -20.8), Vector3(-51.5, 1.2, -20.8)), "vault should open for the way out")
	var reload := await _mount(_json(st), "private", "caelen", [Hesk.PRIVATE])
	_check(bool(reload.clinic_done) and str(reload.clinic_choice) == "copy", "done state lost on reload")

	# ---------------------------------------------------------------------
	# 5. Open road: Wenna, three lenses, the chit, Brannoc lends, Vey's round.
	# ---------------------------------------------------------------------
	st = await _mount({}, "open", "", [Hesk.PUBLIC])
	rt = _rt()
	_check((rt.lenses as Array).size() == 3, "open road should add a Warden lens")
	_check(rt.get("wenna") is Node3D, "Wenna should be home on the open road")
	_place(Clinic.ENTRY)
	_tick(st, 0.2)
	_check(_journal("clinic_arrival").contains("new red lenses"), "open road arrival should note the new lenses")
	_check(_speakers().has("CAELEN"), "Caelen should speak when not mute")
	_check(_use(Clinic.WENNA_USE).contains("TALK") and int(st.clinic_wenna) == 1, "Wenna talk wrong")
	_check(_all_text().contains("Six of us"), "Wenna should remember the road")
	_check(_use(Clinic.WENNA_USE).contains("KEEP IMRE BUSY") and str(rt.clerk_by) == "wenna", "Wenna distraction wrong")
	_check(Clinic.interact(game, false).contains("BUSY"), "Wenna busy prompt wrong")
	_tick(st, 1.0)
	_check((rt.wenna as Node3D).position.distance_to(Clinic.WENNA) > 2.0, "Wenna never walked to the counter")
	_check(_use(Clinic.BOARD_USE) != "" and _journal("clinic_board").contains("PIP HESK"), "public Hesk should be named on the board")
	_check(_journal("clinic_board").contains("SHE CAME HOME"), "open road board missing Wenna's note")
	_check(_use(Clinic.KETT_USE).contains("KETT") and bool(st.clinic_chit), "Kett did not give the chit")
	for i in 6:
		_use(Clinic.KETT_USE)
	_check(_all_text().contains("old knock") and bool(st.clinic_hint), "Kett never tipped the secret")
	_tick(st, Clinic.DISTRACT_WENNA)
	# With a chit the ward is legal.
	rt.vey_t = 0.0
	_place(Vector3(-43.4, 0, -12.8))
	_tick(st, 1.0)
	_check(float(st.clinic_alarm) == 0.0, "chit holder treated as a trespasser in the ward")
	_check(_use(Clinic.BRANNOC_USE).contains("SIT") and bool(st.clinic_talked), "Brannoc talk wrong")
	_check(_all_text().contains("Wardens ride my route"), "open road not echoed by Brannoc")
	_check(_use(Clinic.BRANNOC_USE).contains("LEND") and bool(st.clinic_lent), "Brannoc did not lend")
	_check(str(Clinic.guide(st).text).contains("LENT"), "lent guide wrong")
	_guide_ok(st)
	# Picking the vault while Vey is at her bench: caught.
	rt.vey_t = 0.0
	_check(Clinic.vey_at(game) == "bench", "Vey should start at her bench")
	_check(_use(Clinic.VAULT_OUT).contains("WAIT FOR VEY"), "vault pick prompt wrong")
	_check(str(rt.pick) == "vault", "vault pick not started")
	_tick(st, 1.5)
	_check(int(st.clinic_caught) == 1 and not bool(st.clinic_vault_open), "Vey should catch a picker at her bench")
	# During her ward round, the door is unwatched.
	rt.vey_t = 18.5
	_check(Clinic.vey_at(game) == "ward", "Vey should be on her ward round")
	_use(Clinic.VAULT_OUT)
	_tick(st, Clinic.PICK_TIME + 0.2)
	_check(bool(st.clinic_vault_open) and int(st.clinic_caught) == 1, "vault pick during the round failed")
	await _frames(2)
	_check(_clear(Vector3(-48.5, 1.2, -20.8), Vector3(-51.5, 1.2, -20.8)), "open vault door still blocks")
	_check(_journal("clinic_vault") != "", "vault beat missing")
	# Walking away cancels a pick.
	prompt = _use(Clinic.CRADLE_USE)
	_check(prompt.contains("TAKE THE SEAL BRANNOC LENT") and prompt.contains("CANNOT BE UNDONE"), "lent cradle prompt wrong: %s" % prompt)
	_check(bool(st.clinic_done) and str(st.clinic_choice) == "lend", "lend outcome wrong")
	body = _journal("clinic_lend")
	_check(body.contains("blessing") and body.contains("Warden"), "lend journal missing consequences")
	_check(not (rt.seal_node as Node3D).visible, "lent seal still in its cradle")
	_check(_use(Clinic.LATHE_USE).contains("COLD"), "lathe should be cold after a lend")
	_check(_use(Clinic.BRANNOC_USE).contains("SPEAK") and _all_text().contains("Bring it back warm"), "Brannoc after-line missing")

	# ---------------------------------------------------------------------
	# 6. The other ways in: back door under a looped lens, a lens that sees,
	#    the roof in a blackout, the motor, the mag-lock junction.
	# ---------------------------------------------------------------------
	st = await _mount({}, "private")
	rt = _rt()
	var yard: Dictionary = rt.lenses[0]
	yard.sweep = 0.0
	_check(_use(Clinic.BACK_OUT).contains("PICK THE BACK DOOR"), "back door prompt wrong")
	_tick(st, 0.3)
	_check(str(rt.seen_by) == "lens_0" and float(st.clinic_alarm) > 0.0, "yard lens should see a picker in its beam")
	_tick(st, 1.5)
	_check(int(st.clinic_caught) == 1 and not bool(st.clinic_back_open), "lens catch failed")
	_place(Vector3(-46, 0, -2))
	_check(Clinic.splice(game, Vector3(yard.eye.x + 0.2, 1.3, yard.eye.z)), "yard lens junction splice missed")
	_check(float(yard.loop) > 0.0, "yard lens not looped")
	_use(Clinic.BACK_OUT)
	_tick(st, Clinic.PICK_TIME + 0.2)
	_check(bool(st.clinic_back_open) and float(st.clinic_alarm) == 0.0, "back door pick under a looped lens failed")
	await _frames(2)
	_check(_clear(Vector3(-48.8, 1.2, -8), Vector3(-48.8, 1.2, -12)), "open back door still blocks")
	_place(Clinic.BACK_IN)
	_check(Clinic.interact(game, false) == "", "open back door should have no prompt")
	# Pick cancels when you step away.
	_check(_use(Clinic.VAULT_OUT).contains("PICK"), "inner vault prompt wrong")
	_place(Vector3(-46, 0, -12))
	_tick(st, 0.1)
	_check(str(rt.pick) == "", "pick did not cancel when stepping away")
	# The roof in a blackout: lenses dark, neon out.
	_tick(st, 0.1, "blackout")
	var neon_off := true
	for n in rt.neon:
		neon_off = neon_off and not (n as Node3D).visible
	_check(neon_off, "neon still lit in the blackout")
	_place(Clinic.SKY_USE)
	_check(Clinic.interact(game, false).contains("PADLOCK"), "skylight prompt wrong")
	Clinic.interact(game, true)
	_tick(st, Clinic.PICK_TIME + 0.2, "blackout")
	_check(bool(st.clinic_sky_open) and float(st.clinic_alarm) == 0.0, "skylight pick in the blackout failed")
	await _frames(2)
	_check(_floor_y(-52, -19) < 0.2, "open skylight should drop into the vault")
	_tick(st, 0.2, "live")
	_check((rt.neon[0] as Node3D).visible, "neon did not return after the blackout")
	# Imre in the dark only sees what's under her nose.
	_place(Vector3(-43.4, 0, -12.8))
	_tick(st, 0.5, "blackout")
	_check(float(st.clinic_alarm) == 0.0, "Imre saw across the room in the blackout")
	_place(Clinic.CLERK_POS + Vector3(-1.5, 0, 1.0))
	_tick(st, 0.3, "blackout")
	_check(str(rt.seen_by) == "imre", "Imre should see someone right beside her in the blackout")
	_tick(st, 2.0, "live")
	# The motor and the mag-lock junction.
	st = await _mount({}, "")
	rt = _rt()
	_place(Vector3(-40, 0, -26 + 1.0))
	_check(Clinic.splice(game, Clinic.LOCK_JUNCTION + Vector3(0, 0, -0.1)), "lock junction splice missed")
	_check(bool(st.clinic_lock_cut) and _journal("clinic_lock_cut") != "", "mag-lock not cut")
	_check(str(Clinic.guide(st).text).contains("DEAD"), "dead-lock guide wrong")
	_guide_ok(st)
	_check(_use(Clinic.VAULT_OUT).contains("DEAD MAG-LOCK") and bool(st.clinic_vault_open), "dead mag-lock door did not open")
	_place(Vector3(-38, 0, -3))
	_check(Clinic.splice(game, Clinic.SKY_MOTOR + Vector3(0.1, 0, 0)), "motor splice missed")
	_check(bool(st.clinic_sky_open), "motor splice did not open the skylight")
	# Free phase: nobody cares any more.
	_place(Vector3(-46, 0, -12))
	_tick(st, 1.0, "free")
	_check(float(st.clinic_alarm) == 0.0, "free phase still watched")
	# Suspended outside the chapter; garbage state sanitised.
	game.chapter_id = "ch8_reach"
	var t0 := float(rt.time)
	_tick(st, 0.5)
	_check(is_equal_approx(float(rt.time), t0), "clinic stepped outside its chapter")
	_check(not Clinic.splice(game, Clinic.SIGN_JUNCTION), "splice worked outside the chapter")
	game.chapter_id = CH
	var bad := await _mount({"clinic_choice": "steal", "clinic_alarm": 9.0, "clinic_wenna": 7}, "open")
	_check(str(bad.clinic_choice) == "" and float(bad.clinic_alarm) == 1.0 and int(bad.clinic_wenna) == 2, "bad state not sanitised")
	_guide_ok(bad)
	_guide_ok({})
	_check(str(Clinic.guide({}).text).length() > 0, "empty guide")

	if failures.is_empty():
		print("GLASS CLINIC TEST PASSED")
		quit(0)
	else:
		printerr("GLASS CLINIC TEST FAILED: %d" % failures.size())
		quit(1)
