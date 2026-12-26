extends SceneTree

## Headless verification for the optional Chapter VI post-boss investigation:
## the side proof press, the moving sheet, the darkening occupied berth and the
## unused-type reroute. Runs via:
##   XDG_DATA_HOME=$(mktemp -d) ./run.sh --headless --script tests/register_proof.gd
## Mounts the Walking Press district standalone (same stub as register_press.gd)
## and drives it through register_press's own build / step / interact callbacks.

const L = preload("res://scripts/level_builder.gd")
const Press = preload("res://scripts/chapters/register_press.gd")
const Proof = preload("res://scripts/chapters/register_proof.gd")

const TICK := 1.0 / 60.0
const CID := "ch6_register"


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
		printerr("REGISTER PROOF TEST TIMEOUT")
		quit(1)
	)
	call_deferred("_run")


func _run() -> void:
	game = TestGame.new()
	root.add_child(game)
	game.set_physics_process(false)
	await _frames(3)
	game.level_states["ch5_orchard"] = {"heart_choice": "caelen"}

	# =========================================================================
	# PASS 1: gated behind the boss, run the blank impression, follow the sheet,
	#         the occupied berth goes dark and knocks, reroute to unused type.
	# =========================================================================
	# Not offered before the boss is done.
	var st := _mount({"dead": [], "taken": [], "broken": []})
	await _frames(2)
	_place(Proof.PRESS_POS + Vector3(1.0, 0.05, 0.0))
	_check(Press.interact(game, false) == "", "Proof press must stay inert before press_done")
	_check(str(Press.guide(st).text).contains("INDEXES"), "Pre-boss guide must be unchanged by the proof press")

	st = _mount(_done_state())
	await _frames(2)
	var refs: Dictionary = game.level_root.get_meta(Proof.META_KEY)
	_check(refs.get("lamp") is OmniLight3D, "Occupied berth should carry a lamp light")
	_check(refs.get("diverter_pivot") is Node3D, "Diverter should expose a pivoting arm")

	_place(Proof.PRESS_POS + Vector3(1.0, 0.05, 0.0))
	_check(Press.interact(game, false).contains("BLANK"), "Press should offer a blank impression after the boss")
	var lamp0: OmniLight3D = refs.get("lamp")
	_check(lamp0.light_energy > 0.0, "Occupied berth lamp should start lit")

	# Run it. The sheet travels north and the berth goes dark + knocks.
	Press.interact(game, true)
	_check(float(refs.sheet_t) >= 0.0, "Running should start the sheet moving")
	var sheet: Node3D = refs.get("sheet")
	_check(is_instance_valid(sheet) and sheet.visible, "Sheet should become visible while travelling")
	var run_z := float(sheet.position.z)
	_run_steps(st, 1.0)
	var travelled := float(refs.sheet_t)
	_check(Press.interact(game, true) == "" and float(refs.sheet_t) == travelled, "Pressing again must not restart a moving sheet")
	_check(is_instance_valid(sheet) and float(sheet.position.z) < run_z, "Sheet should move north while travelling (z %s -> %s)" % [run_z, float(sheet.position.z)])
	_run_steps(st, 2.0)
	_check(int(st.get("proof_stage", 0)) == 1, "Arrival should set proof_stage to dark (got %s)" % st.get("proof_stage", "?"))
	_check((refs.lamp as OmniLight3D).light_energy == 0.0, "Occupied berth lamp should go out")
	_check(not (refs.lamp_glow as Node3D).visible, "The occupied lamp's glow should dim")
	_check(_cues().has("maul"), "The occupant should knock from the dark")
	_check((refs.pilot as Node3D).visible, "The diverter's pilot should light while a berth is dark")
	Proof._knock(game, refs, 0.6)
	_run_steps(st, 0.12)
	_check(float((refs.shutter as Node3D).position.x) > float(refs.shutter_x), "The shutter should jump with the knock")
	_run_steps(st, 0.5)
	_check(is_equal_approx(float((refs.shutter as Node3D).position.x), float(refs.shutter_x)), "The shutter should settle between knocks")
	_check(not is_instance_valid(sheet) or not sheet.visible, "Sheet should settle once it arrives")

	# The reroute lever is the way out of the dark.
	_place(Proof.DIVERTER_POS + Vector3(0.8, 0.05, 0.0))
	_check(Press.interact(game, false).contains("REROUTE"), "Diverter should offer to reroute the next print")
	var arm_yaw_dark := float((refs.diverter_pivot as Node3D).rotation.y)
	Press.interact(game, true)
	_check(int(st.get("proof_stage", 0)) == 2, "Rerouting should restore the berth (got %s)" % st.get("proof_stage", "?"))
	_check((refs.lamp as OmniLight3D).light_energy > 0.0, "Restoring should relight the occupied berth")
	_check((refs.lamp_glow as Node3D).visible, "The occupied lamp's glow should return")
	_check(not (refs.pilot as Node3D).visible, "The pilot should go out once the berth is lit")
	_check(absf(float((refs.diverter_pivot as Node3D).rotation.y) - arm_yaw_dark) > 0.4, "The diverter arm should swing to the unused type")
	_check(_cues().has("resonance_wave") and _cues().has("lever"), "Restore should play lever + release cues")
	_place(Proof.PRESS_POS + Vector3(1.0, 0.05, 0.0))
	_check(Press.interact(game, false) == "", "Restored press should offer nothing further")
	_check_plain_state(st, "restored")

	# No collateral: nothing to fight, a clear floor to walk on, no story text, and the
	# main progression guide is untouched.
	_check(_press_enemy_count() == 0, "Proof beat should spawn no enemies")
	_check(game.breakables.is_empty(), "Proof beat should expose no breakables")
	for spot: Vector3 in [Proof.PRESS_POS + Vector3(1.9, 1.2, 0.0), Proof.DIVERTER_POS + Vector3(0.0, 1.2, 1.2), Proof._occupied_berth_pos() + Vector3(2.2, 1.2, 0.0), Proof._occupied_berth_pos() + Vector3(2.2, 1.2, 4.0)]:
		_check(not _solid_at(spot, 0.4), "The investigation must leave room to stand at %s" % spot)
	# Both chains are down by now, so their ramps lie across the side floors. The
	# route from the open hall has to be walkable, not just the places to stand.
	var route := [Vector3(-10.0, 1.0, -57.6), Proof.DIVERTER_POS + Vector3(0.4, 1.0, 1.6), Proof.PRESS_POS + Vector3(1.7, 1.0, 1.4), Vector3(-16.7, 1.0, -61.4), Vector3(-16.6, 1.0, -62.8), Vector3(-14.4, 1.0, -64.2), Proof._occupied_berth_pos() + Vector3(2.4, 1.0, 0.0)]
	for i in route.size() - 1:
		_check(_can_walk(route[i], route[i + 1]), "Something blocks the walk from %s to %s" % [route[i], route[i + 1]])
	_check(_solid_at(Proof.PRESS_POS + Vector3.UP * 0.6, 0.3), "The side press should be solid, not a picture of one")
	_check(str(Press.guide(st).text).contains("LIFT"), "Main progression guide must be unchanged after proof")
	_check(not game.story_flags.has("register_proof"), "Proof beat must add no journal/story text")

	# =========================================================================
	# PASS 2: reload mid-cycle and after restore — visual state must follow st.
	# =========================================================================
	var dark_save := {"dead": [], "taken": [], "broken": [], "press_done": true, "proof_stage": 1}
	var st2 := _mount(dark_save)
	await _frames(2)
	var refs2: Dictionary = game.level_root.get_meta(Proof.META_KEY)
	_check((refs2.lamp as OmniLight3D).light_energy == 0.0, "Reloaded dark stage should keep the lamp out")
	_check_plain_state(st2, "dark reload")

	var done_save := {"dead": [], "taken": [], "broken": [], "press_done": true, "proof_stage": 2}
	var st3 := _mount(done_save)
	await _frames(2)
	var refs3: Dictionary = game.level_root.get_meta(Proof.META_KEY)
	_check((refs3.lamp as OmniLight3D).light_energy > 0.0, "Reloaded restored stage should keep the lamp lit")
	_check(absf(float((refs3.diverter_pivot as Node3D).rotation.y) - PI * 0.5) < 0.01, "Reloaded restored stage should keep the diverter on unused type")

	if failures.is_empty():
		print("REGISTER PROOF TEST PASSED")
		quit(0)
	else:
		for f in failures:
			printerr("FAIL: " + f)
		printerr("REGISTER PROOF TEST FAILED (%d)" % failures.size())
		quit(1)


func _done_state() -> Dictionary:
	return {
		"dead": [], "taken": [],
		"broken": ["press_chain_a", "press_chain_b", "press_chain_c"],
		"press_done": true,
	}


func _mount(state: Dictionary) -> Dictionary:
	if is_instance_valid(game.level_root):
		game.level_root.free()
	game.level_root = Node3D.new()
	game.level_root.name = "LevelRoot"
	game.add_child(game.level_root)
	game.chapter_id = CID
	game.level_states[CID] = state.duplicate(true)
	game.enemies.clear()
	game.bosses.clear()
	game.boss = null
	game.pickups.clear()
	game.breakables.clear()
	game.pushable_blocks.clear()
	game.shootable_targets.clear()
	game.fonts.clear()
	game.inscriptions.clear()
	game.npc_nodes.clear()
	game.held_body = null
	game.hp = game.max_hp
	L.slab(game.level_root, "stub_south_approach", Rect2(-5.0, -32.0, 10.0, 6.0), 0.0, game.mats.stone, 0.9)
	var st: Dictionary = game._state()
	Press.build(game, game.level_root, st)
	_place(Vector3(0.0, 0.05, -29.0))
	return st


func _run_steps(st: Dictionary, seconds: float) -> void:
	for _i in int(seconds / TICK):
		Press.step(game, st, TICK)


func _cues() -> Array[String]:
	return (game.audio_3d as TestAudio).cues


func _press_enemy_count() -> int:
	var n := 0
	for e_v: Variant in game.enemies:
		if is_instance_valid(e_v) and str((e_v as Node).get_meta("id", "")).begins_with("press_"):
			n += 1
	return n


func _solid_at(center: Vector3, radius: float) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var s := CylinderShape3D.new()
	s.radius = radius
	s.height = 2.0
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


func _check_plain_state(st: Dictionary, tag: String) -> void:
	for k: Variant in st.keys():
		_check(_plain(st[k]), "st[%s] must hold only plain values (%s)" % [str(k), tag])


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


func _place(pos: Vector3) -> void:
	game.player.global_position = pos
	game.player.velocity = Vector3.ZERO


func _frames(count: int) -> void:
	for _i in count:
		await physics_frame


func _check(cond: bool, msg: String) -> void:
	if not cond:
		failures.append(msg)
