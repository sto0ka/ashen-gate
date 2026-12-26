extends SceneTree

const Graphics = preload("res://scripts/visuals.gd")
const Atmosphere = preload("res://scripts/atmosphere.gd")
const Registry = preload("res://scripts/chapters/chapter_registry.gd")


func _initialize() -> void:
	var env := Environment.new()
	var moon := DirectionalLight3D.new()
	var directions := []
	var forward_plus := RenderingServer.get_current_rendering_method() == "forward_plus"
	for id in Registry.CHAPTERS:
		assert(Atmosphere.GRADES.has(id), "Missing grade for " + id)
		var grade := Atmosphere.profile(id)
		assert(Atmosphere.profile(Registry.CHAPTERS[id].index) == grade)
		Graphics.configure_environment(env, id, moon)
		assert(not directions.has(moon.rotation_degrees))
		directions.append(moon.rotation_degrees)
		assert(moon.basis.z.y > 0.0 and moon.light_energy > 0.0)
		var axis: Vector3 = env.sky.sky_material.get_shader_parameter("moon_axis")
		assert(moon.basis.z.is_equal_approx(axis))
		assert(env.fog_enabled and env.fog_density > 0.0)
		assert(exp(-env.fog_density * 10.0) > .8, "Too much haze at ten metres in " + id)
		assert(env.volumetric_fog_enabled == forward_plus and env.ssao_enabled == forward_plus)
		assert(env.ssr_enabled == forward_plus and env.ssil_enabled == forward_plus)
		var ramp: Gradient = env.adjustment_color_correction.gradient
		assert(ramp.sample(0.).get_luminance() > 0.0 and ramp.sample(1.).get_luminance() < 1.0)
		for i in range(1, ramp.get_point_count()):
			assert(ramp.get_color(i).get_luminance() > ramp.get_color(i - 1).get_luminance())
		if id in ["ch3_kiln", "ch4_hollow", "ch6_register"]:
			assert(env.ambient_light_energy >= .8 and env.adjustment_contrast <= 1.0)
	moon.free()
	print("ATMOSPHERE PASS")
	quit()
