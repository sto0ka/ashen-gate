extends RefCounted

## Chapter I's own finish: the Bell Keep's front, lit houses, the Drowned Mother, the
## gatehouse gate, burial shelves in the ossuary, and lamps on the causeway.
## Nothing here collides or is read by the rules.
const L = preload("res://scripts/level_builder.gd")
const Fittings = preload("res://scripts/fittings.gd")
const Windows = preload("res://scripts/windows.gd")
const FRONT := -42.0


static func build(game, root: Node3D) -> void:
	var m: Dictionary = game.mats
	var holder := Node3D.new()
	holder.name = "court_dressing"
	root.add_child(holder)
	Windows.dress(root, m.ember)
	_keep(game, root, holder, m)
	_causeway_lamps(root, holder, m)
	_gate(root, m)
	_mother(root, m)
	_cage(root, m)
	_loculi(game, root, holder, m)


# --- The Bell Keep ----------------------------------------------------------------

static func _keep(game, root: Node3D, holder: Node3D, m: Dictionary) -> void:
	var out := Fittings.new()
	for side: float in [-1.0, 1.0]:
		# Stepped buttresses, each stage set back under a sloped weathering.
		for x: float in [5.75, 10.4]:
			var low := -.4
			for stage: Array in [[8.2, .95, .95], [15.6, .82, .66], [21.4, .68, .38]]:
				var top: float = stage[0]
				var deep: float = stage[2]
				out.box("stone", Vector3(side * x, (low + top) * .5, FRONT + deep * .5), Vector3(stage[1], top - low, deep))
				out.box("stone", Vector3(side * x, top + .06, FRONT + deep * .42), Vector3(stage[1] + .14, .16, deep + .12), Basis(Vector3.RIGHT, .5))
				low = top
			out.rod("stone", Vector3(side * x, 21.5, FRONT + .25), Vector3(side * x, 24.6, FRONT + .25), .42, 4, Color.WHITE, .03)
		# Moulded courses between the buttresses.
		for y: float in [10.55, 17.0, 21.75]:
			var near := .2 if y > 16.0 else 2.75
			var from := side * near
			var to := side * 11.9
			out.box("stone", Vector3((from + to) * .5, y, FRONT + .14), Vector3(absf(to - from), .3, .34))
			out.box("stone", Vector3((from + to) * .5, y - .22, FRONT + .06), Vector3(absf(to - from), .16, .16))
		# Rolls up the outer towers, and bands round them.
		for x: float in [11.75, 13.45]:
			out.rod("stone", Vector3(side * x, -.4, -41.55), Vector3(side * x, 23.6, -41.55), .17, 8)
		for y: float in [7.0, 14.0, 20.0, 23.8]:
			out.box("stone", Vector3(side * 12.6, y, -44.0), Vector3(2.1, .32, 5.1))
		# The gable over the door, stepped with crockets, holds the king's name.
		var foot := Vector3(side * 4.15, 7.65, FRONT + .28)
		var peak := Vector3(0, 11.75, FRONT + .28)
		var middle := (foot + peak) * .5
		var way := foot.direction_to(peak)
		var turn := Basis(way, Vector3.BACK.cross(way), Vector3.BACK)
		out.box("stone", middle, Vector3(foot.distance_to(peak) + .3, .42, .5), turn)
		out.box("stone", middle + turn.y * side * .28, Vector3(foot.distance_to(peak) + .5, .14, .62), turn)
		for i in 5:
			var at := foot.lerp(peak, (i + .7) / 5.6) + turn.y * side * .3
			at.y += .1
			out.rod("stone", at, at + Vector3(side * .1, .34, 0), .13, 6, Color.WHITE, .05)
		# Door shafts with caps, in front of the plain jambs.
		for i in 3:
			var x := side * (3.62 + i * .3)
			var z := -41.75 + i * -.06
			out.rod("stone", Vector3(x, 0, z), Vector3(x, 6.6, z), .11, 8)
			out.rod("stone", Vector3(x, 6.6, z), Vector3(x, 6.95, z), .11, 8, Color.WHITE, .19)
			out.rod("stone", Vector3(x, 0, z), Vector3(x, .4, z), .2, 8, Color.WHITE, .13)
		# Canopies over the saints.
		for y: float in [5.0, 12.0]:
			for lean: float in [-1.0, 1.0]:
				var brace := Basis(Vector3.BACK, lean * -.78)
				out.box("stone", Vector3(side * 7.5 + lean * .38, y + 3.05, FRONT + .42), Vector3(1.2, .16, .8), brace)
			out.rod("stone", Vector3(side * 7.5, y + 3.4, FRONT + .42), Vector3(side * 7.5, y + 4.3, FRONT + .42), .12, 6, Color.WHITE, .02)
			out.box("stone", Vector3(side * 7.5, y - .16, FRONT + .42), Vector3(1.5, .24, .9))
	# A stone ring round the rose, and the finial where the gables meet.
	for i in 40:
		var a := TAU * i / 40.0
		var way := Vector3(cos(a), sin(a), 0)
		out.box("stone", Vector3(0, 14.2, FRONT + .22) + way * 2.28, Vector3(.4, .37, .5 if i % 2 else .42), Basis(Vector3.BACK, a))
	out.rod("stone", Vector3(0, 11.8, FRONT + .28), Vector3(0, 12.0, FRONT + .28), .26, 6, Color.WHITE, .1)
	out.build(holder, m, "keep_front")
	var rose := root.find_child("keep_rose_glass", true, false) as Node3D
	if rose:
		var tracery := ShaderMaterial.new()
		tracery.shader = preload("res://shaders/rose_window.gdshader")
		_look(rose).material_override = tracery
	_lancets(holder, m)
	var stone := _shade(m.stone, "aeb4b6")
	for side: float in [-1.0, 1.0]:
		for y: float in [5.0, 12.0]:
			var figure := robed(1.95 / 2.64)
			figure.name = "keep_saint_figure"
			figure.material_override = stone
			figure.position = Vector3(side * 7.5, y - .03, FRONT + .3)
			figure.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			holder.add_child(figure)
	# Moonlight off the water, so the front has form.
	var fill := OmniLight3D.new()
	fill.name = "keep_front_fill"
	fill.position = Vector3(-6.5, 11.0, -33.5)
	fill.light_color = Color("8fa3d8")
	fill.light_energy = 2.6
	fill.light_specular = .3
	fill.omni_range = 19.0
	fill.omni_attenuation = .7
	fill.light_volumetric_fog_energy = 0.0
	holder.add_child(fill)


static func _lancets(holder: Node3D, m: Dictionary) -> void:
	var out := Fittings.new()
	var places: Array[Vector3] = []
	for x: float in [-1.5, 0.0, 1.5]:
		places.append(Vector3(x, 19.1 if x else 19.5, FRONT))
	for side: float in [-1.0, 1.0]:
		for x: float in [7.0, 8.9]:
			places.append(Vector3(side * x, 19.1, FRONT))
	var glass := ShaderMaterial.new()
	glass.shader = preload("res://shaders/lit_window.gdshader")
	glass.set_shader_parameter("glow", Color("7d63e8"))
	glass.set_shader_parameter("strength", .8)
	glass.set_shader_parameter("leaded", true)
	var pane := BoxMesh.new()
	pane.size = Vector3(.72, 2.6, .06)
	var tip := PrismMesh.new()
	tip.size = Vector3(.72, .7, .05)
	for at in places:
		for part: Array in [[pane, 0.0], [tip, 1.65]]:
			var visual := MeshInstance3D.new()
			visual.name = "keep_lancet"
			visual.mesh = part[0]
			visual.material_override = glass if part[0] == pane else m.dark
			visual.position = at + Vector3(0, part[1], .05)
			visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			holder.add_child(visual)
		for lean: float in [-1.0, 1.0]:
			out.box("stone", at + Vector3(lean * .44, 0, .12), Vector3(.17, 2.7, .3))
			out.box("stone", at + Vector3(lean * .24, 1.72, .12), Vector3(.17, 1.0, .3), Basis(Vector3.BACK, lean * .47))
		out.box("stone", at + Vector3(0, -1.4, .16), Vector3(1.15, .18, .42))
	out.build(holder, m, "keep_lancets")


static func _causeway_lamps(root: Node3D, holder: Node3D, m: Dictionary) -> void:
	var out := Fittings.new()
	for side: float in [-1.0, 1.0]:
		for z: float in [-26.0, -36.0]:
			var at := Vector3(side * 5.45, 2.75, z)
			for i in 6:
				var way := Basis(Vector3.UP, TAU * i / 6.0) * Vector3.RIGHT * .2
				out.rod("iron", at + way * .8 - Vector3.UP * .24, at + way + Vector3.UP * .2, .014, 4)
			out.rod("iron", at - Vector3.UP * .3, at - Vector3.UP * .22, .12, 8, Color.WHITE, .19)
			out.rod("iron", at + Vector3.UP * .2, at + Vector3.UP * .44, .27, 8, Color.WHITE, .04)
			out.rod("brass", at + Vector3.UP * .44, at + Vector3.UP * .54, .04, 6, Color.WHITE, .015)
			# A scrolled bracket ties the post into the parapet.
			out.rod("iron", Vector3(at.x, 1.25, z - .3), Vector3(at.x, 1.95, z), .025, 5)
			out.rod("iron", Vector3(at.x, 1.25, z + .3), Vector3(at.x, 1.95, z), .025, 5)
	out.build(holder, m, "causeway_lamps")


# --- Gatehouse --------------------------------------------------------------------

## Oak planks between iron straps, on both faces. It rides on the gate, so it lifts with it.
static func _gate(root: Node3D, m: Dictionary) -> void:
	var gate := root.find_child("gatehouse_bar", true, false) as Node3D
	if not gate:
		return
	var out := Fittings.new()
	for face: float in [-1.0, 1.0]:
		for i in 14:
			var x := -3.08 + i * .474
			if absf(fmod(absf(x), 2.8)) < .001:
				continue
			out.box("timber", Vector3(x, 0, face * .145), Vector3(.45, 3.62, .04 + .012 * (i % 3)))
		for y: float in [-1.45, -.35, .75, 1.6]:
			out.box("iron", Vector3(0, y, face * .185), Vector3(6.5, .17, .05))
			for i in 14:
				out.rivet("iron", Vector3(-3.08 + i * .474, y, face * .21), Vector3(0, 0, face), .045)
	out.build(gate, m, "gate_planks", true)


# --- West cistern -----------------------------------------------------------------

static func _mother(root: Node3D, m: Dictionary) -> void:
	var mother := root.find_child("shrine_drowned_mother", true, false) as Node3D
	if not mother:
		return
	for part in mother.get_children():
		var look := _look(part)
		if look and look.material_override == m.mana:
			(part as Node3D).position = Vector3(signf(part.position.x) * .05, 2.21, .578)
			part.scale = Vector3(.5, .9, .5)
		elif look:
			look.visible = false
	var figure := robed(1.0)
	figure.name = "mother_figure"
	figure.material_override = m.stone
	mother.add_child(figure)


## A hooded figure bowed over a bowl held in both hands, 2.64 m tall at scale 1, facing +z.
static func robed(scale: float) -> MeshInstance3D:
	var out := SurfaceTool.new()
	out.begin(Mesh.PRIMITIVE_TRIANGLES)
	out.set_smooth_group(0)
	# Middle, half width, half depth, depth of the folds.
	_tube(out, [
		[Vector3(0, 0, 0), .95, .87, .10], [Vector3(0, .10, 0), .89, .81, .10], [Vector3(0, .5, 0), .68, .61, .085],
		[Vector3(0, 1.0, .02), .52, .44, .06], [Vector3(0, 1.4, .06), .45, .36, .04], [Vector3(0, 1.75, .12), .50, .33, .01],
		[Vector3(0, 1.93, .17), .46, .29, .0], [Vector3(0, 2.06, .22), .30, .23, .0], [Vector3(0, 2.2, .27), .16, .16, .0],
	], 72, 13)
	# The veil falls from the crown over both shoulders.
	_tube(out, [
		[Vector3(0, 1.36, -.02), .30, .20, .0], [Vector3(0, 1.30, -.08), .50, .33, .06], [Vector3(0, 1.55, -.05), .52, .33, .05], [Vector3(0, 1.8, .02), .52, .32, .03], [Vector3(0, 2.0, .10), .41, .30, .008],
		[Vector3(0, 2.2, .20), .30, .27, .0], [Vector3(0, 2.42, .27), .265, .27, .0], [Vector3(0, 2.56, .29), .20, .21, .0],
		[Vector3(0, 2.63, .29), .09, .10, .0], [Vector3(0, 2.64, .29), .001, .001, .0],
	], 54, 11)
	# Face, a little out of the hood.
	_tube(out, [
		[Vector3(0, 2.07, .47), .001, .001, .0], [Vector3(0, 2.10, .48), .07, .06, .0], [Vector3(0, 2.18, .47), .115, .10, .0],
		[Vector3(0, 2.29, .45), .14, .13, .0], [Vector3(0, 2.40, .42), .13, .12, .0], [Vector3(0, 2.47, .40), .001, .001, .0],
	], 16, 0)
	_tube(out, [[Vector3(0, 2.33, .57), .012, .012, .0], [Vector3(0, 2.23, .605), .026, .022, .0], [Vector3(0, 2.215, .58), .001, .001, .0]], 8, 0)
	# The edge of the hood stands round the face.
	_arm(out, [Vector3(-.10, 2.02, .47), Vector3(-.185, 2.14, .46), Vector3(-.205, 2.30, .44), Vector3(-.13, 2.46, .42), Vector3(0, 2.52, .41), Vector3(.13, 2.46, .42), Vector3(.205, 2.30, .44), Vector3(.185, 2.14, .46), Vector3(.10, 2.02, .47)], [.03, .045, .05, .05, .05, .05, .05, .045, .03], 8)
	for side: float in [-1.0, 1.0]:
		# Wide sleeves, bent at the elbow, and the hands under the bowl.
		_arm(out, [Vector3(side * .40, 1.80, .12), Vector3(side * .50, 1.52, .26), Vector3(side * .44, 1.33, .50), Vector3(side * .22, 1.36, .78)], [.13, .15, .155, .17])
		_arm(out, [Vector3(side * .23, 1.37, .74), Vector3(side * .13, 1.39, .92), Vector3(side * .03, 1.41, .98)], [.065, .06, .035])
	_tube(out, [
		[Vector3(0, 1.41, .93), .06, .06, .0], [Vector3(0, 1.45, .93), .17, .17, .0], [Vector3(0, 1.54, .93), .235, .235, .0],
		[Vector3(0, 1.55, .93), .21, .21, .0], [Vector3(0, 1.49, .93), .12, .12, .0], [Vector3(0, 1.48, .93), .001, .001, .0],
	], 20, 0)
	out.index()
	out.generate_normals()
	var figure := MeshInstance3D.new()
	figure.mesh = out.commit()
	figure.scale = Vector3.ONE * scale
	return figure


static func _tube(out: SurfaceTool, rings: Array, sides: int, folds: int) -> void:
	var at := func(ring: Array, i: int) -> Vector3:
		var a := TAU * (i % sides) / sides
		var fold: float = 1.0 + ring[3] * (sin(a * folds) + .5 * sin(a * folds * .5 + 1.0)) if folds else 1.0
		return ring[0] + Vector3(cos(a) * ring[1], 0, sin(a) * ring[2]) * fold
	for r in rings.size() - 1:
		for i in sides:
			var a: Vector3 = at.call(rings[r], i)
			var b: Vector3 = at.call(rings[r], i + 1)
			var c: Vector3 = at.call(rings[r + 1], i)
			var d: Vector3 = at.call(rings[r + 1], i + 1)
			for v: Vector3 in [a, b, c, b, d, c]:
				out.add_vertex(v)


static func _arm(out: SurfaceTool, points: Array, thick: Array, sides := 12) -> void:
	var rings := []
	for i in points.size():
		var way: Vector3 = (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]).normalized()
		var u := way.cross(Vector3.UP).normalized()
		var v := way.cross(u)
		var ring: Array[Vector3] = []
		for k in sides:
			ring.append(points[i] + (u * cos(TAU * k / sides) + v * sin(TAU * k / sides)) * thick[i])
		rings.append(ring)
	for r in rings.size() - 1:
		for k in sides:
			var n := (k + 1) % sides
			for p: Vector3 in [rings[r][k], rings[r + 1][k], rings[r][n], rings[r][n], rings[r + 1][k], rings[r + 1][n]]:
				out.add_vertex(p)
	for k in range(1, sides - 1):
		for p: Vector3 in [rings[-1][0], rings[-1][k + 1], rings[-1][k]]:
			out.add_vertex(p)


# --- Court of Seals ---------------------------------------------------------------

## The hanging counterweight becomes a cage of iron pigs on a hemp cable.
static func _cage(root: Node3D, m: Dictionary) -> void:
	var cage := root.find_child("suspended_cage", true, false) as Node3D
	if not cage:
		return
	_look(cage).visible = false
	var out := Fittings.new()
	for y: float in [-.56, .56]:
		for side: float in [-1.0, 1.0]:
			out.box("iron", Vector3(0, y, side * .65), Vector3(1.4, .1, .1))
			out.box("iron", Vector3(side * .65, y, 0), Vector3(.1, .1, 1.4))
	out.box("iron", Vector3(0, -.57, 0), Vector3(1.3, .06, 1.3))
	for i in 7:
		var a := -.6 + i * .2
		for side: float in [-1.0, 1.0]:
			out.rod("iron", Vector3(a, -.56, side * .65), Vector3(a, .56, side * .65), .028, 5)
			out.rod("iron", Vector3(side * .65, -.56, a), Vector3(side * .65, .56, a), .028, 5)
	for i in 5:
		out.box("dark", Vector3(-.4 + (i % 3) * .4, -.38 + .3 * (i / 3), .1 if i < 3 else -.1), Vector3(.34, .28, .95))
	for x: float in [-.6, .6]:
		for z: float in [-.6, .6]:
			out.rod("iron", Vector3(x, .56, z), Vector3(0, 1.05, 0), .035, 5)
	out.build(cage, m, "cage", true)
	var cable := root.find_child("cage_rope", true, false) as Node3D
	if cable:
		var hemp := StandardMaterial3D.new()
		hemp.albedo_color = Color("c2954f")
		hemp.roughness = .95
		_look(cable).visible = false
		var rope := Fittings.new()
		# Three strands laid round each other, thick enough to aim at.
		for strand in 3:
			for i in 16:
				var from := Basis(Vector3.UP, TAU * (strand / 3.0 + i / 8.0)) * Vector3(.075, 0, 0) + Vector3.UP * (-1.45 + i * .172)
				var to := Basis(Vector3.UP, TAU * (strand / 3.0 + (i + 1) / 8.0)) * Vector3(.075, 0, 0) + Vector3.UP * (-1.45 + (i + 1) * .172)
				rope.rod("hemp", from, to, .085, 6)
		rope.build(cable, {"hemp": hemp}, "cage_cable")


# --- Ossuary ----------------------------------------------------------------------

## Burial shelves cut into the bare lengths of crypt wall. A shelf that would touch
## anything already standing there is left out.
static func _loculi(game, root: Node3D, holder: Node3D, m: Dictionary) -> void:
	var things := Fittings.things(root, AABB(Vector3(15, -1, -19), Vector3(16, 8, 40)), holder)
	var out := Fittings.new()
	var bone: Material = game._material(Color("a99a80"))
	var pit := StandardMaterial3D.new()
	pit.albedo_color = Color("0e0f13")
	pit.roughness = 1.0
	var skulls: Array[Transform3D] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 3011
	# Wall face, the way it looks, and its run.
	for wall: Array in [
		[Vector3(19.8, 0, -5.65), 0.0, 8.0], [Vector3(26.1, 0, 5.15), PI, 7.6], [Vector3(26.1, 0, 5.85), 0.0, 7.6], [Vector3(19.8, 0, -6.35), PI, 8.0],
		[Vector3(16.25, 0, 4.6), PI * .5, 5.0], [Vector3(16.25, 0, 12.6), PI * .5, 5.8], [Vector3(16.25, 0, -8.8), PI * .5, 5.4], [Vector3(16.25, 0, -15.9), PI * .5, 4.2],
		[Vector3(29.45, 0, -5.0), -PI * .5, 3.6], [Vector3(29.45, 0, -11.8), -PI * .5, 3.8], [Vector3(29.45, 0, 9.6), -PI * .5, 4.0], [Vector3(22.6, 0, 19.35), PI, 11.0],
	]:
		var turn := Basis(Vector3.UP, wall[1])
		var cells := floori(wall[2] / 1.16)
		for i in cells:
			for row in 3:
				var at: Vector3 = wall[0] + turn * Vector3((i - (cells - 1) * .5) * 1.16, 0, 0)
				at.y = .72 + row * .82
				if not Fittings.clear(things, at, turn, Vector3(-.5, -.3, .03), Vector3(.5, .36, .3)):
					continue
				out.box("pit", at + turn * Vector3(0, .02, .012), Vector3(.98, .56, .02), turn)
				out.box("stone", at + turn * Vector3(0, -.31, .09), Vector3(1.16, .1, .2), turn)
				out.box("stone", at + turn * Vector3(0, .33, .05), Vector3(1.16, .08, .12), turn)
				for side: float in [-1.0, 1.0]:
					out.box("stone", at + turn * Vector3(side * .54, .01, .05), Vector3(.1, .58, .12), turn)
				# Some hold skulls in a row, some long bones stacked by the ends, some are empty.
				var kind := rng.randi() % 5
				if kind < 2:
					for k in 3 + rng.randi() % 2:
						skulls.append(Transform3D((turn * Basis(Vector3.UP, rng.randf_range(-.5, .5))).scaled(Vector3.ONE * rng.randf_range(.9, 1.1)), at + turn * Vector3(-.32 + k * .22, -.16, .1)))
				elif kind < 4:
					for k in 8 + rng.randi() % 5:
						var end := at + turn * Vector3(-.4 + .115 * (k % 8) + .05 * (k / 8), -.215 + .085 * (k / 8), .13 + rng.randf_range(-.03, .02))
						out.rod("bone", end - turn.z * .12, end, .034, 6, Color.WHITE, .046)
	out.build(holder, {"pit": pit, "stone": m.stone, "bone": bone}, "crypt_shelves", false, 34.0)
	if skulls.is_empty():
		return
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = _skull(bone, pit)
	batch.instance_count = skulls.size()
	for i in skulls.size():
		batch.set_instance_transform(i, skulls[i])
	var row := MultiMeshInstance3D.new()
	row.name = "crypt_skulls"
	row.multimesh = batch
	row.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	row.visibility_range_end = 34.0
	holder.add_child(row)


## A skull 0.2 m high looking along +z: cranium, cheeks, jaw and dark sockets.
static func _skull(bone: Material, pit: Material) -> ArrayMesh:
	var out := SurfaceTool.new()
	out.begin(Mesh.PRIMITIVE_TRIANGLES)
	out.set_smooth_group(0)
	_tube(out, [
		[Vector3(0, -.06, .035), .045, .04, .0], [Vector3(0, -.03, .02), .062, .065, .0], [Vector3(0, .01, .0), .078, .088, .0],
		[Vector3(0, .05, -.005), .082, .098, .0], [Vector3(0, .09, -.01), .066, .08, .0], [Vector3(0, .115, -.01), .001, .001, .0],
	], 12, 0)
	out.index()
	out.generate_normals()
	out.set_material(bone)
	var mesh := out.commit()
	var dark := SurfaceTool.new()
	dark.begin(Mesh.PRIMITIVE_TRIANGLES)
	for x: float in [-.031, .031]:
		_arm(dark, [Vector3(x, .012, .06), Vector3(x, .012, .088)], [.024, .021], 7)
	_arm(dark, [Vector3(0, -.022, .06), Vector3(0, -.022, .083)], [.011, .009], 5)
	dark.generate_normals()
	dark.set_material(pit)
	dark.commit(mesh)
	return mesh


static func _look(part: Node) -> MeshInstance3D:
	if part is MeshInstance3D:
		return part
	for child in part.get_children():
		if child is MeshInstance3D:
			return child
	return null


static func _shade(source: StandardMaterial3D, tint: String) -> StandardMaterial3D:
	var mat: StandardMaterial3D = source.duplicate()
	mat.albedo_color = Color(tint)
	return mat
