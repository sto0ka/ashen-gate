extends SceneTree
## Also run with --rendering-method gl_compatibility on a display and check
## the engine log after quit. The old leak was reported during shutdown only.
const Graphics = preload("res://scripts/visuals.gd")


func _initialize():
	call_deferred("_run")


func _run():
	var world := WorldEnvironment.new()
	var env := Environment.new()
	Graphics.configure_environment(env, "ch1_court")
	world.environment = env
	root.add_child(world)
	root.add_child(Camera3D.new())
	var id := env.sky.get_instance_id()
	var court_color = env.sky.sky_material.get_shader_parameter("zenith")
	# Startup can mount several chapters without any intervening draw.
	for chapter in ["ch1_court", "ch9_glass", "ch10_breach"]:
		Graphics.configure_environment(env, chapter)
		if env.sky.get_instance_id() != id:
			printerr("FAIL: replaced the sky before the first frame")
			quit(1)
			return
	env.sky.sky_material.set_shader_parameter("zenith", Color.RED)
	for frame in 3:
		await process_frame
	Graphics.configure_environment(env, "ch1_court")
	if env.sky.get_instance_id() != id or env.sky.sky_material.get_shader_parameter("zenith") != court_color:
		printerr("FAIL: returning to the Court changed the sky resource or retained the Breach tint")
		quit(1)
		return
	for frame in 3:
		await process_frame
	print("SKY LIFECYCLE PASS")
	quit()
