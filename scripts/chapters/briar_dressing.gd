extends RefCounted

## Chapter XVII's own growth: thorned canes over every wall, climbers round the piers, cloth
## on the towers, headstones, and the swords of everyone who came here before. No collision.
const Fittings = preload("res://scripts/fittings.gd")
const Foliage = preload("res://scripts/foliage.gd")
const L = preload("res://scripts/level_builder.gd")

const BARK := Color("3b2a26")
const THORN := Color("8a6a4c")
const ROSE := Color("8c1f2a")

static var _made := {}


static func build(game, root: Node3D) -> void:
	var gm: Dictionary = game.mats
	_masonry(root, gm)
	var kit := gm.duplicate()
	kit.paint = Fittings.paint()
	kit.ashlar = gm.stone.duplicate()
	kit.ashlar.vertex_color_use_as_albedo = true
	_road(root, kit)
	_thickets(root)
	_climbers(root)
	_fallen(root, kit)


static func _masonry(root: Node3D, gm: Dictionary) -> void:
	var looks := {}
	for spec: Array in [["road", "9c857c"], ["keep", "93857a"], ["barrow", "868a96"], ["duel", "987d73"]]:
		var look: StandardMaterial3D = gm.dark.duplicate()
		look.albedo_color = Color(spec[1])
		looks[spec[0]] = look
	for visual: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if visual.material_override not in [gm.basalt, gm.dark] or not visual.mesh is BoxMesh:
			continue
		var size := (visual.mesh as BoxMesh).size
		if size.x * size.y * size.z < 1.2 or size.y < .6:
			continue
		var at := visual.global_position
		visual.material_override = looks.duel if at.z < -18.2 and absf(at.x) < 24.0 else looks.keep if at.x < -13.95 else looks.barrow if at.x > 13.95 else looks.road


static func _tone(out: SurfaceTool, tint: Color) -> void:
	out.set_color(tint)


## A thorn: three faces to a point.
static func _thorn(out: SurfaceTool, at: Vector3, way: Vector3, long: float) -> void:
	var u := way.cross(Vector3.UP if absf(way.y) < .9 else Vector3.RIGHT).normalized() * long * .2
	var v := way.cross(u).normalized() * long * .2
	var ring := [at + u, at - u * .5 + v * .87, at - u * .5 - v * .87]
	for i in 3:
		var a: Vector3 = ring[i]
		var b: Vector3 = ring[(i + 1) % 3]
		var away := (a + b) * .5 - at
		_face(out, a, b, at + way * long, away, THORN)


static func _face(out: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, away: Vector3, tint: Color) -> void:
	var normal := (c - a).cross(b - a).normalized()
	if normal.dot(away) < 0.0:
		normal = -normal
		var swap := b
		b = c
		c = swap
	for p: Vector3 in [a, b, c]:
		out.set_normal(normal)
		out.set_color(tint)
		out.add_vertex(p)


## Both sides of a small folded leaf.
static func _leaf(out: SurfaceTool, at: Vector3, way: Vector3, long: float, tint: Color) -> void:
	var side := way.cross(Vector3(.3, 1, .2)).normalized() * long * .3
	var tip := at + way * long
	var mid := at + way * long * .45
	var up := side.cross(way).normalized()
	for s: float in [-1.0, 1.0]:
		_face(out, at, mid + side * s + up * long * .12, tip, up, tint.darkened(.14 * (1.0 + s)))


## A wild rose, open: two rounds of petals and a pale heart.
static func _rose(out: SurfaceTool, at: Vector3, way: Vector3, wide: float, tint: Color) -> void:
	var u := way.cross(Vector3.UP if absf(way.y) < .9 else Vector3.RIGHT).normalized()
	var v := way.cross(u)
	for ring in 2:
		var reach := wide * (1.0 if ring == 0 else .6)
		for i in 5:
			var a := TAU * (i + ring * .5) / 5.0
			var arm := u * cos(a) + v * sin(a)
			var edge := arm.cross(way)
			var shade := tint.lightened(.12 * ring)
			_face(out, at, at + arm * reach * .7 + edge * reach * .42 + way * reach * (.2 + ring * .3), at + arm * reach + way * reach * (.3 + ring * .4), way, shade)
			_face(out, at, at + arm * reach * .7 - edge * reach * .42 + way * reach * (.2 + ring * .3), at + arm * reach + way * reach * (.3 + ring * .4), way, shade.darkened(.12))
	_thorn(out, at + way * wide * .1, way, wide * .4)


static func _dress_cane(out: SurfaceTool, rng: RandomNumberGenerator, line: Array[Vector3], radii: Array[float], every: float, leaves: int, roses: int) -> void:
	for i in line.size() - 1:
		var from := line[i]
		var to := line[i + 1]
		var along := from.direction_to(to)
		var gap := from.distance_to(to)
		var side := along.cross(Vector3.UP if absf(along.y) < .9 else Vector3.RIGHT).normalized()
		for k in maxi(1, int(gap / every)):
			var way := (side.rotated(along, rng.randf() * TAU) + along * -.35).normalized()
			_thorn(out, from.lerp(to, rng.randf()) + way * radii[i] * .8, way, rng.randf_range(.08, .15) + radii[i] * .5)
	for i in leaves:
		var k := rng.randi_range(1, line.size() - 2)
		var way := Vector3(rng.randf_range(-1, 1), rng.randf_range(-.2, .8), rng.randf_range(-1, 1)).normalized()
		var tint := Color("4a4a2a").lerp(Color("71402a"), rng.randf())
		_leaf(out, line[k].lerp(line[k + 1], rng.randf()), way, rng.randf_range(.14, .28), tint)
	for i in roses:
		var k := rng.randi_range(2, line.size() - 2)
		var way := Vector3(rng.randf_range(-.6, .6), rng.randf_range(.2, 1), rng.randf_range(.1, 1)).normalized()
		_rose(out, line[k] + way * radii[k], way, rng.randf_range(.11, .17), ROSE.lerp(Color("b8574a"), rng.randf() * .6))


## Canes that rise, arch and root again, about four metres long and up to two high.
static func cane(shape: int) -> ArrayMesh:
	var key := "cane%d" % shape
	if _made.has(key):
		return _made[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = 1700 + shape * 61
	var out := SurfaceTool.new()
	out.begin(Mesh.PRIMITIVE_TRIANGLES)
	for strand in 2:
		var line: Array[Vector3] = []
		var radii: Array[float] = []
		var long := rng.randf_range(2.6, 4.2)
		var high := rng.randf_range(1.1, 2.1) * (1.0 - strand * .16)
		var start := Vector3(rng.randf_range(-.6, .4), -.1, rng.randf_range(-.12, .12))
		var phase := rng.randf() * TAU
		for i in 10:
			var u := i / 9.0
			line.append(start + Vector3(u * long, sin(u * PI * rng.randf_range(.96, 1.0)) * high, sin(u * 5.0 + phase) * .2 + u * .15))
			radii.append(lerpf(.075, .022, u) * (1.0 - strand * .2))
		_tone(out, BARK)
		Foliage._tube(out, line, radii, 4)
		_dress_cane(out, rng, line, radii, .3, 12, 2 if strand == 0 else 1)
	_made[key] = out.commit()
	return _made[key]


## A climber round a pier one metre in radius and one metre tall.
static func climber(shape: int) -> ArrayMesh:
	var key := "climb%d" % shape
	if _made.has(key):
		return _made[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = 1777 + shape * 13
	var out := SurfaceTool.new()
	out.begin(Mesh.PRIMITIVE_TRIANGLES)
	for strand in 2:
		var line: Array[Vector3] = []
		var radii: Array[float] = []
		var phase := rng.randf() * TAU
		var turns := rng.randf_range(1.1, 1.9) * (1.0 if strand else -1.0)
		var steps := 26
		for i in steps + 1:
			var u := float(i) / steps
			var a := phase + u * turns * TAU
			line.append(Vector3(cos(a), 0, sin(a)) * (.84 + .05 * sin(u * 19.0)) + Vector3.UP * (u * (3.6 - strand * .9) - .06))
			radii.append(lerpf(.07, .02, u))
		_tone(out, BARK)
		Foliage._tube(out, line, radii, 5)
		_dress_cane(out, rng, line, radii, .3, 16, 3)
	_made[key] = out.commit()
	return _made[key]


static func bark() -> StandardMaterial3D:
	if not _made.has("bark"):
		_made.bark = Fittings.paint(.8)
		_made.bark.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _made.bark


static func _scatter(root: Node3D, label: String, mesh: Mesh, mat: Material, places: Array[Transform3D], far := 0.0) -> void:
	if places.is_empty():
		return
	# One batch per stretch of ground, so what is behind the player or far off is skipped.
	var plots := {}
	for place in places:
		var plot := Vector2i(floori(place.origin.x / 16.0), floori(place.origin.z / 16.0))
		if not plots.has(plot):
			var none: Array[Transform3D] = []
			plots[plot] = none
		plots[plot].append(place)
	for plot: Vector2i in plots:
		var batch := L.instances(root, label, mesh, mat, plots[plot])
		batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		batch.visibility_range_end = far


## Canes along the foot of a wall. `out` points away from the wall into the open.
static func _hedge(places: Dictionary, signs: Array[AABB], rng: RandomNumberGenerator, from: Vector3, to: Vector3, out: Vector3, step: float, size: Vector2) -> void:
	var along := from.direction_to(to)
	var gone := rng.randf() * step
	var long := from.distance_to(to)
	while gone < long - 2.0:
		var scale := rng.randf_range(size.x, size.y)
		var flip := 1.0 if rng.randf() < .5 else -1.0
		var at := from + along * (gone + (0.0 if flip > 0 else 3.0)) + out * rng.randf_range(.12, .4)
		var room := AABB(at, Vector3.ZERO).expand(at + along * flip * 3.4 * scale + Vector3.UP * 2.0 * scale).grow(.3)
		gone += step * rng.randf_range(.7, 1.4)
		var hidden := false
		for sign_box in signs:
			hidden = hidden or sign_box.intersects(room)
		if hidden:
			continue
		# Lean the arch back against the stone.
		var turn := Basis(along * flip, Vector3.UP, (along * flip).cross(Vector3.UP)) * Basis(Vector3.RIGHT, 0.0)
		places[rng.randi() % 4].append(Transform3D(turn.scaled_local(Vector3(1, rng.randf_range(.85, 1.35), .8) * scale), at))


static func _thickets(root: Node3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1790
	var signs: Array[AABB] = []
	for node: Node3D in root.find_children("*", "Label3D", true, false):
		signs.append((node.global_transform * (node as Label3D).get_aabb()).grow(.4))
	for zone: Area3D in root.find_children("*", "Area3D", true, false):
		signs.append(AABB(zone.global_position, Vector3.ZERO).grow(2.6))
	var areas := {"road": {}, "duel": {}, "keep": {}, "barrow": {}}
	for area: String in areas:
		for i in 4:
			var none: Array[Transform3D] = []
			areas[area][i] = none
	for side: float in [-1.0, 1.0]:
		var into := Vector3(-side, 0, 0)
		for span: Vector2 in [Vector2(-15.5, -4.6), Vector2(4.6, 8.0) if side < 0 else Vector2(4.6, 30.5), Vector2(36, 43)]:
			_hedge(areas.road, signs, rng, Vector3(side * 13.35, 0, span.x), Vector3(side * 13.35, 0, span.y), into, 2.1, Vector2(.9, 1.5))
		# More of it spills down from the top of the ramparts.
		for z: float in [-13.0, -8.5, 8.0, 14.0, 19.5, 26.0, 33.0, 38.5]:
			var turn := Basis(Vector3(0, 0, 1), Vector3.UP, into * -1.0)
			areas.road[rng.randi() % 4].append(Transform3D(turn.scaled_local(Vector3.ONE * rng.randf_range(.9, 1.3)), Vector3(side * 13.5, 4.0, z)))
		_hedge(areas.road, signs, rng, Vector3(side * 5.6, 0, -17.2), Vector3(side * 13, 0, -17.2), Vector3.BACK, 2.0, Vector2(1.0, 1.7))
		# The ring: walls first, then heaps in the corners.
		_hedge(areas.duel, signs, rng, Vector3(side * 19.9, 0, -66), Vector3(side * 19.9, 0, -20), into, 2.0, Vector2(1.2, 2.3))
		_hedge(areas.duel, signs, rng, Vector3(side * 4.4, 0, -18.9), Vector3(side * 19.5, 0, -18.9), Vector3.FORWARD, 2.2, Vector2(1.1, 2.0))
		_hedge(areas.duel, signs, rng, Vector3(side * 5.0, 0, -66.2), Vector3(side * 19.5, 0, -66.2), Vector3.BACK, 2.2, Vector2(1.2, 2.2))
		_hedge(areas.keep, signs, rng, Vector3(-58, 0, side * 21.0), Vector3(-16, 0, side * 21.0), Vector3(0, 0, -side), 3.0, Vector2(1.0, 1.9))
		_hedge(areas.barrow, signs, rng, Vector3(16, 0, side * 21.3), Vector3(58, 0, side * 21.3), Vector3(0, 0, -side), 3.4, Vector2(1.0, 1.7))
	for area: String in areas:
		for i in 4:
			_scatter(root, "briar_canes", cane(i), bark(), areas[area][i], 42.0)


static func _climbers(root: Node3D) -> void:
	var sets: Array[Array] = [[], [], []]
	var n := 0
	for side: float in [-1.0, 1.0]:
		for z: float in [-16.0, 4.65, 16.0, 32.0]:
			var foot := Vector3(side * (4.25 if z == -16.0 else 8.0), 0, z)
			var tall := 1.35 if z == -16.0 else .95
			sets[n % 3].append(Transform3D(Basis(Vector3.UP, n * 1.3).scaled_local(Vector3(.96, tall, .96)), foot))
			n += 1
	for foot: Vector3 in [Vector3(-8, 0, -26), Vector3(8, 0, -26), Vector3(-12, 0, -38), Vector3(12, 0, -38), Vector3(-7, 0, -52), Vector3(7, 0, -52), Vector3(-15, 0, -56), Vector3(15, 0, -56), Vector3(-11, 0, -62), Vector3(11, 0, -62)]:
		sets[n % 3].append(Transform3D(Basis(Vector3.UP, n * 1.3).scaled_local(Vector3(.96, .92, .96)), foot))
		n += 1
	for i in 3:
		var places: Array[Transform3D] = []
		places.assign(sets[i])
		_scatter(root, "climbers", climber(i), bark(), places, 42.0)


# --- The road --------------------------------------------------------------------

## Headstone, one unit each way: a shaft with shoulders, a round head and a sunken face.
static func headstone() -> ArrayMesh:
	if _made.has("head"):
		return _made.head
	var out := SurfaceTool.new()
	out.begin(Mesh.PRIMITIVE_TRIANGLES)
	var line: Array[Vector2] = [Vector2(-.5, -.6), Vector2(-.5, .12), Vector2(-.36, .16)]
	for i in 7:
		var a := PI - PI * i / 6.0
		line.append(Vector2(cos(a) * .36, .2 + sin(a) * .34))
	line.append_array([Vector2(.36, .16), Vector2(.5, .12), Vector2(.5, -.6)])
	for i in line.size():
		var a := line[i]
		var b := line[(i + 1) % line.size()]
		for face: float in [-1.0, 1.0]:
			_face(out, Vector3(0, -.1, face * .5), Vector3(a.x, a.y, face * .5), Vector3(b.x, b.y, face * .5), Vector3(0, 0, face), Color(.78, .76, .76))
		var middle := (a + b) * .5
		var away := Vector3(middle.x, middle.y + .1, 0)
		_face(out, Vector3(a.x, a.y, -.5), Vector3(b.x, b.y, -.5), Vector3(b.x, b.y, .5), away, Color(.9, .88, .86))
		_face(out, Vector3(a.x, a.y, -.5), Vector3(b.x, b.y, .5), Vector3(a.x, a.y, .5), away, Color(.9, .88, .86))
	# An eclipse cut in the head, on both faces.
	for face: float in [-1.0, 1.0]:
		for i in 10:
			var a := Vector3(cos(TAU * i / 10.0) * .2, .22 + sin(TAU * i / 10.0) * .2, face * .53)
			var b := Vector3(cos(TAU * (i + 1) / 10.0) * .2, .22 + sin(TAU * (i + 1) / 10.0) * .2, face * .53)
			_face(out, Vector3(0, .22, face * .53), a, b, Vector3(0, 0, face), Color(.34, .32, .33))
	_made.head = out.commit()
	return _made.head


## A small open flower, seen from above.
static func blossom() -> ArrayMesh:
	if not _made.has("blossom"):
		var out := SurfaceTool.new()
		out.begin(Mesh.PRIMITIVE_TRIANGLES)
		_rose(out, Vector3.ZERO, Vector3.UP, .62, Color("d98a4a"))
		_made.blossom = out.commit()
	return _made.blossom


static func blossom_paint() -> StandardMaterial3D:
	var mat := Fittings.paint(.7)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.emission_enabled = true
	mat.emission = Color("c86a2a")
	mat.emission_energy_multiplier = .55
	return mat


static func _road(root: Node3D, kit: Dictionary) -> void:
	var f := Fittings.new()
	for side: float in [-1.0, 1.0]:
		for z: float in [-16.0, -4.65, 4.65, 16.0, 32.0]:
			var h := 7.0 if z == -16.0 else 4.5
			var p := Vector3(side * (4.25 if z == -16.0 else 8.0), 0, z)
			# Eight ribs and a string of crockets up each spire, a finial, and small gables at its foot.
			for i in 8:
				var way := Vector3.RIGHT.rotated(Vector3.UP, TAU * (i + .5) / 8.0)
				f.rod("ashlar", p + way * .96 + Vector3.UP * h, p + way * .06 + Vector3.UP * (h + 3.6), .045, 4, Color(.62, .56, .55))
				if i % 2:
					for k in 5:
						var up := .12 + k * .16
						var at := p + way * lerpf(.96, .06, up) + Vector3.UP * (h + 3.6 * up)
						f.rod("ashlar", at, at + way * .13 + Vector3.UP * .12, .05, 5, Color(.7, .63, .6), .02)
				var face := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 8.0)
				f.box("ashlar", p + face * .74 + Vector3.UP * (h - .95), Vector3(.12, .16, .5), Basis(Vector3.UP, TAU * i / 8.0), Color(.6, .55, .54))
			f.rod("ashlar", p + Vector3.UP * (h + 3.5), p + Vector3.UP * (h + 3.72), .13, 6, Color(.7, .63, .6), .09)
			f.rod("iron", p + Vector3.UP * (h + 3.7), p + Vector3.UP * (h + 4.4), .03, 5, Color.WHITE, .006)
			# The cloth and the pole it hangs from.
			var hang := p + Vector3(side * 1.12, h - .2, 0)
			f.rod("iron", hang - Vector3(side * .55, 0, 0), hang + Vector3(side * .66, 0, 0), .035, 6)
			f.rod("brass", hang + Vector3(side * .66, 0, 0), hang + Vector3(side * .78, 0, 0), .06, 6, Color.WHITE, .01)
			L.vestment(root, hang - Vector3.UP * 1.6, Vector2(1.05, 3.1), Color("7a2028"))
	f.build(root, kit, "briar_road", false, 70.0)


# --- What the ring keeps ---------------------------------------------------------

static func _fallen(root: Node3D, kit: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1733
	var f := Fittings.new()
	for i in 46:
		var a := rng.randf() * TAU
		var p := Vector3(cos(a), 0, sin(a)) * rng.randf_range(15.4, 18.6) + Vector3(0, 0, -43)
		if absf(p.x) < 3.4 and p.z > -30.0 or p.distance_to(Vector3(0, 0, -54)) < 5.0:
			continue
		var up := Vector3(rng.randf_range(-.35, .35), 1, rng.randf_range(-.35, .35)).normalized()
		var across := up.cross(Vector3.RIGHT.rotated(Vector3.UP, rng.randf() * TAU)).normalized()
		var turn := Basis(across, up, across.cross(up))
		var rust := Color(rng.randf_range(.62, .95), rng.randf_range(.5, .7), rng.randf_range(.42, .62))
		match i % 4:
			0, 1:
				# Left standing, point down.
				f.box("iron", p + up * .38, Vector3(.1, .9, .025), turn, rust)
				f.box("iron", p + up * .84, Vector3(.42, .05, .06), turn, rust)
				f.rod("paint", p + up * .84, p + up * 1.08, .025, 5, Color("3a2a22"))
				f.rod("iron", p + up * 1.08, p + up * 1.15, .045, 6)
			2:
				# A shield against the ground, its boss gone dull.
				var flat := Basis(across, .35)
				f.rod("paint", p + Vector3.UP * .12, p + Vector3.UP * .12 + up * .05, .46, 10, Color(["5a2a28", "3e4338", "4d4234"][i % 3]))
				f.rod("iron", p + Vector3.UP * .1, p + Vector3.UP * .1 + up * .06, .49, 10)
				f.rod("iron", p + Vector3.UP * .17, p + Vector3.UP * .17 + up * .1, .13, 8, Color.WHITE, .05)
				f.box("iron", p + Vector3.UP * .05 + flat * Vector3(.7, 0, 0), Vector3(.9, .03, .07), Basis(Vector3.UP, rng.randf() * TAU), rust)
			3:
				# A spear, broken off.
				var top := p + up * rng.randf_range(1.0, 1.9)
				f.rod("paint", p, top, .028, 5, Color("4b3829"))
				f.rod("paint", top, top + up * .12 + across * .05, .03, 4, Color("6d5640"), .004)
	f.build(root, kit, "fallen", false, 60.0)
