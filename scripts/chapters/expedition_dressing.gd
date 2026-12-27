extends RefCounted

## Chapter XVI's own growth and camp: trees of dark wood and grown glass, jagged peaks,
## canvas tents, ribbed towers over the buried nave. Nothing here collides.
const Fittings = preload("res://scripts/fittings.gd")
const Foliage = preload("res://scripts/foliage.gd")
const Skins = preload("res://scripts/chapters/flesh_dressing.gd")
const GLASS := preload("res://shaders/expedition_glass.gdshader")

static var _made := {}


static func glass(glow := 1.0) -> ShaderMaterial:
	var key := "glass%f" % glow
	if not _made.has(key):
		var mat := ShaderMaterial.new()
		mat.shader = GLASS
		mat.set_shader_parameter("glow", glow)
		_made[key] = mat
	return _made[key]


static func _tri(out: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, away: Vector3, colors: Array) -> void:
	var normal := (c - a).cross(b - a).normalized()
	var line := [[a, colors[0]], [b, colors[1]], [c, colors[2]]]
	if normal.dot(away) < 0.0:
		normal = -normal
		line = [line[0], line[2], line[1]]
	for corner: Array in line:
		out.set_normal(normal)
		out.set_color(corner[1])
		out.add_vertex(corner[0])


## One grown crystal: narrow foot, widest near the shoulder, an off-centre point.
static func shard(out: SurfaceTool, foot: Vector3, along: Vector3, long: float, wide: float, hue: float, light: float, sides := 5, lean := .3) -> void:
	along = along.normalized()
	var across := along.cross(Vector3.UP if absf(along.y) < .9 else Vector3.RIGHT).normalized()
	var other := along.cross(across)
	var tip := foot + along * long + across * wide * lean
	var shoulder := foot + along * long * .64
	for i in sides:
		var a := across * cos(TAU * i / sides) + other * sin(TAU * i / sides)
		var b := across * cos(TAU * (i + 1) / sides) + other * sin(TAU * (i + 1) / sides)
		var away := a + b
		# Every other shoulder sits lower, so the facets are uneven.
		var la := shoulder + a * wide - along * long * (.12 if i % 2 else 0.0)
		var lb := shoulder + b * wide - along * long * (.12 if (i + 1) % sides % 2 else 0.0)
		var root := Color(0, hue, light)
		var mid := Color(.55, hue, light)
		_tri(out, foot + a * wide * .5, foot + b * wide * .5, lb, away, [root, root, mid])
		_tri(out, foot + a * wide * .5, lb, la, away, [root, mid, mid])
		_tri(out, la, lb, tip, away + along * .4, [mid, mid, Color(1, hue, light)])


## A tree one metre tall: [wood, glass]. Far ones use fewer and simpler shards.
static func tree(shape: int, far: bool) -> Array:
	var key := "tree%d%s" % [shape, far]
	if _made.has(key):
		return _made[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = 1600 + shape * 91
	var wood := SurfaceTool.new()
	wood.begin(Mesh.PRIMITIVE_TRIANGLES)
	var grown := SurfaceTool.new()
	grown.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sides := 4 if far else 5
	# A trunk that leans and corrects itself, flared into roots.
	var points: Array[Vector3] = [Vector3(0, -.03, 0)]
	var radii: Array[float] = [.062]
	var heading := Vector3(rng.randf_range(-.2, .2), 1, rng.randf_range(-.2, .2)).normalized()
	for i in 7:
		heading = (heading + Vector3(rng.randf_range(-.24, .24), .16, rng.randf_range(-.24, .24))).normalized()
		points.append(points[-1] + heading * .105)
		radii.append(lerpf(.044, .012, (i + 1) / 7.0))
	Foliage._tube(wood, points, radii, 5 if far else 9)
	if not far:
		for i in 6:
			var turn := Basis(Vector3.UP, TAU * i / 6 + rng.randf_range(-.3, .3))
			Foliage._tube(wood, [Vector3(0, .1, 0), turn * Vector3(.05, .035, 0), turn * Vector3(.13, -.015, 0)], [.03, .024, .006], 5)
	var hue := .82 if shape % 2 else .12
	# Limbs in a rising spiral, each ending in a spray of glass.
	for i in 8:
		var up := .3 + i * .085
		var from: Vector3 = points[0].lerp(points[-1], up)
		var joint := clampi(int(up * 7.0), 0, 6)
		from = points[joint].lerp(points[joint + 1], up * 7.0 - joint)
		var way := Vector3.RIGHT.rotated(Vector3.UP, i * 2.4 + rng.randf_range(-.3, .3))
		var long := lerpf(.34, .13, i / 7.0) * rng.randf_range(.85, 1.2)
		var bend := from + (way * .8 + Vector3.UP * .25) * long * .55
		var end := bend + (way * .55 + Vector3.UP * .85) * long * .55
		Foliage._tube(wood, [from, bend, end], [.021 - i * .0013, .014 - i * .0008, .006], 3 if far else 5)
		for k in 3 if far else 6:
			var out := (way * rng.randf_range(-.1, 1.0) + Vector3.UP * rng.randf_range(.5, 1.3) + way.cross(Vector3.UP) * rng.randf_range(-.8, .8)).normalized()
			var size := rng.randf_range(.07, .17) * (1.25 if k == 0 else .85)
			shard(grown, end - out * .008, out, size, size * rng.randf_range(.10, .17), clampf(hue + rng.randf_range(-.12, .12), 0, 1), .12 if k else .55, sides)
		if not far:
			for k in 3:
				var out := (way * .5 + Vector3.UP * rng.randf_range(.3, 1.1) + way.cross(Vector3.UP) * rng.randf_range(-1, 1)).normalized()
				shard(grown, from.lerp(bend, rng.randf_range(.4, 1.0)), out, rng.randf_range(.03, .075), .008, hue, .05, 4)
	for k in 4 if far else 8:
		var out := (Vector3.UP + Vector3(rng.randf_range(-.6, .6), 0, rng.randf_range(-.6, .6)) * (0.0 if k == 0 else 1.0)).normalized()
		var size := .26 if k == 0 else rng.randf_range(.09, .19)
		shard(grown, points[-1] - out * .02, out, size, size * .13, hue, .5 if k == 0 else .15, sides)
	wood.generate_tangents()
	_made[key] = [wood.commit(), grown.commit()]
	return _made[key]


static func plant(parent: Node3D, at: Vector3, tall: float, bark: Material, solid: bool) -> void:
	var shape := absi(int(at.x * 3.7 + at.z * 1.9)) % 4
	var parts := tree(shape, not solid)
	for i in 2:
		var visual := MeshInstance3D.new()
		visual.name = ["glass_tree", "grown_glass"][i]
		visual.mesh = parts[i]
		visual.material_override = glass() if i else bark
		visual.position = at
		visual.rotation.y = at.x * 1.7 + at.z
		visual.scale = Vector3(1, 1, 1) * tall
		if i or not solid:
			visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(visual)


## Broken rock with a leaning summit, one unit across the foot and one tall.
static func crag(shape: int) -> ArrayMesh:
	var key := "crag%d" % shape
	if _made.has(key):
		return _made[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = 1688 + shape
	var out := SurfaceTool.new()
	out.begin(Mesh.PRIMITIVE_TRIANGLES)
	for part in 4:
		var foot := Vector3.ZERO if part == 0 else Vector3(rng.randf_range(-.55, .55), 0, rng.randf_range(-.55, .55))
		var tall := 1.0 if part == 0 else rng.randf_range(.34, .74)
		var wide := .5 if part == 0 else rng.randf_range(.24, .4)
		var lean := Vector3(rng.randf_range(-.22, .22), 0, rng.randf_range(-.22, .22))
		var rings: Array[Array] = []
		for level in 6:
			var up := level / 5.0
			var ring := []
			for i in 7:
				var reach: float = wide * [1.0, .82, .6, .5, .28, .07][level] * rng.randf_range(.62, 1.35)
				var step: float = rng.randf_range(-.09, .09) if level in [1, 2, 3, 4] else 0.0
				ring.append(foot + lean * up + Vector3(cos(TAU * i / 7.0) * reach, (up + step) * tall, sin(TAU * i / 7.0) * reach))
			rings.append(ring)
		for level in 5:
			for i in 7:
				var a: Vector3 = rings[level][i]
				var b: Vector3 = rings[level][(i + 1) % 7]
				var c: Vector3 = rings[level + 1][(i + 1) % 7]
				var d: Vector3 = rings[level + 1][i]
				var away := (a + b) * .5 - foot - lean * level / 5.0
				away.y = .2
				_tri(out, a, b, c, away, [Color.WHITE, Color.WHITE, Color.WHITE])
				_tri(out, a, c, d, away, [Color.WHITE, Color.WHITE, Color.WHITE])
	_made[key] = out.commit()
	return _made[key]


static func peak(parent: Node3D, middle: Vector3, wide: float, tall: float, mat: Material) -> void:
	var visual := MeshInstance3D.new()
	visual.name = "horizon"
	visual.mesh = crag(absi(int(middle.x + middle.z)) % 5)
	visual.material_override = mat
	visual.position = middle - Vector3.UP * tall * .5
	visual.rotation.y = middle.z * .7
	visual.scale = Vector3(wide * 2.1, tall, wide * 2.1)
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(visual)


## The seed that hangs over the vault, cut in long facets.
static func seed_glass(parent: Node3D, middle: Vector3, wide: float, up: float, down: float) -> void:
	var out := SurfaceTool.new()
	out.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 9:
		var a := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 9.0)
		var b := Vector3.RIGHT.rotated(Vector3.UP, TAU * (i + 1) / 9.0)
		var line := [[0.0, up], [wide * .52, up * .45], [wide, -down * .02], [wide * .86, -down * .2], [0.0, -down]]
		var shade := [1.0, .85, .5, .4, .9]
		for k in 4:
			var c := [Color(shade[k], .12, .8), Color(shade[k + 1], .12, .8)]
			var p: Array = line[k]
			var q: Array = line[k + 1]
			_tri(out, a * p[0] + Vector3.UP * p[1], b * p[0] + Vector3.UP * p[1], b * q[0] + Vector3.UP * q[1], a + b + Vector3.UP * .1, [c[0], c[0], c[1]])
			_tri(out, a * p[0] + Vector3.UP * p[1], b * q[0] + Vector3.UP * q[1], a * q[0] + Vector3.UP * q[1], a + b + Vector3.UP * .1, [c[0], c[1], c[1]])
	var visual := MeshInstance3D.new()
	visual.name = "suspended_seed"
	visual.mesh = out.commit()
	var cut := glass(1.5).duplicate() as ShaderMaterial
	cut.set_shader_parameter("grain", .16)
	visual.material_override = cut
	visual.position = middle
	parent.add_child(visual)


static func shard_mesh() -> ArrayMesh:
	if not _made.has("shard"):
		var out := SurfaceTool.new()
		out.begin(Mesh.PRIMITIVE_TRIANGLES)
		shard(out, Vector3(0, -.5, 0), Vector3.UP, 1.0, .085, .5, .1, 4)
		shard(out, Vector3(0, -.5, 0), Vector3(.55, 1, .3), .55, .055, .5, .1, 3)
		_made.shard = out.commit()
	return _made.shard


## Glass standing on a flute of the Listening Wall.
static func spire(parent: Node3D, foot: Vector3) -> void:
	var visual := MeshInstance3D.new()
	visual.name = "pipe"
	visual.mesh = shard_mesh()
	visual.material_override = glass(1.3)
	visual.position = foot + Vector3.UP * 1.3
	visual.rotation.y = foot.x
	visual.scale = Vector3(4.4, 2.7, 4.4)
	parent.add_child(visual)


static func bed_glass(hue: float, light: float) -> ShaderMaterial:
	var mat := glass().duplicate() as ShaderMaterial
	var cold := Color("1a5c66").lerp(Color("752131"), hue)
	mat.set_shader_parameter("cold", cold)
	mat.set_shader_parameter("warm", cold)
	mat.set_shader_parameter("glow", light)
	return mat


# --- Camp ------------------------------------------------------------------------

static func canvas() -> StandardMaterial3D:
	if _made.has("canvas"):
		return _made.canvas
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.albedo_texture = Skins._noise(0, .014, 5, [[0.0, "6a6058"], [.4, "a89c8e"], [.65, "cfc5b6"], [1.0, "eee6da"]])
	mat.normal_enabled = true
	mat.normal_texture = Skins._noise(0, .02, 3, [], 4.0)
	mat.normal_scale = .35
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3(.4, .4, .4)
	mat.roughness = .95
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_made.canvas = mat
	return mat


## A striped field tent: hanging walls, a sagging hipped roof, a cut valance.
static func tent(parent: Node3D, middle: Vector3, size: Vector2, wall: float, ridge: float, dye: Color, pale: Color) -> void:
	var out := SurfaceTool.new()
	out.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hx := size.x * .5
	var hz := size.y * .5
	var edge: Array[Vector3] = []
	var steps := Vector2i(int(size.x / .5), int(size.y / .5))
	for i in steps.x:
		edge.append(Vector3(lerpf(-hx, hx, float(i) / steps.x), 0, hz))
	for i in steps.y:
		edge.append(Vector3(hx, 0, lerpf(hz, -hz, float(i) / steps.y)))
	for i in steps.x:
		edge.append(Vector3(lerpf(hx, -hx, float(i) / steps.x), 0, -hz))
	for i in steps.y:
		edge.append(Vector3(-hx, 0, lerpf(-hz, hz, float(i) / steps.y)))
	var rim := func(p: Vector3) -> Vector3: return Vector3(p.x * 1.07, wall + .02, p.z * 1.07)
	var count := edge.size()
	for i in count:
		var a := edge[i]
		var b := edge[(i + 1) % count]
		var cloth := (dye if i % 2 else pale)
		var away := (a + b).normalized()
		var fold := away * .07 * (1.0 if i % 2 else 0.0)
		var fold_b := away * .07 * (0.0 if i % 2 else 1.0)
		# Walls hang in soft folds, darker and damp at the hem.
		var line := [wall, wall * .5, .28, 0.0]
		var shade := [.62, .8, .5, .26]
		for k in 3:
			var c: Color = pale.lerp(dye, .55) * Color(shade[k], shade[k], shade[k])
			var d: Color = pale.lerp(dye, .55) * Color(shade[k + 1], shade[k + 1], shade[k + 1])
			_tri(out, a + fold + Vector3.UP * line[k], b + fold_b + Vector3.UP * line[k], b + fold_b * 1.5 + Vector3.UP * line[k + 1], away, [c, c, d])
			_tri(out, a + fold + Vector3.UP * line[k], b + fold_b * 1.5 + Vector3.UP * line[k + 1], a + fold * 1.5 + Vector3.UP * line[k + 1], away, [c, d, d])
		# The roof runs up to the ridge in a slack curve.
		var ra: Vector3 = rim.call(a)
		var rb: Vector3 = rim.call(b)
		var ta := Vector3(clampf(a.x, -hx * .42, hx * .42), ridge, 0)
		var tb := Vector3(clampf(b.x, -hx * .42, hx * .42), ridge, 0)
		for k in 5:
			var u := k / 5.0
			var v := (k + 1) / 5.0
			var su := Vector3.DOWN * sin(u * PI) * .22
			var sv := Vector3.DOWN * sin(v * PI) * .22
			var c := cloth.darkened(.3 - u * .3)
			var d := cloth.darkened(.3 - v * .3)
			_tri(out, ra.lerp(ta, u) + su, rb.lerp(tb, u) + su, rb.lerp(tb, v) + sv, away + Vector3.UP, [c, c, d])
			_tri(out, ra.lerp(ta, u) + su, rb.lerp(tb, v) + sv, ra.lerp(ta, v) + sv, away + Vector3.UP, [c, d, d])
		var drop := cloth.darkened(.22)
		_tri(out, ra, rb, (ra + rb) * .5 + Vector3.DOWN * .36, away, [drop, drop, drop.darkened(.2)])
	var visual := MeshInstance3D.new()
	visual.name = "tent_canvas"
	visual.mesh = out.commit()
	visual.material_override = canvas()
	visual.position = middle
	parent.add_child(visual)


static func build(game, root: Node3D, rt: Dictionary) -> void:
	var gm: Dictionary = game.mats
	var kit := gm.duplicate()
	kit.paint = Fittings.paint()
	for spec: Array in [["warm", gm.timber], ["ashlar", gm.stone]]:
		kit[spec[0]] = spec[1].duplicate()
		kit[spec[0]].vertex_color_use_as_albedo = true
	kit.vein = StandardMaterial3D.new()
	kit.vein.albedo_color = Color("12363a")
	kit.vein.emission_enabled = true
	kit.vein.emission = Color("58cfc6")
	kit.vein.emission_energy_multiplier = .85
	kit.lit = StandardMaterial3D.new()
	kit.lit.albedo_color = Color("7a4620")
	kit.lit.emission_enabled = true
	kit.lit.emission = Color("ff9d4c")
	kit.lit.emission_energy_multiplier = 1.5
	_camp(root, kit)
	_nave(root, kit)
	_wall(root, kit, rt)


static func _camp(root: Node3D, kit: Dictionary) -> void:
	var f := Fittings.new()
	for side: float in [-1.0, 1.0]:
		var at := Vector3(side * 8, 0, 31)
		tent(root, at, Vector2(6.3, 5.3), 2.9, 5.0, Color("6d2a2f"), Color("93836f"))
		for x: float in [-1.35, 1.35]:
			f.rod("warm", at + Vector3(x, 4.7, 0), at + Vector3(x, 5.6, 0), .06, 6)
			f.rod("brass", at + Vector3(x, 5.6, 0), at + Vector3(x, 5.85, 0), .09, 6, Color.WHITE, .01)
			f.box("paint", at + Vector3(x + .3, 5.42, 0), Vector3(.56, .3, .02), Basis(Vector3.UP, .4), Color("7e3034"))
		# Corner poles, guy ropes and pegs, on the sides away from the path.
		for z: float in [-2.75, 2.75]:
			for x: float in [-3.25, 3.25]:
				f.rod("warm", at + Vector3(x, 0, z), at + Vector3(x, 3.1, z), .06, 6)
			for x: float in [-1.6, .4, 2.6]:
				if side < 0 and z > 0 and x == .4:
					continue  # The pay counter takes the middle guy rope.
				var top := at + Vector3(side * x, 2.95, z * 1.03)
				var peg := at + Vector3(side * x, 0, z * 1.52)
				f.rod("paint", top, peg, .014, 4, Color("8d7f63"))
				f.rod("warm", peg - Vector3(0, .05, 0), peg + Vector3(0, .26, signf(z) * .09), .035, 4)
		for z: float in [-1.5, 1.5]:
			var top := at + Vector3(side * 3.35, 2.95, z)
			var peg := at + Vector3(side * 4.7, 0, z)
			f.rod("paint", top, peg, .014, 4, Color("8d7f63"))
			f.rod("warm", peg, peg + Vector3(side * .09, .26, 0), .035, 4)
		# The way in: a parted flap with lamplight behind it.
		var door := at + Vector3(-side * 3.24, 0, -.4)
		f.box("lit", door + Vector3(0, 1.15, 0), Vector3(.03, 2.3, .34))
		for lean: float in [-1.0, 1.0]:
			f.box("paint", door + Vector3(-side * .05, 1.2, lean * .36), Vector3(.04, 2.42, .5), Basis(Vector3.RIGHT, lean * .09), Color("594a40"))
		# Baggage along the outer wall.
		for i in 4:
			var bag := at + Vector3(side * 3.9, .22, -1.9 + i * 1.1)
			f.rod("paint", bag - Vector3(0, 0, .34), bag + Vector3(0, 0, .34), .21, 8, Color(["5b5040", "4a3c38", "6a5c48", "3f4441"][i]))
			for z: float in [-.18, .18]:
				f.rod("warm", bag + Vector3(0, 0, z - .025), bag + Vector3(0, 0, z + .025), .22, 8, Color(.4, .34, .3))
	# Plank joins and the nails that hold them.
	for side: float in [-1.0, 1.0]:
		for i in 9:
			var z := 36.0 - i * 1.45
			for k in 3:
				f.box("iron", Vector3(side * (.5 + k * 1.13), .035, z), Vector3(.05, .008, 1.2))
	f.build(root, kit, "camp", false, 60.0)


static func _nave(root: Node3D, kit: Dictionary) -> void:
	var f := Fittings.new()
	var grown := SurfaceTool.new()
	grown.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1671
	for side: float in [-1.0, 1.0]:
		for i in 4:
			var p := Vector3(side * 12, 0, -31 - i * 9)
			f.rod("ashlar", p, p + Vector3.UP * .8, 2.95, 8, Color(.6, .58, .62), 2.8)
			for spec: Array in [[2.0, .3], [9.6, .3], [13.2, .5]]:
				f.rod("ashlar", p + Vector3.UP * spec[0], p + Vector3.UP * (spec[0] + spec[1]), 2.62, 8, Color(.62, .6, .64))
				f.rod("vein", p + Vector3.UP * (spec[0] + spec[1]), p + Vector3.UP * (spec[0] + spec[1] + .06), 2.58, 8)
			for k in 8:
				var turn := Basis(Vector3.UP, TAU * k / 8.0)
				var out := turn * Vector3.RIGHT
				f.rod("ashlar", p + out * 2.42 + Vector3.UP * .8, p + out * 2.42 + Vector3.UP * 13.4, .17, 5, Color(.68, .66, .7))
				# Slits between the ribs, a few still burning cold.
				var face := Basis(Vector3.UP, TAU * (k + .5) / 8.0)
				var wall := face * Vector3(2.25, 0, 0)
				for y: float in [5.6, 11.2]:
					var live := (k + i * 3 + int(y)) % 5 == 0
					f.box("vein" if live else "paint", p + wall + Vector3.UP * y, Vector3(.05, 1.9, .3), face, Color("0c0b10"))
					f.box("ashlar", p + wall * 1.02 + Vector3.UP * (y + 1.05), Vector3(.2, .18, .7), face, Color(.7, .68, .72))
					f.box("ashlar", p + wall * 1.02 + Vector3.UP * (y - 1.02), Vector3(.24, .14, .7), face, Color(.7, .68, .72))
				# The broken crown: some ribs still meet, some stop short.
				var top := p + Vector3.UP * 13.6
				var whole := (k + i) % 3 != 0
				f.rod("ashlar", top + out * 2.4, top + out * 1.9 + Vector3.UP * 2.6, .2, 5, Color(.64, .62, .66))
				if whole:
					f.rod("ashlar", top + out * 1.9 + Vector3.UP * 2.6, top + out * .3 + Vector3.UP * 5.4, .17, 5, Color(.64, .62, .66), .09)
			# Glass has grown up through it.
			for k in 9:
				var way := Vector3(rng.randf_range(-.5, .5), 1, rng.randf_range(-.5, .5)) if k else Vector3.UP
				shard(grown, p + Vector3(rng.randf_range(-1, 1), 13.4, rng.randf_range(-1, 1)) * Vector3(1.2 if k else 0.0, 1, 1.2 if k else 0.0), way, 6.6 if k == 0 else rng.randf_range(1.8, 4.2), .62 if k == 0 else rng.randf_range(.2, .4), .14, .35 if k == 0 else .1, 6)
			for k in 5:
				var way := Vector3(rng.randf_range(-1, 1), rng.randf_range(.7, 1.4), rng.randf_range(-1, 1))
				var round_foot := Vector3.RIGHT.rotated(Vector3.UP, rng.randf() * TAU) * 2.7
				shard(grown, p + round_foot, way, rng.randf_range(.5, 1.3), rng.randf_range(.07, .14), .8 if k % 2 else .12, .1, 5)
			# Vault ribs over the nave. The keystones have gone from two of them.
			var last := p + Vector3(-side * 2.3, 13.3, 0)
			var spans := 8 if i in [0, 2] else 6
			for k in spans:
				var u := (k + 1) / 8.0
				var next := Vector3(side * 9.7 * (1.0 - u), 13.3 + 6.4 * sin(u * PI * .5), p.z)
				f.rod("ashlar", last, next, .42, 6, Color(.62, .6, .66))
				f.rod("ashlar", last + Vector3.DOWN * .42, next + Vector3.DOWN * .42, .16, 5, Color(.74, .72, .76))
				last = next
			if spans == 8 and side > 0:
				f.rod("ashlar", last + Vector3.DOWN * 1.0, last + Vector3.UP * .5, .75, 8, Color(.7, .68, .72), .6)
				f.rod("vein", last + Vector3.DOWN * 1.06, last + Vector3.DOWN * 1.0, .4, 8)
	f.build(root, kit, "nave")
	var visual := MeshInstance3D.new()
	visual.name = "crown_glass"
	visual.mesh = grown.commit()
	visual.material_override = glass()
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(visual)


static func _wall(root: Node3D, kit: Dictionary, rt: Dictionary) -> void:
	var f := Fittings.new()
	# The fallen tower, round again: drums, bands and a dark hollow at each end.
	for i in 5:
		var x := 6.0 + i * 2.8
		f.rod("ashlar", Vector3(x, 1.62, 10), Vector3(x + 2.76, 1.62, 10), 1.74, 14, Color(.8, .78, .82) if i % 2 else Color(.7, .68, .73))
		f.rod("ashlar", Vector3(x - .16, 1.62, 10), Vector3(x + .16, 1.62, 10), 1.9, 14, Color(.6, .58, .63))
	for side: float in [-1.0, 1.0]:
		var end := Vector3(13 + side * 7, 1.62, 10)
		f.rod("paint", end, end + Vector3.RIGHT * side * .05, 1.3, 14, Color("0b090d"))
		for i in 9:
			var way := Vector3.UP.rotated(Vector3.RIGHT, TAU * i / 9.0)
			f.box("ashlar", end + way * 1.5 + Vector3.RIGHT * side * (.1 + (i * 5 % 4) * .1), Vector3(.5 + (i * 3 % 4) * .16, .44, .8), Basis(Vector3.RIGHT, TAU * i / 9.0), Color(.66, .64, .69))
	f.build(root, kit, "fallen_tower")
	# The leaves of the Listening Wall are shaped like the inside of an ear.
	for i in 2:
		var side := 1.0 if i else -1.0
		for face: float in [-1.0, 1.0]:
			for ring in 5:
				var radius := .55 + ring * .72
				var steps := 6 + ring * 3
				for k in steps:
					var a := -PI * .5 + PI * k / steps
					var b := -PI * .5 + PI * (k + 1) / steps
					var kind := "vein" if ring == 1 else "ashlar"
					f.rod(kind, Vector3(-side * 2 + side * cos(a) * radius, sin(a) * radius * 1.25, face * .5), Vector3(-side * 2 + side * cos(b) * radius, sin(b) * radius * 1.25, face * .5), .06 if ring == 1 else .13, 5, Color(.5, .56, .62))
			f.box("ashlar", Vector3(0, 4.75, face * .52), Vector3(3.96, .5, .16), Basis.IDENTITY, Color(.5, .54, .6))
			f.box("ashlar", Vector3(0, -4.65, face * .52), Vector3(3.96, .6, .16), Basis.IDENTITY, Color(.45, .5, .56))
		f.build(rt.gates[i], kit, "ear")
