extends RefCounted

const L = preload("res://scripts/level_builder.gd")


static func build(game, root: Node3D, st: Dictionary, r: Dictionary, coil: Vector3):
	var m: Dictionary = game.mats
	var post := coil + Vector3(-.5, 0, -.98)
	L.cylinder(root, "standard", post + Vector3.UP * 1.17, .11, 2.34, m.iron, true)
	L.cylinder(root, "foot", post + Vector3.UP * .23, .2, .46, m.copper)
	L.cylinder(root, "collar", post + Vector3.UP * 2.12, .17, .18, m.brass)
	L.cylinder(root, "sill", post + Vector3.UP * 2.3, .44, .12, m.iron)
	var centre := post + Vector3.UP * 2.75
	r.pane = L.cylinder(root, "landing_glass", centre, .36, .8, r.amber, false, 18).get_child(0)
	L.cone(root, "hood", post + Vector3.UP * 3.29, .55, .14, .3, m.copper)
	L.cylinder(root, "finial", post + Vector3.UP * 3.47, .09, .17, m.brass)
	r.landing = game._light(centre, Color("ffb85c"), 8, 8)
	sync(game, st, r)


static func sync(game, st: Dictionary, r: Dictionary):
	r.landing.visible = not st.coil_done
	r.pane.material_override = r.amber if r.landing.visible else game.mats.iron
