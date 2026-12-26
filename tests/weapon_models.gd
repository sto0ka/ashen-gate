extends SceneTree

const Models = preload("res://scripts/meshes_3d.gd")
const PARTS := ["rune_glow", "bolt_mesh", "censer_bowl/bowl_shell", "spark_core"]
const WIDTH := 160
const HEIGHT := 90


func _initialize() -> void:
	var game = preload("res://main.tscn").instantiate()
	game._build_player()
	for mode in 4:
		game.mode = mode
		if mode > 0:
			game._build_weapon()
		game.equip_offset = 0
		game._animate_weapon_3d(0, Vector2.ZERO, false)
		var rig: Node3D = game.weapon_rig
		var part := rig.get_node(PARTS[mode]) as MeshInstance3D
		assert(part and rig.has_node("glove"))
		var pickup := Models.build_weapon_viewmodel(rig.name, {})
		assert(not pickup.has_node("glove"))
		assert(pickup.get_node(PARTS[mode]).mesh == part.mesh)
		assert(pickup.get_meta("weapon_finish") != part.material_override)
		pickup.free()
		var area := _coverage(game)
		print(rig.name, " screen coverage ", snappedf(area * 100, .1), "%")
		assert(area > .01 and area < .12)
		var mat := part.material_override as ShaderMaterial
		assert(is_zero_approx(mat.get_shader_parameter("charge")))
		game.parry_active_timer = .14
		game._animate_weapon_3d(0, Vector2.ZERO, false)
		var full: float = mat.get_shader_parameter("charge")
		assert(full > .5)
		game.settings.reduced_effects = true
		game._animate_weapon_3d(0, Vector2.ZERO, false)
		assert(mat.get_shader_parameter("charge") < full)
		game.settings.reduced_effects = false
		game.parry_active_timer = 0
		game.weapon_sway = Vector2(.05, .04)
		game._animate_weapon_3d(0, Vector2.ZERO, false)
		var normal: Vector3 = game.weapon_holder.position
		game.settings.reduced_motion = true
		game._animate_weapon_3d(0, Vector2.ZERO, false)
		var reduced: Vector3 = game.weapon_holder.position
		game.settings.reduced_motion = false
		game.weapon_sway = Vector2.ZERO
		game._animate_weapon_3d(0, Vector2.ZERO, false)
		var rest: Vector3 = game.weapon_holder.position
		assert(reduced.distance_to(rest) < normal.distance_to(rest))
	game.free()
	quit()


# Rasterize the silhouette at 16:9 without depending on a rendering device.
func _coverage(game) -> float:
	var mask := PackedByteArray()
	mask.resize(WIDTH * HEIGHT)
	var focal := HEIGHT * .5 / tan(deg_to_rad(game.camera.fov) * .5)
	var parts: Array = game.weapon_rig.find_children("*", "MeshInstance3D", true, false)
	assert(parts.size() <= 4)
	for part: MeshInstance3D in parts:
		assert(part.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
		var view := part.transform
		var parent := part.get_parent()
		while parent != game.camera:
			view = parent.transform * view
			parent = parent.get_parent()
		var points := PackedVector2Array()
		for v: Vector3 in part.mesh.get_faces():
			var p := view * v
			assert(p.is_finite() and p.z < 0)
			points.append(Vector2(WIDTH, HEIGHT) * .5 + Vector2(p.x, -p.y) * focal / -p.z)
		for i in range(0, points.size(), 3):
			var a := points[i]
			var b := points[i + 1]
			var c := points[i + 2]
			var low := a.min(b).min(c).floor().max(Vector2.ZERO)
			var high := a.max(b).max(c).ceil().min(Vector2(WIDTH, HEIGHT))
			for y in range(int(low.y), int(high.y)):
				for x in range(int(low.x), int(high.x)):
					if Geometry2D.point_is_inside_triangle(Vector2(x + .5, y + .5), a, b, c):
						assert(x > WIDTH / 2 or y > HEIGHT / 2)
						assert(abs(x - WIDTH / 2) > 8 or abs(y - HEIGHT / 2) > 6)
						mask[y * WIDTH + x] = 1
	return float(mask.count(1)) / mask.size()
