extends RefCounted

## Chapter II's own finish: the escapement wheel, cast chimes, loose brickwork, the
## shutter's ironwork, small bells in the foundry and the belfry's crown of pinnacles.
## Nothing here collides or is read by the rules.
const L = preload("res://scripts/level_builder.gd")
const Fittings = preload("res://scripts/fittings.gd")
const BELFRY := Vector3(0, 9.5, -43.1)


static func build(game, root: Node3D) -> void:
	var holder := Node3D.new()
	holder.name = "tower_dressing"
	root.add_child(holder)
	_belfry(holder, game.mats)
	_foundry(game, root, holder)
	_lift(holder, game.mats)


## Copper let into the floor: visible, but clearly dead until it is powered.
static func cold_seam(game) -> StandardMaterial3D:
	var seam: StandardMaterial3D = game._material(Color("9e6941"), true)
	seam.emission_energy_multiplier = .4
	return seam


# The wheel turns about its own y axis and lies 0.6 deep.
static func gear(wheel: Node3D, m: Dictionary) -> void:
	for part in wheel.get_children():
		if str(part.name).begins_with("gear_tooth") or not part is CollisionShape3D and part.get_index() > 1:
			_look(part).visible = false
	var out := Fittings.new()
	out.hoop("iron", Vector3.ZERO, 2.16, .56, .34, 48)
	out.hoop("brass", Vector3(0, .29, 0), 2.16, .05, .16, 48, 24)
	out.hoop("brass", Vector3(0, -.29, 0), 2.16, .05, .16, 48)
	out.hoop("iron", Vector3.ZERO, 1.28, .3, .14, 36)
	out.rod("iron", Vector3(0, -.42, 0), Vector3(0, .42, 0), .46, 20)
	out.rod("brass", Vector3(0, -.47, 0), Vector3(0, .47, 0), .24, 16)
	for i in 36:
		var turn := Basis(Vector3.UP, TAU * i / 36.0)
		# Teeth narrow toward the tip.
		out.box("iron", turn * Vector3(2.40, 0, 0), Vector3(.20, .52, .25), turn)
		out.box("brass", turn * Vector3(2.53, 0, 0), Vector3(.12, .50, .16), turn)
	for i in 8:
		var turn := Basis(Vector3.UP, TAU * i / 8.0)
		out.box("iron", turn * Vector3(1.22, 0, 0), Vector3(1.62, .26, .2), turn)
		out.box("iron", turn * Vector3(1.22, 0, 0), Vector3(1.62, .10, .36), turn)
		out.rivet("brass", turn * Vector3(.62, .13, 0), Vector3.UP, .05)
		out.rivet("brass", turn * Vector3(1.72, .13, 0), Vector3.UP, .05)
	# Between rim and inner ring the wheel is plated with pierced iron, so it still blocks the eye.
	for i in 48:
		var turn := Basis(Vector3.UP, TAU * i / 48.0)
		out.box("dark", turn * Vector3(1.0, 0, 0), Vector3(1.95, .05, .085), turn)
	# The wheel's own visual takes the ironwork, because frost whitens that one.
	var face := _look(wheel)
	for piece in out.build(wheel, m, "escapement", true):
		if str(piece.name).ends_with("iron"):
			face.mesh = piece.mesh
			piece.free()


static func chime(bell: Node3D, tone: Color) -> void:
	var look := _look(bell)
	look.mesh = L.Bells.mesh(.52, .98)
	var bronze := StandardMaterial3D.new()
	bronze.albedo_color = Color("6b5a40").lerp(tone, .3)
	bronze.metallic = .8
	bronze.roughness = .34
	bronze.emission_enabled = true
	bronze.emission = tone
	bronze.emission_energy_multiplier = .15
	look.material_override = bronze
	# A bright ring at the lip carries the colour of its note.
	var ring := MeshInstance3D.new()
	ring.name = "note"
	var hoop := TorusMesh.new()
	hoop.inner_radius = .485
	hoop.outer_radius = .545
	hoop.rings = 28
	hoop.ring_segments = 6
	ring.mesh = hoop
	ring.position.y = -.4
	var glow := StandardMaterial3D.new()
	glow.albedo_color = tone
	glow.emission_enabled = true
	glow.emission = tone
	glow.emission_energy_multiplier = 1.7
	ring.material_override = glow
	bell.add_child(ring)


## Courses of brick on the weak wall, worked loose along the cracks.
static func bricks(wall: Node3D, cracks: Array[PackedVector2Array]) -> void:
	var out := Fittings.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 3011
	var tall := .205
	for row in 21:
		var shift := .24 if row % 2 else 0.0
		for i in 12:
			var z := -2.45 + .24 + i * .48 - shift
			var y := -2.15 + tall * (row + .5)
			var near := 9.0
			for branch in cracks:
				for j in range(1, branch.size()):
					near = minf(near, Vector2(z, y).distance_to(Geometry2D.get_closest_point_to_segment(Vector2(z, y), branch[j - 1], branch[j])))
			if near < .12:
				continue
			var left := maxf(z - .2275, -2.45)
			var right := minf(z + .2275, 2.45)
			if right - left < .08:
				continue
			var loose := clampf(1.0 - near / .6, 0.0, 1.0)
			var tint := Color("8d5545").lerp(Color("5d3b36"), rng.randf()) * rng.randf_range(.8, 1.1)
			tint.a = 1.0
			for face: float in [-1.0, 1.0]:
				out.box("brick", Vector3(face * (.335 + rng.randf() * .02 + loose * rng.randf() * .05), y, (left + right) * .5), Vector3(.09, tall - .022, right - left), Basis(Vector3.RIGHT, loose * rng.randf_range(-.07, .07)), tint)
	out.build(wall, {"brick": Fittings.paint(.92)}, "bricks")
	_look(wall).material_override = Fittings.paint(1.0)
	(_look(wall).material_override as StandardMaterial3D).albedo_color = Color("2b2422")


static func lattice(shutter: Node3D, m: Dictionary) -> void:
	var out := Fittings.new()
	for face: float in [-1.0, 1.0]:
		var x := face * .27
		for i in 7:
			out.box("steel", Vector3(x, 0, -2.25 + i * .75), Vector3(.05, 3.7, .11))
		for i in 6:
			out.box("steel", Vector3(x + face * .02, -1.75 + i * .7, 0), Vector3(.05, .11, 4.7))
			for k in 7:
				out.rivet("brass", Vector3(x + face * .045, -1.75 + i * .7, -2.25 + k * .75), Vector3(face, 0, 0), .05)
		# Crescent, crown and skull stand for the three notes.
		for i in 3:
			var at := Vector3(x + face * .05, .55, -1.5 + i * 1.5)
			out.rod("brass", at, at + Vector3(face * .05, 0, 0), .44, 24)
			out.rod("dark", at, at + Vector3(face * .06, 0, 0), .37, 24)
			var top := at + Vector3(face * .065, 0, 0)
			if i == 0:
				for k in 9:
					var a := lerpf(-2.0, 2.0, k / 8.0)
					out.box("brass", top + Vector3(0, sin(a) * .23, cos(a) * .23), Vector3(.03, .10, .14 * cos(a * .62)), Basis(Vector3.RIGHT, -a))
			elif i == 1:
				out.box("brass", top + Vector3(0, -.13, 0), Vector3(.03, .09, .44))
				for k in 3:
					out.rod("brass", top + Vector3(0, -.1, -.16 + k * .16), top + Vector3(0, .2 - .05 * absf(k - 1.0), -.18 + k * .18), .07, 5, Color.WHITE, .015)
			else:
				out.rod("brass", top + Vector3(face * -.03, .06, 0), top + Vector3(face * .02, .06, 0), .19, 14)
				out.box("brass", top + Vector3(0, -.14, 0), Vector3(.03, .13, .19))
				for eye: float in [-.075, .075]:
					out.rod("dark", top + Vector3(0, .05, eye), top + Vector3(face * .03, .05, eye), .05, 8)
	var steel: StandardMaterial3D = m.iron.duplicate()
	steel.albedo_color = Color("c4ccd2")
	out.build(shutter, {"steel": steel, "brass": m.brass, "dark": m.dark}, "shutter")


# --- Belfry -----------------------------------------------------------------------

static func _belfry(holder: Node3D, m: Dictionary) -> void:
	var out := Fittings.new()
	for i in 12:
		if i == 2:
			continue
		var a := TAU * i / 12.0 + PI / 12.0
		var b := a + TAU / 12.0
		var p1 := BELFRY + Vector3(cos(a), 0, sin(a)) * 12.9
		var p2 := BELFRY + Vector3(cos(b), 0, sin(b)) * 12.9
		var edge := p2 - p1
		var turn := Basis(Vector3.UP, atan2(-edge.z, edge.x))
		var middle := (p1 + p2) * .5
		# The inner face of the wall is the one toward the bell.
		var face := signf((turn.inverse() * (BELFRY - middle)).z)
		if i % 3 != 1:
			out.pinnacle("stone", p1 + Vector3.UP * 3.42, .82, 4.4, Basis(Vector3.UP, -a))
		var top := middle + Vector3.UP * 3.3
		out.box("stone", top, Vector3(edge.length() + .3, .16, 1.0), turn)
		for k in 5:
			# Merlons, with a sloped cap on each.
			if k % 2 == 0:
				var at := top + turn * Vector3((k - 2) * 1.12, .38, 0)
				out.box("stone", at, Vector3(1.0, .62, .6), turn)
				out.box("stone", at + Vector3.UP * .36, Vector3(1.14, .13, .8), turn)
		# Blind arches along the inside.
		var bays := 5
		for k in bays + 1:
			out.box("stone", middle + Vector3.UP * 1.25 + turn * Vector3((k - bays * .5) * 1.22, 0, face * .42), Vector3(.17, 2.5, .16), turn)
		for k in bays:
			for lean: float in [-1.0, 1.0]:
				out.box("stone", middle + Vector3.UP * 2.62 + turn * Vector3((k - (bays - 1) * .5) * 1.22 + lean * .29, 0, face * .42), Vector3(.78, .15, .16), turn * Basis(Vector3.BACK, lean * -.72))
		out.box("stone", middle + Vector3.UP * .16 + turn * Vector3(0, 0, face * .46), Vector3(edge.length() - .2, .32, .26), turn)
	out.build(holder, m, "belfry_crown", true)
	for x: float in [-7, 7]:
		for z: float in [-36.3, -47.1]:
			L.pier_trim(holder, Vector3(x, 9.5, z), .96, 5.4, m)
	# Iron straps and ring pulls make a trap of the boards over the shaft.
	var trap := Fittings.new()
	for side: float in [-1.0, 1.0]:
		trap.box("iron", Vector3(side * 2.86, 9.515, -42), Vector3(.24, .05, 5.96))
		trap.box("iron", Vector3(0, 9.515, -42 + side * 2.86), Vector3(5.96, .05, .24))
	for z: float in [-1.4, 1.4]:
		trap.box("iron", Vector3(0, 9.513, -42 + z), Vector3(5.6, .045, .2))
		for i in 9:
			trap.rivet("iron", Vector3(-2.6 + i * .65, 9.535, -42 + z), Vector3.UP, .045)
	var boards := holder.get_parent().get_node_or_null("belfry_floorboards") as Node3D
	if boards:
		var made := trap.build(holder, m, "trap")
		for piece in made:
			piece.reparent(boards)


# --- Bell foundry -----------------------------------------------------------------

## Tuned hand bells on oak shelves along the outer wall, largest first.
static func _foundry(game, root: Node3D, holder: Node3D) -> void:
	var things := Fittings.things(root, AABB(Vector3(15, -1, -11), Vector3(20, 12, 24)), holder)
	var out := Fittings.new()
	var bells: Array[Transform3D] = []
	for wall: Array in [[Vector3(33.5, 0, 6.0), -PI * .5, 10.0, [2.05, 3.15]], [Vector3(25.0, 0, 11.4), PI, 14.0, [2.3, 3.4]], [Vector3(24.0, 0, -9.5), 0.0, 6.0, [5.6, 6.5]]]:
		var turn := Basis(Vector3.UP, wall[1])
		var spans := floori(wall[2] / 1.5)
		for y: float in wall[3]:
			for i in spans:
				var at: Vector3 = wall[0] + turn * Vector3((i - (spans - 1) * .5) * 1.5, 0, 0) + Vector3.UP * y
				if not Fittings.clear(things, at, turn, Vector3(-.74, -.3, .04), Vector3(.74, .75, .42)):
					continue
				out.box("timber", at + turn * Vector3(0, 0, .2), Vector3(1.5, .06, .38), turn)
				out.box("timber", at + turn * Vector3(0, .66, .2), Vector3(1.5, .06, .1), turn)
				for side: float in [-1.0, 1.0]:
					out.box("iron", at + turn * Vector3(side * .7, -.12, .16), Vector3(.05, .2, .3), turn)
					out.box("timber", at + turn * Vector3(side * .72, .33, .2), Vector3(.07, .66, .09), turn)
				for k in 4:
					var big := .17 - .022 * k
					bells.append(Transform3D((turn * Basis(Vector3.UP, k)).scaled(Vector3.ONE * big), at + turn * Vector3(-.5 + k * .335, .60 - big * 1.12, .2)))
					out.box("iron", at + turn * Vector3(-.5 + k * .335, .62, .2), Vector3(.04, .09, .04), turn)
	out.build(holder, game.mats, "bell_shelves")
	if bells.is_empty():
		return
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = L.Bells.small(1.0, 2.0)
	batch.instance_count = bells.size()
	for i in bells.size():
		batch.set_instance_transform(i, bells[i])
	var row := MultiMeshInstance3D.new()
	row.name = "hand_bells"
	row.multimesh = batch
	row.material_override = game.mats.brass
	row.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	row.visibility_range_end = 38.0
	holder.add_child(row)


## Racks and rollers on the lift's guide posts.
static func _lift(holder: Node3D, m: Dictionary) -> void:
	var out := Fittings.new()
	for x: float in [-5.1, 5.1]:
		var inward := -signf(x)
		for z: float in [-8.8, -3.6]:
			for i in 40:
				out.box("brass", Vector3(x + inward * .24, .6 + i * .22, z), Vector3(.05, .09, .2))
			out.box("iron", Vector3(x, .2, z), Vector3(.72, .4, .72))
			for y: float in [2.4, 4.6, 6.8]:
				out.box("iron", Vector3(x, y, z), Vector3(.55, .16, .54))
	out.build(holder, m, "lift_racks", false, 40.0)


static func _look(part: Node) -> MeshInstance3D:
	if part is MeshInstance3D:
		return part
	for child in part.get_children():
		if child is MeshInstance3D:
			return child
	return null
