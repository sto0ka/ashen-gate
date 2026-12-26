extends RefCounted
const L = preload("res://scripts/level_builder.gd")


static func sign(root: Node3D, pos: Vector3, words: String) -> Label3D:
	var label := Label3D.new()
	label.position = pos
	label.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	label.text = words
	label.modulate = Color("ffda99")
	label.font_size = 42
	label.outline_size = 8
	label.pixel_size = .006
	root.add_child(label)
	return label


static func build(game, root: Node3D, q: Dictionary) -> void:
	var m: Dictionary = game.mats
	game.world_env.fog_light_color = Color("47355e")
	game.world_env.fog_density = .014
	var sea := ShaderMaterial.new()
	sea.shader = preload("res://shaders/hollow_sea.gdshader")
	q.sea = sea
	L.box(root, "sky_sea", Vector3(0, 32, -10), Vector3(340, .3, 340), sea, false)
	var lights: Array[Transform3D] = []
	var ledges: Array[Transform3D] = []
	var houses_dark: Array[Transform3D] = []
	var houses_stone: Array[Transform3D] = []
	var roofs: Array[Transform3D] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 3011
	for i in 58:
		var a := TAU * i / 58
		var r := rng.randf_range(32, 72)
		var x := cos(a) * r
		var z := sin(a) * r - 8
		var h := rng.randf_range(6, 18)
		var w := rng.randf_range(4, 8)
		var hxf := Transform3D(Basis.from_scale(Vector3(w, h, w)), Vector3(x, 32 - h * .5, z))
		if i % 2:
			houses_dark.append(hxf)
		else:
			houses_stone.append(hxf)
		roofs.append(
			Transform3D(
				Basis(Vector3.UP, PI / 4).scaled(Vector3(w * .79, w * .8, w * .79)),
				Vector3(x, 32 - h - w * .38, z)
			)
		)
		for row in range(1, int(h / 3) + 1):
			var y := 33.3 - row * 3
			ledges.append(
				Transform3D(Basis.from_scale(Vector3(w + .35, .21, w + .35)), Vector3(x, y + 1.2, z))
			)
			for side in [-1, 1]:
				for k in [-1, 1]:
					if rng.randf() > .4:
						lights.append(
							Transform3D(
								Basis.from_scale(Vector3(.63, 1.3, .1)),
								Vector3(x + k * w * .22, y, z + side * w * .5)
							)
						)
					if rng.randf() > .4:
						lights.append(
							Transform3D(
								Basis.from_scale(Vector3(.1, 1.3, .63)),
								Vector3(x + side * w * .5, y, z + k * w * .22)
							)
						)
	L.instances(root, "hanging_houses_dark", BoxMesh.new(), m.dark, houses_dark)
	L.instances(root, "hanging_houses_stone", BoxMesh.new(), m.stone, houses_stone)
	var slate_cone := CylinderMesh.new()
	slate_cone.bottom_radius = .035
	slate_cone.top_radius = 1.0
	slate_cone.height = 1.0
	slate_cone.radial_segments = 4
	slate_cone.rings = 1
	L.instances(root, "hanging_slates", slate_cone, m.basalt, roofs)
	var win_glass := ShaderMaterial.new()
	win_glass.shader = preload("res://shaders/lit_window.gdshader")
	win_glass.set_shader_parameter("glow", Color("ff9e4a"))
	win_glass.set_shader_parameter("strength", 1.45)
	win_glass.set_shader_parameter("leaded", true)
	L.instances(root, "glowing_windows", BoxMesh.new(), win_glass, lights)
	L.instances(root, "cornices", BoxMesh.new(), m.timber, ledges)
	q.glow = Node3D.new()
	root.add_child(q.glow)
	for x in [-12, 12]:
		for z in [-12, 12]:
			var p := Vector3(x, 0, z)
			L.cylinder(root, "mooring", p + Vector3.UP * 3, .71, 6, m.stone, true, 8)
			L.cylinder(root, "band", p + Vector3.UP * 5.8, .94, .41, m.brass)
			L.cylinder(q.glow, "lantern", p + Vector3.UP * 6.6, .6, 1.2, m.ember)
			L.cone(root, "hood", p + Vector3.UP * 7.75, 1.3, .05, 1.4, m.dark, 8)
			L.cylinder(root, "chain", p + Vector3.UP * 20, .075, 24, m.iron)
			game._light(p + Vector3.UP * 4.2, Color("ffb067"), 5, 13).reparent(q.glow, false)
	for side in [-1, 1]:
		for i in 5:
			var pos := Vector3(side * (3.6 + sin(i * 1.8) * .67), 0, 29.5 - 3 * i)
			L.cylinder(root, "pile", pos + Vector3.DOWN, .32, 4, m.timber, true)
			L.cylinder(root, "wick", pos + Vector3.UP * 1.18, .2, .45, m.ember)
			L.cylinder(root, "cap", pos + Vector3.UP * 1.45, .33, .12, m.brass)
			if i % 2 == 0:
				game._light(pos + Vector3.UP * 1.6, Color("ffab54"), 2, 6)
		for x in [-6, 6]:
			L.box(root, "quay_cover", Vector3(x, .64, side * 9), Vector3(3.1, 1.28, .86), m.dark)
			L.box(root, "quay_coping", Vector3(x, 1.25, side * 9), Vector3(3.25, .16, 1), m.stone, false)
	# The answering kitchen faces the east wharf, above the Bell-Slip.
	L.box(root, "kitchen", Vector3(21, 24, 0), Vector3(5, 16, 6), m.stone, false)
	L.cone(root, "kitchen_roof", Vector3(21, 14.6, 0), .03, 4.45, 3, m.basalt, 4).rotation.y = PI / 4
	q.window = L.box(root, "kitchen_window", Vector3(18.48, 18.2, 0), Vector3(.13, 2.5, 1.8), win_glass, false)
	q.window.visible = "home_light" in game.story_flags
	for y in [16.2, 19.8, 23.4, 27]:
		L.box(root, "sill", Vector3(21, y, 0), Vector3(5.6, .3, 6.6), m.timber, false)
	L.box(root, "mullion", Vector3(18.3, 18.2, 0), Vector3(.23, 2.6, .15), m.timber, false)
	L.box(root, "lintel", Vector3(18.3, 18.2, 0), Vector3(.23, .16, 2), m.timber, false)
	# A stationary cast bronze crown bell marks true north during a tide.
	var north_bell := MeshInstance3D.new()
	north_bell.name = "north_bell"
	north_bell.mesh = L.Bells.mesh(3.35, 5.1, true)
	north_bell.material_override = m.brass
	north_bell.position = Vector3(0, 12.15, -18.5)
	north_bell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(north_bell)
	L.cylinder(root, "bell_chain", Vector3(0, 23.4, -18.5), .22, 17.6, m.iron)
	var rim_vis := MeshInstance3D.new()
	rim_vis.name = "bell_rim"
	var rim_torus := TorusMesh.new()
	rim_torus.inner_radius = 3.22
	rim_torus.outer_radius = 3.44
	rim_torus.rings = 28
	rim_torus.ring_segments = 10
	rim_vis.mesh = rim_torus
	rim_vis.material_override = m.mana
	rim_vis.position = Vector3(0, 9.72, -18.5)
	rim_vis.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(rim_vis)
	q.beacon = rim_vis
	for side in [-1, 1]:
		L.hanging_chain(root, Vector3(side * 12, 10, -18.5), Vector3(side * 1.8, 12, -18.5), .24, m.iron)
		L.cylinder(root, "bell_stay", Vector3(side * 12, 9, -18.5), .4, 4, m.brass)
	game._light(Vector3(0, 8.9, -16), Color("7cdcff"), 8, 17)
	game._light(Vector3(0, 4, 6), Color("57ccff"), 4, 14)
