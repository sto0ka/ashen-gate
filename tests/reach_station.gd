extends SceneTree

## Standalone headless regression for Chapter VIII — the Grey Reach listening
## station finale (scripts/chapters/reach_station.gd).
##
## Run with an isolated XDG_DATA_HOME:
##   XDG_DATA_HOME=$(mktemp -d) ./run.sh --headless --script tests/reach_station.gd
## The station is mounted alone on a stub floor covering x -24..24, z -62..-34.

const L = preload("res://scripts/level_builder.gd")
const Hesk = preload("res://scripts/hesk_vigil.gd")
const Station = preload("res://scripts/chapters/reach_station.gd")

const DT := 1.0 / 60.0
const CH := "ch8_reach"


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
	create_timer(120.0).timeout.connect(func() -> void:
		printerr("REACH STATION TEST TIMEOUT")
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


func _mount(state: Dictionary, relay: Dictionary = {}, orchard_choice := "", flags: Array = []) -> Dictionary:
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
	game.level_states["ch7_relay"] = relay
	game.level_states["ch5_orchard"] = {"heart_choice": orchard_choice}
	game.camera_shake = 0.0
	L.slab(game.level_root, "stub_floor", Rect2(-30.0, -66.0, 60.0, 38.0), 0.0, game.mats.stone, 0.8)
	var st: Dictionary = game._state()
	Station.build(game, game.level_root, st)
	_place(Vector3(0, 0, -20))
	await _frames(3)
	return st


func _place(pos: Vector3) -> void:
	game.player.global_position = Vector3(pos.x, pos.y + 0.1, pos.z)
	game.player.velocity = Vector3.ZERO


func _tick(st: Dictionary, seconds: float, phase := "calm") -> void:
	var n := int(ceil(seconds / DT))
	for _i in n:
		game.elapsed += DT
		Station.step(game, st, DT, phase)
		game.narrative.set_gameplay_hud_visible(true)
		game.narrative.tick(DT)


## The call waits for its own voices, and the keys wait for the end of it.
func _hear_call(st: Dictionary, phase := "calm") -> void:
	for _i in int(ceil(90.0 / DT)):
		if Station.call_ready(st) and not game.narrative.is_speaking():
			return
		_tick(st, DT, phase)


func _use(at: Vector3) -> String:
	_place(at)
	var prompt := Station.interact(game, false)
	Station.interact(game, true)
	if "UNDONE" in prompt:
		_check(not bool(game._state().station_done), "one press keyed what cannot be undone")
		Station.interact(game, true)
	return prompt


func _ray(a: Vector3, b: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(a, b)
	q.exclude = [game.player.get_rid()]
	return game.get_world_3d().direct_space_state.intersect_ray(q)


func _journal(id: String) -> String:
	for j: Dictionary in game.journal_entries:
		if str(j.id) == id:
			return str(j.body)
	return ""


func _all_text() -> String:
	var out := ""
	for j: Dictionary in game.journal_entries:
		out += str(j.body) + "\n"
	for s: Array in Station.runtime(game).said:
		out += str(s[0]) + ": " + str(s[1]) + "\n"
	return out


func _speakers() -> Array:
	var out: Array = []
	for s: Array in Station.runtime(game).said:
		out.append(str(s[0]))
	return out


func _json(st: Dictionary) -> Dictionary:
	return JSON.parse_string(JSON.stringify(st))


func _bounds_ok() -> bool:
	var rt: Dictionary = Station.runtime(game)
	var beam: Node3D = rt.beam
	var ok := true
	var stack: Array = [rt.holder]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n == beam:
			continue
		for c in n.get_children():
			stack.append(c)
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			var box: AABB = mi.global_transform * mi.mesh.get_aabb()
			if box.position.x < -24.3 or box.end.x > 24.3 or box.position.z < -62.3 or box.end.z > -33.7 or box.position.y < -1.0:
				printerr("out of bounds: ", mi.get_parent().name, " ", box)
				ok = false
	return ok


func _call_through(st: Dictionary) -> void:
	_use(Station.RECEIVER_USE)
	_check(int(st.station_call) >= 1, "call did not start at the receiver")
	_hear_call(st, "storm")
	_check(Station.call_ready(st), "call never finished (stage %d)" % int(st.station_call))


func _run() -> void:
	game = TestGame.new()
	root.add_child(game)
	game.set_physics_process(false)
	await _frames(3)
	game.set_physics_process(false)
	game.set_process(false)

	# ---------------------------------------------------------------------
	# 1. Build, footprint, shelter, access from every side.
	# ---------------------------------------------------------------------
	var st := await _mount({})
	_check(st.has("station_done") and not bool(st.station_done), "defaults missing station_done")
	_check(not Station.runtime(game).is_empty(), "runtime missing")
	_check(_bounds_ok(), "geometry escapes the x -24..24 z -62..-34 footprint")
	var down := _ray(Vector3(-15, 3, -40), Vector3(-15, -2, -40))
	_check(not down.is_empty() and absf((down.position as Vector3).y) < 0.05, "field floor should stay at y 0")
	_check(not _ray(Vector3(0, 1.5, -50), Vector3(0, 12, -50)).is_empty(), "hall has no roof (storm shelter)")
	var room_up := _ray(Vector3(0, Station.DECK_Y + 1.0, -48), Vector3(0, 20, -48))
	_check(not room_up.is_empty() and (room_up.position as Vector3).y > 8.0, "observation room has no roof")
	var deck := _ray(Vector3(7.5, 9, -48), Vector3(7.5, 2, -48))
	_check(not deck.is_empty() and absf((deck.position as Vector3).y - Station.DECK_Y) < 0.05, "deck not walkable at y 5.4")
	var mid := _ray(Vector3(12.5, 12, -46), Vector3(12.5, -1, -46))
	_check(not mid.is_empty() and absf((mid.position as Vector3).y - 2.7) < 0.4, "stair not walkable midway (%s)" % str(mid.get("position")))
	var landing := _ray(Vector3(11.5, 9, -53.5), Vector3(11.5, 2, -53.5))
	_check(not landing.is_empty() and absf((landing.position as Vector3).y - Station.DECK_Y) < 0.05, "landing missing")
	_check(_ray(Vector3(14.5, Station.DECK_Y + 1.0, -53.5), Vector3(6.5, Station.DECK_Y + 1.0, -53.5)).size() > 0, "landing should be railed on the east")
	_check(_ray(Vector3(11.5, Station.DECK_Y + 1.0, -53.5), Vector3(7.5, Station.DECK_Y + 1.0, -53.5)).is_empty(), "landing not open onto the deck")
	_check(_ray(Vector3(7.5, Station.DECK_Y + 1.0, -53.0), Vector3(7.5, Station.DECK_Y + 1.0, -43.0)).is_empty(), "east deck walk blocked")
	_check(_ray(Vector3(0, Station.DECK_Y + 1.0, -42.5), Vector3(0, Station.DECK_Y + 1.0, -50.5)).is_empty(), "observation room door blocked")
	_check(not _ray(Vector3(-3, Station.DECK_Y + 1.0, -42.5), Vector3(-3, Station.DECK_Y + 1.0, -46)).is_empty(), "observation room south glass missing")
	_check(not _ray(Vector3(-7.5, Station.DECK_Y + 0.6, -48), Vector3(-11, Station.DECK_Y + 0.6, -48)).is_empty(), "deck parapet missing on the west")
	# Hall doors on all four sides; shelter walls between them.
	_check(_ray(Vector3(0, 1.2, -36), Vector3(0, 1.2, -50)).is_empty(), "south door blocked")
	_check(_ray(Vector3(5.5, 1.2, -50), Vector3(5.5, 1.2, -58)).is_empty(), "north door blocked")
	_check(_ray(Vector3(-14, 1.2, -52.2), Vector3(-4, 1.2, -52.2)).is_empty(), "west breach blocked")
	_check(_ray(Vector3(10.2, 1.2, -49), Vector3(4, 1.2, -49)).is_empty(), "east door blocked")
	_check(_ray(Vector3(10.2, 1.2, -48), Vector3(10.2, 1.2, -36)).is_empty(), "east corridor beside the stair blocked")
	_check(not _ray(Vector3(-6, 1.2, -38), Vector3(-6, 1.2, -46)).is_empty(), "hall south wall missing")
	# Walk around the whole building at ground level.
	_check(_ray(Vector3(-21, 1.2, -36), Vector3(-21, 1.2, -61)).is_empty(), "west ring blocked")
	_check(_ray(Vector3(21, 1.2, -36), Vector3(21, 1.2, -56)).is_empty(), "east ring blocked")

	# ---------------------------------------------------------------------
	# 2. Arrive early: no parts. Listening hears only; keys are dead.
	# ---------------------------------------------------------------------
	_place(Station.ENTRY)
	_tick(st, 0.2)
	_check(bool(st.station_seen) and _journal("station_arrival") != "", "arrival beat missing")
	var g := Station.guide(st)
	_check(str(g.text).contains("COIL") and str(g.text).contains("REED"), "no-part guide wrong: %s" % str(g))
	_check(Station.interact(game, false) == "", "prompt where none should be")
	_check(_use(Station.COIL_USE).contains("WEST WRECK"), "empty coil socket prompt wrong")
	_check(not bool(st.station_coil), "coil seated without coil_done")
	_check(_use(Station.LOG_USE).contains("LOG") and _journal("station_log") != "", "operator log missing")
	_check(_use(Station.RECEIVER_USE).contains("LISTEN") and bool(st.station_heard), "receiver should listen early")
	_check(int(st.station_call) == 0, "call started without parts")
	_check(_use(Station.OPEN_USE).contains("DEAD"), "open key should be dead without parts")
	_check(not bool(st.station_done), "keyed without parts")
	_tick(st, 1.0, "warning")
	_tick(st, 1.0, "storm")
	var rt: Dictionary = Station.runtime(game)
	for a: Node3D in rt.arcs:
		_check(not a.visible, "mast arcs while dead")

	# ---------------------------------------------------------------------
	# 3. One part, then both. Mast goes live; arcs in the storm.
	# ---------------------------------------------------------------------
	st.reed_done = true
	_check(str(Station.guide(st).text).contains("REED"), "guide should ask to seat the reed")
	_check(_use(Station.REED_USE).contains("SEAT THE BRASS REED") and bool(st.station_reed), "reed did not seat")
	_check((rt.reed_node as Node3D).visible and not (rt.coil_node as Node3D).visible, "seated parts not shown")
	_check(not Station.is_live(st) and str(Station.guide(st).text).contains("WEST WRECK"), "one-part guide wrong")
	_check(_use(Station.PRIVATE_USE).contains("DEAD"), "key should be dead with one part")
	st.coil_done = true
	_use(Station.COIL_USE)
	_check(Station.is_live(st) and game.story_flags.has("station_live"), "mast not live after both parts")
	_check((rt.mast_light as OmniLight3D).visible, "mast lamp did not light")
	_check(str(Station.guide(st).text).contains("LISTEN"), "live guide should send to the receiver")
	_check(_use(Station.OPEN_USE).contains("LISTEN TO THE RECEIVER FIRST"), "keys should wait for the call")
	_tick(st, 1.0, "storm")
	var any_arc := false
	for a: Node3D in rt.arcs:
		any_arc = any_arc or a.visible
	_check(any_arc, "no arcs on the live mast in the storm")
	_tick(st, 0.3, "calm")
	for a: Node3D in rt.arcs:
		_check(not a.visible, "arcs persist after the storm")

	# ---------------------------------------------------------------------
	# 4. The call (Marrit: no Nell, nothing lost), mid-call save, the keys.
	# ---------------------------------------------------------------------
	_check(_use(Station.RECEIVER_USE).contains("SOMEONE IS ON THE CARRIER"), "receiver prompt with carrier wrong")
	_check(int(st.station_call) == 1 and _speakers().has("MARRIT — RELAY NIGHT SHIFT"), "default caller should be Marrit")
	for _i in int(ceil(60.0 / DT)):
		if int(st.station_call) >= 3:
			break
		_tick(st, DT)
	_check(_all_text().contains("Forty-one"), "intact archive should give the gate book")
	var saved := _json(st)
	st = await _mount(saved)
	rt = Station.runtime(game)
	_check(Station.is_live(st) and (rt.coil_node as Node3D).visible, "parts not restored on reload")
	_check(int(st.station_call) >= 3, "call progress lost on reload")
	_hear_call(st)
	_check(Station.call_ready(st), "call did not finish after reload")
	_check(_all_text().contains("WENNA"), "open-band stranger never broke in")
	_check(str(Station.guide(st).text).contains("KEY THE ROAD"), "post-call guide wrong")
	_place(Station.OPEN_USE)
	var prompt := Station.interact(game, false)
	_check(prompt.contains("OPEN BAND") and prompt.contains("CANNOT BE UNDONE"), "open key prompt wrong: %s" % prompt)
	_place(Station.PRIVATE_USE)
	prompt = Station.interact(game, false)
	_check(prompt.contains("SEALED BAND") and prompt.contains("CANNOT BE UNDONE"), "sealed key prompt wrong: %s" % prompt)
	# Suspended outside the chapter.
	game.chapter_id = "ch7_relay"
	var t0 := float(rt.time)
	_tick(st, 0.5)
	_check(is_equal_approx(float(rt.time), t0), "station stepped outside its chapter")
	game.chapter_id = CH

	# ---------------------------------------------------------------------
	# 5. Open band.
	# ---------------------------------------------------------------------
	_use(Station.OPEN_USE)
	_check(bool(st.station_done) and str(st.station_choice) == "open", "open outcome wrong")
	_check(_journal("station_open").contains("open band") and _journal("station_open").contains("Wall"), "open journal missing consequences")
	_check((rt.beam as Node3D).visible, "choice beam not shown")
	var yaw0 := (rt.beam as Node3D).rotation.y
	_tick(st, 1.0)
	_check(not is_equal_approx((rt.beam as Node3D).rotation.y, yaw0), "open beam should sweep")
	_use(Station.PRIVATE_USE)
	_check(str(st.station_choice) == "open", "second key changed the choice")
	_check(_use(Station.PRIVATE_USE).contains("COLD"), "unchosen key should read cold")
	_check(str(Station.guide(st).text).contains("ON THE AIR"), "done guide wrong")
	_use(Station.RECEIVER_USE)
	var reload := await _mount(_json(st))
	_check(bool(reload.station_done) and (Station.runtime(game).beam as Node3D).visible, "done state lost on reload")

	# ---------------------------------------------------------------------
	# 6. Sealed band: Tam (sorters left), archive burned, mute Caelen,
	#    private Hesk never named.
	# ---------------------------------------------------------------------
	st = await _mount({"coil_done": true, "reed_done": true},
		{"line_lost": "sorters", "line_archive_burned": true, "nell_saved": false}, "caelen", [Hesk.PRIVATE])
	_use(Station.COIL_USE)
	_use(Station.REED_USE)
	_call_through(st)
	_check(_speakers().has("TAM — RELAY NIGHT SHIFT") and not _speakers().has("MARRIT — RELAY NIGHT SHIFT"), "caller should be Tam when the sorters were left")
	Station._relay(game)["relay_game"] = "played"
	_check(str(Station.caller(game).id) == "lisk", "Tam left with the post, so Lisk has the night shift")
	Station._relay(game).erase("relay_game")
	_check(_all_text().contains("archive went up the main"), "burned archive not echoed in the call")
	_check(_all_text().contains("sealed a well"), "lost well not echoed in the call")
	_check(not _speakers().has("CAELEN") and _speakers().has("ILSE"), "mute Caelen should not speak; Ilse speaks for him")
	_use(Station.PRIVATE_USE)
	_check(bool(st.station_done) and str(st.station_choice) == "private", "private outcome wrong")
	var body := _journal("station_private")
	_check(body.contains("sealed band") and body.contains("Wenna"), "private journal missing consequences")
	_check(body.contains("Whoever knocks back is ours"), "burned archive not reflected in private outcome")
	_check(body.contains("once, twice, once"), "private Hesk knock missing")
	_check(not _all_text().contains("Hesk") and not _all_text().contains("Pip"), "private Hesk name leaked")
	_check(not _speakers().has("CAELEN"), "mute Caelen spoke at the end")
	var rt2: Dictionary = Station.runtime(game)
	var e0 := (rt2.beam_mat as StandardMaterial3D).emission_energy_multiplier
	var seen_low := false
	var seen_high := false
	for _i in 240:
		_tick(st, DT)
		var e := (rt2.beam_mat as StandardMaterial3D).emission_energy_multiplier
		seen_low = seen_low or e < 1.0
		seen_high = seen_high or e > 2.0
	_check(seen_low and seen_high, "sealed beam should knock (e0 %.2f)" % e0)
	_check(JSON.parse_string(JSON.stringify(st)) is Dictionary, "state not JSON-safe")

	# ---------------------------------------------------------------------
	# 7. Nell on the night shift, public Hesk, Ilse in the roots, open.
	# ---------------------------------------------------------------------
	st = await _mount({"coil_done": true, "reed_done": true, "station_coil": true, "station_reed": true},
		{"nell_saved": true, "line_lost": ""}, "ilse", [Hesk.PUBLIC])
	_call_through(st)
	_check(_speakers().has("NELL — RELAY NIGHT SHIFT"), "Nell should call when saved")
	_check(_all_text().contains("flooding well"), "Nell's rescue not remembered")
	_check(_speakers().has("THE RECEIVER — ILSE'S VOICE"), "Ilse's root voice missing")
	_use(Station.OPEN_USE)
	_check(_journal("station_open").contains("Pip Hesk"), "public Hesk should be named on the open band")
	_check(str(st.station_choice) == "open", "nell open outcome wrong")

	if failures.is_empty():
		print("REACH STATION TEST PASSED")
		quit(0)
	else:
		printerr("REACH STATION TEST FAILED: %d" % failures.size())
		quit(1)
