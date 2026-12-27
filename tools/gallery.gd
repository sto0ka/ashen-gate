extends SceneTree
## Retakes the README pictures from fixed cameras, so an old and a new build can be compared.
##   OUT=/tmp/pictures ONLY=ch5_orchard,isle-forge ./run.sh --resolution 1280x720 --script tools/gallery.gd
## ONLY takes chapter ids or picture names. Leave it out for all of them.
## Each entry: picture, eye, target, then optionally the chapter state to load with and
## true to show the weapon and the display.
const SHOTS := {
	"ch1_court": [
		["gameplay", Vector3(0, 7.7, 54), Vector3(0, 5.6, 41), {}, true],
		["seraphina", Vector3(-3.9, 1.55, 32.39), Vector3(-5, 1.45, 32.4)],
		["ch1_gatehouse_seraphina", Vector3(-3, 1.65, 32.2), Vector3(-5, 1.4, 32.4)],
		["preview", Vector3(0, 7.7, 60), Vector3(0, 2, 41)],
		["ch1_basin_portcullis", Vector3(2, 1.7, 11), Vector3(0, 3, -15)],
		["ch1_west_cistern", Vector3(-19, 4.4, 6.5), Vector3(-26, 0, -3)],
		["ch1_east_ossuary", Vector3(14.5, 1.7, -4), Vector3(26, 1.5, -8)],
	],
	"ch2_tower": [
		["ch2_lower_nave", Vector3(0, 1.7, 29), Vector3(0, 4, 12)],
		["ch2_pendulum_foundry", Vector3(19, 4.6, 5), Vector3(28, 3, -3)],
		["ch2_choir_loft", Vector3(0, 7.7, -8), Vector3(0, 9, -24)],
		["ch2_belfry_boss", Vector3(-1.6, 11.2, -36.5), Vector3(0, 11.4, -44.2), {"wards": ["ward_1", "ward_2", "ward_3"], "boss_hp": 519}],
		["stillhouse", Vector3(-22, 1.7, 6.5), Vector3(-22, 3, 15)],
		["relay", Vector3(-23, 1.7, 21.1), Vector3(-26, 2, 28)],
		["bonaval-ruins", Vector3(23, 1.72, 23.5), Vector3(46, 5.1, 23.5)],
		["bonaval-first", Vector3(23, 1.72, 23.5), Vector3(46, 5.1, 23.5), {"bonaval_past": true}],
		["bonaval-portal", Vector3(9.3, 1.74, 21.5), Vector3(15.3, 3.25, 23.5)],
		["bonaval-singers", Vector3(40.5, 5.65, 31.5), Vector3(41, 6, 19), {"bonaval_past": true}],
	],
	"bonaval": [
		["monastery-east", Vector3(17, 5, 24), Vector3(2, 6, 2)],
		["monastery-aerial", Vector3(-24, 19, -30), Vector3(-7, 3, -7)],
		["monastery-approach", Vector3(0, 1.62, 27), Vector3(0, 6.85, 13)],
		["monastery-courtyard", Vector3(-15.65, 1.7, -21), Vector3(-9, 3.4, -12)],
		["monastery-west", Vector3(-20, 1.65, 0), Vector3(5, 5, 0)],
	],
	"ch3_kiln": [
		["ch3_foundry_rim", Vector3(0, 7.7, 19), Vector3(-1.6, 4.5, -4)],
		["charging-bridge", Vector3(-19, 7.8, -7.1), Vector3(5, 8, -7.1)],
		["ch3_crucible_colossus", Vector3(0, 1.7, 6), Vector3(-5, 2.8, -12)],
		["ch3_great_ashen_gate", Vector3(0, 2.2, -31), Vector3(0, 3.4, -52), {"colossus_dead": true, "gate_turns": 3, "great_gate_open": true}],
		["post", Vector3(-26, 1.7, 19), Vector3(-25, 1.5, 26)],
		["row", Vector3(-24.6, 1.7, 28.2), Vector3(-24, 1.8, 33)],
	],
	"ch4_hollow": [
		["hollow-quay", Vector3(0, 1.7, 32), Vector3(0, 6, 0)],
		["hollow-customs", Vector3(-25, 1.65, 5.3), Vector3(-35, 2, 0)],
		["hollow-barge", Vector3(34, 4.8, -9.2), Vector3(42, 5, 0)],
		["hollow-lockyard", Vector3(-1, 1.7, -35), Vector3(1, 3, -51)],
	],
	"ch5_orchard": [
		["orchard", Vector3(1.2, 1.7, 31), Vector3(-1, 4.5, 10)],
		["orchard-walk", Vector3(-8, 4.6, 4.7), Vector3(2, 4, -7)],
		["voice-mill", Vector3(21, 1.67, 0), Vector3(41, 8, 0)],
		["mother-tree", Vector3(1, 1.7, -24), Vector3(0, 9, -50)],
	],
	"ch6_register": [
		["register-pear", Vector3(0, 13.6, 54), Vector3(-1, 14, 40)],
		["register-rush", Vector3(0, 1.6, 14), Vector3(-2, 4, -4)],
		["register-index", Vector3(40, 3, 10), Vector3(60, 5, 8)],
		["register-warrant", Vector3(1, 2, -41), Vector3(0, 6.5, -56)],
	],
	"ch7_relay": [
		["relay-tram", Vector3(0, 1.65, 79.6), Vector3(0, 2.1, 59)],
		["relay-dispatch", Vector3(-2, 1.68, 35.5), Vector3(5, 2.45, 16)],
		["relay-exchange", Vector3(0, 1.66, -2), Vector3(0, 3, -27)],
		["relay-lung", Vector3(41, 1.78, -15), Vector3(52, 3.05, -24)],
		["relay-shaft", Vector3(50, 1.8, 46), Vector3(27, 8, 30)],
	],
	"ch8_reach": [
		["reach-masthead", Vector3(-12, 1.7, -33), Vector3(-3, 9, -52)],
		["reach-coil", Vector3(-30, 1.72, 7.5), Vector3(-33, 1.9, -4)],
		["reach-millrace", Vector3(27.7, 1.78, 6.5), Vector3(34.5, 3.53, -3.3)],
		["reach-storm", Vector3(-9, 1.77, 11), Vector3(-29, 6, -5)],
		["reach-horizon", Vector3(2, 7.18, -42), Vector3(-7, 3, 10)],
		["reach-home", Vector3(-.63, 1.62, 24), Vector3(-2.85, 1.5, 13), {"station_done": true, "station_choice": "open", "road_time": 26.0}],
	],
	"ch9_glass": [
		["glass-market", Vector3(.4, 1.7, 42), Vector3(-.5, 5, 22)],
		["glass-clinic", Vector3(-28.7, 1.69, -14.3), Vector3(-39, 3.2, -17)],
		["glass-skyrail", Vector3(38.5, 5.9, 11.5), Vector3(38.5, 6, -6)],
		["glass-parish", Vector3(-2.6, 5.64, 8.7), Vector3(0, 16, -39)],
		["glass-blackout", Vector3(-2.6, 5.64, 8.7), Vector3(0, 16, -39), {"blackout": 60.0}],
	],
	"ch10_breach": [
		["breach-gate", Vector3(0, 1.65, 36), Vector3(0, 6, 18)],
		["breach-foundry", Vector3(0, 1.65, -3), Vector3(0, 3, -20)],
		["breach-rampart", Vector3(1, 1.65, -24), Vector3(0, 5, -36)],
		["breach-chain", Vector3(4, 3, -42), Vector3(0, 2, -32)],
	],
	"ch11_cathedral": [
		["cathedral-arrival", Vector3(0, 15.65, 45), Vector3(0, 9, -16)],
		["cathedral-walk", Vector3(0, 1.64, 38), Vector3(0, 2.5, 14)],
		["cathedral-hub", Vector3(0, 1.65, 12), Vector3(0, 4, 0)],
		["cathedral-lock", Vector3(-31, 2.6, 7), Vector3(-43, 3.8, -3)],
		["cathedral-street", Vector3(26, 1.65, 2.4), Vector3(34, 2, -2)],
		["cathedral-nave", Vector3(0, 1.65, -20), Vector3(0, 4, -44)],
	],
	"ch12_house": [
		["house-today", Vector3(0, 1.63, 39), Vector3(0, 6, 20)],
		["house-yesterday", Vector3(0, 1.63, 39), Vector3(0, 6, 20), {"yesterday": true}],
		["house-glass", Vector3(18, 1.68, 1.2), Vector3(37, 5, 0), {"yesterday": true}],
		["house-grove", Vector3(18, 1.68, 1.2), Vector3(37, 5, 0), {"garden_has_seed": true, "garden_planted": true}],
		["house-regulator", Vector3(-25, 1.68, 3), Vector3(-34, 2.45, -2), {"yesterday": true}],
	],
	"ch13_iron": [
		["iron-sleeper", Vector3(0, 1.6, 29), Vector3(0, 2.9, 9)],
		["iron-window", Vector3(-4.95, 1.85, 15), Vector3(-39, 7, 3)],
		["iron-giant", Vector3(5.12, 1.65, 15), Vector3(40, 15, 3)],
		["iron-boiler", Vector3(4.5, 4.25, -21), Vector3(0, 2.9, -13)],
		["iron-aisle", Vector3(0, 1.67, -34), Vector3(0, 3.25, -58)],
		["iron-pipes", Vector3(-2, 1.68, -52), Vector3(0, 3.2, -61)],
	],
	"ch14_flesh": [
		["flesh-pipe", Vector3(0, 1.65, 32), Vector3(0, 6, 7)],
		["flesh-hall", Vector3(-3, 1.65, 7), Vector3(1, 3, -2)],
		["flesh-lungs", Vector3(-23, 1.65, -7), Vector3(-37, 3, 1)],
		["flesh-loom", Vector3(39, 1.65, -3), Vector3(30, 2, 1)],
		["flesh-heart", Vector3(0, 1.65, -18), Vector3(0, 4, -40)],
		["flesh-finale", Vector3(-5, 1.65, -37), Vector3(0, 5, -43)],
	],
	"ch15_watch": [
		["watch-square", Vector3(0, 1.65, 31), Vector3(0, 5.5, 12)],
		["watch-roof", Vector3(7.4, 5.65, 17), Vector3(-5, 6, -11)],
		["watch-sky", Vector3(-1, 1.65, 22), Vector3(0, 25, -18)],
		["watch-ward", Vector3(-18, 1.65, -1.4), Vector3(-36, 3.4, 0)],
		["watch-arsenal", Vector3(14, 1.65, 0), Vector3(36, 3.5, 0)],
		["watch-tribunal", Vector3(0, 1.65, -18), Vector3(0, 4, -40)],
	],
	"ch16_expedition": [
		["expedition-camp", Vector3(.5, 1.65, 34), Vector3(-1, 6, 10)],
		["expedition-lens", Vector3(-16, 5.65, 14.6), Vector3(3, 5, -8)],
		["expedition-wall", Vector3(-4, 1.65, -11), Vector3(2, 8, -25)],
		["expedition-city", Vector3(0, 1.65, -27), Vector3(0, 12, -51)],
	],
	"ch17_briars": [
		["briars-road", Vector3(0, 1.65, 36), Vector3(0, 11, 0)],
		["briars-barrow", Vector3(15.6, 1.65, 1.6), Vector3(46, 4, -1)],
		["briars-ridge", Vector3(31.8, 5.3, -16.8), Vector3(50, 4.6, -18.6)],
		["briars-rest", Vector3(2, 1.72, 20), Vector3(5, 3, 14)],
	],
	"ch18_isle": [
		["isle-shore", Vector3(0, 1.65, 55), Vector3(0, 7, 3)],
		["isle-village", Vector3(-23, 1.65, 30.5), Vector3(-40, 3, 29)],
		["isle-forge", Vector3(35, 5.4, 1), Vector3(47, 5, -16)],
	],
}
var game
var camera: Camera3D
var hidden := []
var out := OS.get_environment("OUT")


func _initialize():
	call_deferred("_run")


func _run():
	var only := OS.get_environment("ONLY").split(",", false)
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	var save = load("res://scripts/save_system.gd")
	if save.has_method("set_graphics_preset"):
		save.set_graphics_preset(game.settings, "High")
	for i in 4:
		await process_frame
	camera = Camera3D.new()
	camera.fov = 75
	root.add_child(camera)
	for chapter: String in SHOTS:
		var wanted: Array = SHOTS[chapter].filter(func(s): return only.is_empty() or chapter in only or s[0] in only)
		if wanted.is_empty():
			continue
		var loaded := {"unloaded": true}
		var fresh: Dictionary = game.level_states[chapter].duplicate(true)
		if fresh.has("taught"):
			fresh.taught = 63  # no lessons on the controls across a picture
		for shot: Array in wanted:
			var state: Dictionary = shot[3] if shot.size() > 3 else {}
			if state != loaded:
				loaded = state
				game.level_states[chapter] = fresh.duplicate(true)
				game.level_states[chapter].merge(state.duplicate(true), true)
				game._load_chapter(chapter, true, false)
				await _settle()
			await _take(shot, shot.size() > 4)
	game.audio_3d.stop_all()
	quit()


func _settle():
	for i in 6:
		await physics_frame
	paused = false
	game.pause_menu.visible = false
	hidden = game.find_children("*", "CanvasLayer", true, false).filter(func(layer): return layer.visible or layer in hidden)
	game.set_physics_process(false)
	game.player.set_physics_process(false)


func _take(shot: Array, playing: bool):
	var eye: Vector3 = shot[1]
	var at: Vector3 = shot[2]
	camera.global_transform = Transform3D(Basis.looking_at(at - eye), eye)
	game.player.global_position = eye - Vector3.UP * 1.65 + (eye - at).normalized() * .6
	if playing:
		game.player.global_position = eye - Vector3.UP * 1.65
		game.player.rotation.y = atan2(eye.x - at.x, eye.z - at.z)
		game.camera.rotation = Vector3(camera.rotation.x, 0, 0)
		game.camera.current = true
		game._update_compass()
	else:
		camera.current = true
		game._update_puzzles(.05)
	for layer in hidden:
		layer.visible = playing
	for i in 16:
		await process_frame
	root.get_texture().get_image().save_png(out.path_join(shot[0] + ".png"))
	print("PICTURE ", shot[0])
