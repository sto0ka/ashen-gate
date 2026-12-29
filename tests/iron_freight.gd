extends SceneTree

## Standalone headless verification for Chapter XIII — The Iron Pilgrimage
## (Freight / Boiler wagon, scripts/chapters/iron_freight.gd).
##
## Run with an isolated XDG_DATA_HOME:
##   XDG_DATA_HOME=$(mktemp -d) .tools/Godot_v4.7.2-stable_linux.x86_64 \
##       --headless --path . --script tests/iron_freight.gd

const L = preload("res://scripts/level_builder.gd")
const Freight = preload("res://scripts/chapters/iron_freight.gd")

const TICK := 1.0 / 60.0
const CID := "ch13_iron"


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
		printerr("IRON FREIGHT TEST TIMEOUT")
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
	level.name = "IronFreightTestRoot"
	game.add_child(level)
	game.level_root = level
	game.chapter_id = CID
	game.level_states[CID] = initial_st

	# Parent supplies the train deck / gangways at y = 0 around the wagon.
	L.box(level, "parent_ground_y0", Vector3(0.0, -0.5, -16.0), Vector3(16.0, 1.0, 40.0), game.mats.floor, true)

	Freight.build(game, level, initial_st)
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
		Freight.step(game, st, TICK)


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
			if min_x < Freight.X_MIN - 0.03 or max_x > Freight.X_MAX + 0.03 or min_z < Freight.Z_MIN - 0.03 or max_z > Freight.Z_MAX + 0.03:
				ok = false
				printerr("  Solid body outside footprint x -6..6 z -28..-4: ", sb.name, " x=[%.2f..%.2f] z=[%.2f..%.2f]" % [min_x, max_x, min_z, max_z])
	_check(ok, "All StaticBody3D solids must stay strictly inside x -6..6, z -28..-4")


func _check_blowdown() -> void:
	var st := _mount({"freight_valves": [1, 2, 2]})
	var rt := Freight.runtime(game)
	var audio := game.audio_3d as TestAudio
	_place(Vector3(1.5, 0.05, -10.4))
	_step_for(st, 2.5)
	_check(not rt.warning.visible and game.hp == game.max_hp, "Cold boiler stays safe")
	_check(rt.watch.is_empty() and rt.frost.size() == 2, "First cock wakes only the watch")
	var pair: Array = rt.frost.duplicate()
	for guard in pair:
		_check(guard.get_meta("dormant") and guard.position.distance_to(game.player.position) > 8, "Frost pair wait clear of controls")
	audio.cues.clear()
	Freight.interact(game, true)
	_step_for(st, 0.1)
	_check(st.freight_done and game.enemies.size() == 4, "Finish a legacy cock puzzle without adding enemies")
	_check(rt.warning.visible and audio.cues.has("valve_breath"), "Both light and sound precede pressure")
	_check(not pair[0].get_meta("dormant") and not pair[1].get_meta("dormant"), "Pressure wakes both sides")
	pair[0].position = Vector3(-2.5, 0.05, -10)
	pair[1].position = Vector3(2.5, Freight.CATWALK_Y, -10)
	_step_for(st, Freight.WARNING_TIME - 0.2)
	_check(rt.warning.visible and not rt.jets[0].emitting and game.hp == game.max_hp, "Time to step clear before scald")
	_step_for(st, 0.3)
	_check(not rt.warning.visible and rt.jets[0].emitting and audio.cues.has("steam_ram"), "Steam jets and release sound on burst")
	_check(game.hp == game.max_hp - 12 and game.labels.message.text.contains("STEAM"), "First scald names the hazard")
	_check(pair[0].get_meta("hp") == 30 and pair[0].get_meta("stagger") > 0, "Opposite jet scalds and interrupts a pursuer")
	_check(pair[1].get_meta("hp") == 65, "Above the vent is safe")
	_place(Vector3(0, 0.05, -10))
	game.hurt_cooldown = 0
	_step_for(st, Freight.VENT_PERIOD - Freight.WARNING_TIME)
	_check(rt.warning.visible and audio.cues.count("valve_breath") == 2, "Second burst also warns")
	_step_for(st, Freight.WARNING_TIME)
	_check(game.hp == game.max_hp - 12 and pair[0] not in game.enemies, "Centre aisle stays safe, steam kills count")
	_place(Vector3.ZERO)
	Freight.step(game, st, TICK)
	_check(rt.vent_time == 0.0 and not rt.jets[0].emitting, "Leaving resets pressure warning")
	st = _mount(_json_roundtrip(st))
	_place(Vector3(-1.5, 0.05, -10.4))
	_step_for(st, Freight.WARNING_TIME - 0.2)
	_check(game.hp == game.max_hp and Freight.runtime(game).warning.visible, "Full warning on a hot reload")
	_check(game.enemies.size() == 3, "No respawn after a steam kill")
	for guard in game.enemies.duplicate():
		game._damage_enemy(guard, 1000, false)
	_step_for(st, 5.5)
	_check(game.hp == game.max_hp and not Freight.runtime(game).warning.visible, "Cleared wagon stays safe")


func _run() -> void:
	game = TestGame.new()
	root.add_child(game)
	game.set_physics_process(false)
	game.set_process(false)
	await _frames(3)
	_check_blowdown()

	# =========================================================================
	# PASS 1: contract, JSON-safe defaults, footprint, no reference cycles
	# =========================================================================
	var st := _mount({})
	await _frames(2)
	var rt := Freight.runtime(game)
	_check(not rt.is_empty(), "Runtime metadata missing after build")
	_check_no_cycles(rt, game.level_root, game, st)
	_check_footprint(rt.holder)

	_check(st.get("freight_done") == false, "freight_done must default false")
	_check(st.get("freight_secret") == false, "freight_secret must default false")
	_check(st.get("freight_stoked") == false, "freight_stoked must default false")
	_check(st.get("freight_primed") == false, "freight_primed must default false")
	_check(st.get("freight_log_read") == false, "freight_log_read must default false")
	_check(st.get("freight_valves") is Array and st.freight_valves == [0, 0, 0], "freight_valves must default [0,0,0]")

	# guide() contract.
	var g0 := Freight.guide({})
	_check(g0.has("text") and g0.has("target") and g0.target is Vector3, "guide({}) must return {text, target}")
	_check(str(g0.text).length() <= 42, "guide text must be <= 42 chars (got %d: '%s')" % [str(g0.text).length(), g0.text])
	for _k in ["freight_done", "freight_secret", "freight_stoked", "freight_primed", "freight_log_read", "freight_valves"]:
		_check(Freight.guide(st).has("text"), "guide(st) must tolerate missing keys")

	# Interact outside the wagon returns empty.
	_place(Vector3(0.0, 0.05, 0.0))
	_check(Freight.interact(game, false) == "", "interact() outside the wagon must return empty")

	# =========================================================================
	# PASS 2: kinetic route — push both coal blocks onto the firebox grate
	# =========================================================================
	var st_c := _mount({})
	await _frames(2)
	var rt_c := Freight.runtime(game)
	var coal_0: RigidBody3D = rt_c.get("coal_0")
	var coal_1: RigidBody3D = rt_c.get("coal_1")
	_check(is_instance_valid(coal_0) and is_instance_valid(coal_1), "Coal blocks missing")
	coal_0.global_position = Vector3(-0.9, 0.7, -10.3)
	coal_1.global_position = Vector3(0.9, 0.7, -10.3)
	Freight.step(game, st_c, TICK)
	_check(bool(st_c.get("freight_stoked", false)), "Both coals in the grate must set freight_stoked")
	_check(bool(st_c.get("freight_done", false)), "Stoking the firebox must set freight_done")
	_check(Freight.guide(st_c).text.contains("NORTH"), "Completed guide should point north")

	# =========================================================================
	# PASS 3: tactile route — set the three steam cocks to HALF SHUT OPEN
	# =========================================================================
	var st_v := _mount({})
	await _frames(2)
	var rt_v := Freight.runtime(game)
	# Cock II -> SHUT (2), past HALF.
	_place(Freight.VALVE_POS[1] + Vector3(0.0, 0.05, 1.5))
	Freight.interact(game, true)
	_check(game.labels.message.text.contains("ONE COCK HOLDS"), "The gauge answers a wrong setting: " + game.labels.message.text)
	Freight.interact(game, true)
	_check(game.labels.message.text.contains("TWO COCKS HOLD"), "And climbs for a right one: " + game.labels.message.text)
	# Cock I -> HALF (1). Cock III stays OPEN (0).
	_place(Freight.VALVE_POS[0] + Vector3(0.0, 0.05, 1.5))
	Freight.interact(game, true)
	_check(st_v.get("freight_valves") == [1, 2, 0], "Cocks should read [1,2,0]")
	_check(bool(st_v.get("freight_primed", false)), "Correct cock code must set freight_primed")
	_check(bool(st_v.get("freight_done", false)), "Setting the cocks must set freight_done")

	# =========================================================================
	# PASS 4: optional secret — the stoker's cache behind the rotten panel
	# =========================================================================
	var st_s := _mount({})
	await _frames(2)
	var rt_s := Freight.runtime(game)
	var panel: RigidBody3D = rt_s.get("secret_bar")
	_check(is_instance_valid(panel), "Secret panel missing")
	var flasks_before := game.flasks
	game._smash_pot(panel)
	await _frames(2)
	_place(Freight.SECRET_POS + Vector3(0.0, 0.05, 0.0))
	_check(Freight.interact(game, false).contains("CACHE"), "Stoker's cache prompt missing")
	Freight.interact(game, true)
	_check(bool(st_s.get("freight_secret", false)), "Opening the cache must set freight_secret")
	_check(game.flasks == flasks_before + 1, "Cache should grant +1 flask")
	_check("Half · Shut · Open" in str(game.journal_entries.back().body), "The stoker's note names the right code")
	# A page from the first released build is put right when the wagon is built.
	game.journal_entries.append({"id": "iron_freight_log", "title": "", "body": "set the three cocks to SHUT · OPEN · SHUT to thaw", "chapter": "ch13_iron"})
	_mount({"freight_log_read": true})
	_check(str(game.journal_entries.back().body) == "set the three cocks to HALF · SHUT · OPEN to thaw", "An old page names the new code: " + str(game.journal_entries.back().body))

	# =========================================================================
	# PASS 5: JSON save/reload persistence
	# =========================================================================
	var st_e := {"freight_done": true, "freight_secret": true, "freight_valves": [1, 2, 0], "freight_stoked": true, "freight_primed": true, "freight_route": "coal", "freight_log_read": true, "dead": [], "taken": [], "broken": ["iron_freight_secret_panel"]}
	var saved := _json_roundtrip(st_e)
	_mount(saved)
	await _frames(2)
	var rt_e := Freight.runtime(game)
	_check(bool(saved.get("freight_done", false)) and bool(saved.get("freight_secret", false)), "Saved flags lost in reload")
	_check((rt_e.secret_lid as Node3D).rotation.z < -0.9, "Reloaded cache lid should stay open")
	_check(Freight.guide(saved).text.contains("NORTH"), "Reloaded completed guide should point north")

	if failures.is_empty():
		print("IRON FREIGHT PASS: contract, defaults, footprint, both steam routes, secret, save restore")
		quit(0)
	else:
		printerr("IRON FREIGHT FAILED (%d failure(s))" % failures.size())
		quit(1)
