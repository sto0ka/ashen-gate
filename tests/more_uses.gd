extends SceneTree

## Tools that had nothing to do, or did what they should not: steam cannot be
## parried, the Warden's aegis answers every blow, the push goes forward, the
## fork breaks what bolts break, and four rooms ask for a tool again.
const Combat = preload("res://scripts/combat_systems.gd")
const Freight = preload("res://scripts/chapters/iron_freight.gd")
const Echo = preload("res://scripts/chapters/orchard_echo.gd")
const Sandbox = preload("res://scripts/physics_sandbox.gd")

var game
var failed := 0


func check(ok: bool, what: String) -> void:
	if not ok:
		failed += 1
		printerr("FAIL: ", what)


func _initialize() -> void:
	call_deferred("_run")


func _mount(cid: String, patch: Dictionary, at: Vector3) -> Dictionary:
	game._init_level_states()
	game.level_states[cid].merge(patch, true)
	game.hp = 100
	game._load_chapter(cid, true, false)
	game.player.position = at
	await physics_frame
	await physics_frame
	return game._state()


func _run() -> void:
	create_timer(100.0).timeout.connect(func() -> void: quit(1))
	game = preload("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	preload("res://tests/smoke.gd").TestAudio.install(game)
	await _steam_and_steel()
	await _push()
	await _strongbox()
	await _boughs()
	await _vents()
	await _crates()
	game.audio_3d.stop_all()
	game.free()
	await process_frame
	if failed == 0:
		print("MORE USES PASS: steam, aegis, push, fork, strongbox, boughs, vents and crates")
	quit(mini(failed, 1))


func _steam_and_steel() -> void:
	await _mount("ch2_tower", {"wards": ["ward_1", "ward_2", "ward_3"], "choir_confronted": true, "malcor_balcony_done": true}, Vector3(0, 9.6, -36))
	game.parry_active_timer = .2
	game._hurt(12, Vector3.ZERO, Color.WHITE, null, 1)
	check(game.hp < 100, "steam goes past a raised blade")
	game.hurt_cooldown = 0.0
	game.hp = 100
	game.parry_active_timer = .2
	game._hurt(12, Vector3.ZERO)
	check(game.hp == 100, "a wave on the floor can still be turned")
	game._enemy(Vector3(0, 9.5, -44.2), true, "warden", true, "warden")
	var warden: CharacterBody3D = game.boss
	var aegis := float(warden.get_meta("aegis_hp"))
	var health := int(warden.get_meta("hp"))
	game._apply_frost_to_enemy(warden)
	check(float(warden.get_meta("aegis_hp")) < aegis, "frost wears at the aegis")
	check(health - int(warden.get_meta("hp")) < 8, "and does not go through it")


func _push() -> void:
	await _mount("ch1_court", {"coldopen_done": true, "fractured": true, "gatehouse_open": true}, Vector3(0, .1, 5))
	var pots: Array = game.breakables.filter(func(b): return is_instance_valid(b) and b.freeze)
	check(pots.size() > 1, "there are pots")
	var behind: RigidBody3D = pots[0]
	var ahead: RigidBody3D = pots[1]
	game.player.rotation.y = 0.0
	game.camera.rotation = Vector3.ZERO
	game.head.rotation = Vector3.ZERO
	var here: Vector3 = game.player.global_position
	behind.global_position = here + Vector3(0, .6, 4.5)
	ahead.global_position = here + Vector3(0, .6, -4.5)
	await physics_frame
	await physics_frame
	game.mana = 100
	game._repulse()
	await physics_frame
	check(not is_instance_valid(ahead) or not game.breakables.has(ahead), "the push breaks what is in front")
	check(is_instance_valid(behind) and game.breakables.has(behind), "and leaves what is behind")
	if not is_instance_valid(behind):
		return
	var from := behind.global_position + Vector3(0, 0, 3)
	behind.global_position.y = 2.0
	from.y = 2.0
	await physics_frame
	await physics_frame
	var result: Dictionary = Combat.fire_voltaic_arc(game, from, Vector3.FORWARD)
	check(result.hit_type == "target" and not (is_instance_valid(behind) and game.breakables.has(behind)), "the fork breaks it: " + str(result.hit_type))


func _strongbox() -> void:
	var st := await _mount("ch4_hollow", {"customs_met": true}, Vector3(-56.4, .1, 11.6))
	var box: Node3D = game._find_unpick_lock()
	check(box != null and box.name == "strongbox", "IV the picks find the strongbox")
	game._use()
	check(not st.get("customs_box_open", false), "IV one press does not open it")
	game.unpick_held = true
	for i in 25:
		game._step_unpick(.05)
	game.unpick_held = false
	check(st.get("customs_box_open", false) and game._find_unpick_lock() == null, "IV three turns do")
	game._save_game()
	game._load_game(false)
	await physics_frame
	check(game._find_unpick_lock() == null, "IV and it stays open")


func _boughs() -> void:
	await _mount("ch5_orchard", {}, Vector3(6, .1, 8))
	var rt: Dictionary = game.level_root.get_meta(Echo.META_KEY)
	var before := int(rt.get("sound_captures", 0))
	Sandbox.emit_noise(game.noise_events, Vector3(8, 1.2, 8), 12.0, 1.0)
	game.noise_events.back()["knock"] = true
	Echo._capture_noises(game, rt, game._state())
	check(int(rt.get("sound_captures", 0)) == before + 1, "V a bough drinks a knock")


func _vents() -> void:
	await _mount("ch13_iron", {}, Vector3(0, .1, -8))
	var rt := Freight.runtime(game)
	check(not game.enemies.is_empty(), "XIII there is a fight")
	Freight._step_vents(game, rt, .05)
	check(rt.warning.visible, "XIII the light comes on")
	check(Freight.freeze_vents(game, Vector3(2.3, .1, -9.8)) and not rt.warning.visible, "XIII frost puts it out")
	for i in 40:
		Freight._step_vents(game, rt, .25)
	check(not rt.warning.visible and not rt.jets[0].emitting, "XIII nothing for ten seconds")
	for i in 20:
		Freight._step_vents(game, rt, .25)
	check(float(rt.vents_shut) <= 0.0 and float(rt.vent_time) > 0.0, "XIII then the steam is back")


func _crates() -> void:
	await _mount("ch15_watch", {}, Vector3(22, .1, -8))
	var crates: Array = game.pushable_blocks.filter(func(b): return str(b.get_meta("id", "")).begins_with("arsenal_crate"))
	check(crates.size() == 3, "XV three crates to lift")
	check(crates.all(func(b): return Combat._can_grasp(game, b)), "XV and Grasp takes them")
