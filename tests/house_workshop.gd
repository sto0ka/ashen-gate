extends SceneTree

## Standalone headless verification for Chapter XII — The House of Hours
## (West Wing: The Horologist's Workshop, scripts/chapters/house_workshop.gd).
##
## Run with an isolated XDG_DATA_HOME:
##   XDG_DATA_HOME=$(mktemp -d) .tools/Godot_v4.7.2-stable_linux.x86_64 \
##       --headless --path . --script tests/house_workshop.gd

const L = preload("res://scripts/level_builder.gd")
const House = preload("res://scripts/chapters/chapter_12_house.gd")
const Save = preload("res://scripts/save_system.gd")
const Workshop = preload("res://scripts/chapters/house_workshop.gd")

const TICK := 1.0 / 60.0
const CID := "ch12_house"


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
		printerr("HOUSE WORKSHOP TEST TIMEOUT")
		quit(1)
	)
	call_deferred("_run")


func _check(ok: bool, msg: String) -> void:
	if not ok:
		failures.append(msg)
		printerr("FAIL: ", msg)


func _frames(count: int) -> void:
	for _i in count:
		await physics_frame


func _mount(initial_st: Dictionary) -> Dictionary:
	if is_instance_valid(game.level_root):
		game.remove_child(game.level_root)
		game.level_root.free()
	game.enemies.clear()
	game.pickups.clear()
	game.breakables.clear()
	game.pushable_blocks.clear()
	game.fonts.clear()
	game.wet_zones.clear()
	game.bolts.clear()
	game.enemy_bolts.clear()
	game.voltaic_conduits.clear()
	game.shootable_targets.clear()
	game.checkpoint_triggers.clear()
	game.held_body = null

	var level := Node3D.new()
	level.name = "HouseWorkshopTestRoot"
	game.add_child(level)
	game.level_root = level
	game.chapter_id = CID
	game.level_states[CID] = initial_st

	# Parent supplies continuous solid ground at y = 0 across the district.
	L.box(level, "parent_ground_y0", Vector3(-34.0, -0.5, 0.0), Vector3(40.0, 1.0, 32.0), game.mats.floor, true)

	Workshop.build(game, level, initial_st)
	game.hp = game.max_hp
	game.mana = game.max_mana
	game.hurt_cooldown = 0.0
	return initial_st


func _place(pos: Vector3) -> void:
	game.player.global_position = pos
	game.player.velocity = Vector3.ZERO


func _step_for(st: Dictionary, seconds: float) -> void:
	var n := int(ceil(seconds / TICK))
	for _i in n:
		Workshop.step(game, st, TICK)


func _json_roundtrip(st: Dictionary) -> Dictionary:
	var encoded := JSON.stringify(st)
	var parsed: Variant = JSON.parse_string(encoded)
	_check(parsed is Dictionary, "State failed JSON round-trip")
	return parsed as Dictionary if parsed is Dictionary else {}


func _check_no_cycles(rt: Dictionary, level_root: Node3D, g: Node, st: Dictionary) -> void:
	for k: Variant in rt.keys():
		var v: Variant = rt[k]
		if v is Object:
			_check(v != level_root and v != g, "Runtime key '%s' references root or game" % str(k))
		elif v is Dictionary:
			_check(v != st, "Runtime key '%s' references st" % str(k))


func _check_footprint(holder: Node3D) -> void:
	var ok := true
	for node in holder.find_children("*", "StaticBody3D", true, false):
		var sb := node as StaticBody3D
		for child in sb.get_children():
			if not child is CollisionShape3D:
				continue
			var cs := child as CollisionShape3D
			var shape := cs.shape
			var half := Vector3.ZERO
			if shape is BoxShape3D:
				half = (shape as BoxShape3D).size * 0.5
			elif shape is CylinderShape3D:
				var cyl := shape as CylinderShape3D
				half = Vector3(cyl.radius, cyl.height * 0.5, cyl.radius)
			else:
				continue
			var xf := cs.global_transform
			var min_x := INF
			var max_x := -INF
			var min_z := INF
			var max_z := -INF
			for sx: float in [-1.0, 1.0]:
				for sy: float in [-1.0, 1.0]:
					for sz: float in [-1.0, 1.0]:
						var corner := xf * Vector3(half.x * sx, half.y * sy, half.z * sz)
						min_x = minf(min_x, corner.x)
						max_x = maxf(max_x, corner.x)
						min_z = minf(min_z, corner.z)
						max_z = maxf(max_z, corner.z)
			if min_x < Workshop.X_MIN - 0.03 or max_x > Workshop.X_MAX + 0.03 or min_z < Workshop.Z_MIN - 0.03 or max_z > Workshop.Z_MAX + 0.03:
				ok = false
				printerr("  Solid body outside footprint x -54..-14 z -16..16: ", sb.name, " x=[%.2f..%.2f] z=[%.2f..%.2f]" % [min_x, max_x, min_z, max_z])
	_check(ok, "All StaticBody3D solids must stay strictly inside x -54..-14, z -16..16")


func _clock() -> void:
	var st := _mount({})
	var rt := Workshop.runtime(game)
	var at := Vector3(-24, .08, 0)
	_place(at)
	_step_for(st, 1.1)
	_check(rt.dial.visible and not rt.teeth.visible and game.hp == game.max_hp, "full turn before the stroke")
	_check(Save.write_save(game, true), "checkpoint during a turn")
	_place(Vector3.ZERO)
	_step_for(st, .1)
	_check(not rt.dial.visible and game.enemies.all(func(e): return e.get_meta("dormant")), "no clock or pursuit out of the workshop")
	game._hurt(9999)
	game._get_up()
	await _frames(1)
	st = game._state()
	rt = Workshop.runtime(game)
	_place(at + Vector3.RIGHT)
	var guard = game.enemies.filter(func(e): return e.get_meta("id") == "house_exe_0")[0]
	guard.position = at + Vector3.LEFT
	_step_for(st, 1.5)
	_check(rt.dial.visible and rt.dial.position.x == at.x and game.hp == game.max_hp, "reload restores the mark and renews its warning")
	_check(House.shift(game), "turn the hour during the warning")
	_step_for(st, .9)
	_check(rt.turned and rt.teeth.visible and game.hp == game.max_hp, "turning the hour shelters the player")
	_check(guard.get_meta("hp") == 40 and guard.get_meta("stagger") > 1., "the other hour catches the guard once")
	_step_for(st, 3.)
	game.hp = 2
	_step_for(st, 2.2)
	_check(game.hp == 1 and guard.get_meta("hp") == 15, "ordinary stroke hits both but spares the player")
	var old := {"dead":["house_shr_0","house_shr_1","house_exe_0","house_aco_0"]}
	st = _mount(old)
	_place(at)
	_step_for(st, 3.)
	_check(game.enemies.is_empty() and not Workshop.runtime(game).dial.visible, "old cleared workshop stays quiet")


func _run() -> void:
	game = TestGame.new()
	root.add_child(game)
	game.set_physics_process(false)
	game.set_process(false)
	await _frames(3)

	# =========================================================================
	# PASS 1: contract, JSON-safe defaults, footprint, era gating
	# =========================================================================
	var st := _mount({})
	await _frames(2)
	var rt := Workshop.runtime(game)
	_check(not rt.is_empty(), "Runtime metadata missing after build")
	_check_no_cycles(rt, game.level_root, game, st)
	_check_footprint(rt.holder)

	# JSON-safe defaults.
	_check(st.get("yesterday") == false, "Default era must be today (yesterday=false)")
	_check(st.get("workshop_done") == false, "workshop_done must default false")
	_check(st.get("workshop_wound") == false, "workshop_wound must default false")
	_check(st.get("workshop_forced") == false, "workshop_forced must default false")
	_check(st.get("workshop_pins") is Array and st.workshop_pins == [0, 0, 0], "workshop_pins must default [0,0,0]")

	# guide() contract.
	var g0 := Workshop.guide({})
	_check(g0.has("text") and g0.has("target") and g0.target is Vector3, "guide({}) must return {text, target}")
	_check(str(g0.text).length() <= 42, "guide text must be <= 42 chars (got %d: '%s')" % [str(g0.text).length(), g0.text])
	for _k in ["workshop_done", "workshop_wound", "workshop_forced", "workshop_secret"]:
		_check(Workshop.guide(st).has("text"), "guide(st) must tolerate missing keys")
	_check(Workshop.guide(st).text.contains("BEAM"), "Today guide should point to the fallen beam")

	# Interact outside the district returns empty.
	_place(Vector3(0.0, 0.05, 0.0))
	_check(Workshop.interact(game, false) == "", "interact() outside the district must return empty")

	# Today (burnt): intact case hidden, burnt case visible, beam active, regulator fused.
	_check((rt.case as Node3D).visible == false, "Today: intact case must be hidden")
	_check((rt.burnt_case as Node3D).visible == true, "Today: burnt case must be visible")
	_check((rt.barrier as RigidBody3D).visible == true and (rt.barrier as RigidBody3D).freeze == false, "Today: fallen beam must be active")
	_place(Workshop.REG_POS + Vector3(0.0, 0.05, 0.0))
	_check(Workshop.interact(game, false).contains("FUSED"), "Today: regulator should report FUSED")

	# =========================================================================
	# PASS 2: physical route (today) — push the beam clear, pry the escapement
	# =========================================================================
	var st_p := _mount({})
	await _frames(2)
	var rt_p := Workshop.runtime(game)
	var beam: RigidBody3D = rt_p.get("barrier")
	_check(is_instance_valid(beam), "Fallen beam missing")
	beam.global_position = Vector3(-30.0, 0.7, 0.0)
	Workshop.step(game, st_p, TICK)
	_check(bool(st_p.get("workshop_forced", false)), "Pushing the beam clear must set workshop_forced")
	_check(not beam.visible, "Cleared beam should be stowed")
	_place(Workshop.ESC_POS + Vector3(0.0, 0.05, 0.0))
	_check(Workshop.interact(game, false).contains("PRY"), "Cleared case should offer PRY")
	Workshop.interact(game, true)
	_check(bool(st_p.get("workshop_done", false)), "Prying the escapement must set workshop_done")
	_check(Workshop.guide(st_p).text.contains("HUB"), "Completed guide should point to the hub")

	# =========================================================================
	# PASS 3: kinetic route (yesterday) — set the pins, take the escapement
	# =========================================================================
	var st_k := _mount({"yesterday": true})
	await _frames(2)
	var rt_k := Workshop.runtime(game)
	_check((rt_k.case as Node3D).visible == true, "Yesterday: intact case must be visible")
	_check((rt_k.barrier as RigidBody3D).visible == false, "Yesterday: fallen beam must be hidden")
	# Turn pin I twice -> STOP(2).
	var p_i := Workshop.REG_POS + Workshop.PIN_OFFSETS[0]
	_place(Vector3(p_i.x, 0.05, p_i.z))
	Workshop.interact(game, true)
	Workshop.interact(game, true)
	# Turn pin III twice -> STOP(2).
	var p_iii := Workshop.REG_POS + Workshop.PIN_OFFSETS[2]
	_place(Vector3(p_iii.x, 0.05, p_iii.z))
	Workshop.interact(game, true)
	Workshop.interact(game, true)
	_check(st_k.get("workshop_pins") == [2, 0, 2], "Pins should read [2,0,2]")
	_check(bool(st_k.get("workshop_wound", false)), "Correct pin code must set workshop_wound")
	_check((rt_k.case_lid as Node3D).rotation.x < -0.9, "Wound case lid should open")
	_place(Workshop.ESC_POS + Vector3(0.0, 0.05, 0.0))
	_check(Workshop.interact(game, false).contains("TAKE"), "Wound case should offer TAKE")
	Workshop.interact(game, true)
	_check(bool(st_k.get("workshop_done", false)), "Taking the escapement must set workshop_done")

	# =========================================================================
	# PASS 4: can_shift rejects unsafe destinations
	# =========================================================================
	var st_s := _mount({})
	await _frames(2)
	_place(Workshop.ESC_POS + Vector3(0.0, 0.05, 0.0))
	_check(Workshop.can_shift(game, st_s) == false, "Cannot shift to yesterday while standing where the case appears")
	_place(Vector3(-32.0, 0.05, 0.0))
	_check(Workshop.can_shift(game, st_s) == true, "Safe spot should allow shift to yesterday")

	var st_y := _mount({"yesterday": true})
	await _frames(2)
	_place(Workshop.BARRIER_POS + Vector3(0.0, 0.05, 0.0))
	_check(Workshop.can_shift(game, st_y) == false, "Cannot shift to today while standing where the beam appears")
	_place(Vector3(-32.0, 0.05, 0.0))
	_check(Workshop.can_shift(game, st_y) == true, "Safe spot should allow shift to today")

	# =========================================================================
	# PASS 5: optional secret — the Master Horologist's Cache
	# =========================================================================
	var st_c := _mount({})
	await _frames(2)
	var rt_c := Workshop.runtime(game)
	var panel: RigidBody3D = rt_c.get("secret_bar")
	_check(is_instance_valid(panel), "Secret panel missing")
	var flasks_before := game.flasks
	game._smash_pot(panel)
	await _frames(2)
	_place(Workshop.SECRET_POS + Vector3(0.0, 0.05, 1.6))
	_check(Workshop.interact(game, false).contains("CACHE"), "Master's cache prompt missing")
	Workshop.interact(game, true)
	_check(bool(st_c.get("workshop_secret", false)), "Opening cache must set workshop_secret")
	_check(game.flasks == flasks_before + 1, "Cache should grant +1 flask")

	# =========================================================================
	# PASS 6: JSON save/reload persistence
	# =========================================================================
	var st_e := {"yesterday": false, "workshop_done": true, "workshop_wound": true, "workshop_forced": true, "workshop_secret": true, "workshop_pins": [2, 0, 2], "dead": [], "taken": [], "broken": []}
	var saved := _json_roundtrip(st_e)
	_mount(saved)
	await _frames(2)
	var rt_e := Workshop.runtime(game)
	_check(bool(saved.get("workshop_done", false)) and bool(saved.get("workshop_secret", false)), "Saved flags lost in reload")
	_check((rt_e.secret_lid as Node3D).rotation.z < -0.9, "Reloaded cache lid should stay open")
	_check(Workshop.guide(saved).text.contains("HUB"), "Reloaded completed guide should point to hub")

	await _clock()
	if failures.is_empty():
		print("HOUSE WORKSHOP PASS: contract, defaults, footprint, both era routes, can_shift, secret, save restore")
		quit(0)
	else:
		printerr("HOUSE WORKSHOP FAILED (%d failure(s))" % failures.size())
		quit(1)
