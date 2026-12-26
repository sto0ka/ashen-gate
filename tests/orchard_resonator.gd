extends SceneTree

## Headless verification for the optional Voice-Resonator — a systemic voice-lure
## wired into the Voice-Mill's East Voice-Silo ambush. Runs via:
##   XDG_DATA_HOME=$(mktemp -d) ./run.sh --headless --script tests/orchard_resonator.gd
##
## Proves the lure is real, not staged: redirecting the trapped voice emits an
## actual noise event (strength >= 2.0) at the tube mouth that the stalker AI's
## own hearing query (PhysicsSandbox.get_nearest_noise) resolves — so enemies
## physically walk toward it. The halting method colours cue, reach and strength.

const L = preload("res://scripts/level_builder.gd")
const Mill = preload("res://scripts/chapters/orchard_mill.gd")
const Resonator = preload("res://scripts/chapters/orchard_resonator.gd")
const PhysicsSandbox = preload("res://scripts/physics_sandbox.gd")

const TICK := 1.0 / 60.0
const STALKER_POS := Vector3(55.2, 0.0, -4.8)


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
		printerr("ORCHARD RESONATOR TEST TIMEOUT")
		quit(1)
	)
	call_deferred("_run")


func _run() -> void:
	game = TestGame.new()
	root.add_child(game)
	game.set_physics_process(false)
	await _frames(3)

	# Halting methods must give distinct voice cues and different trail reach/strength.
	var p_ballast: Dictionary = Resonator._profile("ballast")
	var p_shatter: Dictionary = Resonator._profile("shatter")
	var p_answer: Dictionary = Resonator._profile("answer")
	_check(str(p_ballast.cue) != str(p_shatter.cue) and str(p_shatter.cue) != str(p_answer.cue), "ballast/shatter/answer should give distinct voice cues")
	_check(float(p_shatter.radius) < float(p_ballast.radius) and float(p_ballast.radius) < float(p_answer.radius), "shatter should shorten, answer should widen the lure reach (%.0f < %.0f < %.0f)" % [float(p_shatter.radius), float(p_ballast.radius), float(p_answer.radius)])
	_check(float(p_shatter.strength) < float(p_ballast.strength) and float(p_ballast.strength) < float(p_answer.strength), "shatter should muffle, answer should strengthen the lure")

	# PASS 1: ballast halt — redirect north, re-emit, redirect south.
	var st := _mount_mill({"dead": [], "taken": [], "broken": []})
	await _frames(2)
	var mill: Dictionary = game.level_root.get_meta(Mill.META_KEY)
	_check(_tube(mill, "n") != null and _tube(mill, "s") != null, "two speaking tubes should exist in the silo")

	# Before halt, the trapped voice is not yet redirectable.
	_place(Vector3(55.4, 0.05, -5.6))
	_check(Mill.interact(game, false) == "", "no lure prompt before the mill halts")

	_halt(game, st, mill, "ballast")
	_check(bool(st.get("mill_halted", false)), "ballast brake should halt the mill")
	_check(bool(st.get("mill_ambush", false)), "halting should spawn the silo ambush")

	var mouth_n := _mouth(_tube(mill, "n"))
	var cues0: int = game.audio_3d.cues.size()
	_place(Vector3(55.4, 0.05, -5.6))
	var prompt := Mill.interact(game, false)
	_check(prompt.contains("TUBE"), "silo speaking tube should prompt to draw the trapped voice (got '%s')" % prompt)
	Mill.interact(game, true)
	_check(str(st.get(Resonator.KEY, "")) == "n", "redirecting north should set st.mill_lure = 'n'")
	_check(game.audio_3d.cues.size() > cues0 and game.audio_3d.cues.back() == str(p_ballast.cue), "ballast lure should play '%s' (got '%s')" % [str(p_ballast.cue), game.audio_3d.cues.back() if game.audio_3d.cues.size() > cues0 else ""])
	var heard := _nearest_heard(game, STALKER_POS)
	_check(not heard.is_empty() and float(heard.strength) >= 2.0, "lure noise must reach the stalker's hearing (strength=%.2f)" % (float(heard.strength) if not heard.is_empty() else 0.0))
	_check(heard.get("pos", Vector3.ZERO).distance_to(mouth_n) < 0.6, "lure noise should originate at the north tube mouth")

	# Sustained lure: the voice re-emits on a cadence while redirected.
	var count0: int = game.noise_events.size()
	for _i in 60:
		Mill.step(game, st, TICK, "calm")
	_check(game.noise_events.size() == count0, "no duplicate pulse immediately after use")
	for _i in 185:
		Mill.step(game, st, TICK, "calm")
	_check(game.noise_events.size() > count0, "redirected voice should re-emit the lure over time")

	# Redirect the same trapped voice to the south tube.
	var mouth_s := _mouth(_tube(mill, "s"))
	var cues1: int = game.audio_3d.cues.size()
	_place(Vector3(55.4, 0.05, 5.6))
	Mill.interact(game, true)
	_check(str(st.get(Resonator.KEY, "")) == "s", "redirecting south should move st.mill_lure to 's'")
	_check(game.audio_3d.cues.size() > cues1, "redirecting to a new tube should re-sound the voice")
	_check(game.noise_events.back().get("pos", Vector3.ZERO).distance_to(mouth_s) < 0.6, "south lure should originate at the south tube mouth")

	# PASS 2: shatter halt — torn reeds muffle and shorten the trail.
	var st2 := _mount_mill({"dead": [], "taken": [], "broken": []})
	await _frames(2)
	var mill2: Dictionary = game.level_root.get_meta(Mill.META_KEY)
	_halt(game, st2, mill2, "shatter")
	var cues2: int = game.audio_3d.cues.size()
	_place(Vector3(55.4, 0.05, -5.6))
	Mill.interact(game, true)
	_check(game.audio_3d.cues.size() > cues2 and game.audio_3d.cues.back() == str(p_shatter.cue), "shatter lure should play '%s' (got '%s')" % [str(p_shatter.cue), game.audio_3d.cues.back() if game.audio_3d.cues.size() > cues2 else ""])
	var heard2 := _nearest_heard(game, STALKER_POS)
	_check(is_equal_approx(float(heard2.strength), float(p_shatter.strength)), "shatter lure strength should match its profile")

	# PASS 3: answer halt — the answered voice resonates loudest.
	var st3 := _mount_mill({"dead": [], "taken": [], "broken": []})
	await _frames(2)
	var mill3: Dictionary = game.level_root.get_meta(Mill.META_KEY)
	_halt(game, st3, mill3, "answer")
	var cues3: int = game.audio_3d.cues.size()
	_place(Vector3(55.4, 0.05, 5.6))
	Mill.interact(game, true)
	_check(game.audio_3d.cues.size() > cues3 and game.audio_3d.cues.back() == str(p_answer.cue), "answer lure should play '%s' (got '%s')" % [str(p_answer.cue), game.audio_3d.cues.back() if game.audio_3d.cues.size() > cues3 else ""])
	var heard3 := _nearest_heard(game, STALKER_POS)
	_check(is_equal_approx(float(heard3.strength), float(p_answer.strength)), "answer lure strength should match its profile")

	# PASS 4: recoverability — an old save carrying mill_lure resumes the lure.
	var st4 := _mount_mill({"dead": [], "taken": [], "broken": [], "mill_halted": true, "mill_method": "ballast", "mill_ambush": true, "mill_lure": "n"})
	await _frames(2)
	var mill4: Dictionary = game.level_root.get_meta(Mill.META_KEY)
	_check(str(mill4.get("lure", "")) == "n", "reload with mill_lure should restore the resonator state")
	var count4: int = game.noise_events.size()
	Mill.step(game, st4, TICK, "calm")
	_check(game.noise_events.size() > count4, "reloaded lure should resume re-emitting on step")

	# A freed mill (mill_done) silences the lure — the voice is gone.
	var st5 := _mount_mill({"dead": [], "taken": [], "broken": [], "mill_done": true, "mill_halted": true, "mill_method": "ballast", "mill_lure": "n"})
	await _frames(2)
	var mill5: Dictionary = game.level_root.get_meta(Mill.META_KEY)
	var count5: int = game.noise_events.size()
	for _i in 10:
		Mill.step(game, st5, TICK, "calm")
	_check(game.noise_events.size() == count5, "freed mill (mill_done) must not re-emit the lure")

	game.audio_3d.stop_all()
	await _frames(4)
	game.free()
	await process_frame

	if not failures.is_empty():
		for msg: String in failures:
			printerr("ORCHARD RESONATOR FAIL: ", msg)
		quit(1)
		return
	print("ORCHARD RESONATOR PASS: no lure before halt, ballast/shatter/answer cue+reach+strength differ, real noise at tube mouth audible to stalker hearing, sustained re-emit, N/S redirect, old-save reload, freed-mill silence")
	quit()


func _mount_mill(state: Dictionary) -> Dictionary:
	if is_instance_valid(game.level_root):
		game.level_root.free()
	game.level_root = Node3D.new()
	game.level_root.name = "LevelRoot"
	game.level_root.set_meta("chapter_id", "ch5_orchard")
	game.add_child(game.level_root)
	game.chapter_id = "ch5_orchard"
	game.level_states["ch5_orchard"] = state.duplicate(true)
	game.enemies.clear()
	game.bosses.clear()
	game.boss = null
	game.pickups.clear()
	game.breakables.clear()
	game.pushable_blocks.clear()
	game.shootable_targets.clear()
	game.voltaic_conduits.clear()
	game.fonts.clear()
	game.inscriptions.clear()
	game.npc_nodes.clear()
	game.wet_zones.clear()
	game.noise_events.clear()
	game.audio_3d.cues.clear()
	game.held_body = null
	game.hp = game.max_hp
	game.mana = game.max_mana
	game.green_mana = game.max_mana

	L.slab(game.level_root, "stub_west_bridge", Rect2(12.0, -3.0, 6.0, 6.0), 0.0, game.mats.stone, 0.9)

	var st: Dictionary = game._state()
	Mill.build(game, game.level_root, st)
	_place(Vector3(15.0, 0.05, 0.0))
	return st


func _halt(game, st: Dictionary, mill: Dictionary, method: String) -> void:
	Mill._start_halt(game, st, mill, method)
	for _i in 100:
		Mill.step(game, st, TICK, "calm")
	await _frames(2)


func _tube(mill: Dictionary, side: String) -> Node3D:
	for tube_v: Variant in mill.speaking_tubes:
		if is_instance_valid(tube_v) and str((tube_v as Node3D).get_meta("tube_id", "")).ends_with("_" + side):
			return tube_v
	return null


func _mouth(tube: Node3D) -> Vector3:
	var origin: Variant = tube.get_meta("voice_origin")
	if origin is Node3D and is_instance_valid(origin):
		return (origin as Node3D).global_position
	return tube.global_position + Vector3.UP * 0.75


func _nearest_heard(game, listener: Vector3) -> Dictionary:
	return PhysicsSandbox.get_nearest_noise(game.noise_events, listener, 24.0)


func _place(pos: Vector3) -> void:
	game.player.global_position = pos
	game.player.velocity = Vector3.ZERO


func _frames(count: int) -> void:
	for _i in count:
		await physics_frame


func _check(cond: bool, msg: String) -> void:
	if not cond:
		failures.append(msg)
