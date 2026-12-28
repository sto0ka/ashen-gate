extends SceneTree

const Budget = preload("res://scripts/render_budget.gd")
const L = preload("res://scripts/level_builder.gd")
const Menu = preload("res://scripts/ui_menu.gd")
const Save = preload("res://scripts/save_system.gd")
const Visuals = preload("res://scripts/visuals.gd")
var failures := 0


func check(ok: bool, description: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL: ", description)


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_settings()
	_pace()
	_geometry()
	if failures == 0:
		print("RENDER BUDGET PASS")
	quit(mini(failures, 1))


func _settings() -> void:
	var legacy := Save.normalize_settings({"ssil": false, "upscale": true, "reduced_motion": true})
	check(legacy.graphics_preset == "Custom" and not legacy.ssil and legacy.upscale and legacy.msaa, "legacy switches survive")
	check(Save.normalize_settings({"graphics_preset": "Low", "msaa": true}).graphics_preset == "Custom", "explicit choices override presets")
	check(Save.normalize_settings({"graphics_preset": 2, "msaa": "no"}).msaa, "invalid values use defaults")
	var menu := Menu.new()
	root.add_child(menu)
	menu.setup(null, legacy)
	check(menu._preset.text == "Custom", "custom label on open")
	var env := Environment.new()
	var moon := DirectionalLight3D.new()
	moon.name = "Moonlight"
	root.add_child(moon)
	var forward := RenderingServer.get_current_rendering_method() == "forward_plus"
	for i in 3:
		var preset: String = ["Low", "Medium", "High"][i]
		menu._preset.item_selected.emit(i)
		check(menu._preset.text == preset and menu._settings.reduced_motion, "preset keeps accessibility choices")
		check(not menu._settings.graphics_auto, "a preset picked in the menu is the player's")
		menu._settings.graphics_auto = true
		for key: String in Save.GRAPHICS_PRESETS[preset]:
			check(menu._graphics[key].button_pressed == Save.GRAPHICS_PRESETS[preset][key], preset + " " + key)
		Visuals.apply_graphics_settings(env, root, menu._settings)
		check(env.ssao_enabled == (forward and i > 0) and env.ssil_enabled == (forward and i == 2), "effects follow renderer and preset")
		check(root.scaling_3d_scale == (0.75 if i == 0 else 1.0), "render scale")
		check((moon.directional_shadow_mode == DirectionalLight3D.SHADOW_ORTHOGONAL) == (i == 0), "shadow cascades follow scale")
		check((root.msaa_3d == Viewport.MSAA_4X) == (i == 2), "MSAA follows preset")
		check((root.screen_space_aa == Viewport.SCREEN_SPACE_AA_FXAA) == (i != 2), "FXAA replaces MSAA")
		menu._graphics.reduced_effects.button_pressed = not menu._graphics.reduced_effects.button_pressed
		check(menu._preset.text == preset, "reduced effects stays independent")
	menu._graphics.msaa.button_pressed = false
	check(menu._preset.text == "Custom" and not menu._settings.msaa, "one switch enters Custom")
	Save.save_settings(menu._settings)
	var kept := Save.load_settings()
	check(kept.graphics_preset == "Custom" and kept.ssil and not kept.msaa, "custom survives reload")
	moon.free()
	menu.free()


func _pace() -> void:
	const Pace = preload("res://scripts/render_pace.gd")
	check(is_equal_approx(Pace.scale_for(720), .75) and is_equal_approx(Pace.scale_for(1080), .6) and is_equal_approx(Pace.scale_for(1440), .45), "the same work on a bigger screen")
	check(Pace.scale_for(2160) == Pace.LOWEST and Pace.scale_for(400) == .75, "within what FSR can take")
	var pace := Pace.new()
	root.add_child(pace)
	Pace.apply(root, false)
	pace.watch(30., 10., true)
	pace.watch(30., 10., true)
	check(Pace.lines == Pace.LINES and root.scaling_3d_scale == 1.0, "a full picture is never touched")
	Pace.apply(root, true)
	pace.rest()
	for i in 30:
		pace.watch(.1, 10., true)
	check(Pace.lines == Pace.LINES, "loading is not being slow")
	for i in 100:
		pace.watch(.1, 10. if i % 40 else 60., true)
	check(Pace.lines == Pace.LINES, "nor is one bad moment")
	for i in 100:
		pace.watch(.1, 10., false)
	check(Pace.lines == Pace.LINES, "nor is another window")
	for i in 60:
		pace.watch(.1, 20., true)
	check(Pace.lines == Pace.FEWER and Pace.scale_for(1080) == .5, "five slow seconds: one step fewer")
	Pace.lines = Pace.LINES
	Pace.apply(root, false)
	# A full picture the game picked itself is reported once per slow spell.
	var told := [0]
	pace.too_slow.connect(func() -> void: told[0] += 1)
	pace.auto = true
	pace.rest()
	for i in 80:
		pace.watch(.1, 20., true)
	check(told[0] == 0, "not while it settles")
	for i in 60:
		pace.watch(.1, 20., true)
	check(told[0] == 1 and root.scaling_3d_scale == 1.0 and Pace.lines == Pace.LINES, "too slow is said once")
	for i in 200:
		pace.watch(.1, 60., true)
	check(told[0] == 1, "and never when it runs well")
	check(Save.lighter_preset("High") == "Medium" and Save.lighter_preset("Medium") == "Low" and Save.lighter_preset("Low") == "Low" and Save.lighter_preset("Custom") == "Custom", "one step at a time")
	check(Save.normalize_settings({"graphics_preset": "High", "graphics_auto": true}).graphics_auto, "the game's own pick is remembered")
	check(not Save.normalize_settings({"graphics_preset": "High"}).graphics_auto, "older settings count as the player's")
	check(not Save.normalize_settings({"graphics_preset": "High", "graphics_auto": true, "ssr": false}).graphics_auto, "so do single switches")
	pace.free()


func _geometry() -> void:
	var level := Node3D.new()
	root.add_child(level)
	var size := Vector3(2, 3, 4)
	var mat := StandardMaterial3D.new()
	var a := L.box(level, "a", Vector3.ZERO, size, mat)
	var b := L.box(level, "b", Vector3.ONE, size, mat)
	check(a.get_child(0).mesh == b.get_child(0).mesh and a.get_child(0).mesh.size == size, "identical boxes share geometry")
	check(a.get_child(1).shape != b.get_child(1).shape and a.get_child(1).shape.size == size, "collision stays independent")
	var lane := L.box(level, "punch_lane", Vector3.ZERO, size, mat, false)
	lane.get_child(0).mesh.size = Vector3.ONE
	check(a.get_child(0).mesh.size == size, "warning lane can resize independently")
	var post := L.cylinder(level, "post", Vector3.ZERO, 0.5, 2, mat)
	var twin := L.cylinder(level, "twin", Vector3.ONE, 0.5, 2, mat)
	check(post.get_child(0).mesh == twin.get_child(0).mesh, "matching cylinders share geometry")
	var cone := L.cone(level, "roof", Vector3.ZERO, 0.5, 0.2, 2, mat)
	var horn := L.cone(level, "horn_bell", Vector3.ZERO, 0.5, 0.2, 2, mat)
	horn.get_child(0).mesh.cap_top = false
	check(cone.get_child(0).mesh.cap_top, "horn does not open a matching roof")
	var lamp := OmniLight3D.new()
	level.add_child(lamp)
	Budget.finish_chapter(level, "ch1_court")
	check(lamp.distance_fade_enabled and lamp.distance_fade_begin > lamp.omni_range and lamp.distance_fade_length > 0, "distant light fades")
	level.free()
