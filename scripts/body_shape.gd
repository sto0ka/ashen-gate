extends RefCounted

## The dead of the city: rounded, clothed bodies in place of stacked boxes. A lying body is
## on its back with its head toward -z; a seated one leans back and faces +z.


static func dress(body: Node3D, seated: bool, lift: float, standing: bool, rng: RandomNumberGenerator, cloth: Material, armor: Material, skin: Material) -> void:
	var wear := _begin()
	var hose := _begin()
	var plate := _begin()
	var flesh := _begin()
	if seated:
		_loft(wear, [Vector3(0, .02, -.02), Vector3(0, .12, 0), Vector3(0, .30, -.03), Vector3(0, .40, -.05)], [Vector2(.17, .14), Vector2(.215, .17), Vector2(.185, .13), Vector2(.17, .115)], 16)
		_loft(plate, [Vector3(0, .32, -.04), Vector3(0, .46, -.06), Vector3(0, .62, -.08), Vector3(0, .74, -.08), Vector3(0, .82, -.05)], [Vector2(.175, .12), Vector2(.21, .145), Vector2(.235, .14), Vector2(.19, .10), Vector2(.07, .07)], 16)
		_head(flesh, wear, Vector3(.04, .92, .02), Vector3(.12, .72, .55).normalized(), Vector3(0, -.45, .9).normalized())
		for side: float in [-1.0, 1.0]:
			var knee := Vector3(.17 * side, .40, .38) if side > 0.0 else Vector3(.2 * side, .12, .46)
			var foot := Vector3(.18 * side, .06, .60) if side > 0.0 else Vector3(.24 * side, .07, .88)
			if lift > .15:
				# On a stool the feet reach the floor.
				knee = Vector3(.17 * side, .13, .42 if side > 0.0 else .46)
				foot = Vector3(.2 * side, .09 - lift, .40 if side > 0.0 else .66)
			_leg(hose, plate, Vector3(.10 * side, .13, .04), knee, foot, Vector3(side * .15, .1, 1) if side > 0.0 or lift > .15 else Vector3(side * .35, .9, .2))
			_reach(wear, plate, flesh, Vector3(.22 * side, .70, -.07), Vector3(.31 * side, .42, -.02), Vector3(.21 * side, .24, .24), Vector3(-side * .3, -.35, .8))
	else:
		var sway := rng.randf_range(-.04, .04)
		_loft(plate, [Vector3(0, .13, -.33), Vector3(0, .13, -.27), Vector3(0, .135, -.16), Vector3(sway * .5, .14, .02), Vector3(sway, .13, .2), Vector3(sway, .12, .32)], [Vector2(.07, .07), Vector2(.18, .10), Vector2(.235, .13), Vector2(.225, .145), Vector2(.185, .12), Vector2(.18, .115)], 18)
		_loft(wear, [Vector3(sway, .12, .26), Vector3(sway, .12, .42), Vector3(0, .11, .62), Vector3(0, .085, .90)], [Vector2(.172, .11), Vector2(.21, .13), Vector2(.25, .115), Vector2(.29, .085)], 18)
		_loft(plate, [Vector3(sway, .12, .29), Vector3(sway, .12, .35)], [Vector2(.20, .135), Vector2(.205, .137)], 18)
		_head(flesh, wear, Vector3(.03, .13, -.47), Vector3(rng.randf_range(-.18, .18), .05, -1).normalized(), Vector3(0.0 if standing else rng.randf_range(-.8, .8), 1, -.1).normalized())
		for side: float in [-1.0, 1.0]:
			var out := rng.randf_range(.0, .10)
			_leg(hose, plate, Vector3(.10 * side, .11, .52), Vector3((.13 + out) * side, .13, .98), Vector3((.15 + out) * side, .08, 1.36), Vector3(side * (.25 if standing else .55), 1, .15))
			var elbow := Vector3(.38 * side, .08, .06)
			var hand := Vector3(.50 * side, .08, .34)
			if not standing:
				elbow = Vector3(rng.randf_range(.36, .46) * side, .07, rng.randf_range(-.02, .10))
				hand = Vector3(rng.randf_range(.18, .58) * side, .07, rng.randf_range(.2, .36))
				if absf(hand.x) < .34:
					hand.y = .27
			_reach(wear, plate, flesh, Vector3(.22 * side, .13, -.19), elbow, hand, (hand - elbow).normalized())
	for spec: Array in [["wear", wear, cloth], ["hose", hose, _darker(cloth)], ["plate", plate, armor], ["flesh", flesh, skin]]:
		var part := MeshInstance3D.new()
		part.name = spec[0]
		part.mesh = _end(spec[1])
		part.material_override = spec[2]
		body.add_child(part)


## A spear: a round haft and a leaf blade, lying along z.
static func spear(root: Node3D, haft: Material, steel: Material) -> void:
	var wood := _begin()
	_loft(wood, [Vector3(0, 0, .75), Vector3(0, 0, -.66)], [Vector2(.023, .023), Vector2(.02, .02)], 8)
	var blade := _begin()
	_loft(blade, [Vector3(0, 0, -.58), Vector3(0, 0, -.70), Vector3(0, 0, -.71), Vector3(0, 0, -.79), Vector3(0, 0, -.94), Vector3(0, 0, -1.05)], [Vector2(.032, .032), Vector2(.026, .026), Vector2(.03, .014), Vector2(.075, .012), Vector2(.05, .009), Vector2(.002, .002)], 8)
	for spec: Array in [["haft", wood, haft], ["blade", blade, steel]]:
		var part := MeshInstance3D.new()
		part.name = spec[0]
		part.mesh = _end(spec[1])
		part.material_override = spec[2]
		root.add_child(part)


static func _darker(cloth: Material) -> Material:
	if not cloth is StandardMaterial3D:
		return cloth
	var hose := cloth.duplicate() as StandardMaterial3D
	hose.albedo_color = Color(hose.albedo_color.r * .5, hose.albedo_color.g * .5, hose.albedo_color.b * .55)
	return hose


static func _leg(wear: SurfaceTool, plate: SurfaceTool, hip: Vector3, knee: Vector3, ankle: Vector3, toe: Vector3) -> void:
	_loft(wear, [hip, hip.lerp(knee, .5), knee, knee.lerp(ankle, .35), knee.lerp(ankle, .7)], [Vector2(.10, .10), Vector2(.09, .09), Vector2(.066, .068), Vector2(.066, .07), Vector2(.052, .054)], 10)
	var way := toe.normalized()
	var heel := ankle + (ankle - knee).normalized() * .06
	_loft(plate, [knee.lerp(ankle, .55), ankle, heel], [Vector2(.07, .07), Vector2(.055, .058), Vector2(.05, .055)], 10)
	_loft(plate, [heel - way * .06, heel + way * .02, heel + way * .14, heel + way * .20], [Vector2(.035, .035), Vector2(.05, .045), Vector2(.05, .035), Vector2(.02, .015)], 10)


static func _reach(wear: SurfaceTool, plate: SurfaceTool, flesh: SurfaceTool, shoulder: Vector3, elbow: Vector3, wrist: Vector3, way: Vector3) -> void:
	_loft(wear, [shoulder, shoulder.lerp(elbow, .5), elbow, elbow.lerp(wrist, .5)], [Vector2(.075, .075), Vector2(.066, .066), Vector2(.052, .052), Vector2(.05, .05)], 10)
	_loft(plate, [elbow.lerp(wrist, .35), elbow.lerp(wrist, .92)], [Vector2(.058, .058), Vector2(.042, .042)], 10)
	_loft(plate, [shoulder.lerp(elbow, -.18), shoulder, shoulder.lerp(elbow, .3)], [Vector2(.04, .04), Vector2(.092, .092), Vector2(.088, .088)], 10)
	var on := way.normalized()
	_loft(flesh, [wrist - on * .03, wrist + on * .03, wrist + on * .08, wrist + on * .16, wrist + on * .175], [Vector2(.026, .024), Vector2(.036, .02), Vector2(.042, .02), Vector2(.028, .014), Vector2(.006, .006)], 8)


# Skull along `up`, looking toward `face`, in a cloth coif.
static func _head(flesh: SurfaceTool, wear: SurfaceTool, at: Vector3, up: Vector3, face: Vector3) -> void:
	var out := (face - up * face.dot(up)).normalized()
	_loft(flesh, [at - up * .17, at - up * .10, at - up * .09 + out * .02, at - up * .03 + out * .02, at + up * .06 + out * .01, at + up * .12, at + up * .145], [Vector2(.055, .055), Vector2(.05, .055), Vector2(.06, .07), Vector2(.082, .092), Vector2(.085, .10), Vector2(.05, .065), Vector2(.002, .002)], 14)
	_loft(flesh, [at + up * .035 + out * .10, at - up * .015 + out * .128, at - up * .025 + out * .10], [Vector2(.010, .010), Vector2(.017, .015), Vector2(.012, .008)], 6)
	# Coif: a shell drawn back from the face.
	var back := -out * .032
	_loft(wear, [at - up * .20 + back * .4, at - up * .12 + back, at - up * .03 + back, at + up * .06 + back, at + up * .13 + back * .6, at + up * .165], [Vector2(.11, .10), Vector2(.082, .082), Vector2(.10, .098), Vector2(.102, .108), Vector2(.066, .082), Vector2(.002, .002)], 14)


static func _begin() -> SurfaceTool:
	var out := SurfaceTool.new()
	out.begin(Mesh.PRIMITIVE_TRIANGLES)
	out.set_smooth_group(0)
	return out


static func _end(out: SurfaceTool) -> ArrayMesh:
	out.index()
	out.generate_normals()
	return out.commit()


# An oval tube through the points: x of each size is the width along the body's x axis.
static func _loft(out: SurfaceTool, points: Array, sizes: Array, sides: int) -> void:
	var rings: Array[PackedVector3Array] = []
	for i in points.size():
		var way: Vector3 = (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]).normalized()
		var across := Vector3.RIGHT if absf(way.x) < .9 else Vector3.BACK
		var u := (across - way * way.dot(across)).normalized()
		var v := way.cross(u)
		var ring := PackedVector3Array()
		for k in sides:
			var a := TAU * k / sides
			ring.append(points[i] + u * cos(a) * sizes[i].x + v * sin(a) * sizes[i].y)
		rings.append(ring)
	for r in rings.size() - 1:
		for k in sides:
			var n := (k + 1) % sides
			for p: Vector3 in [rings[r][k], rings[r + 1][k], rings[r][n], rings[r][n], rings[r + 1][k], rings[r + 1][n]]:
				out.add_vertex(p)
	for k in range(1, sides - 1):
		for p: Vector3 in [rings[0][0], rings[0][k], rings[0][k + 1], rings[-1][0], rings[-1][k + 1], rings[-1][k]]:
			out.add_vertex(p)
