extends RefCounted

## The drowned cathedral up close: clustered piers, tracery, weed, nets, and iron ribs
## holding the sea off the Gillwrights' roof.
const L = preload("res://scripts/level_builder.gd")
const Fittings = preload("res://scripts/fittings.gd")
const Foliage = preload("res://scripts/foliage.gd")
const Iron = preload("res://scripts/chapters/iron_dressing.gd")

const QUARTER_ROOF := 8.8

static var _weed: ArrayMesh


static func tinted(source: StandardMaterial3D, shade: String, rough := -1.0) -> StandardMaterial3D:
	var mat: StandardMaterial3D = source.duplicate()
	mat.albedo_color = Color(shade)
	if rough >= 0.0:
		mat.roughness = rough
	return mat


## Paving with moving light on it, as in the crossing.
static func seabed(source: StandardMaterial3D, shade: String, rough: float) -> StandardMaterial3D:
	var mat := tinted(source, shade, rough)
	var light := ShaderMaterial.new()
	light.shader = preload("res://shaders/sounding_glass.gdshader")
	mat.next_pass = light
	return mat


## A bunch of hanging weed one metre tall, from +0.5 down to -0.5.
static func weed() -> ArrayMesh:
	if _weed:
		return _weed
	var rng := RandomNumberGenerator.new()
	rng.seed = 1107
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 9:
		var foot := Vector3(rng.randf_range(-.4, .4), .5, rng.randf_range(-.4, .4))
		var tall := rng.randf_range(.55, 1.0)
		var way := Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)).normalized()
		var phase := rng.randf() * TAU
		var shade := rng.randf_range(.65, 1.1)
		var last: Array[Vector3] = []
		for k in 8:
			var t := k / 7.0
			var middle := foot + Vector3(sin(phase + t * 5.0) * .09 * t, -tall * t, cos(phase + t * 4.0) * .09 * t)
			var half := way * (.10 + .05 * sin(t * 19.0 + phase)) * (1.0 - t * t * .85)
			var next: Array[Vector3] = [middle - half, middle + half]
			if k:
				for v: Vector3 in [last[0], last[1], next[1], last[0], next[1], next[0]]:
					surface.set_color(Color(shade, shade, shade))
					surface.set_normal((way.cross(Vector3.UP) + Vector3.UP * .3).normalized())
					surface.add_vertex(v)
			last = next
	_weed = surface.commit()
	return _weed


static func weed_material(tint: String) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(tint)
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = .55
	mat.emission_enabled = true
	mat.emission = Color(tint)
	mat.emission_energy_multiplier = .12
	return mat


## Puts a new shape on a piece that already stands there.
static func reshape(piece: Node3D, mesh: Mesh, size: Vector3, mat: Material) -> void:
	var look := piece.get_child(0) as MeshInstance3D
	look.mesh = mesh
	look.scale = size
	look.material_override = mat


static func build(game, root: Node3D) -> void:
	var m: Dictionary = game.mats.duplicate()
	m.paint = Fittings.paint()
	m.pale = tinted(m.stone, "a9c0bb", .6)
	m.pale.vertex_color_use_as_albedo = true
	m.shell = tinted(m.clay, "a9b3a2", .95)
	m.weed = weed_material("2f6a45")
	_nave(root, m)
	_quarter(root, m)
	_crossing(root, m)


static func _nave(root: Node3D, m: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1111
	var f := Fittings.new()
	var weeds: Array[Transform3D] = []
	for side: float in [-1.0, 1.0]:
		for i in 5:
			var foot := Vector3(side * 10.2, .45, -21.5 - i * 6.0)
			# Four shafts round each pillar, bound by rings, under a stepped capital.
			for k in 4:
				var way := Basis(Vector3.UP, PI * .25 + k * PI * .5) * Vector3.RIGHT
				f.rod("pale", foot + way * .56 + Vector3.UP * .6, foot + way * .56 + Vector3.UP * 7.4, .13, 7, Color(.82, .86, .86))
			for y: float in [3.0, 5.4]:
				f.hoop("pale", foot + Vector3.UP * y, .62, .16, .16, 12)
			f.rod("pale", foot + Vector3.UP * 7.3, foot + Vector3.UP * 7.75, .72, 12, Color.WHITE, 1.0)
			f.box("pale", foot + Vector3.UP * 7.88, Vector3(2.1, .26, 2.1))
			f.rod("pale", foot + Vector3.UP * .58, foot + Vector3.UP * .8, .78, 12, Color.WHITE, .62)
			f.box("pale", foot + Vector3.UP * .1, Vector3(1.75, .2, 1.75))
			# Barnacles crowd the seaward side.
			for k in 34:
				var turn := rng.randf() * TAU
				var way := Vector3(cos(turn), 0, sin(turn))
				var at := foot + way * .57 + Vector3.UP * (.8 + absf(rng.randfn(0, .55)))
				var big := rng.randf_range(.035, .085)
				f.rod("shell", at, at + way * big * 1.1, big, 5, Color.WHITE, big * .45)
			weeds.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(.8, rng.randf_range(1.6, 3.2), .8)), foot + Vector3(-side * .1, 6.2, .3)))
			# Brass set into the channel floor from pillar to pillar.
			f.box("brass", Vector3(side * 3.9, .026, foot.z), Vector3(6.4, .012, .07))
		# Pointed heads and tracery over the sea-glass.
		for i in 5:
			var at := Vector3(side * 16.27, 0, -22.0 - i * 6.0)
			_lancet(f, "pale", at, Vector3.BACK, 1.16, 6.7, 10.3, 12.2, .1)
			for k in 3:
				f.box("iron", at + Vector3(0, 7.7 + k * 1.1, 0), Vector3(.05, .05, 2.2))
		# Gallery front: sunk panels, a coping, and brackets carrying it.
		f.box("pale", Vector3(side * 12.72, 4.24, -39), Vector3(.4, .1, 16.1))
		f.box("pale", Vector3(side * 12.6, 3.1, -39), Vector3(.18, .34, 16.0))
		for i in 11:
			var z := -31.2 - i * 1.56
			f.box("pale", Vector3(side * 12.58, 3.72, z), Vector3(.1, .94, .2))
			if i % 2 == 0:
				f.box("pale", Vector3(side * 12.8, 2.72, z), Vector3(.5, .34, .3))
				f.box("pale", Vector3(side * 12.95, 2.45, z), Vector3(.28, .3, .24))
			if i < 10:
				_ring(f, "pale", Vector3(side * 12.57, 3.72, z - .78), Vector3.RIGHT, .34, .035, 12)
		# The balustrade before the drum.
		f.box("pale", Vector3(side * 6.05, 2.24, -48.15), Vector3(7.2, .1, .44))
		f.box("pale", Vector3(side * 6.05, 1.3, -48.15), Vector3(7.12, .2, .38))
		for i in 6:
			f.box("pale", Vector3(side * (2.75 + i * 1.32), 1.72, -48.15), Vector3(.22, 1.0, .4))
			if i < 5:
				for face: float in [-.165, .165]:
					_ring(f, "pale", Vector3(side * (3.41 + i * 1.32), 1.78, -48.15 + face), Vector3.BACK, .34, .035, 12)
		# Stair cheeks.
		var low := Vector3(side * 12.6, .95, -21.0)
		var high := Vector3(side * 12.6, 3.7, -31.0)
		for i in 7:
			var at := low.lerp(high, i / 6.0)
			f.box("pale", at + Vector3.UP * .22, Vector3(.32, 1.3, .24))
	f.build(root, m, "nave", false, 70.0)
	L.instances(root, "nave_weed", weed(), m.weed, weeds).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func _ring(f: Fittings, kind: String, middle: Vector3, axis: Vector3, radius: float, thick: float, sides: int) -> void:
	var u := axis.cross(Vector3.UP if absf(axis.y) < .9 else Vector3.RIGHT).normalized()
	var v := axis.cross(u)
	for i in sides:
		var a := TAU * i / sides
		var b := TAU * (i + 1) / sides
		f.rod(kind, middle + (u * cos(a) + v * sin(a)) * radius, middle + (u * cos(b) + v * sin(b)) * radius, thick, 4)


## Two arcs meeting in a point, on straight sides.
static func _lancet(f: Fittings, kind: String, at: Vector3, along: Vector3, half: float, low: float, spring: float, tip: float, thick: float) -> void:
	for side: float in [-1.0, 1.0]:
		var last := at + along * side * half + Vector3.UP * spring
		f.rod(kind, at + along * side * half + Vector3.UP * low, last, thick, 5)
		for k in range(1, 7):
			var t := k / 6.0
			var next := at + along * side * half * (1.0 - t * t) + Vector3.UP * lerpf(spring, tip, sin(t * PI * .5) * .5 + t * .5)
			f.rod(kind, last, next, thick, 5)
			last = next


static func _quarter(root: Node3D, m: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1121
	var f := Fittings.new()
	# Ribs and purlins under the glass, so the sea has something to lean on.
	for i in 9:
		var x := 17.6 + i * 5.35
		f.box("iron", Vector3(x, QUARTER_ROOF - .24, 0), Vector3(.2, .28, 33.4))
		for side: float in [-1.0, 1.0]:
			f.rod("iron", Vector3(x, 5.7, side * 16.55), Vector3(x, QUARTER_ROOF - .34, side * 14.9), .07, 6)
			f.box("iron", Vector3(x, 5.6, side * 16.5), Vector3(.3, .3, .24))
			for z: float in [2.6, 8.0]:
				f.rivet("brass", Vector3(x, QUARTER_ROOF - .38, side * z), Vector3.DOWN, .07)
	for z: float in [-12.0, -7.0, -2.4, 2.4, 7.0, 12.0]:
		f.box("iron", Vector3(39, QUARTER_ROOF - .17, z), Vector3(43.6, .13, .1))
	# House sides seen from the square: nets, floats and oars, all flat to the wall.
	for row: float in [-1.0, 1.0]:
		var x := 28.64
		var mid := row * 7.0
		_net(f, Vector3(x, 3.9, mid - 1.5), 2.6, 1.9, rng)
		for k in 5:
			var at := Vector3(x - .06, 3.55 - (k % 3) * .42, mid - 1.1 + k * .55)
			f.rod("paint", at + Vector3.UP * .1, at - Vector3.UP * .1, .1, 7, [Color("2f8f86"), Color("c9713a"), Color("d8c58c")][k % 3], .07)
		for k in 2:
			var foot := Vector3(x - .08, .1, mid + 1.7 + k * .34)
			f.rod("timber", foot, foot + Vector3(.04, 3.0, .3), .035, 6, Color(.8, .72, .62))
			f.box("timber", foot + Vector3(.035, 2.95, .3), Vector3(.05, .8, .17), Basis(Vector3.RIGHT, .1), Color(.75, .5, .4))
		for k in 3:
			_barrel(f, Vector3(x - .42, 0, mid + 2.45 - k * .0 + (.72 if k == 1 else 0.0)) + (Vector3(0, .84, .36) if k == 2 else Vector3.ZERO), .32)
		# Lanterns bracketed out over the lane.
		for i in 3:
			var hx := 31.0 + i * 5.5
			var at := Vector3(hx - 1.4, 2.72, row * 3.62)
			f.rod("iron", at + Vector3(0, .1, 0), at + Vector3(0, .1, -row * .42), .025, 5)
			# Shell-tile courses on the roof edge.
			for k in 12:
				f.box("clay", Vector3(hx - 2.3 + k * .42, 4.92, row * 3.62), Vector3(.38, .1, .34), Basis(Vector3.RIGHT, row * .35), Color(.62, .72, .72) if k % 2 else Color(.5, .62, .64))
	# Workshop walls: shelves of jars, hanging tools, a pressure helmet.
	for y: float in [1.35, 2.1, 2.85]:
		f.box("timber", Vector3(60.62, y, 5.5), Vector3(.34, .06, 6.0))
		for z: float in [2.7, 5.5, 8.3]:
			f.box("iron", Vector3(60.7, y - .12, z), Vector3(.2, .18, .05))
		var z := 2.8
		while z < 8.2:
			var tall := rng.randf_range(.16, .42)
			var fat := rng.randf_range(.07, .13)
			f.rod("paint", Vector3(60.6, y + .03, z), Vector3(60.6, y + .03 + tall, z), fat, 7, [Color("3f7f78"), Color("8c5a34"), Color("b9a878"), Color("35505c")][rng.randi() % 4])
			f.rod("brass", Vector3(60.6, y + .03 + tall, z), Vector3(60.6, y + .07 + tall, z), fat * .7, 7)
			z += fat * 2.0 + rng.randf_range(.05, .3)
	for i in 7:
		var at := Vector3(60.72, 3.0, -8.4 + i * .8)
		f.rod("iron", at, at - Vector3.UP * rng.randf_range(.5, 1.0), .03, 5)
		f.box("iron", at - Vector3.UP * .1, Vector3(.06, .1, .34 if i % 2 else .16))
	f.box("timber", Vector3(60.74, 3.05, -6), Vector3(.08, .14, 6.0))
	# A low kerb and gutter keep the houses out of the wet.
	for row: float in [-1.0, 1.0]:
		f.box("pale", Vector3(36.5, .06, row * 3.55), Vector3(16.2, .12, .5), Basis.IDENTITY, Color(.72, .78, .78))
	f.build(root, m, "quarter", false, 55.0)


static func _barrel(f: Fittings, foot: Vector3, radius: float) -> void:
	f.rod("timber", foot, foot + Vector3.UP * .42, radius * .84, 10, Color(.8, .72, .64), radius)
	f.rod("timber", foot + Vector3.UP * .42, foot + Vector3.UP * .84, radius, 10, Color(.8, .72, .64), radius * .84)
	for y: float in [.14, .7]:
		f.rod("iron", foot + Vector3.UP * (y - .03), foot + Vector3.UP * (y + .03), radius * .96, 10)


## A fishing net pinned at its top corners, sagging between.
static func _net(f: Fittings, corner: Vector3, wide: float, tall: float, rng: RandomNumberGenerator) -> void:
	var grid := []
	for i in 10:
		var column: Array[Vector3] = []
		for k in 8:
			var u := i / 9.0
			var v := k / 7.0
			var sag := sin(u * PI) * .35 * (1.0 - v * .3)
			column.append(corner + Vector3(-.03 - .05 * sin(u * 9.0 + v * 4.0) * v, -v * tall * (.85 + .15 * sin(u * 7.0)) - sag, u * wide + rng.randf_range(-.03, .03)))
		grid.append(column)
	for i in 10:
		for k in 8:
			if i < 9:
				f.rod("paint", grid[i][k], grid[i + 1][k], .02, 3, Color("b09a68"))
			if k < 7:
				f.rod("paint", grid[i][k], grid[i][k + 1], .02, 3, Color("b09a68"))


static func _crossing(root: Node3D, m: Dictionary) -> void:
	# A compass over each of the three ways on.
	var f := Fittings.new()
	for way: Array in [[Vector3(0, 9.2, -13.72), Vector3.BACK], [Vector3(-13.72, 9.2, 0), Vector3.RIGHT], [Vector3(13.72, 9.2, 0), Vector3.LEFT]]:
		var middle: Vector3 = way[0]
		var out: Vector3 = way[1]
		var across := out.cross(Vector3.UP)
		_ring(f, "brass", middle, out, 2.5, .07, 28)
		_ring(f, "brass", middle, out, 1.9, .035, 24)
		_ring(f, "brass", middle, out, .55, .05, 16)
		for i in 16:
			var turn := TAU * i / 16
			var ray := across * cos(turn) + Vector3.UP * sin(turn)
			f.rod("copper" if i % 2 else "brass", middle + ray * .55, middle + ray * (2.9 if i % 4 == 0 else 2.42 if i % 2 == 0 else 1.9), .085 if i % 4 == 0 else .05, 4, Color.WHITE, .012)
	f.build(root, m, "compass", false, 60.0)
