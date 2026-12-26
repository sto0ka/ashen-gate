extends RefCounted
## The road doubles as a live readout of the final transmission.
const L = preload("res://scripts/level_builder.gd")
const Terrain = preload("res://scripts/chapters/reach_terrain.gd")


static func _cloak(parent: Node3D, pos: Vector3, bottom: float, top: float, h: float, mat: Material):
	var shape := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.radial_segments = 10
	mesh.rings = 0
	mesh.height = h
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	shape.mesh = mesh
	shape.material_override = mat
	parent.add_child(shape)
	shape.position = pos
	shape.scale.z = .79


static func _walker(game, root: Node3D, r: Dictionary, index: int) -> Dictionary:
	var m: Dictionary = game.mats
	var person := Node3D.new()
	root.add_child(person)
	var cloth := StandardMaterial3D.new()
	cloth.albedo_color = Color(["88442a", "43494b", "786440", "33524e", "5f3527", "535246"][index])
	var upper := Node3D.new()
	person.add_child(upper)
	_cloak(upper, Vector3.UP * .84, .345, .205, .74, cloth)
	_cloak(upper, Vector3.UP * 1.27, .345, .154, .36, cloth)
	_cloak(upper, Vector3.UP * 1.54, .209, .131, .34, cloth)
	_cloak(upper, Vector3.UP * 1.72, .137, .025, .083, cloth)
	_cloak(upper, Vector3(0, 1.556, .083), .123, .111, .224, m.basalt)
	_cloak(upper, Vector3.UP * 1.08, .258, .252, .085, m.iron)
	L.box(upper, "pack", Vector3(0, 1.17, -.24), Vector3(.46, .5, .21), m.timber, false)
	L.cylinder(upper, "roll", Vector3(0, 1.44, -.24), .113, .58, cloth).rotation.z = PI * .5
	var legs := []
	for side in [-1, 1]:
		var leg := Node3D.new()
		person.add_child(leg)
		leg.position = Vector3(side * .115, .66, 0)
		legs.append(leg)
		L.cylinder(leg, "boot", Vector3(0, -.33, 0), .084, .58, m.iron)
		L.box(leg, "toe", Vector3(0, -.596, .046), Vector3(.166, .129, .26), m.iron, false)
		Terrain.beam(upper, Vector3(.21 * side, 1.34, 0), Vector3(.325 * side, .964, .079), .085, cloth)
		Terrain.beam(upper, Vector3(.325 * side, .964, .079), Vector3(.398 * side, .88, .21), .072, m.timber)
	var lamp := Node3D.new()
	lamp.name = "hand_lamp"
	upper.add_child(lamp)
	lamp.position = Vector3(.3, .9, .16)
	L.cylinder(lamp, "bail", Vector3.DOWN * .102, .017, .22, m.brass)
	L.cylinder(lamp, "lamp", Vector3.DOWN * .265, .074, .17, r.amber)
	for y in [.18, .36]:
		L.cylinder(lamp, "hood", Vector3.DOWN * y, .098, .036, m.iron)
	if index % 2 == 0:
		var light: OmniLight3D = game._light(Vector3.ZERO, Color("ffb146"), 1.4, 3.5)
		light.reparent(lamp, false)
		light.position = Vector3.DOWN * .25
	preload("res://scripts/cast.gd").swap(person, ["refugee_a", "refugee_b", "refugee_c", "traveller_child", "idris", "traveller_a"][index], 1.76, ["hand_lamp"])
	var small := index in [3, 4]
	person.scale = Vector3.ONE * (.71 if small else 1. - .03 * (index % 3))
	return {"person": person, "legs": legs, "upper": upper, "lamp": lamp}


static func step(game, st: Dictionary, r: Dictionary, dt: float):
	if not st.station_done:
		return
	var public_road: bool = st.station_choice == "open"
	if not r.has("walkers"):
		r.walkers = []
		for i in 6 if public_road else 2:
			r.walkers.append(_walker(game, game.level_root, r, i))
		for lamp in r.lamps:
			lamp.visible = public_road
	st.road_time = minf(52, float(st.get("road_time", 0)) + dt)
	for i in r.walkers.size():
		var w: Dictionary = r.walkers[i]
		var t := maxf(0, st.road_time - i * 1.76)
		var end := Vector3(1.7 + i % 3 * 1.2, 0, 42. - (i / 3) * 1.65)
		# West of the road's fold and the shelter, then turn toward the fire.
		var walk := minf(1., t / 36.)
		var p := Vector3(-2. + .46 * sin(i), 0, -32 + 68 * walk)
		var turn := clampf((t - 36.) / 5., 0, 1)
		p = p.lerp(end, turn)
		w.person.visible = t > 0.
		w.person.position = p
		w.person.rotation.y = (
			lerpf(turn * .69, -1.8, maxf(0., (turn - .85) / .15)) if turn > .85 else turn * .69
		)
		var gait := sin(t * 6.3) * (.0 if turn >= 1 else .46)
		w.legs[0].rotation.x = gait
		w.legs[1].rotation.x = -gait
		w.upper.position.y = absf(gait) * .079
		w.lamp.rotation.x = gait * .71
	if (
		not st.get("road_heard", false)
		and r.walkers[0].person.visible
		and game.player.position.distance_to(r.walkers[0].person.position) < 7
	):
		st.road_heard = true
		game.narrative.say(
			"WENNA CROFT" if public_road else "A WALKER",
			(
				"The little ones didn’t believe in the city. Show them the lights again."
				if public_road
				else "There was another lamp out there. When I knocked, it didn’t know how to answer."
			),
			5,
			Color("ffd499")
		)
