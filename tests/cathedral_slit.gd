extends SceneTree

## End-to-end verification for Chapter XI order-dependent wings
## (scripts/chapters/cathedral_slit.gd):
##   - Pressure First: listening slit in lockhouse pressure door (light, breath,
##     moving shadows, solid/not a passage), overhearing concrete quarter help +
##     physical breath-duct cues at scuttle & salt crate, Fenn's reaction with
##     witness-knowledge discipline, reload mid-route, capsule walk checks.
##   - Consent First: Gillwright far-side signal in Pressure Works (lamp, double
##     knock, sliding pipe collar & semaphore vane one stroke ahead of the steam
##     that staggers enemies), cold vents when consent not won, no solution change.
##   - Old saves derivation (one wing done -> derived; both done -> ""),
##     accessibility (reduced_motion / reduced_effects), mute Caelen, Hesk privacy.

const C = preload("res://scripts/chapters/chapter_11_cathedral.gd")
const W = preload("res://scripts/chapters/cathedral_works.gd")
const Q = preload("res://scripts/chapters/cathedral_quarter.gd")
const Slit = preload("res://scripts/chapters/cathedral_slit.gd")
const Save = preload("res://scripts/save_system.gd")
const L = preload("res://scripts/level_builder.gd")

const DT := 1.0 / 60.0
const CID := "ch11_cathedral"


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
	create_timer(160.0).timeout.connect(func() -> void:
		printerr("CATHEDRAL SLIT TEST TIMEOUT")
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


func _place(pos: Vector3) -> void:
	game.player.global_position = pos
	game.player.velocity = Vector3.ZERO


func _use_at(pos: Vector3) -> String:
	_place(pos + Vector3(0.0, 0.05, 0.0))
	var prompt := C.interact(game, false)
	C.interact(game, true)
	return prompt


func _step(seconds: float) -> void:
	var n := int(ceil(seconds / DT))
	for _i in n:
		game.elapsed += DT
		game._update_puzzles(DT)


func _cues() -> Array[String]:
	return (game.audio_3d as TestAudio).cues


func _clear_cues() -> void:
	(game.audio_3d as TestAudio).cues.clear()


func _can_walk(from: Vector3, to: Vector3) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var s := CapsuleShape3D.new()
	s.radius = 0.4
	s.height = 1.7
	q.shape = s
	q.transform = Transform3D(Basis(), from)
	q.motion = to - from
	q.collision_mask = L.LAYER_WORLD
	var space := game.get_world_3d().direct_space_state
	return space.intersect_shape(q, 1).is_empty() and space.cast_motion(q)[0] >= 1.0


func _ray_clear(a: Vector3, b: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(a, b)
	q.exclude = [game.player.get_rid()]
	q.collision_mask = L.LAYER_WORLD
	return game.get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _said_text() -> String:
	var qrt: Dictionary = Q.runtime(game)
	var out := ""
	for pair: Array in qrt.get("said", []):
		out += str(pair[0]) + ": " + str(pair[1]) + "\n"
	return out


func _fresh_chapter(heart := "", flags: Array = []) -> Dictionary:
	game.story_flags.clear()
	for f: String in flags:
		game.story_flags.append(f)
	game.journal_entries.clear()
	game.level_states["ch5_orchard"] = {"heart_choice": heart}
	game.level_states.erase(CID)
	game._load_chapter(CID, true, false)
	await _frames(3)
	# Skip the bell descent so the crossing and wings are active.
	game._use()
	await _frames(2)
	_clear_cues()
	return game._state()


func _plain(v: Variant) -> bool:
	if v is Object:
		return false
	if v is Array:
		for x: Variant in v:
			if not _plain(x):
				return false
	if v is Dictionary:
		for x: Variant in (v as Dictionary).values():
			if not _plain(x):
				return false
	return true


func _check_plain_state(st: Dictionary, tag: String) -> void:
	for k: Variant in st.keys():
		_check(_plain(st[k]), "st[%s] must be JSON-safe (%s)" % [str(k), tag])
	var parsed: Variant = JSON.parse_string(JSON.stringify(st))
	_check(parsed is Dictionary and (parsed as Dictionary).size() == st.size(), "JSON roundtrip failed (%s)" % tag)


func _run() -> void:
	game = TestGame.new()
	root.add_child(game)
	game.set_physics_process(false)
	game.set_process(false)
	await _frames(3)

	# =========================================================================
	# PASS 1: PRESSURE FIRST — earned through real interactions in full chapter
	# =========================================================================
	var st := await _fresh_chapter("caelen", ["hesk_home"])
	var srt := Slit.runtime(game)
	_check(not srt.is_empty(), "Slit runtime missing in assembled chapter")
	_check(str(st.get("wing_first", "")) == "" and not bool(st.get("slit_heard", false)), "Fresh state should start with empty wing_first and slit_heard=false")
	_check(not (srt.slit_fx as Node3D).visible, "Listening slit should start closed before pressure works")
	_check(not (srt.duct_fx as Node3D).visible, "Breath duct cues should stay hidden before pressure works")

	# Before consent is given, verify Works signal stays and vents stay completely inert.
	_place(Vector3(-23.0, 0.05, 0.0))
	_clear_cues()
	var pushed_from: Vector3 = game.player.global_position
	_step(9.2)  # A whole cycle
	var s_vest: Dictionary = (srt.stations as Array)[0]
	var vent_a: Dictionary = (srt.vents as Array)[0]
	_check(not (vent_a.plume as Node3D).visible and not (vent_a.hiss as Node3D).visible, "Basin vents must stay cold without the family")
	_check(game.player.global_position.distance_to(pushed_from) < 0.5, "Works must not push the player")
	_check(not _cues().has("steam_ram"), "No steam sound without the family")
	_check((s_vest.light as OmniLight3D).light_energy == 0.0, "Signal lamp must stay dark when consent is not yet given")
	_check(is_zero_approx((s_vest.collar as Node3D).position.x), "Pipe collar must stay still when consent is not yet given")
	_check(not _cues().has("maul"), "Family pipe knocks must not play before consent is given")

	# Complete Pressure Works via real interactions: flood -> ride/walk up -> strike West Seal.
	_use_at(W.VALVE_POS + Vector3(1.2, 0.0, 0.0))
	_step(3.2)
	_use_at(W.SEAL_POS)
	_step(0.6)
	_check(bool(st.works_done), "Striking charged West Seal should set works_done")
	_check(str(st.wing_first) == "pressure", "Finishing works first must set wing_first='pressure' (got '%s')" % str(st.wing_first))
	_check(not bool(st.slit_heard), "slit_heard must still be false before listening")
	var after_pressure_save := Save.serialize_game(game)

	# Slit is now physically open on the sealed lockhouse pressure door.
	_check((srt.slit_fx as Node3D).visible, "Pressure first should reveal slit light/breath/shadows")
	_check((srt.duct_fx as Node3D).visible, "Pressure first should reveal physical breath-duct cues at scuttle & crate")
	_check((srt.slit_shutter as Node3D).position.y > -0.75, "Pressure slit shutter should lift open")
	_check((srt.slit_light_out as OmniLight3D).light_energy > 2.0, "Slit should cast bright amber light into the alley")
	var fenn_z0 := (srt.shadow_fenn as Node3D).position.z
	_step(0.8)
	_check(absf((srt.shadow_fenn as Node3D).position.z - fenn_z0) > 0.05, "Family shadows should move behind the slit")

	# Slit is NOT a passage (solid door still blocks movement and rays).
	_check(not _can_walk(Vector3(46.8, 1.0, 0.0), Vector3(49.2, 1.0, 0.0)), "Listening slit must not allow walking through the sealed door")
	_check(not _ray_clear(Vector3(47.4, 1.5, 0.0), Vector3(48.6, 1.5, 0.0)), "Sealed pressure door collision must stay solid while slit is open")

	# Capsule walk checks along real routes in the Quarter (nothing obstructing routes).
	var q_route := [
		Vector3(12.0, 1.0, 0.0),
		Vector3(21.0, 1.0, 0.0),
		Vector3(21.0, 1.0, 11.4),
		Vector3(23.75, 1.0, 11.4),
	]
	for i in q_route.size() - 1:
		_check(_can_walk(q_route[i], q_route[i + 1]), "Quarter route to salt crate blocked: %s -> %s" % [q_route[i], q_route[i + 1]])
	var alley_route := [
		Vector3(21.0, 1.0, 0.0),
		Vector3(24.0, 1.0, -2.2),
		Vector3(28.0, 1.0, 0.0),
		Vector3(41.0, 1.0, 0.0),
		Vector3(47.0, 1.0, 0.0),
	]
	for i in alley_route.size() - 1:
		_check(_can_walk(alley_route[i], alley_route[i + 1]), "Quarter alley route to listening slit blocked: %s -> %s" % [alley_route[i], alley_route[i + 1]])
	_check(_can_walk(Vector3(47.0, 1.0, 13.0), Vector3(49.5, 1.0, 13.0)), "South aisle approach to south scuttle blocked")

	# Existing nearby prompts stay distinct and reachable.
	_place(Q.YSABEL_USE + Vector3(0.0, 0.05, 0.0))
	_check(C.interact(game, false).contains("YSABEL"), "Ysabel prompt must stay intact near the slit")
	_place(Q.BELL_USE + Vector3(0.0, 0.05, 0.0))
	_check(C.interact(game, false).contains("BELL"), "Tide Bell prompt must stay intact near the slit")
	_place(Q.RHYME_USE + Vector3(0.0, 0.05, 0.0))
	_check(C.interact(game, false).contains("RHYME"), "Tide Rhyme prompt must stay intact near the slit")

	# Listen at the pressure slit: overhear concrete help and set slit_heard.
	_clear_cues()
	var slit_prompt := _use_at(Q.DOOR_USE)
	_check(slit_prompt == "[ E ] LISTEN AT THE PRESSURE SLIT", "Expected listening slit prompt (got '%s')" % slit_prompt)
	_check(bool(st.slit_heard), "Listening at the slit must set st.slit_heard = true")
	_check(_cues().has("valve_breath"), "Listening at the slit should play valve_breath cue")
	var said := _said_text()
	_check(said.contains("salt crate") and said.contains("south scuttle"), "Overheard lines must reveal the concrete salt crate / south scuttle route")
	_check(not said.contains("—"), "New overheard lines must contain no em dashes")
	_check(not said.contains("Pip") and not said.contains("Mara") and not said.contains("Hesk"), "Hesk privacy violated in slit lines")
	var slit_j_count := 0
	for j: Dictionary in game.journal_entries:
		if str(j.id) == "cathedral_slit_heard":
			slit_j_count += 1
			_check(not str(j.body).contains("—"), "New journal entry must contain no em dashes")
			_check(not str(j.body).contains("Pip") and not str(j.body).contains("Hesk"), "Hesk privacy violated in journal")
	_check(slit_j_count == 1, "Listening at the slit should add one journal entry (got %d)" % slit_j_count)

	# Repeated E at the slit must not repeat the overheard dialogue or journal entry.
	var said_len_before := (Q.runtime(game).said as Array).size()
	_use_at(Q.DOOR_USE)
	var slit_j_count2 := 0
	for j: Dictionary in game.journal_entries:
		if str(j.id) == "cathedral_slit_heard":
			slit_j_count2 += 1
	_check(slit_j_count2 == 1, "Re-listening must not duplicate journal entry")
	_check((Q.runtime(game).said as Array).size() == said_len_before + 1, "Re-listening should give only a single short reply")
	_check_plain_state(st, "pressure_first_slit_heard")

	# Reload mid-route (after slit_heard, before opening door): slit stays open, no replay.
	var mid_save := Save.serialize_game(game)
	game._restore_game(mid_save, "")
	await _frames(3)
	st = game._state()
	srt = Slit.runtime(game)
	_check(str(st.wing_first) == "pressure" and bool(st.slit_heard), "Reload lost wing_first or slit_heard")
	_check((srt.slit_fx as Node3D).visible and (srt.slit_shutter as Node3D).position.y > -0.75, "Reloaded slit should immediately rebuild open")

	# Act on the overheard clue: shift the salt crate, pull the release lever inside, speak with Fenn.
	_use_at(Q.CRATE_USE)
	_check(bool(st.quarter_crate), "Salt crate should shift after overhearing")
	_use_at(Q.LEVER_USE)
	_step(1.2)
	_check(bool(st.quarter_door_open), "Release lever should open the pressure door")
	_check(not (srt.slit_fx as Node3D).visible, "Opening the pressure door should hide the closed-door slit effects")
	_check(_can_walk(Vector3(46.8, 1.0, 0.0), Vector3(49.5, 1.0, 0.0)), "Open pressure door must allow walking through")

	# Speak with Fenn: he reacts to the slit & duct, and offers untouched spoken/written consent.
	(Q.runtime(game).said as Array).clear()
	_use_at(Q.FENN_USE)
	var fenn_said := _said_text()
	_check(fenn_said.contains("slit") and fenn_said.contains("boots"), "Fenn should react to Caelen listening at the slit")
	_check(fenn_said.contains("breath duct"), "Fenn should notice Caelen came through the breath duct")
	_check(not fenn_said.contains("CAELEN:"), "Mute Caelen must never speak")
	_use_at(Q.SLATE_USE)
	_step(0.2)
	_check(bool(st.quarter_done) and str(st.quarter_choice) == "written", "Existing written consent choice must remain untouched")
	_check(str(st.wing_first) == "pressure", "Completing second wing must preserve wing_first='pressure'")
	var crt: Dictionary = game.level_root.get_meta("cathedral")
	_check((crt.gate as Node3D).position.y > 7.0, "Both wings completed (pressure first) must open the Nave gate")

	# =========================================================================
	# PASS 2: PRESSURE FIRST WITHOUT LISTENING — witness-knowledge discipline
	# =========================================================================
	game._restore_game(after_pressure_save.duplicate(true), "")
	await _frames(3)
	st = game._state()
	_check(str(st.wing_first) == "pressure" and not bool(st.slit_heard), "Restored pressure-first save should have slit_heard=false")
	# Open the door via gills + bell without ever listening at the slit.
	for i in [0, 2]:
		_use_at(Q.GILLS[i] + Vector3(0.0, 0.0, 0.6))
	_use_at(Q.BELL_USE)
	_step(1.0)
	(Q.runtime(game).said as Array).clear()
	_use_at(Q.FENN_USE)
	var no_listen_said := _said_text()
	_check(no_listen_said.contains("slit"), "Fenn should know the west pressure lifted the slit")
	_check(not no_listen_said.contains("boots"), "Fenn must not accuse Caelen of listening when slit_heard is false")

	# =========================================================================
	# PASS 3: CONSENT FIRST — earned through real interactions in full chapter
	# =========================================================================
	st = await _fresh_chapter("ilse", ["hesk_home"])
	srt = Slit.runtime(game)
	_place(Q.DOOR_USE + Vector3(0.0, 0.05, 0.0))
	_check(C.interact(game, false) == "[ E ] LISTEN AT THE PRESSURE DOOR", "Consent-first pressure door prompt should stay original before pressure works")

	# Complete Gillwrights' Quarter FIRST via real interactions (gills + bell + spoken consent).
	for i in [0, 2]:
		_use_at(Q.GILLS[i] + Vector3(0.0, 0.0, 0.6))
	_use_at(Q.BELL_USE)
	_step(0.6)
	_use_at(Q.FENN_USE)
	_use_at(Q.FENN_USE)
	_step(0.2)
	_check(bool(st.quarter_done) and str(st.quarter_choice) == "spoken", "Existing spoken consent choice must remain untouched")
	_check(str(st.wing_first) == "consent", "Finishing quarter first must set wing_first='consent' (got '%s')" % str(st.wing_first))
	_check(_said_text().contains("Two knocks, then the steam"), "Fenn should mention signaling the works when consent is first")
	_check(not _said_text().contains("ILSE:"), "Rooted/absent Ilse must never speak")

	# Walk into the Pressure Works (capsule walk checks across vestibule -> basin -> pan & bulkhead).
	var w_route := [
		Vector3(-12.0, 1.0, 0.0),
		Vector3(-19.5, 1.0, 0.0),
		Vector3(-21.0, 1.0, -1.8),
		Vector3(-23.0, 1.0, 0.0),
		Vector3(-29.0, 1.0, 0.0),
		Vector3(-35.0, 1.0, 4.0),
	]
	for i in w_route.size() - 1:
		_check(_can_walk(w_route[i], w_route[i + 1]), "Works route blocked: %s -> %s" % [w_route[i], w_route[i + 1]])
	_check(_can_walk(Vector3(-29.0, 1.0, 0.0), Vector3(-29.0, 1.0, -4.5)), "North basin flank blocked")

	# Observe the 3-stroke cycle with Consent First:
	# Stroke 0 (REST): lamp standby, collar at rest, vents quiet.
	_place(Vector3(-23.0, 0.05, 0.0))
	srt.cycle_clock = 0.0
	srt.last_stroke = -1
	srt.knock_stage = 0
	srt.collar_k = 0.0
	_clear_cues()
	_step(1.0)
	var vest_st: Dictionary = (srt.stations as Array)[0]
	var basin_st: Dictionary = (srt.stations as Array)[1]
	vent_a = (srt.vents as Array)[0]
	_check(Slit.current_stroke(srt) == Slit.STROKE_REST, "Should be in REST stroke at t=1.0")
	_check(not (vent_a.hiss as Node3D).visible and not (vent_a.plume as Node3D).visible, "REST stroke should leave the vents quiet")
	_check((vest_st.light as OmniLight3D).light_energy < 1.0, "Signal lamp should sit at dim standby during REST")

	# Stroke 1 (KNOCK, one stroke before the steam): double knock, amber lamp, collar and vane; the vents only hiss.
	_step(3.0)  # t = 4.0 -> inside STROKE_KNOCK after both knocks
	_check(Slit.current_stroke(srt) == Slit.STROKE_KNOCK, "Should be in KNOCK stroke at t=4.0")
	_check((vent_a.hiss as Node3D).visible and not (vent_a.plume as Node3D).visible, "KNOCK stroke should hiss, not blow")
	_check(_cues().has("maul"), "Consent first must play knock cue one stroke ahead of the steam")
	_check((vest_st.light as OmniLight3D).light_energy > 3.0 and (basin_st.light as OmniLight3D).light_energy > 3.0, "Both signal lamps must flare brightly during advance warning")
	_check((vest_st.halo as Node3D).visible, "Signal halo must appear during advance warning")
	_check((vest_st.collar as Node3D).position.x < -0.5 and (basin_st.collar as Node3D).position.x < -0.5, "Brass pipe collars must slide visibly during advance warning")
	_check((vest_st.vane as Node3D).rotation.z > 0.8, "Semaphore vane must swing visibly during advance warning")

	# Stroke 2 (STEAM): vents blow and stagger an enemy standing in one, never one outside, never the player.
	_check(game.enemies.size() >= 2, "Works should have at least two enemies to test the steam")
	var caught: CharacterBody3D = game.enemies[0]
	var clear: CharacterBody3D = game.enemies[1]
	for e: CharacterBody3D in [caught, clear]:
		e.set_meta("stagger", 0.0)
	_place(Slit.VENT_B + Vector3(0.6, 0.05, 0.0))
	srt.cycle_clock = Slit.STROKE_LEN * 2.0 - 0.01
	caught.global_position = Slit.VENT_A + Vector3(0.5, 0.05, 0.0)
	clear.global_position = Slit.VENT_A + Vector3(5.0, 0.05, 6.0)
	var stood: Vector3 = game.player.global_position
	var speed: Vector3 = game.player.velocity
	Slit.step(game, st, 0.05)
	_check(Slit.current_stroke(srt) == Slit.STROKE_STEAM, "Should be in STEAM stroke")
	_check((vent_a.plume as Node3D).visible, "STEAM stroke should blow the basin vents")
	_check(float(caught.get_meta("stagger")) >= 1.9, "Steam must stagger an enemy standing in a vent")
	_check(float(clear.get_meta("stagger")) == 0.0, "Steam must not reach an enemy outside the vents")
	_check(game.player.global_position == stood and game.player.velocity == speed, "Steam must never move the player")
	caught.set_meta("stagger", 0.0)
	Slit.step(game, st, 0.05)
	_check(float(caught.get_meta("stagger")) == 0.0, "Steam must stagger each enemy only once per stroke")
	_check((vest_st.light as OmniLight3D).light_energy > 2.0, "Signal lamp should stay warm gold through the STEAM stroke")

	# Complete Works via existing hydraulic solution (unchanged!) and verify both wings open the Nave.
	_use_at(W.VALVE_POS + Vector3(1.2, 0.0, 0.0))
	_step(3.2)
	_use_at(W.SEAL_POS)
	_step(0.4)
	_check(bool(st.works_done), "Hydraulic works solution must remain untouched")
	_check(str(st.wing_first) == "consent", "Finishing works second must preserve wing_first='consent'")
	_check((vest_st.light as OmniLight3D).light_energy == 0.0 and not (vent_a.plume as Node3D).visible, "Works vents and signal lamps should quiet once works_done")
	crt = game.level_root.get_meta("cathedral")
	_check((crt.gate as Node3D).position.y > 7.0, "Both wings completed (consent first) must open the same Nave gate")
	_check_plain_state(st, "consent_first_done")

	# =========================================================================
	# PASS 4: OLD SAVES DERIVATION & SANITISATION
	# =========================================================================
	var old_pressure := {"descent": 1.0, "works_done": true, "quarter_done": false}
	Slit.ensure_state(old_pressure)
	_check(str(old_pressure.wing_first) == "pressure" and not bool(old_pressure.slit_heard), "Old save with only works_done must derive wing_first='pressure'")

	var old_consent := {"descent": 1.0, "works_done": false, "quarter_done": true}
	Slit.ensure_state(old_consent)
	_check(str(old_consent.wing_first) == "consent" and not bool(old_consent.slit_heard), "Old save with only quarter_done must derive wing_first='consent'")

	var old_both := {"descent": 1.0, "works_done": true, "quarter_done": true}
	Slit.ensure_state(old_both)
	_check(str(old_both.wing_first) == "" and not bool(old_both.slit_heard), "Old save with both wings done and no record must keep wing_first=''")

	var bad_wf := {"descent": 1.0, "works_done": true, "quarter_done": false, "wing_first": "invalid"}
	Slit.ensure_state(bad_wf)
	_check(str(bad_wf.wing_first) == "pressure", "Invalid wing_first should be sanitised and re-derived")

	# Load an old one-wing save through the real chapter builder to verify rebuild.
	game.level_states[CID] = {"descent": 1.0, "works_done": true, "quarter_done": false}
	game._load_chapter(CID, false, false)
	await _frames(3)
	_check(str(game._state().wing_first) == "pressure", "Loaded old works-only save should derive wing_first='pressure'")
	_check((Slit.runtime(game).slit_fx as Node3D).visible, "Loaded old works-only save should show the open listening slit")

	# =========================================================================
	# PASS 5: REDUCED MOTION & REDUCED EFFECTS
	# =========================================================================
	game.settings["reduced_motion"] = true
	game.settings["reduced_effects"] = true
	srt = Slit.runtime(game)
	_step(0.5)
	var rm_z0 := (srt.shadow_fenn as Node3D).position.z
	_step(0.8)
	_check(is_equal_approx((srt.shadow_fenn as Node3D).position.z, rm_z0), "reduced_motion must stop continuous shadow swaying")

	game.audio_3d.stop_all()
	game.queue_free()
	await process_frame
	if failures.is_empty():
		print("CATHEDRAL SLIT PASS: pressure-first slit & cues, consent-first pipe signal, both orders, walks, reloads, old saves, accessibility")
		quit(0)
	else:
		printerr("CATHEDRAL SLIT FAILED (%d failure(s))" % failures.size())
		quit(1)
