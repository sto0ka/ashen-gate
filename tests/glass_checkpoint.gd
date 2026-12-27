extends SceneTree

## Verification for the Lamp Square papers posts in Chapter IX
## (scripts/chapters/glass_checkpoint.gd).
##
## Run with an isolated XDG_DATA_HOME:
##   TEST_TIMEOUT=170s nice -n 10 ./run-tests.sh tests/glass_checkpoint.gd
##
## Covers: closed posts before the clinic; copy at the staffed desk (lamp,
## half shutter, reach for the bell, step back, bell, shut), then a clean
## pass at the unattended reader; lend at the reader (annunciator, suspicion,
## step back, bell, lock), then a challenged pass at the staffed desk; the
## courier parcel granted once; reload without repeating rewards or journal;
## Brannoc's bedside reaction to what he actually heard or saw; capsule walk
## sweeps; and the same beat earned through the real assembled chapter with
## real prompts and real interactions.

const L = preload("res://scripts/level_builder.gd")
const Glass = preload("res://scripts/chapters/chapter_9_glass.gd")
const Clinic = preload("res://scripts/chapters/glass_clinic.gd")
const Checkpoint = preload("res://scripts/chapters/glass_checkpoint.gd")

const DT := 1.0 / 60.0
const CH := "ch9_glass"
const PARCEL_STAND := Vector3(-22.0, 0.0, -7.4)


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
		printerr("GLASS CHECKPOINT TEST TIMEOUT")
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


func _cues() -> Array[String]:
	return (game.audio_3d as TestAudio).cues


func _place(pos: Vector3) -> void:
	game.player.global_position = Vector3(pos.x, pos.y + 0.1, pos.z)
	game.player.velocity = Vector3.ZERO


func _json(st: Dictionary) -> Dictionary:
	return JSON.parse_string(JSON.stringify(st))


func _rt() -> Dictionary:
	return Checkpoint.runtime(game)


func _tick(st: Dictionary, seconds: float) -> void:
	for _i in int(ceil(seconds / DT)):
		Checkpoint.step(game, st, DT)


func _use(at: Vector3) -> String:
	_place(at)
	var prompt := Checkpoint.interact(game, false)
	Checkpoint.interact(game, true)
	return prompt


func _mount_module(state: Dictionary) -> Dictionary:
	if is_instance_valid(game.level_root):
		game.remove_child(game.level_root)
		game.level_root.free()
	game.story_flags.clear()
	game.journal_entries.clear()
	game.level_root = Node3D.new()
	game.level_root.name = "LevelRoot"
	game.add_child(game.level_root)
	game.chapter_id = CH
	game.level_states[CH] = state
	game.level_states["ch8_reach"] = {"station_choice": "private"}
	game.level_states["ch5_orchard"] = {"heart_choice": "ilse"}
	game.enemies.clear()
	game.npc_nodes.clear()
	game.camera_shake = 0.0
	game.hp = game.max_hp
	L.slab(game.level_root, "stub_floor", Rect2(-34.0, -16.0, 18.0, 18.0), 0.0, game.mats.stone, 0.6)
	var st: Dictionary = game._state()
	Checkpoint.build(game, game.level_root, st)
	_place(Vector3(-31.0, 0, -7.4))
	return st


func _mount_clinic(state: Dictionary) -> Dictionary:
	if is_instance_valid(game.level_root):
		game.remove_child(game.level_root)
		game.level_root.free()
	game.story_flags.clear()
	game.journal_entries.clear()
	game.level_root = Node3D.new()
	game.level_root.name = "LevelRoot"
	game.add_child(game.level_root)
	game.chapter_id = CH
	game.level_states[CH] = state
	game.level_states["ch8_reach"] = {"station_choice": "private"}
	game.level_states["ch5_orchard"] = {"heart_choice": "ilse"}
	L.slab(game.level_root, "stub_floor", Rect2(-58.0, -28.0, 42.0, 50.0), 0.0, game.mats.stone, 0.6)
	var st: Dictionary = game._state()
	Clinic.build(game, game.level_root, st)
	_place(Clinic.BRANNOC_USE)
	return st


func _solid_at(center: Vector3, radius: float) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var s := CylinderShape3D.new()
	s.radius = radius
	s.height = 1.6
	q.shape = s
	q.transform = Transform3D(Basis(), center)
	q.collision_mask = L.LAYER_WORLD
	return not game.get_world_3d().direct_space_state.intersect_shape(q, 4).is_empty()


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


func _use_chapter(at: Vector3, word: String) -> void:
	game.player.position = at + Vector3.UP * 0.06
	game.player.velocity = Vector3.ZERO
	game._update_prompt()
	var prompt := str(game.labels.prompt.text)
	_check(word in prompt, "assembled prompt at %s missing '%s': '%s'" % [at, word, prompt])
	game._use()


func _pump(st: Dictionary, seconds: float) -> void:
	for _i in int(ceil(seconds / DT)):
		game._update_puzzles(DT)


func _shoot(at: Vector3, offset: Vector3) -> void:
	game.player.position = Vector3(at.x, 0.08, at.z) + offset
	game.camera.look_at(at)
	Glass.splice(game)
	for _i in 4:
		game._update_puzzles(0.1)


func _all_said(rt: Dictionary) -> String:
	var out := ""
	for s: Array in rt.said:
		out += str(s[0]) + ": " + str(s[1]) + "\n"
	return out


func _said_lines(rt: Dictionary) -> String:
	var out := ""
	for s: Array in rt.said:
		out += str(s[1]) + "\n"
	return out


func _journal(id: String) -> String:
	for j: Dictionary in game.journal_entries:
		if str(j.id) == id:
			return str(j.body)
	return ""


func _rest_yaw() -> float:
	return atan2(-(Checkpoint.LEDGER_POS.z - Checkpoint.LAMP_PIVOT.z), Checkpoint.LEDGER_POS.x - Checkpoint.LAMP_PIVOT.x)


func _aim_yaw(at: Vector3) -> float:
	return atan2(-(at.z - Checkpoint.LAMP_PIVOT.z), at.x - Checkpoint.LAMP_PIVOT.x)


func _journal_count(id: String) -> int:
	var n := 0
	for j: Dictionary in game.journal_entries:
		if str(j.id) == id:
			n += 1
	return n


func _run() -> void:
	game = TestGame.new()
	root.add_child(game)
	game.set_physics_process(false)
	await _frames(3)
	game.set_physics_process(false)
	game.set_process(false)

	# =====================================================================
	# 1. Closed before the clinic; bad and old state sanitised.
	# =====================================================================
	var st := _mount_module({})
	await _frames(2)
	var rt := _rt()
	_check(str(st.get("papers_route", "x")) == "" and st.get("papers_suspect", true) == false, "defaults missing")
	_check(_json(st) is Dictionary and _json(st).size() == st.size(), "state not JSON-safe")
	_check(_use(Checkpoint.STAND_STAFFED) == "", "staffed post open before the clinic")
	_check(_use(Checkpoint.STAND_READER) == "", "reader post open before the clinic")
	_tick(st, 0.2)
	_check(float(rt.shutter_k) == 1.0, "closed shutters should be down")
	_check(not (rt.attendant as Node3D).visible, "clerk should not be behind a shut post")
	_check((rt.reader_eye as MeshInstance3D).material_override == (rt.mats as Dictionary).eye_dead, "reader should be dead before the clinic")
	st = _mount_module({"clinic_done": true, "clinic_choice": "copy", "papers_route": "bogus", "papers_suspect": "x"})
	await _frames(2)
	_check(str(st.papers_route) == "" and st.papers_suspect is bool and st.papers_suspect == false, "bad papers state not sanitised")
	st = _mount_module({"clinic_done": false, "clinic_choice": "copy", "papers_route": "reader", "papers_suspect": true})
	await _frames(2)
	_check(str(st.papers_route) == "" and st.papers_suspect == false, "closed clinic kept papers state")

	# =====================================================================
	# 2. Copy: staffed desk raises suspicion, step back, bell, then reader.
	# =====================================================================
	st = _mount_module({"clinic_done": true, "clinic_choice": "copy"})
	await _frames(2)
	rt = _rt()
	_check(float(rt.shutter_k) == 0.0, "open window shutter should be up after the clinic")
	_check((rt.attendant as Node3D).visible, "clerk should be at the desk after the clinic")
	_check(not _solid_at(Checkpoint.STAND_STAFFED + Vector3.UP * 0.9, 0.35), "staffed stand is blocked")
	_check(not _solid_at(Checkpoint.STAND_READER + Vector3.UP * 0.9, 0.35), "reader stand is blocked")
	_check(_solid_at(Vector3(-25.5, 1.0, -9.75), 0.3), "desk counter should be solid")
	_check(_solid_at(Vector3(-26.0, 1.3, Checkpoint.GATE_N_Z), 0.1), "closed staffed gate should be solid")
	_check(_solid_at(Vector3(-26.0, 1.3, Checkpoint.GATE_S_Z), 0.1), "closed reader gate should be solid")
	_check(_can_walk(Vector3(-32.0, 0.9, -15.0), Vector3(-29.0, 0.9, -9.75))
		and _can_walk(Vector3(-29.0, 0.9, -9.75), Checkpoint.STAND_STAFFED + Vector3.UP * 0.9),
		"route from the clinic side to the staffed stand is blocked")
	_check(_can_walk(Checkpoint.STAND_STAFFED + Vector3.UP * 0.9, Vector3(-28.6, 0.9, -6.55))
		and _can_walk(Vector3(-28.6, 0.9, -6.55), Checkpoint.STAND_READER + Vector3.UP * 0.9),
		"route between the two stands is blocked")
	_check(not _can_walk(Checkpoint.STAND_READER + Vector3.UP * 0.9, Vector3(-21.8, 0.9, -7.4)), "closed kiosk let the player inside")
	_check(_can_walk(Vector3(-25.6, 0.9, -11.4), Vector3(-20.8, 0.9, -11.4)), "gap between the kiosk and the news kiosk is too narrow")
	# Prompts do not overlap each other, nor leave a dead zone at the front.
	_place(Checkpoint.STAND_STAFFED)
	_check(Checkpoint.interact(game, false) == "[ E ] SHOW PAPERS TO THE CLERK", "staffed prompt wrong")
	_place(Checkpoint.STAND_READER)
	_check(Checkpoint.interact(game, false) == "[ E ] RUN PAPERS THROUGH THE READER", "reader prompt wrong")
	_place(Vector3(-27.0, 0, -8.15))
	_check(Checkpoint.interact(game, false) == "", "prompt between the two stands should be empty")
	# Present at the staffed desk with a copy.
	_place(Vector3(-26.9, 0, -9.75))
	_check(Checkpoint.interact(game, false).contains("SHOW PAPERS"), "staffed prompt missing before use")
	Checkpoint.interact(game, true)
	_check(str(rt.active) == "staffed" and str(rt.stage) == "look", "presenting at the desk should start the look")
	_tick(st, 0.1)
	_check(absf(angle_difference(float(rt.lamp_yaw), _rest_yaw())) > 0.3, "desk lamp should already be swinging at the player")
	var busy := Checkpoint.interact(game, false)
	_check(busy.contains("CLERK"), "busy prompt missing during the look: " + busy)
	var t_held := float(rt.t)
	Checkpoint.interact(game, true)
	_check(is_equal_approx(float(rt.t), t_held), "pressing E again restarted the look")
	_check(str(game.labels.message.text).contains("LAMP") or str(game.labels.message.text).contains("CLERK"), "desk check caption missing: " + str(game.labels.message.text))
	_tick(st, Checkpoint.LOOK_TIME + 0.1)
	_check(str(rt.stage) == "hold", "copy at the desk should raise suspicion (stage %s)" % str(rt.stage))
	_check(str(game.labels.message.text).contains("STEP BACK") or str(game.labels.message.text).contains("BELL"), "suspicion caption missing: " + str(game.labels.message.text))
	_check(st.papers_suspect is bool and st.papers_suspect == true, "suspicion did not set papers_suspect")
	_check(absf(float(rt.shutter_k) - Checkpoint.HALF_SHUTTER) < 0.08, "window shutter should half close (%.2f)" % float(rt.shutter_k))
	_tick(st, 0.45)
	_check(absf(angle_difference(float(rt.lamp_yaw), _aim_yaw(Checkpoint.STAND_STAFFED))) < 0.25, "lamp should turn onto the player's face (%.2f)" % float(rt.lamp_yaw))
	_check(float(rt.arm_t) > 0.85, "clerk should reach for the bell (%.2f)" % float(rt.arm_t))
	# Step back: the lamp returns, the shutter lifts, the route stays empty.
	_place(Vector3(-30.5, 0, -9.75))
	_tick(st, 0.1)
	_check(str(rt.active) == "", "stepping back should cancel the check")
	_tick(st, 0.7)
	_check(float(rt.shutter_k) < 0.05, "shutter should open again after stepping back (%.2f)" % float(rt.shutter_k))
	_check(float(rt.arm_t) < 0.05, "clerk's hand should leave the bell after stepping back")
	_check(absf(angle_difference(float(rt.lamp_yaw), _rest_yaw())) < 0.2, "lamp should turn back to the ledger (%.2f)" % float(rt.lamp_yaw))
	_check(str(st.papers_route) == "" and bool(st.papers_suspect), "step back must not pass or clear suspicion")
	_check(Checkpoint.interact(game, false) == "", "no prompt far from the posts")
	# Stay in the lamp: the bell rings and the desk shuts for the night.
	_use(Checkpoint.STAND_STAFFED)
	_tick(st, Checkpoint.LOOK_TIME + Checkpoint.SUSPICION_TIME + 0.2)
	_check(bool(rt.blown_staffed), "the desk bell should shut the staffed post")
	_check(_cues().has("bell"), "bell cue missing")
	_check(str(game.labels.message.text).contains("BELL"), "bell caption missing: " + str(game.labels.message.text))
	_check(Checkpoint.interact(game, false) == "THE DESK IS SHUT FOR THE NIGHT", "shut desk prompt wrong: " + Checkpoint.interact(game, false))
	_tick(st, 0.6)
	_check(float(rt.shutter_k) > 0.95, "desk shutter should be fully down after the bell (%.2f)" % float(rt.shutter_k))
	_check(str(st.papers_route) == "", "the bell must not pass the player")
	# The reader takes the copy cleanly and opens the store.
	game.hp = 25
	game.flasks = 1
	game.mana = 0
	game.green_mana = 0
	var prompt := _use(Checkpoint.STAND_READER)
	_check(prompt.contains("RUN PAPERS THROUGH THE READER"), "reader prompt wrong: " + prompt)
	_check(str(st.papers_route) == "reader", "copy should pass the reader (got '%s')" % str(st.papers_route))
	_check(bool(st.papers_suspect), "papers_suspect should stay true after the desk")
	_check(int(game.hp) == 25 and int(game.flasks) == 1 and not bool(st.papers_parcel), "passing must not open the parcel by itself")
	_check(_journal_count("glass_papers") == 1, "journal entry should be written once")
	_check(_journal("glass_papers").contains("copied") or _journal("glass_papers").contains("copy"), "journal should be in Caelen's voice about the copy")
	_check(not _journal("glass_papers").contains("—"), "no em dash in the journal")
	_check(game.story_flags.has("glass_papers"), "journal flag missing")
	_check(_cues().has("key_turn") and _cues().has("gate_grind"), "reader and gate cues missing")
	_check((rt.gate_reader as Dictionary).node.collision_layer == 0, "reader gate collision should open on the commit")
	_check((rt.gate_staffed as Dictionary).node.collision_layer == L.LAYER_WORLD, "unused staffed gate should stay shut")
	_check(_all_said(rt).contains("BRANNOC TULL"), "reader should print the name")
	_tick(st, 0.6)
	_check(float(rt.gate_s_k) < 0.05, "reader gate should be rolled up (%.2f)" % float(rt.gate_s_k))
	_check((rt.reader_slip as Label3D).visible and (rt.reader_slip as Label3D).text.contains("BRANNOC"), "printed slip missing")
	_check((rt.record_bulb as MeshInstance3D).material_override != (rt.mats as Dictionary).amber, "record lamp should be off on a copy")
	_check(float(rt.store_t) == 1.0 and not (rt.parcel_contents as Node3D).visible, "parcel should wait, closed, in a lit store")
	_check(Checkpoint.interact(game, false) == "", "no parcel prompt from outside the store")
	_check(_use(PARCEL_STAND) == "[ E ] OPEN BRANNOC'S PARCEL", "parcel prompt missing in the store")
	_check(bool(st.papers_parcel) and int(game.hp) == int(game.max_hp), "parcel should restore health")
	_check(int(game.flasks) >= 3 and int(game.mana) == int(game.max_mana) and int(game.green_mana) == int(game.max_mana), "parcel should restore flasks and mana")
	_check(_journal_count("glass_parcel") == 1, "parcel journal should be written once")
	_tick(st, 0.6)
	_check((rt.parcel_contents as Node3D).visible, "parcel should be open")
	game.hp = 40
	_check(Checkpoint.interact(game, true) == "" and int(game.hp) == 40, "the parcel must not refill twice")
	game.hp = game.max_hp
	_check(_can_walk(Checkpoint.STAND_READER + Vector3.UP * 0.9, Vector3(-27.15, 0.9, -5.0))
		and _can_walk(Vector3(-27.15, 0.9, -5.0), Vector3(-25.0, 0.9, -5.2))
		and _can_walk(Vector3(-25.0, 0.9, -5.2), Vector3(-21.8, 0.9, -7.4))
		and _can_walk(Vector3(-21.8, 0.9, -7.4), Vector3(-22.4, 0.9, -9.5)),
		"cannot walk through the open reader gate into the store")
	_check(not _can_walk(Checkpoint.STAND_STAFFED + Vector3.UP * 0.9, Vector3(-25.0, 0.9, -8.3)), "staffed gate should stay shut")
	_check(_solid_at(Vector3(-20.85, 0.45, -7.4), 0.2), "store shelf should be solid")
	_check(Checkpoint.interact(game, false) == "", "no prompt after passing")
	_check(Checkpoint.interact(game, true) == "", "use after passing should do nothing")
	_check(str(st.papers_route) == "reader" and _journal_count("glass_papers") == 1, "second use changed state")
	# Reload from JSON: the same picture, no repeated reward or journal.
	var saved := _json(st)
	st = _mount_module(saved)
	await _frames(2)
	rt = _rt()
	_check(str(st.papers_route) == "reader" and bool(st.papers_suspect), "reloaded papers state lost")
	_check((rt.gate_reader as Dictionary).node.collision_layer == 0 and float(rt.gate_s_k) == 0.0, "reloaded reader gate not open")
	_check(float(rt.store_t) == 1.0 and (rt.parcel_contents as Node3D).visible, "reloaded parcel not open")
	_place(PARCEL_STAND)
	_check(Checkpoint.interact(game, false) == "", "reload must not refill the parcel")
	_check((rt.reader_slip as Label3D).visible and (rt.reader_slip as Label3D).text.contains("BRANNOC"), "reloaded slip missing")
	_tick(st, 0.6)
	_check(_journal_count("glass_papers") == 0 and not game.story_flags.has("glass_papers"), "reload repeated the journal or reward")
	_check(Checkpoint.interact(game, false) == "", "reloaded posts should offer nothing")
	_check(game.enemies.is_empty(), "papers posts spawned enemies")

	# Reduced motion snaps the shutter, lamp and arm; reduced effects does not
	# flare the lamp brighter than rest.
	game.settings["reduced_motion"] = true
	game.settings["reduced_effects"] = true
	st = _mount_module({"clinic_done": true, "clinic_choice": "copy"})
	await _frames(2)
	rt = _rt()
	_use(Checkpoint.STAND_STAFFED)
	_tick(st, Checkpoint.LOOK_TIME + 0.05)
	_check(str(rt.stage) == "hold" and absf(float(rt.shutter_k) - Checkpoint.HALF_SHUTTER) < 0.03, "reduced motion did not settle the half shutter at once (%.2f)" % float(rt.shutter_k))
	_check(absf(angle_difference(float(rt.lamp_yaw), _aim_yaw(Checkpoint.STAND_STAFFED))) < 0.05, "reduced motion did not turn the lamp at once")
	_check(float(rt.lamp_spot.light_energy) <= 1.95, "reduced effects still flared the lamp (%.2f)" % float(rt.lamp_spot.light_energy))
	st = _mount_module(_json(st))
	game.settings["reduced_motion"] = false
	game.settings["reduced_effects"] = false

	# =====================================================================
	# 3. Lend: reader raises the desk, step back, bell, then staffed pass.
	# =====================================================================
	st = _mount_module({"clinic_done": true, "clinic_choice": "lend"})
	await _frames(2)
	rt = _rt()
	_check(not (rt.blown_reader) and not (rt.blown_staffed), "fresh lend mount should have both posts open")
	prompt = _use(Checkpoint.STAND_READER)
	_check(prompt.contains("RUN PAPERS THROUGH THE READER"), "lend reader prompt wrong: " + prompt)
	_check(str(rt.active) == "reader" and str(rt.stage) == "hold", "genuine seal at the reader should raise suspicion at once")
	_check(st.papers_suspect is bool and st.papers_suspect == true, "reader suspicion should set papers_suspect")
	_check(_cues().has("bell"), "desk annunciator should chime for a real seal")
	_check(str(game.labels.message.text).contains("BRANNOC TULL"), "read-aloud caption missing: " + str(game.labels.message.text))
	_check((rt.reader_slip as Label3D).visible and (rt.reader_slip as Label3D).text.contains("BRANNOC"), "reader should print BRANNOC TULL")
	_check((rt.record_bulb as MeshInstance3D).material_override == (rt.mats as Dictionary).amber, "record lamp should light for a genuine seal")
	_tick(st, 0.8)
	_check(absf(float(rt.shutter_k) - Checkpoint.HALF_SHUTTER) < 0.08, "desk shutter should half close on the reader's read (%.2f)" % float(rt.shutter_k))
	_check(float(rt.arm_t) > 0.85, "clerk should reach for the bell from the reader (%.2f)" % float(rt.arm_t))
	_check(absf(angle_difference(float(rt.lamp_yaw), _aim_yaw(Checkpoint.STAND_READER))) < 0.4, "desk lamp should swing out toward the reader (%.2f)" % float(rt.lamp_yaw))
	_check(Checkpoint.interact(game, false).contains("STEP BACK"), "held reader prompt should tell the player to step back")
	_check((rt.gate_reader as Dictionary).node.collision_layer == L.LAYER_WORLD, "reader gate must stay shut while held")
	# Step back: the reader spits the seal out and clears.
	_place(Vector3(-30.5, 0, -6.55))
	_tick(st, 0.2)
	_check(str(rt.active) == "", "stepping back from the reader should cancel")
	_tick(st, 0.6)
	_check(not (rt.reader_slip as Label3D).visible, "printed slip should clear after stepping back")
	_check((rt.record_bulb as MeshInstance3D).material_override != (rt.mats as Dictionary).amber, "record lamp should go out after stepping back")
	_check(float(rt.shutter_k) < 0.05 and float(rt.arm_t) < 0.05, "desk should return to rest after stepping back")
	_check(str(st.papers_route) == "", "stepping back must not pass the reader")
	# Stay at the reader: the bell rings and the reader locks.
	_use(Checkpoint.STAND_READER)
	_tick(st, Checkpoint.SUSPICION_TIME + 0.2)
	_check(bool(rt.blown_reader), "the bell should lock the reader")
	_check(str(st.papers_route) == "", "the locked reader must not pass the player")
	_tick(st, 0.5)
	_check(Checkpoint.interact(game, false) == "THE READER IS LOCKED FOR THE NIGHT", "locked reader prompt wrong: " + Checkpoint.interact(game, false))
	# The staffed desk hears the genuine seal out: challenged, then through.
	game.hp = 30
	prompt = _use(Checkpoint.STAND_STAFFED)
	_check(prompt.contains("SHOW PAPERS TO THE CLERK"), "lend staffed prompt wrong: " + prompt)
	_tick(st, Checkpoint.LOOK_TIME + 0.15)
	_check(str(rt.stage) == "challenge", "lend at the desk should be challenged (stage %s)" % str(rt.stage))
	_check(absf(float(rt.shutter_k) - Checkpoint.HALF_SHUTTER) < 0.08, "challenge should half close the shutter (%.2f)" % float(rt.shutter_k))
	_check(float(rt.arm_t) > 0.7, "challenge should move the clerk's hand toward the bell (%.2f)" % float(rt.arm_t))
	_check(str(st.papers_route) == "", "challenge is not yet a pass")
	_tick(st, Checkpoint.CHALLENGE_TIME + 0.05)
	_check(str(st.papers_route) == "staffed", "lend should pass the staffed desk (got '%s')" % str(st.papers_route))
	_check(bool(st.papers_suspect), "the challenge should record suspicion")
	_check((rt.gate_staffed as Dictionary).node.collision_layer == 0, "staffed gate collision should open on the commit")
	_check((rt.gate_reader as Dictionary).node.collision_layer == L.LAYER_WORLD, "the locked reader gate stays shut")
	_check(int(game.hp) == 30, "passing must not open the lend parcel by itself")
	_use(PARCEL_STAND)
	_check(int(game.hp) == int(game.max_hp) and bool(st.papers_parcel), "lend parcel should restore health")
	_check(_journal_count("glass_papers") == 1 and _journal("glass_papers").contains("clerk"), "staffed journal wrong")
	_check(not _journal("glass_papers").contains("—"), "no em dash in the journal")
	_check(_all_said(rt).contains("Worn right through"), "clerk should speak after seeing the worn seal")
	_tick(st, 0.7)
	_check(float(rt.gate_n_k) < 0.05 and float(rt.shutter_k) < 0.05, "staffed gate should be open and shutter up (%.2f, %.2f)" % [float(rt.gate_n_k), float(rt.shutter_k)])
	_check(float(rt.clamp_anim) >= 1.0, "seal should have been clamped to the ledger")
	_check(_can_walk(Checkpoint.STAND_STAFFED + Vector3.UP * 0.9, Vector3(-26.9, 0.9, -8.3))
		and _can_walk(Vector3(-26.9, 0.9, -8.3), Vector3(-25.1, 0.9, -8.3))
		and _can_walk(Vector3(-25.1, 0.9, -8.3), Vector3(-23.8, 0.9, -8.3))
		and _can_walk(Vector3(-23.8, 0.9, -8.3), Vector3(-22.2, 0.9, -8.3))
		and _can_walk(Vector3(-22.2, 0.9, -8.3), Vector3(-22.2, 0.9, -7.4)),
		"cannot walk through the open staffed gate into the store")
	_check(not _can_walk(Checkpoint.STAND_READER + Vector3.UP * 0.9, Vector3(-25.0, 0.9, -5.2)), "reader gate should stay shut after a staffed pass")
	st = _mount_module(_json(st))
	await _frames(2)
	rt = _rt()
	_check((rt.gate_staffed as Dictionary).node.collision_layer == 0 and float(rt.gate_n_k) == 0.0, "reloaded staffed gate not open")
	_check(float(rt.clamp_anim) >= 1.0 and float(rt.shutter_k) == 0.0, "reloaded desk not settled")
	_check((rt.gate_reader as Dictionary).node.collision_layer == L.LAYER_WORLD, "reloaded reader gate should stay shut")

	# =====================================================================
	# 4. Brannoc in the ward reacts only to what reached him.
	# =====================================================================
	st = _mount_clinic({"clinic_done": true, "clinic_choice": "lend"})
	await _frames(2)
	_check(Clinic.interact(game, false).contains("BRANNOC"), "Brannoc prompt missing")
	Clinic.interact(game, true)
	var ward_said := _all_said(Clinic.runtime(game))
	_check(ward_said.contains("Bring it back warm"), "old save without papers keys lost Brannoc's baseline line")
	_check(not ward_said.contains("Halloway"), "Brannoc mentioned the papers desk with no evidence")
	st = _mount_clinic({"clinic_done": true, "clinic_choice": "copy", "papers_route": "reader", "papers_suspect": false})
	await _frames(2)
	Clinic.interact(game, true)
	ward_said = _all_said(Clinic.runtime(game))
	_check(ward_said.contains("heard my name read out"), "Brannoc should react to his name read aloud by the reader")
	_check(not ward_said.contains("Halloway"), "clean reader pass should not mention the clerk")
	st = _mount_clinic({"clinic_done": true, "clinic_choice": "copy", "papers_route": "reader", "papers_suspect": true})
	await _frames(2)
	Clinic.interact(game, true)
	ward_said = _all_said(Clinic.runtime(game))
	_check(ward_said.contains("heard my name read out") and ward_said.contains("Halloway"), "Brannoc should mention the desk he was told about")
	st = _mount_clinic({"clinic_done": true, "clinic_choice": "lend", "papers_route": "staffed", "papers_suspect": true})
	await _frames(2)
	Clinic.interact(game, true)
	ward_said = _all_said(Clinic.runtime(game))
	_check(ward_said.contains("clamp") and ward_said.contains("Halloway") and ward_said.contains("Bring it back warm"), "Brannoc should react to the clamped seal and the clerk")
	_check(not _said_lines(Clinic.runtime(game)).contains("—"), "no em dash in Brannoc's new lines")
	st = _mount_clinic({"clinic_done": true, "clinic_choice": "lend", "papers_route": "", "papers_suspect": true})
	await _frames(2)
	Clinic.interact(game, true)
	ward_said = _all_said(Clinic.runtime(game))
	_check(ward_said.contains("Halloway"), "Brannoc should react when the clerk spoke to him after a snooping")
	_check(not ward_said.contains("clamp"), "Brannoc invented a seal clamp with no pass")

	# =====================================================================
	# 5. The real assembled chapter: earn the clinic, then pass on foot.
	# =====================================================================
	game.story_flags.clear()
	game.journal_entries.clear()
	game.level_states[CH] = {}
	game.level_states["ch8_reach"] = {"station_choice": "private", "station_done": true}
	game.level_states["ch5_orchard"] = {"heart_choice": "ilse"}
	game._load_chapter(CH, true, false)
	await _frames(2)
	game.set_physics_process(false)
	st = game._state()
	_check(str(st.get("papers_route", "x")) == "" and st.get("papers_suspect", true) == false, "assembled chapter defaults missing")
	# Earn the copy at the clinic through the real splice and lathe prompt.
	_shoot(Clinic.LOCK_JUNCTION, Vector3.FORWARD * 3.0)
	_check(bool(st.clinic_lock_cut), "assembled clinic lock splice failed")
	_use_chapter(Clinic.LATHE_USE, "COPY")
	_use_chapter(Clinic.LATHE_USE, "AGAIN")
	_check(bool(st.clinic_done) and str(st.clinic_choice) == "copy", "assembled clinic copy not earned")
	# Walk route in the real world: front door to the posts, stand to stand.
	_check(_can_walk(Vector3(-36.0, 0.9, -17.0), Vector3(-33.0, 0.9, -14.0))
		and _can_walk(Vector3(-33.0, 0.9, -14.0), Vector3(-29.0, 0.9, -9.75))
		and _can_walk(Vector3(-29.0, 0.9, -9.75), Checkpoint.STAND_STAFFED + Vector3.UP * 0.9),
		"assembled walk from the Mending House to the staffed stand blocked")
	_check(_can_walk(Checkpoint.STAND_STAFFED + Vector3.UP * 0.9, Vector3(-28.6, 0.9, -6.55))
		and _can_walk(Vector3(-28.6, 0.9, -6.55), Checkpoint.STAND_READER + Vector3.UP * 0.9),
		"assembled walk between the two stands blocked")
	# Existing prompts still answer nearby in the square and beyond.
	game.player.position = Clinic.CHALK_USE + Vector3.UP * 0.06
	game._update_prompt()
	_check(str(game.labels.prompt.text).contains("CHALK"), "existing Chalk prompt hidden by the checkpoint: " + str(game.labels.prompt.text))
	_use_chapter(Clinic.KETT_USE, "KETT")
	# The checkpoint prompt through the chapter's real prompt path.
	game.player.position = Checkpoint.STAND_STAFFED + Vector3.UP * 0.06
	game._update_prompt()
	_check(str(game.labels.prompt.text) == "[ E ] SHOW PAPERS TO THE CLERK", "assembled staffed prompt wrong: " + str(game.labels.prompt.text))
	game._use()
	_check(str(_rt().active) == "staffed", "assembled use did not present at the desk")
	_pump(st, Checkpoint.LOOK_TIME + 0.5)
	_check(str(_rt().stage) == "hold" and bool(st.papers_suspect), "assembled desk did not raise suspicion on a copy")
	_check(absf(float(_rt().shutter_k) - Checkpoint.HALF_SHUTTER) < 0.1, "assembled half shutter missing")
	# Step back and use the reader with the real prompt and use path.
	game.player.position = Vector3(-30.5, 0.08, -9.75)
	_pump(st, 0.8)
	_check(str(_rt().active) == "" and str(st.papers_route) == "", "assembled step back failed")
	game.player.position = Checkpoint.STAND_READER + Vector3.UP * 0.06
	game._update_prompt()
	_check(str(game.labels.prompt.text) == "[ E ] RUN PAPERS THROUGH THE READER", "assembled reader prompt wrong: " + str(game.labels.prompt.text))
	game._use()
	_check(str(st.papers_route) == "reader", "assembled copy did not pass the reader")
	_pump(st, 0.6)
	_check(_journal_count("glass_papers") == 1, "assembled journal missing")
	_check(_can_walk(Checkpoint.STAND_READER + Vector3.UP * 0.9, Vector3(-27.15, 0.9, -5.0))
		and _can_walk(Vector3(-27.15, 0.9, -5.0), Vector3(-25.0, 0.9, -5.2))
		and _can_walk(Vector3(-25.0, 0.9, -5.2), Vector3(-21.8, 0.9, -7.4)),
		"assembled walk through the open reader gate blocked")
	# Existing chapter prompts and guide untouched.
	_check(str(Glass.guide(game, st).text).contains("NEON RAIL"), "assembled guide changed by the optional posts: " + str(Glass.guide(game, st).text))
	game.player.position = Clinic.KETT_USE + Vector3.UP * 0.06
	game._update_prompt()
	_check(str(game.labels.prompt.text).contains("KETT"), "existing Kett prompt lost after the papers pass")
	# Save and load again: the open gate and no repeated reward.
	game._save_game()
	game._load_game()
	await _frames(2)
	game.set_physics_process(false)
	st = game._state()
	_check(str(st.papers_route) == "reader" and bool(st.papers_suspect), "assembled save lost papers state")
	_check((_rt().gate_reader as Dictionary).node.collision_layer == 0 and float(_rt().gate_s_k) == 0.0, "assembled reload lost the open reader gate")

	# Lend through the assembled chapter too: real Kett chit, real Brannoc,
	# real cradle, the wrong reader first, then the challenged desk.
	game.story_flags.clear()
	game.journal_entries.clear()
	game.level_states[CH] = {}
	game.level_states["ch8_reach"] = {"station_choice": "private", "station_done": true}
	game.level_states["ch5_orchard"] = {"heart_choice": "ilse"}
	game._load_chapter(CH, true, false)
	await _frames(2)
	game.set_physics_process(false)
	st = game._state()
	_use_chapter(Clinic.KETT_USE, "KETT")
	_check(bool(st.clinic_chit), "assembled Kett chit failed")
	_use_chapter(Clinic.BRANNOC_USE, "SIT")
	_use_chapter(Clinic.BRANNOC_USE, "LEND")
	_check(bool(st.clinic_lent), "assembled Brannoc lend failed")
	_shoot(Clinic.LOCK_JUNCTION, Vector3.FORWARD * 3.0)
	_use_chapter(Clinic.CRADLE_USE, "TAKE THE SEAL BRANNOC LENT")
	_check(bool(st.clinic_done) and str(st.clinic_choice) == "lend", "assembled clinic lend not earned")
	# Wrong route first: reader sees a real seal and wakes the desk. Step back.
	_use_chapter(Checkpoint.STAND_READER, "RUN PAPERS THROUGH THE READER")
	_check(str(_rt().active) == "reader" and bool(st.papers_suspect), "assembled lend reader did not raise suspicion")
	_pump(st, 0.9)
	_check(float(_rt().arm_t) > 0.8 and absf(float(_rt().shutter_k) - Checkpoint.HALF_SHUTTER) < 0.1, "assembled reader suspicion visuals missing")
	game.player.position = Vector3(-30.5, 0.08, -6.55)
	_pump(st, 0.8)
	_check(str(_rt().active) == "" and str(st.papers_route) == "", "assembled reader step back failed")
	# Natural route: hold still in the desk lamp and pass on the worn seal.
	_use_chapter(Checkpoint.STAND_STAFFED, "SHOW PAPERS TO THE CLERK")
	_pump(st, Checkpoint.LOOK_TIME + 0.5)
	_check(str(_rt().stage) == "challenge", "assembled lend desk did not challenge")
	_pump(st, Checkpoint.CHALLENGE_TIME + 0.2)
	_check(str(st.papers_route) == "staffed", "assembled lend did not pass the staffed desk")
	_pump(st, 0.7)
	_check((_rt().gate_staffed as Dictionary).node.collision_layer == 0 and float(_rt().gate_n_k) < 0.05, "assembled staffed gate did not open")
	_check(_can_walk(Checkpoint.STAND_STAFFED + Vector3.UP * 0.9, Vector3(-26.9, 0.9, -8.3))
		and _can_walk(Vector3(-26.9, 0.9, -8.3), Vector3(-25.1, 0.9, -8.3))
		and _can_walk(Vector3(-25.1, 0.9, -8.3), Vector3(-23.8, 0.9, -8.3))
		and _can_walk(Vector3(-23.8, 0.9, -8.3), Vector3(-22.2, 0.9, -8.3)),
		"assembled walk through the open staffed gate blocked")
	# Brannoc has seen the clamped seal and heard from Halloway.
	_use_chapter(Clinic.BRANNOC_USE, "SPEAK WITH BRANNOC")
	var ward_text := _all_said(Clinic.runtime(game))
	_check(ward_text.contains("clamp") and ward_text.contains("Halloway"), "assembled Brannoc did not react to the papers beat")
	game.player.position = Clinic.BRANNOC_USE + Vector3.UP * 0.06
	game._update_prompt()
	_check(not str(game.labels.prompt.text).contains("PAPERS"), "papers prompt followed the player to the ward")

	if failures.is_empty():
		print("GLASS CHECKPOINT TEST PASSED")
		quit(0)
	else:
		printerr("GLASS CHECKPOINT TEST FAILED: %d" % failures.size())
		quit(1)
