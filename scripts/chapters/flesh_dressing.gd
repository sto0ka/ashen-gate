extends RefCounted

## Chapter XIV's own finish: porous bone, wet hide stretched on ribs, vertebrae, pleated
## bellows and the sacs that breathe in the lung vault. Nothing here collides or is read
## by the rules.
const L = preload("res://scripts/level_builder.gd")
const Fittings = preload("res://scripts/fittings.gd")
const Grown = preload("res://scripts/chapters/orchard_dressing.gd")
const Lung = preload("res://scripts/chapters/flesh_lung.gd")
const Loom = preload("res://scripts/chapters/flesh_loom.gd")
const Core = preload("res://scripts/chapters/flesh_core.gd")

static var _skins := {}


static func build(game, root: Node3D) -> void:
	var holder := Node3D.new()
	holder.name = "flesh_dressing"
	root.add_child(holder)
	var gm: Dictionary = game.mats
	var lung: Dictionary = root.get_meta(Lung.META_KEY)
	var loom: Dictionary = root.get_meta(Loom.META_KEY)
	var core: Dictionary = root.get_meta(Core.META_KEY)
	for spec: Array in [[lung.mats.ivory, "b3a285"], [loom.mats.ivory, "b3a285"], [loom.mats.bone, "a2927a"], [core.mats.ivory, "ab9a7e"], [core.mats.rib, "9d8a74"]]:
		bone(spec[0], Color(spec[1]))
	for spec: Array in [[lung.mats.flesh, "c06a6c", .1], [lung.mats.wine, "8a3a4a", 0.0], [lung.mats.dark, "6a3c44", 0.0], [loom.mats.wine, "a84858", .12],
			[core.mats.flesh, "b85a5e", .08], [core.mats.artery, "8a3a46", 0.0], [core.mats.dark_flesh, "6c4048", 0.0]]:
		hide(spec[0], Color(spec[1]), spec[2])
	_masonry(root, gm)
	var kit := {"bone": bone(StandardMaterial3D.new(), Color("ab9b80")), "hide": hide(StandardMaterial3D.new(), Color("b0606a")), "sinew": hide(StandardMaterial3D.new(), Color("9a4450")),
		"brass": gm.brass, "iron": gm.iron, "cyan": loom.mats.cyan, "copper": gm.copper}
	_loom(root, holder, loom, kit)
	_lung(root, holder, lung, kit)
	_hall(root, holder, kit)
	_creepers(holder, kit)
	for part: GeometryInstance3D in holder.find_children("*", "GeometryInstance3D", true, false):
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The wings are closed rooms: nothing in them is drawn from the far end of the hall.
	for label: String in ["creepers*", "bone_joists", "alveoli*", "stretched_hide", "bent_ribs", "laces*", "harness*", "bone_rib", "vertebrae", "processes", "knuckle", "heart_vessels"]:
		for part: GeometryInstance3D in root.find_children(label, "GeometryInstance3D", true, false):
			part.visibility_range_end = 30.0 + part.get_aabb().size.length() * .4


# --- Skins -----------------------------------------------------------------------

static func _noise(kind: int, pitch: float, octaves: int, ramp: Array, bump := 0.0) -> NoiseTexture2D:
	var key := "%d %f %d %f %s" % [kind, pitch, octaves, bump, ramp]
	if _skins.has(key):
		return _skins[key]
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_CELLULAR if kind == 1 else FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.fractal_type = FastNoiseLite.FRACTAL_RIDGED if kind == 2 else FastNoiseLite.FRACTAL_FBM
	noise.frequency = pitch
	noise.fractal_octaves = octaves
	noise.domain_warp_enabled = true
	noise.domain_warp_amplitude = 14.0
	noise.domain_warp_frequency = .012
	var out := NoiseTexture2D.new()
	out.width = 384
	out.height = 384
	out.seamless = true
	out.generate_mipmaps = true
	out.noise = noise
	if bump > 0.0:
		out.as_normal_map = true
		out.bump_strength = bump
	else:
		var colors := Gradient.new()
		colors.offsets = PackedFloat32Array(ramp.map(func(stop): return stop[0]))
		colors.colors = PackedColorArray(ramp.map(func(stop): return Color(stop[1])))
		out.color_ramp = colors
	_skins[key] = out
	return out


## Old bone: porous, yellowed in the hollows, stained where it meets the floor.
static func bone(mat: StandardMaterial3D, tint: Color) -> StandardMaterial3D:
	mat.albedo_color = tint
	mat.albedo_texture = _noise(0, .02, 5, [[0.0, "6f5f50"], [.3, "a89b88"], [.5, "cfc4b0"], [.72, "e2d8c6"], [1.0, "f2ead9"]])
	mat.normal_enabled = true
	mat.normal_texture = _noise(1, .06, 4, [], 5.0)
	mat.normal_scale = .55
	mat.uv1_triplanar = true
	# Grain runs with the bone: long upright, tight across it.
	mat.uv1_scale = Vector3(.85, .2, .85)
	mat.emission_enabled = false
	mat.metallic = 0.0
	mat.roughness = .68
	return mat


## Wet hide: dark meat with pale tendon running through it.
static func hide(mat: StandardMaterial3D, tint: Color, glow := 0.0) -> StandardMaterial3D:
	mat.albedo_color = tint
	mat.albedo_texture = _noise(2, .011, 4, [[0.0, "4a2026"], [.45, "85424a"], [.72, "b9777a"], [.9, "e8c0b0"], [1.0, "f6dfd0"]])
	mat.normal_enabled = true
	mat.normal_texture = _noise(2, .011, 4, [], 9.0)
	mat.normal_scale = .7
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3(.36, .36, .36)
	mat.metallic = 0.0
	mat.metallic_specular = .35
	mat.roughness = .52
	mat.emission_enabled = glow > 0.0
	if glow > 0.0:
		mat.emission = tint
		mat.emission_texture = mat.albedo_texture
		mat.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
		mat.emission_energy_multiplier = glow * 8.0
	return mat


## The big walls were black. Each room gets courses of its own colour.
static func _masonry(root: Node3D, gm: Dictionary) -> void:
	var looks := {}
	for spec: Array in [["hall", "9a7c86"], ["lung", "7f9086"], ["loom", "7f8a9c"], ["core", "a07a74"]]:
		var look: StandardMaterial3D = gm.dark.duplicate()
		look.albedo_color = Color(spec[1])
		looks[spec[0]] = look
	for visual: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if visual.material_override not in [gm.basalt, gm.dark] or not visual.mesh is BoxMesh:
			continue
		var size := (visual.mesh as BoxMesh).size
		if maxf(size.x, size.z) < 3.0 or size.y < 1.0 and size.x * size.z < 200.0:
			continue
		var at := visual.global_position
		visual.material_override = looks.core if at.z < -16.0 else looks.lung if at.x < -11.95 else looks.loom if at.x > 11.95 else looks.hall


# --- Nerve loom ------------------------------------------------------------------

static func _loom(root: Node3D, holder: Node3D, rt: Dictionary, kit: Dictionary) -> void:
	var home: Node3D = root.get_node("FleshLoom")
	for id: String in ["screen_a", "screen_b", "screen_c"]:
		_stretched(home.get_node(id), Vector3(1.0, 4.0, 7.0), kit, 5)
	var frame: Node3D = rt.rib_frame
	for side: int in [-1, 1]:
		var plate: Node3D = frame.get_node("plate_%d" % side)
		_stretched(plate, Vector3(17.0, 2.6, .3), kit, 7)
		# Nerve threads run from the hide up to the ceiling, one bundle to each rib bay.
		var threads := Fittings.new()
		for i in 34:
			var x := -8.25 + i * .5
			threads.rod("cyan" if i % 5 == 2 else "sinew", Vector3(x, 1.15, 0), Vector3(x + .22 * sin(i * 1.7), 3.55, side * .32), .013 if i % 5 == 2 else .02, 4)
		threads.build(plate, kit, "harness")
	for post: Node in frame.get_children():
		if not str(post.name).begins_with("rib_"):
			continue
		Grown.hide(post)
		var out := Grown.begin()
		var way := signf((post as Node3D).position.z)
		Grown.limb(out, [Vector3(0, -2.6, way * .35), Vector3(0, -1.4, way * .55), Vector3(0, .6, way * .42), Vector3(0, 2.1, way * -.1), Vector3(0, 3.1, way * -.95)], [.24, .16, .14, .12, .06], 9)
		Grown.add(post, "bone_rib", out, kit.bone)
	# The brain-stem is a column of vertebrae.
	var spine: Node3D = home.get_node("spine")
	Grown.hide(spine)
	var column := ArrayMesh.new()
	var line: Array = []
	for i in 9:
		var y := -2.6 + i * .575
		line.append_array([Vector2(.34, y), Vector2(.52, y + .06), Vector2(.55, y + .2), Vector2(.42, y + .3), Vector2(.52, y + .42), Vector2(.36, y + .5)])
	L._add_turned(column, line, kit.bone, 22)
	var look := MeshInstance3D.new()
	look.name = "vertebrae"
	look.mesh = column
	spine.add_child(look)
	var prongs := Grown.begin()
	for i in 9:
		var y := -2.38 + i * .575
		for k in 3:
			var out_way := Vector3.RIGHT.rotated(Vector3.UP, PI * .5 + k * TAU / 3.0)
			Grown.limb(prongs, [Vector3.UP * y + out_way * .4, Vector3.UP * (y - .04) + out_way * .72, Vector3.UP * (y - .2) + out_way * .95], [.13, .09, .035], 7, 2)
	Grown.add(spine, "processes", prongs, kit.bone)
	for i in 4:
		var foot := home.get_node_or_null("ganglion_ped_%d" % i) as Node3D
		if foot != null:
			_pedestal(foot, .5, 1.1, kit)
	var heart := home.get_node_or_null("loom_heart") as Node3D
	if heart != null:
		var vessels := Grown.begin()
		var from := heart.position
		for i in 5:
			var a := i * TAU / 5.0 + .4
			var way := Vector3(cos(a), 0, sin(a))
			Grown.limb(vessels, [from + way * .45, from + way * .8 + Vector3.DOWN * .3, from + way * .95 + Vector3.DOWN * .75, from + way * 1.5 + Vector3.DOWN * .97], [.13, .11, .09, .04], 7)
		Grown.limb(vessels, [from + Vector3(0, .5, -.1), from + Vector3(0, 1.0, -.5), from + Vector3(0, 1.3, -.95)], [.2, .17, .15], 9)
		Grown.add(home, "heart_vessels", vessels, kit.sinew)


## A box screen becomes hide stretched over bent bones: same footprint, same height.
static func _stretched(part: Node3D, size: Vector3, kit: Dictionary, bays: int) -> void:
	Grown.hide(part)
	var turned := size.x > size.z
	var wide := maxf(size.x, size.z)
	var deep := minf(size.x, size.z)
	var out := Grown.begin()
	out.set_smooth_group(0)
	var columns := bays * 6
	var rows := 6
	for face: float in [-1.0, 1.0]:
		var at := func(i: int, j: int) -> Vector3:
			var bay := float(i) / 6.0
			var taut := absf(cos(PI * bay))
			var up := float(j) / rows
			var sag := (1.0 - taut) * (.09 if j == rows else -.07 if j == 0 else 0.0)
			var skin := face * deep * (.15 + .27 * taut + .06 * sin(up * PI))
			var along := (float(i) / columns - .5) * wide * .985
			var point := Vector3(skin, (up - .5) * size.y * .985 - sag * size.y * .3, along)
			return Vector3(point.z, point.y, point.x) if turned else point
		for i in columns:
			for j in rows:
				var quad := [at.call(i, j), at.call(i, j + 1), at.call(i + 1, j + 1), at.call(i, j), at.call(i + 1, j + 1), at.call(i + 1, j)]
				if (face > 0.0) == turned:
					quad.reverse()
				for point: Vector3 in quad:
					out.set_uv(Vector2(point.x + point.z, point.y))
					out.add_vertex(point)
	out.generate_normals()
	Grown.add(part, "stretched_hide", out, kit.hide)
	var ribs := Grown.begin()
	var laces := Fittings.new()
	for i in bays + 1:
		var along := (float(i) / bays - .5) * wide * .985
		var place := func(across: float, y: float, shift := 0.0) -> Vector3:
			return Vector3(along + shift, y, across) if turned else Vector3(across, y, along + shift)
		var low := -size.y * .5
		var high := size.y * .5
		var bow := deep * .5
		var thick := clampf(deep * .16, .06, .13)
		for face: float in [-1.0, 1.0]:
			Grown.limb(ribs, [place.call(face * bow * .7, low), place.call(face * bow * .98, low + size.y * .3), place.call(face * bow * .9, high - size.y * .2), place.call(face * bow * .35, high + .12)], [thick * 1.35, thick, thick * .9, thick * .7], 8)
		Grown.limb(ribs, [place.call(-bow * .5, high + .06), place.call(0.0, high + .2), place.call(bow * .5, high + .06)], [thick * .7, thick * .9, thick * .7], 7)
		for k in 4:
			var y := low + size.y * (.16 + .22 * k)
			laces.box("sinew", place.call(0.0, y), (Vector3(.05 + thick * 2.2, .05, deep * 1.02) if turned else Vector3(deep * 1.02, .05, .05 + thick * 2.2)))
	Grown.add(part, "bent_ribs", ribs, kit.bone)
	laces.build(part, kit, "laces")


static func _pedestal(foot: Node3D, radius: float, tall: float, kit: Dictionary) -> void:
	Grown.hide(foot)
	var mesh := ArrayMesh.new()
	var half := tall * .5
	L._add_turned(mesh, [Vector2(radius * 1.12, -half), Vector2(radius * 1.1, -half + .1), Vector2(radius * .72, -half + .24), Vector2(radius * .56, -.02), Vector2(radius * .62, half * .4), Vector2(radius * .95, half - .14), Vector2(radius, half - .04), Vector2(radius * .9, half), Vector2(0, half)], kit.bone, 20)
	var look := MeshInstance3D.new()
	look.name = "knuckle"
	look.mesh = mesh
	foot.add_child(look)


# --- Lungs -----------------------------------------------------------------------

static func _lung(root: Node3D, holder: Node3D, rt: Dictionary, kit: Dictionary) -> void:
	# The bag folds like a bellows; the chapter scales the same node.
	var bag: Node3D = rt.bellows_bag
	_look(bag).mesh = _pleats(Vector3(1.6, 1.7, 6.4), 9)
	var gate: Node3D = rt.gate
	_stretched(gate, Lung.GATE_SIZE, kit, 4)
	# Bone joists carry the walkways.
	var joists := Grown.begin()
	for z: float in range(-12, 14, 3):
		Grown.limb(joists, [Vector3(-51.4, 5.2, z), Vector3(-49.5, 5.62, z), Vector3(-44, 5.64, z), Vector3(-39.6, 5.68, z)], [.24, .17, .15, .2], 8)
	for z: float in range(-10, 12, 4):
		Grown.limb(joists, [Vector3(-51.4, 2.2, z), Vector3(-50.2, 2.66, z), Vector3(-46.3, 2.72, z)], [.2, .14, .12], 8)
	Grown.add(holder, "bone_joists", joists, kit.bone)
	# Alveoli: sacs in bunches between the vault ribs, with a dim light inside each one.
	var sac := SphereMesh.new()
	sac.radius = .5
	sac.height = 1.0
	sac.radial_segments = 10
	sac.rings = 5
	var wet := ShaderMaterial.new()
	wet.shader = preload("res://shaders/alveoli.gdshader")
	var stems := Grown.begin()
	var spots: Array[Transform3D] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 1408
	for z: float in [-9.0, -3.0, 3.0, 9.0]:
		for x: float in [-45.5, -34.5, -27.0, -19.5]:
			var top := Vector3(x + rng.randf_range(-.8, .8), Lung.WALL_H, z + rng.randf_range(-.5, .5))
			var low := top + Vector3(rng.randf_range(-.3, .3), -1.0, rng.randf_range(-.3, .3))
			Grown.limb(stems, [top, top.lerp(low, .5) + Vector3(.14, 0, .1), low], [.17, .1, .07], 6)
			for i in 15:
				var way := Vector3(rng.randfn(0, .5), rng.randf_range(-.62, .5), rng.randfn(0, .5))
				var wide := rng.randf_range(.34, .72)
				spots.append(Transform3D(Basis.from_scale(Vector3(wide, wide * 1.12, wide)), low + way))
	Grown.add(holder, "alveoli_stems", stems, kit.sinew)
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = sac
	many.instance_count = spots.size()
	for i in spots.size():
		many.set_instance_transform(i, spots[i])
	var bunch := MultiMeshInstance3D.new()
	bunch.name = "alveoli"
	bunch.multimesh = many
	bunch.material_override = wet
	bunch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(bunch)


static func _pleats(size: Vector3, folds: int) -> ArrayMesh:
	var out := Grown.begin()
	out.set_smooth_group(0)
	var around := 28
	var steps := folds * 4
	var at := func(i: int, k: int) -> Vector3:
		var fold := .5 + .5 * cos(TAU * i / 4.0)
		var a := TAU * k / around
		var end := 1.0 - .22 * pow(absf(2.0 * i / steps - 1.0), 6.0)
		var round_x := signf(cos(a)) * pow(absf(cos(a)), .55)
		var round_y := signf(sin(a)) * pow(absf(sin(a)), .55)
		return Vector3(round_x * size.x * .5, round_y * size.y * .5, 0) * (.8 + .22 * fold) * end + Vector3(0, 0, (float(i) / steps - .5) * size.z)
	for i in steps:
		for k in around:
			for point: Vector3 in [at.call(i, k), at.call(i + 1, k + 1), at.call(i, k + 1), at.call(i, k), at.call(i + 1, k), at.call(i + 1, k + 1)]:
				out.add_vertex(point)
	out.generate_normals()
	return out.commit()


# --- The breathing hall ----------------------------------------------------------

static func _hall(root: Node3D, holder: Node3D, kit: Dictionary) -> void:
	# A band of hide laced along the foot of the front wall, and marrow pipes over the doors.
	var out := Fittings.new()
	for side: float in [-1.0, 1.0]:
		for i in 5:
			var x := side * (4.6 + i * 1.6)
			out.pipe("copper", [Vector3(x, .1, -15.42), Vector3(x, 1.1, -15.42), Vector3(x + side * .3, 1.7, -15.42), Vector3(x + side * .3, 6.8, -15.42)], .09, 8)
			out.hoop("brass", Vector3(x, .75, -15.42), .11, .1, .04, 10)
			out.hoop("brass", Vector3(x + side * .3, 4.9, -15.42), .11, .1, .04, 10)
	# The operator's screen is a braced partition, not a slab.
	for part: Array in [[Vector3(6.26, 1.86, 26), Vector3(.41, 3.72, 6)], [Vector3(9.1, 1.86, 28.76), Vector3(5.4, 3.72, .38)]]:
		var at: Vector3 = part[0]
		var size: Vector3 = part[1]
		var long := Vector3.BACK if size.z > size.x else Vector3.RIGHT
		var deep := Vector3.RIGHT if size.z > size.x else Vector3.BACK
		var wide := maxf(size.x, size.z)
		out.box("iron", at + Vector3.UP * 1.9, long * (wide + .16) + deep * .56 + Vector3.UP * .14)
		out.box("iron", at + Vector3.DOWN * 1.74, long * (wide + .16) + deep * .56 + Vector3.UP * .24)
		for i in 5:
			var along := (i / 4.0 - .5) * (wide - .1)
			for face: float in [-1.0, 1.0]:
				out.box("iron", at + long * along + deep * face * .225, long * .16 + deep * .07 + Vector3.UP * 3.5)
				for y: float in [-1.35, -.45, .45, 1.35]:
					out.rivet("brass", at + long * along + deep * face * .26 + Vector3.UP * y, deep * face, .04)
	out.build(holder, kit, "front_pipes")
	# Marrow hangs in the ribs' own colour, so the arches read as grown and not as painted pipe.
	for rib: Node3D in root.get_meta("thorax").ribs:
		for visual: MeshInstance3D in rib.find_children("*", "MeshInstance3D", true, false):
			var now := visual.material_override as StandardMaterial3D
			if now != null and not now.emission_enabled and now.albedo_color.is_equal_approx(Color("d0bb92")):
				visual.material_override = kit.bone


## Tendons and vessels climb out of the floor along the big walls.
static func _creepers(holder: Node3D, kit: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1431
	var rooms := {}
	# Foot of the wall, the direction out of it, how high it may climb.
	var spots: Array = []
	for x: float in [-47.0, -40.0, -34.0, -18.0]:
		spots.append([Vector3(x, 0, 15.45), Vector3.FORWARD, 7.0])
	for x: float in [-44.0, -36.5, -18.0]:
		spots.append([Vector3(x, 0, -15.45), Vector3.BACK, 7.0])
	for x: float in [16.0, 23.5, 31.0, 38.0]:
		spots.append([Vector3(x, 0, 15.45), Vector3.FORWARD, 5.0])
	for x: float in [21.5, 28.0, 36.5, 45.0]:
		spots.append([Vector3(x, 0, -15.45), Vector3.BACK, 5.0])
	for z: float in [-21.5, -26.5, -46.5]:
		spots.append([Vector3(-15.4, 1.5, z), Vector3.RIGHT, 5.6])
		spots.append([Vector3(15.4, 1.5, z), Vector3.LEFT, 5.6])
	for spot: Array in spots:
		var foot: Vector3 = spot[0]
		# One mesh to a wall, so a room behind you costs nothing.
		var wall := "%s %s" % ["core" if foot.z < -16.0 else "lung" if foot.x < -12.0 else "loom", spot[1]]
		if not rooms.has(wall):
			rooms[wall] = Grown.begin()
		var meat: SurfaceTool = rooms[wall]
		var way: Vector3 = spot[1]
		var along := way.cross(Vector3.UP)
		for i in 5:
			var from := foot + along * rng.randf_range(-.9, .9) + way * rng.randf_range(.15, .4)
			var tall: float = spot[2] * rng.randf_range(.45, 1.0)
			var line := [from, foot + along * rng.randf_range(-.7, .7) + Vector3.UP * tall * .3 + way * .1]
			for k in 3:
				line.append(foot + along * rng.randf_range(-1.5, 1.5) * (.6 + k * .3) + Vector3.UP * tall * (.52 + .24 * k) + way * .05)
			var girth := rng.randf_range(.09, .2)
			Grown.limb(meat, line, [girth * 1.5, girth, girth * .75, girth * .5, girth * .14], 6, 2)
	for wall: String in rooms:
		Grown.add(holder, "creepers", rooms[wall], kit.sinew)


static func _look(part: Node) -> MeshInstance3D:
	if part is MeshInstance3D:
		return part
	for child in part.get_children():
		if child is MeshInstance3D:
			return child
	return null
