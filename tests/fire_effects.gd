extends SceneTree

const L = preload("res://scripts/level_builder.gd")
const Visuals = preload("res://scripts/visuals.gd")

class FakeGame extends Node:
	var settings := {"reduced_motion": false, "reduced_effects": false}
	var mats := {}

var failures := 0


func check(ok: bool, description: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL: ", description)


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var game := FakeGame.new()
	root.add_child(game)
	game.mats = {"iron": StandardMaterial3D.new(), "brass": StandardMaterial3D.new(), "flame": ShaderMaterial.new()}
	game.mats.flame.shader = preload("res://shaders/torch_flame.gdshader")
	var level := Node3D.new()
	game.add_child(level)
	_lanterns(game, level)
	var full := _amounts(level)
	game.settings.reduced_effects = true
	game.settings.reduced_motion = true
	var calm := _amounts(level)
	for kind: String in full:
		check(calm[kind].amount < full[kind].amount, kind + " thins out with reduced effects")
		check(calm[kind].speed < full[kind].speed or kind.begins_with("burst"), kind + " slows with reduced motion")
	check(Visuals.make_smoke_material().get_shader_parameter("motion_scale") < 1.0, "smoke swirls slowly with reduced motion")
	game.free()
	if failures == 0:
		print("FIRE EFFECTS PASS")
	quit(mini(failures, 1))


func _lanterns(game: FakeGame, level: Node3D) -> void:
	var warm := L.hanging_chain_lamp(game, level, Vector3.UP * 3, 1.0, Color("ff9248"), 2.0, 8.0)
	var twin := L.hanging_chain_lamp(game, level, Vector3(4, 3, 0), 1.0, Color("ff9248"), 2.0, 8.0)
	var cold := L.hanging_chain_lamp(game, level, Vector3(8, 3, 0), 1.0, Color("6fd8ff"), 2.0, 8.0)
	for lamp: Node3D in [warm, twin, cold]:
		for part: String in ["lantern_housing", "lantern_flame", "lantern_glass"]:
			var mesh := lamp.get_node_or_null(part) as MeshInstance3D
			check(mesh != null and mesh.mesh != null and mesh.material_override != null, part + " is present")
			check(mesh.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, part + " does not block its own light")
		var lights := lamp.find_children("*", "OmniLight3D", true, false)
		check(lights.size() == 1 and is_equal_approx(lights[0].omni_range, 8.0), "one light with the requested reach")
	check(warm.get_node("lantern_housing").mesh == cold.get_node("lantern_housing").mesh, "housings share a mesh")
	check(warm.get_node("lantern_glass").material_override == twin.get_node("lantern_glass").material_override, "matching lamps share glass")
	check(warm.get_node("lantern_flame").material_override == game.mats.flame, "warm lamps burn like the torches")
	var core: Color = cold.get_node("lantern_flame").material_override.get_shader_parameter("mid_color")
	check(core.b > core.r, "a cold lamp keeps its colour")
	# The flame burns behind the glass, below the hood. Its base sits in the oil pan.
	var glass := warm.get_node("lantern_glass") as MeshInstance3D
	var flame := warm.get_node("lantern_flame") as MeshInstance3D
	var pane := glass.transform * glass.get_aabb()
	var fire := flame.transform * flame.get_aabb()
	check(fire.end.y <= pane.end.y and fire.position.x >= pane.position.x and fire.end.x <= pane.end.x, "flame fits inside the glass")


func _amounts(level: Node3D) -> Dictionary:
	var made := {
		"steam": L.add_steam_jet(level, Vector3.ZERO),
		"smoke": L.furnace_plume(level, Vector3.ZERO, 40, 6.0, Vector2(1, 2), 3.0, Color(0.5, 0.5, 0.5, 0.5), Color(0.4, 0.4, 0.4, 0.3), false),
		"embers": L.furnace_plume(level, Vector3.ZERO, 40, 6.0, Vector2(1, 2), 0.1, Color.ORANGE, Color.RED, true),
		"ember air": Visuals.spawn_ambient_particles(level, "ember", Vector3.ZERO, Vector3(6, 3, 6), 140),
		"ash air": Visuals.spawn_ambient_particles(level, "ash", Vector3.ZERO, Vector3(6, 3, 6), 140),
	}
	for kind: String in ["dust", "ash", "ice", "glass", "spark", "slag", "blood"]:
		made["burst " + kind] = Visuals.spawn_dust_burst(level, Vector3.ZERO, Vector3.UP, kind)
	var result := {}
	for kind: String in made:
		var p: GPUParticles3D = made[kind]
		check(p != null and p.amount > 0 and p.amount <= 60, kind + " stays within the particle budget")
		check(p.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, kind + " casts no shadow")
		var mat: Material = (p.draw_pass_1 as QuadMesh).material
		if kind in ["steam", "smoke", "burst dust", "burst ash"]:
			check(mat is ShaderMaterial and mat.shader == Visuals.SMOKE_SHADER, kind + " uses the soft smoke")
			check(mat.get_shader_parameter("max_brightness") <= 0.5, kind + " never outshines a lamp")
		result[kind] = {"amount": p.amount, "speed": (p.process_material as ParticleProcessMaterial).initial_velocity_max}
	return result
