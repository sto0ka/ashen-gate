extends RefCounted

## Chapter V's own finish: grown trees, the tiled ward, iron beds and the root knot.
## Nothing here collides or is read by the rules.
const L = preload("res://scripts/level_builder.gd")
const Fittings = preload("res://scripts/fittings.gd")
const Foliage = preload("res://scripts/foliage.gd")
const Canopy = preload("res://scripts/chapters/orchard_canopy.gd")
const BodyShape = preload("res://scripts/body_shape.gd")
const Court = preload("res://scripts/chapters/court_dressing.gd")
const Cast = preload("res://scripts/cast.gd")
const WARD := preload("res://shaders/ward_wall.gdshader")


# --- Wood ------------------------------------------------------------------------

static func bark(tint: Color, glow := Color.BLACK) -> StandardMaterial3D:
	Canopy._ensure_cached_assets()
	var mat := Canopy._make_bark_material()
	mat.vertex_color_use_as_albedo = false
	mat.albedo_color = tint
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3(.62, .62, .62)
	if glow != Color.BLACK:
		mat.emission_enabled = true
		mat.emission = glow
	return mat


static func begin() -> SurfaceTool:
	var out := SurfaceTool.new()
	out.begin(Mesh.PRIMITIVE_TRIANGLES)
	return out


static func add(parent: Node3D, label: String, out: SurfaceTool, mat: Material) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = label
	part.mesh = out.commit()
	part.material_override = mat
	parent.add_child(part)
	return part


## A limb that bends through its points instead of breaking at each one.
static func limb(out: SurfaceTool, points: Array, radii: Array, sides := 9, steps := 3) -> void:
	var line := []
	var girth := []
	for i in points.size() - 1:
		var before: Vector3 = points[maxi(i - 1, 0)]
		var after: Vector3 = points[mini(i + 2, points.size() - 1)]
		for k in steps:
			var t := float(k) / steps
			line.append((points[i] as Vector3).cubic_interpolate(points[i + 1], before, after, t))
			girth.append(lerpf(radii[i], radii[i + 1], t))
	line.append(points[-1])
	girth.append(radii[-1])
	Foliage._tube(out, line, girth, sides)


## A furrowed trunk whose flutes open into roots at the foot.
static func trunk(out: SurfaceTool, line: Array, radii: Array, lobes: int, turn: float, flare: float, sides := 40) -> void:
	var rings: Array[PackedVector3Array] = []
	for i in line.size():
		var up := float(i) / (line.size() - 1)
		var ring := PackedVector3Array()
		for k in sides:
			var a := TAU * k / sides
			var lobe := .5 + .5 * cos((a - turn - up * .5) * lobes)
			var r: float = radii[i] * (1.0 - .14 * (1.0 - lobe)) + flare * pow(lobe, 1.6) * pow(1.0 - up, 9.0)
			ring.append(line[i] + Vector3(cos(a) * r, 0, sin(a) * r))
		rings.append(ring)
	out.set_smooth_group(0)
	for i in line.size() - 1:
		for k in sides:
			var n := (k + 1) % sides
			for v: Vector3 in [rings[i][k], rings[i + 1][k], rings[i][n], rings[i][n], rings[i + 1][k], rings[i + 1][n]]:
				out.set_uv(Vector2.ZERO)
				out.add_vertex(v)
	out.index()
	out.generate_normals()


## A grafted tree in place of a post: trunk, roots over the floor, boughs up into the crown.
static func grafted(parent: Node3D, look: Material, tall: float, girth: float, tips: Array, seed_value: int, low := 0.0) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var stem := begin()
	var line := []
	var radii := []
	for i in 13:
		var t := i / 12.0
		line.append(Vector3(sin(t * 3.1 + seed_value) * .09, low + t * tall, cos(t * 2.3) * .08))
		radii.append(girth * lerpf(1.02, .66, t))
	trunk(stem, line, radii, 5, rng.randf() * TAU, girth * .5, 25)
	add(parent, "grown_trunk", stem, look)
	var wood := begin()
	var head: Vector3 = line[-1]
	for tip: Vector3 in tips:
		var out := Vector3(tip.x, 0, tip.z)
		var start: Vector3 = line[9 + rng.randi() % 3]
		limb(wood, [start, start.lerp(tip, .42) + out * .10 - Vector3.UP * .12, tip], [girth * .46, girth * .28, girth * .09], 8)
		for k in 2:
			var from := start.lerp(tip, .5 + .2 * k)
			limb(wood, [from, from + out.rotated(Vector3.UP, .9 - k * 1.8) * .35 + Vector3.UP * .25, from + out.rotated(Vector3.UP, 1.2 - k * 2.4) * .55 + Vector3.UP * .75], [girth * .2, girth * .12, girth * .03], 5, 2)
	limb(wood, [head - Vector3.UP * .3, head + Vector3(.1, .5, .05), head + Vector3(-.1, 1.2, .1)], [girth * .6, girth * .35, girth * .08], 8)
	for i in 6:
		var way := Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 6.0 + rng.randf_range(-.3, .3))
		var reach := girth * rng.randf_range(2.6, 4.2)
		limb(wood, [Vector3.UP * (low + girth * 1.1) + way * girth * .5, Vector3.UP * (low + girth * .35) + way * reach * .45, Vector3.UP * (low + .02) + way * reach + way.cross(Vector3.UP) * rng.randf_range(-.4, .4)], [girth * .42, girth * .26, girth * .05], 7)
	add(parent, "grown_boughs", wood, look)


## A shade of someone: the same painting as the living, washed pale and thinned at the hem.
static func shade(parent: Node3D, who: String, tint: Color, tall: float) -> Node3D:
	var spirit := Node3D.new()
	parent.add_child(spirit)
	Cast.paint(spirit, who, tall, {"wash": Color(tint, .62), "ghost": .75})
	return spirit


static func hide(part: Node) -> void:
	if part is MeshInstance3D:
		part.visible = false
	for child in part.get_children():
		if child is MeshInstance3D:
			child.visible = false


# --- The ward --------------------------------------------------------------------

## Glazed tile to shoulder height, limewash above it, brick where the damp got in.
static func ward(root: Node3D, m: Dictionary) -> void:
	var skin := ShaderMaterial.new()
	skin.shader = WARD
	for look: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if look.material_override == m.dark and look.mesh is BoxMesh and (look.mesh as BoxMesh).size.y > 1.1 and look.global_position.x < -18.0:
			look.material_override = skin
	var out := Fittings.new()
	for x: float in [-58, -51, -44, -37, -30, -23]:
		for side: float in [-1.0, 1.0]:
			out.box("timber", Vector3(x, 3.75, side * 15.29), Vector3(.34, 7.5, .22))
			out.box("dark", Vector3(x, .2, side * 15.27), Vector3(.44, .4, .28))
			out.box("timber", Vector3(x, 6.85, side * 14.72), Vector3(.2, 1.75, .2), Basis(Vector3.RIGHT, side * .82))
			out.rod("iron", Vector3(x, 7.0, side * 15.2), Vector3(x, 7.0, side * 15.12), .06, 6)
	# Purlins tie the open roof together.
	for z: float in [-10.5, 0.0, 10.5]:
		out.box("timber", Vector3(-40.5, 7.98, z), Vector3(36.0, .2, .26))
	for z: float in [-10.5, -5.5, 5.5, 10.5]:
		out.rod("stone", Vector3(-28, 0, z), Vector3(-28, .22, z), .56, 16)
		out.rod("stone", Vector3(-28, .22, z), Vector3(-28, .42, z), .5, 16, Color.WHITE, .4)
		out.rod("stone", Vector3(-28, 6.9, z), Vector3(-28, 7.2, z), .4, 16, Color.WHITE, .62)
		out.box("stone", Vector3(-28, 7.32, z), Vector3(1.3, .24, 1.3))
	var holder := Node3D.new()
	holder.name = "ward_dressing"
	root.add_child(holder)
	out.build(holder, m, "ward_frame", true)


## An iron ward bed with its sleeper under a blanket.
static func bed(root: Node3D, body: Node3D, at: Vector3, side: float, m: Dictionary, linen: Material) -> void:
	var out := Fittings.new()
	for end: float in [-1.0, 1.0]:
		var z := at.z + end * 1.02
		var tall := 1.18 if end == side else .86
		for x: float in [-.52, .52]:
			out.rod("iron", Vector3(at.x + x, 0, z), Vector3(at.x + x, tall, z), .028, 8)
			out.rod("brass", Vector3(at.x + x, tall, z), Vector3(at.x + x, tall + .07, z), .045, 8, Color.WHITE, .012)
		for y: float in [.34, tall - .06]:
			out.rod("iron", Vector3(at.x - .52, y, z), Vector3(at.x + .52, y, z), .02, 6)
		for i in 5:
			out.rod("iron", Vector3(at.x - .35 + i * .175, .34, z), Vector3(at.x - .35 + i * .175, tall - .06, z), .011, 5)
	for x: float in [-.52, .52]:
		out.box("iron", Vector3(at.x + x, .36, at.z), Vector3(.035, .07, 2.02))
	out.box("tick", Vector3(at.x, .5, at.z), Vector3(.98, .22, 1.96))
	var tick := StandardMaterial3D.new()
	tick.albedo_color = Color("8d8676")
	tick.roughness = 1.0
	var holder := Node3D.new()
	holder.name = "ward_bed"
	root.add_child(holder)
	out.build(holder, {"iron": m.iron, "brass": m.brass, "tick": tick}, "ward_bed", true)
	# The sleeper rides on the patient node, so it goes wherever the patient does.
	var wool := StandardMaterial3D.new()
	wool.albedo_color = Color("3b4744")
	wool.roughness = 1.0
	var skin := StandardMaterial3D.new()
	skin.albedo_color = Color("a58f80")
	skin.roughness = .8
	var blanket := BodyShape._begin()
	var toe := -side
	BodyShape._loft(blanket, [Vector3(0, -.08, side * .24), Vector3(0, -.07, side * .20), Vector3(0, -.05, 0), Vector3(0, -.06, toe * .4), Vector3(0, -.08, toe * .85), Vector3(0, -.03, toe * 1.12), Vector3(0, -.10, toe * 1.26)], [Vector2(.02, .02), Vector2(.40, .12), Vector2(.42, .15), Vector2(.38, .12), Vector2(.33, .09), Vector2(.31, .12), Vector2(.36, .02)], 20)
	var pillow := BodyShape._begin()
	BodyShape._loft(pillow, [Vector3(-.36, -.04, side * .46), Vector3(-.3, -.04, side * .46), Vector3(.3, -.04, side * .46), Vector3(.36, -.04, side * .46)], [Vector2(.04, .02), Vector2(.18, .07), Vector2(.18, .07), Vector2(.04, .02)], 12)
	var head := BodyShape._begin()
	BodyShape._head(head, head, Vector3(0, .10, side * .42), Vector3(0, .1, side).normalized(), Vector3.UP)
	for spec: Array in [["blanket", blanket, wool], ["pillow", pillow, linen], ["sleeper", head, skin]]:
		var part := MeshInstance3D.new()
		part.name = spec[0]
		part.mesh = BodyShape._end(spec[1])
		part.material_override = spec[2]
		body.add_child(part)


## The door the roots closed: a wall of them, not a block.
static func knot(body: Node3D, look: Material) -> void:
	hide(body)
	for child in body.get_children():
		if child is Node3D and child.get_child_count() > 0:
			hide(child)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4806
	var out := begin()
	for i in 19:
		var z := -1.88 + i * .209
		var x: float = [.02, .27, .12][i % 3]
		limb(out, [Vector3(x, -1.5, z + rng.randf_range(-.2, .2)), Vector3(x + rng.randf_range(-.1, .12), -.6, z + rng.randf_range(-.14, .14)), Vector3(x + rng.randf_range(-.08, .14), .4, z + rng.randf_range(-.14, .14)), Vector3(x, 1.5, z + rng.randf_range(-.2, .2))], [rng.randf_range(.2, .27), rng.randf_range(.15, .2), rng.randf_range(.14, .19), rng.randf_range(.18, .24)], 8)
	for i in 9:
		var y := -1.2 + i * .3
		var way := 1.0 if i % 2 else -1.0
		limb(out, [Vector3(.3, y, -1.95 * way), Vector3(.56, y + rng.randf_range(.1, .5), -.7 * way), Vector3(.52, y + rng.randf_range(-.4, .2), .6 * way), Vector3(.3, y + rng.randf_range(-.3, .5), 1.95 * way)], [.12, .13, .10, .06], 7)
	add(body, "root_wall", out, look)


static func surgeon(parent: Node3D) -> void:
	for child in parent.get_children():
		hide(child)
	var gown := StandardMaterial3D.new()
	gown.albedo_color = Color("77726a")
	gown.roughness = 1.0
	var figure := Court.robed(.67)
	figure.name = "surgeon_figure"
	figure.material_override = gown
	parent.add_child(figure)


## The mill's ear: a flared brass horn with a real mouth, a dark throat and riveted seams.
static func horn(part: Node3D, m: Dictionary) -> void:
	hide(part)
	var shell := ArrayMesh.new()
	L._add_turned(shell, [Vector2(.74, -1.05), Vector2(.78, -.6), Vector2(.88, -.1), Vector2(1.06, .4), Vector2(1.34, .8), Vector2(1.66, 1.02), Vector2(1.72, 1.06), Vector2(1.70, 1.12), Vector2(1.62, 1.08), Vector2(1.28, .84), Vector2(.98, .42), Vector2(.80, -.1), Vector2(.70, -.6)], m.brass, 36)
	L._add_turned(shell, [Vector2(.70, -.6), Vector2(.62, -.8), Vector2(.0, -.82)], m.dark, 36)
	var look := MeshInstance3D.new()
	look.name = "horn_shell"
	look.mesh = shell
	part.add_child(look)
	var out := Fittings.new()
	out.hoop("copper", Vector3(0, -.95, 0), .77, .16, .06, 28, 14)
	out.hoop("copper", Vector3(0, -.1, 0), .89, .10, .04, 28, 14)
	for i in 8:
		var a := TAU * i / 8.0
		var way := Vector3(cos(a), 0, sin(a))
		out.pipe("copper", [way * .80 + Vector3.UP * -.6, way * .91 + Vector3.UP * -.1, way * 1.09 + Vector3.UP * .4, way * 1.37 + Vector3.UP * .8, way * 1.66 + Vector3.UP * 1.0], .022, 5)
	# A grille of reeds across the throat.
	for i in 5:
		var x := -.4 + i * .2
		var half := sqrt(.72 * .72 - x * x)
		out.rod("iron", Vector3(x, -.35, -half), Vector3(x, -.35, half), .02, 5)
	out.build(part, m, "horn_trim")


## The windshaft's cast boss: stepped, ribbed and bolted, with a poll end through the middle.
static func hub_nose(hub: Node3D, m: Dictionary) -> void:
	var boss := ArrayMesh.new()
	L._add_turned(boss, [Vector2(0, -.1), Vector2(.78, -.1), Vector2(.80, .08), Vector2(.66, .14), Vector2(.62, .30), Vector2(.50, .42), Vector2(.44, .62), Vector2(.30, .74), Vector2(.27, .92), Vector2(.17, 1.0), Vector2(.0, 1.03)], m.iron, 24)
	var look := MeshInstance3D.new()
	look.name = "hub_nose"
	look.mesh = boss
	look.rotation.z = PI * .5
	hub.add_child(look)
	var out := Fittings.new()
	for i in 12:
		var a := TAU * i / 12.0
		out.rod("brass", Vector3(-.05, cos(a) * .70, sin(a) * .70), Vector3(-.17, cos(a) * .70, sin(a) * .70), .055, 6)
	for i in 4:
		var a := TAU * i / 4.0 + PI * .25
		var way := Vector3(0, cos(a), sin(a))
		out.rod("iron", way * .60 + Vector3(-.2, 0, 0), way * .26 + Vector3(-.86, 0, 0), .05, 5)
	out.build(hub, m, "hub_bolts")


# --- Leaves ----------------------------------------------------------------------

## One folded leaf, a unit long, lying flat.
static func leaf() -> ArrayMesh:
	var out := SurfaceTool.new()
	out.begin(Mesh.PRIMITIVE_TRIANGLES)
	var edge := [Vector2(0, -.5), Vector2(.2, -.3), Vector2(.5, -.22), Vector2(.3, 0), Vector2(.36, .2), Vector2(.14, .22), Vector2(0, .5)]
	for side: float in [-1.0, 1.0]:
		for i in edge.size() - 1:
			var a := Vector3(edge[i].x * side, absf(edge[i].x) * .8, edge[i].y)
			var b := Vector3(edge[i + 1].x * side, absf(edge[i + 1].x) * .8, edge[i + 1].y)
			for v: Vector3 in ([Vector3.ZERO, b, a] if side > 0.0 else [Vector3.ZERO, a, b]):
				out.set_normal(Vector3(-v.x * .8, 1, 0).normalized())
				out.add_vertex(v)
	return out.commit()


static func leaf_paint(tint: String) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(tint)
	mat.roughness = .85
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat
