extends SceneTree

## Standalone headless regression for Chapter IX — the Glass Parish finale
## district (scripts/chapters/glass_crown.gd).
##
## Run with an isolated XDG_DATA_HOME:
##   XDG_DATA_HOME=$(mktemp -d) ./run.sh --headless --script tests/glass_crown.gd
## The district is mounted alone on a stub floor covering x -35..35, z -60..-26.

const L = preload("res://scripts/level_builder.gd")
const Hesk = preload("res://scripts/hesk_vigil.gd")
const Crown = preload("res://scripts/chapters/glass_crown.gd")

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
	create_timer(150.0).timeout.connect(func() -> void:
		printerr("GLASS CROWN TEST TIMEOUT")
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


func _mount(state: Dictionary, station := "", orchard_choice := "", flags: Array = []) -> Dictionary:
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
	game.level_states["ch8_reach"] = {"station_choice": station}
	game.level_states["ch5_orchard"] = {"heart_choice": orchard_choice}
	game.camera_shake = 0.0
	L.slab(game.level_root, "stub_floor", Rect2(-35.0, -60.0, 70.0, 34.0), 0.0, game.mats.stone, 0.8)
	var st: Dictionary = game._state()
	Crown.build(game, game.level_root, st)
	_place(Vector3(0, 0, -20))
	await _frames(3)
	return st


func _place(pos: Vector3) -> void:
	game.player.global_position = Vector3(pos.x, pos.y + 0.1, pos.z)
	game.player.velocity = Vector3.ZERO


func _pos() -> Vector3:
	return game.player.global_position


func _tick(st: Dictionary, seconds: float, phase := "live") -> void:
	var n := int(ceil(seconds / DT))
	for _i in n:
		game.elapsed += DT
		Crown.step(game, st, DT, phase)


func _use(at: Vector3) -> String:
	_place(at)
	var prompt := Crown.interact(game, false)
	Crown.interact(game, true)
	return prompt


func _ray(a: Vector3, b: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(a, b, L.LAYER_WORLD)
	q.exclude = [game.player.get_rid()]
	return game.get_world_3d().direct_space_state.intersect_ray(q)


func _floor_y(x: float, z: float) -> float:
	var hit := _ray(Vector3(x, 40, z), Vector3(x, -3, z))
	return (hit.position as Vector3).y if not hit.is_empty() else -99.0


func _journal(id: String) -> String:
	for j: Dictionary in game.journal_entries:
		if str(j.id) == id:
			return str(j.body)
	return ""


func _all_text() -> String:
	var out := ""
	for j: Dictionary in game.journal_entries:
		out += str(j.body) + "\n"
	for s: Array in Crown.runtime(game).said:
		out += str(s[0]) + ": " + str(s[1]) + "\n"
	return out


func _speakers() -> Array:
	var out: Array = []
	for s: Array in Crown.runtime(game).said:
		out.append(str(s[0]))
	return out


func _json(st: Dictionary) -> Dictionary:
	return JSON.parse_string(JSON.stringify(st))


func _guide_ok(st: Dictionary, stage: String) -> void:
	var g := Crown.guide(st)
	_check(g.has("text") and g.has("target") and g.target is Vector3, "guide malformed at %s" % stage)
	_check(str(g.text).length() <= 42, "guide too long at %s: '%s' (%d)" % [stage, g.text, str(g.text).length()])


func _bounds_ok() -> bool:
	var rt: Dictionary = Crown.runtime(game)
	var ok := true
	var stack: Array = [rt.holder]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children():
			stack.append(c)
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			var box: AABB = mi.global_transform * mi.mesh.get_aabb()
			if box.position.x < -31.05 or box.end.x > 31.05 or box.position.z < -55.05 or box.end.z > -29.95 or box.position.y < -1.0:
				printerr("out of bounds: ", mi.get_parent().name, " ", box)
				ok = false
	return ok


func _splice_all(st: Dictionary) -> void:
	for id: String in Crown.JUNCTION_ORDER:
		_use(Crown.JUNCTIONS[id].use)
	_check(Crown._splices(st).size() == 3, "splicing by hand failed")


func _blackout(st: Dictionary) -> void:
	_check(_use(Crown.BREAKER_USE).contains("THROW"), "breaker not ready")
	_check(Crown.blackout_active(st), "blackout did not start")


func _run() -> void:
	game = TestGame.new()
	root.add_child(game)
	game.set_physics_process(false)
	await _frames(3)
	game.set_physics_process(false)
	game.set_process(false)

	# ---------------------------------------------------------------------
	# 1. Build, footprint, approaches, shelter.
	# ---------------------------------------------------------------------
	var st := await _mount({})
	_check(st.has("crown_done") and not bool(st.crown_done) and str(st.crown_choice) == "", "defaults wrong")
	_check(not Crown.runtime(game).is_empty(), "runtime missing from root metadata")
	_check(_bounds_ok(), "geometry escapes x -31..31 z -55..-30")
	_check(absf(_floor_y(0, -30.4)) < 0.05, "south approach on x 0 should be ground at y 0")
	_check(absf(_floor_y(-26, -40)) < 0.05 and absf(_floor_y(26, -50)) < 0.05 and absf(_floor_y(0, -54.5)) < 0.05, "ground ring around the plinth not open")
	_check(_ray(Vector3(0, 1.0, -26), Vector3(0, 1.0, -31.0)).is_empty(), "south approach blocked before the ramp")
	var mid := _floor_y(0, -34.5)
	_check(absf(mid - 1.5) < 0.25, "grand ramp not walkable midway (%.2f)" % mid)
	_check(absf(_floor_y(0, -38.6) - Crown.TOP) < 0.05, "plinth top not at y 3")
	_check(absf(_floor_y(-18.5, -36.0) - 1.5) < 0.3, "west side ramp not walkable (%.2f)" % _floor_y(-18.5, -36.0))
	_check(absf(_floor_y(18.5, -36.0) - 1.5) < 0.3, "east side ramp not walkable")
	_check(absf(_floor_y(18.5, -43.0) - Crown.TOP) < 0.05, "east landing missing")
	_check(_ray(Vector3(18.5, 4.0, -43.0), Vector3(12.0, 4.0, -43.0)).is_empty(), "east landing not open onto the plinth")
	_check(_ray(Vector3(0, 4.2, -37.0), Vector3(0, 4.2, -45.5)).is_empty(), "nave south door blocked")
	_check(_ray(Vector3(-13, 4.2, -44.2), Vector3(-6, 4.2, -44.2)).is_empty(), "west side door blocked")
	_check(_ray(Vector3(13, 4.2, -44.2), Vector3(4.8, 4.2, -44.2)).is_empty(), "east side door blocked")
	_check(not _ray(Vector3(-6, 4.2, -37.0), Vector3(-6, 4.2, -42.0)).is_empty(), "nave south wall missing")
	_check(not _ray(Vector3(0, 5.0, -45.0), Vector3(0, 30.0, -45.0)).is_empty(), "nave has no roof (rain shelter)")
	_check(not _ray(Vector3(0, 4.2, -44.0), Vector3(0, 4.2, -47.6)).is_empty(), "ward should block the sanctum")
	_check(not _ray(Vector3(-13.4, 3.8, -48.0), Vector3(-16.0, 3.8, -48.0)).is_empty(), "west feed junction not solid")
	_guide_ok(st, "fresh")

	# ---------------------------------------------------------------------
	# 2. Early visit: arrival, teller, roll. No seals yet.
	# ---------------------------------------------------------------------
	_place(Crown.ENTRY + Vector3(0, 0, -1.0))
	_tick(st, 0.2)
	_check(bool(st.crown_seen) and _journal("crown_arrival") != "", "arrival beat missing")
	_check(_speakers().has("CAELEN"), "Caelen should speak by default")
	_guide_ok(st, "arrived")
	_check(str(Crown.guide(st).text).contains("TELLER"), "guide should send to the teller")
	_check(_use(Crown.TELLER_USE).contains("TELLER") and _journal("crown_teller").contains("leased"), "teller explanation missing")
	_check(_use(Crown.ROLL_USE).contains("ROLL") and _journal("crown_roll") != "", "roll of leases missing")
	_check(str(Crown.guide(st).text).contains("SPLICE"), "guide should ask for splices: %s" % str(Crown.guide(st)))
	_check(_use(Crown.BREAKER_USE).contains("0/3"), "breaker should count feeds")
	_check(not Crown.blackout_active(st), "blackout without splices")

	# ---------------------------------------------------------------------
	# 3. Splices: by hand, ranged within 30 m, refused beyond 30 m.
	# ---------------------------------------------------------------------
	_check(_use(Crown.JUNCTIONS.west.use).contains("SPLICE THE WEST FEED"), "west junction prompt wrong")
	_check(Crown._splices(st) == ["west"], "west splice not recorded")
	_place(Vector3(0, 0, -20))
	_check(not Crown.splice(game, Crown.JUNCTIONS.east.at), "ranged splice should fail beyond 30 m")
	_check(not Crown.splice(game, Vector3(-25, 0, -50)), "ranged splice on bare ground should fail")
	_place(Vector3(10, 0, -32))
	_check(Crown.splice(game, Crown.JUNCTIONS.east.at + Vector3(0.3, 0.2, 0.45)), "ranged splice on east junction failed")
	_check(not Crown.splice(game, Crown.JUNCTIONS.east.at), "re-splicing should return false")
	_check(Crown.splice(game, Crown.JUNCTIONS.north.at + Vector3(0, 0, 0.3)), "ranged splice on north junction failed")
	_check(Crown._splices(st).size() == 3 and _journal("crown_spliced") != "", "three splices not complete")
	_guide_ok(st, "spliced, no seals")
	_check(str(Crown.guide(st).text).contains("IDENTITY AND TRANSIT"), "guide should ask for both seals: %s" % str(Crown.guide(st)))

	# ---------------------------------------------------------------------
	# 4. Blackout without seals: ward drops, reliquary locked, power returns
	#    and the player is shown out of the sanctum.
	# ---------------------------------------------------------------------
	var rt: Dictionary = Crown.runtime(game)
	_blackout(st)
	_guide_ok(st, "blackout no seals")
	_check(_ray(Vector3(0, 4.2, -44.0), Vector3(0, 4.2, -47.6)).is_empty(), "ward should drop in the blackout")
	for b: Node3D in rt.beams:
		_check(not b.visible, "sentry beam visible during blackout")
	var street0 := (rt.street[0] as OmniLight3D).light_energy
	_tick(st, 0.5)
	_check((rt.street[0] as OmniLight3D).light_energy > 2.0 and (rt.street[0] as OmniLight3D).light_energy > street0 * 0.5, "street lamps should blaze in the blackout")
	var locked := _use(Crown.RELIQ_USE)
	_check(locked.contains("IDENTITY SEAL") and locked.contains("TRANSIT SEAL"), "locked reliquary prompt wrong: %s" % locked)
	_check(not bool(st.crown_open) and _journal("crown_locks") != "", "reliquary opened without seals")
	_check(_use(Crown.HOLD_USE) == locked or not bool(st.crown_done), "chose without opening")
	_place(Crown.RELIQ_USE)
	_tick(st, Crown.BLACKOUT_TIME + 0.2)
	_check(not Crown.blackout_active(st), "blackout never ended")
	_check(int(st.crown_caught) == 0 and _journal("crown_caught") == "" and _pos().z > -34.0, "player not shown out when the halo returned (z %.1f)" % _pos().z)
	_check(not _ray(Vector3(0, 4.2, -44.0), Vector3(0, 4.2, -47.6)).is_empty(), "ward did not come back up")
	_check(_use(Crown.BREAKER_USE).contains("RESETTING"), "breaker should reset briefly")
	_tick(st, 3.2)

	# ---------------------------------------------------------------------
	# 5. Sentries outside a blackout.
	# ---------------------------------------------------------------------
	for _i in 40:
		var foot: Vector3 = Crown.beam_feet(rt)[0]
		_place(foot)
		_tick(st, DT)
		if int(st.crown_caught) >= 1:
			break
	_check(int(st.crown_caught) == 1 and _pos().z > -34.0, "sentry beam did not catch the player")
	_check(_journal("crown_caught") != "", "caught journal missing")
	_place(Vector3(0, Crown.TOP, -41.0))
	_tick(st, 1.0)
	_check(int(st.crown_caught) == 1, "caught outside the beam band")

	# ---------------------------------------------------------------------
	# 6. Seals arrive (copy). Open the reliquary, survive a reload mid-heist.
	# ---------------------------------------------------------------------
	st.clinic_done = true
	_guide_ok(st, "identity only")
	_check(str(Crown.guide(st).text).contains("TRANSIT"), "guide should ask for the transit seal")
	st.rail_done = true
	st.clinic_choice = "copy"
	_guide_ok(st, "ready")
	_check(str(Crown.guide(st).text).contains("BREAKER"), "guide should send to the breaker")
	_blackout(st)
	_check(str(Crown.guide(st).text).contains("RELIQUARY"), "blackout guide wrong")
	_check(_use(Crown.RELIQ_USE).contains("SET THE IDENTITY AND TRANSIT SEALS") and bool(st.crown_open), "reliquary did not open")
	_check(_journal("crown_reliquary").contains("copy"), "copied identity seal not reflected")
	_guide_ok(st, "open")
	# Double tap on Use at the socket, even sliding onto HOLD, chooses nothing.
	_check(not Crown.interact(game, true).contains("[ E ]") and not bool(st.crown_done), "second Use at the socket chose")
	_use(Crown.HOLD_USE)
	_check(not bool(st.crown_done), "double tap at the reliquary chose HOLD")
	_place(Crown.RELIQ_USE)
	_tick(st, 0.4, "blackout")
	_check(not bool(st.crown_done) and Crown.interact(game, false).contains("STEP TO A LECTERN"), "choices armed without stepping off the socket")
	_check(not bool(st.crown_done), "waiting at the socket chose")
	var p := Crown.interact(game, false)
	_place(Crown.REMEMBER_USE)
	p = Crown.interact(game, false)
	_check(p.contains("REMEMBER") and p.contains("CANNOT BE UNDONE"), "remember prompt wrong: %s" % p)
	_place(Crown.FORGIVE_USE)
	_check(Crown.interact(game, false).contains("FORGIVE"), "forgive prompt wrong")
	_place(Crown.HOLD_USE)
	_check(Crown.interact(game, false).contains("HOLD"), "hold prompt wrong")
	var saved := _json(st)
	_check(saved is Dictionary and saved.has("crown_splices"), "state not JSON-safe")
	st = await _mount(saved)
	rt = Crown.runtime(game)
	_check(bool(st.crown_open) and Crown._splices(st).size() == 3, "heist progress lost on reload")
	# A save mid-blackout keeps the remaining time (no trapped loaded player).
	_check(Crown.blackout_active(st) and float(st.crown_blackout) > Crown.BLACKOUT_TIME - 1.0, "blackout time not kept on reload")
	_check(_ray(Vector3(0, 4.2, -44.0), Vector3(0, 4.2, -47.6)).is_empty(), "ward up after a mid-blackout reload")
	# Expire it by hand from outside, then the ward is up again.
	_place(Vector3(0, 0, -32))
	_tick(st, float(st.crown_blackout) + 0.2)
	_check(not Crown.blackout_active(st) and int(st.crown_caught) == 1, "manual expiry wrong")
	_check(not _ray(Vector3(0, 4.2, -44.0), Vector3(0, 4.2, -47.6)).is_empty(), "ward not up after expiry")
	_place(Crown.REMEMBER_USE)
	_check(Crown.interact(game, false).contains("WARD IS UP"), "choice possible with the ward up")
	_place(Vector3(0, 0, -32))
	_tick(st, 3.2)
	# Suspended outside the chapter.
	game.chapter_id = "ch8_reach"
	var t0 := float(rt.time)
	_tick(st, 0.5)
	_check(is_equal_approx(float(rt.time), t0), "district stepped outside its chapter")
	_check(not Crown.splice(game, Crown.BREAKER + Vector3.UP), "splice worked outside the chapter")
	game.chapter_id = CH
	# Ranged splice on the breaker throws it.
	_place(Vector3(0, 0, -34))
	_check(Crown.splice(game, Crown.BREAKER + Vector3(0, 1.0, 0.2)), "ranged splice on the breaker failed")
	_check(Crown.blackout_active(st), "ranged breaker did not black out")

	# ---------------------------------------------------------------------
	# 7. REMEMBER (default Caelen, no station, no Hesk record).
	# ---------------------------------------------------------------------
	_use(Crown.REMEMBER_USE)
	_check(bool(st.crown_done) and str(st.crown_choice) == "remember", "remember outcome wrong")
	var body := _journal("crown_remember")
	_check(body.contains("remembered") and body.contains("copy"), "remember journal missing consequences")
	_check(body.contains("plate"), "being caught not remembered")
	_check(not Crown.blackout_active(st) and float(st.crown_blackout) == 0.0, "blackout persisted after the finale")
	_check(_ray(Vector3(0, 4.2, -44.0), Vector3(0, 4.2, -47.6)).is_empty(), "sanctum not free after the finale")
	_use(Crown.FORGIVE_USE)
	_check(str(st.crown_choice) == "remember", "second choice changed the outcome")
	_check(_use(Crown.REMEMBER_USE).contains("RETURNED"), "chosen lectern should read settled")
	_place(Crown.HOLD_USE)
	var caught_before := int(st.crown_caught)
	_tick(st, 2.0)
	_check(int(st.crown_caught) == caught_before and _pos().z < -46.0, "player shown out after the finale")
	for b: Node3D in rt.beams:
		_check(not b.visible, "sentries active after the finale")
	_check((rt.sign as Label3D).text == "ALL NAMES RETURNED", "sign did not change")
	_check(_use(Crown.BREAKER_USE).contains("KEEPS ITS LIGHT"), "breaker should be quiet after the finale")
	_check(not Crown.splice(game, Crown.BREAKER + Vector3.UP), "splice should do nothing after the finale")
	_guide_ok(st, "done")
	_check(str(Crown.guide(st).text).contains("LEAVE THE HOUSE"), "done guide should lead out of the House")
	var reload := await _mount(_json(st))
	_check(bool(reload.crown_done) and str(reload.crown_choice) == "remember", "done state lost on reload")
	_check(_ray(Vector3(0, 4.2, -44.0), Vector3(0, 4.2, -47.6)).is_empty(), "ward returned after reload")

	# ---------------------------------------------------------------------
	# 8. FORGIVE: mute Caelen, private Hesk, private station, lent name.
	# ---------------------------------------------------------------------
	st = await _mount({"crown_splices": ["west", "east", "north"], "crown_open": true, "clinic_done": true, "rail_done": true, "clinic_choice": "lend"},
		"private", "caelen", [Hesk.PRIVATE])
	_place(Crown.ENTRY + Vector3(0, 0, -1.0))
	_tick(st, 0.1)
	_use(Crown.TELLER_USE)
	_check(_journal("crown_teller").contains("knock"), "private station not reflected at the teller")
	_blackout(st)
	_use(Crown.FORGIVE_USE)
	_check(bool(st.crown_done) and str(st.crown_choice) == "forgive", "forgive outcome wrong")
	body = _journal("crown_forgive")
	_check(body.contains("I watched in silence") and body.contains("broke the Crown") and body.contains("knock") and body.contains("lent"), "forgive journal missing consequences")
	_check(not _all_text().contains("Hesk") and not _all_text().contains("Pip"), "private Hesk name leaked")
	_check(not _speakers().has("CAELEN") and _speakers().has("ILSE"), "mute Caelen should not speak; Ilse speaks")
	_check((Crown.runtime(game).shards as Node3D).visible and not (Crown.runtime(game).crown as Node3D).visible, "shattered crown not shown")

	# ---------------------------------------------------------------------
	# 9. HOLD: open station, public Hesk, Ilse in the roots.
	# ---------------------------------------------------------------------
	st = await _mount({"crown_splices": ["west", "east", "north"], "clinic_done": true, "rail_done": true, "crown_teller": 1},
		"open", "ilse", [Hesk.PUBLIC])
	_use(Crown.ROLL_USE)
	_check(_journal("crown_roll").contains("CROFT") and _journal("crown_roll").contains("HESK"), "open station / public Hesk missing from the roll")
	_blackout(st)
	_use(Crown.RELIQ_USE)
	_check(bool(st.crown_open), "reliquary did not open in hold run")
	_tick(st, 0.5, "blackout")
	_use(Crown.HOLD_USE)
	_check(bool(st.crown_done) and str(st.crown_choice) == "hold", "hold outcome wrong")
	body = _journal("crown_hold")
	_check(body.contains("owes me") and body.contains("Wenna") and body.contains("Pip Hesk") and body.contains("Ilse"), "hold journal missing consequences")
	_check(not (Crown.runtime(game).crown as Node3D).visible, "held crown still on the pedestal")
	_check(JSON.parse_string(JSON.stringify(st)) is Dictionary, "state not JSON-safe at the end")

	# ---------------------------------------------------------------------
	# 10. Junk state is sanitised.
	# ---------------------------------------------------------------------
	st = await _mount({"crown_splices": ["west", "bogus", "west"], "crown_choice": "weird", "crown_blackout": 99.0})
	_check(Crown._splices(st) == ["west"] and str(st.crown_choice) == "" and float(st.crown_blackout) <= Crown.BLACKOUT_TIME, "junk state not sanitised")
	_guide_ok(st, "junk")

	if failures.is_empty():
		print("GLASS CROWN TEST PASSED")
		quit(0)
	else:
		printerr("GLASS CROWN TEST FAILED: %d" % failures.size())
		quit(1)
