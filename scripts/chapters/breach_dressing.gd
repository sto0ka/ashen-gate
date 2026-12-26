extends RefCounted

## Architectural dressing, battlements, foundry furnaces and siege clutter for
## Chapter X — The Breach. Everything here is non-colliding and batched by zone
## with MultiMesh so frustum culling, walk routes and Low frame time stay fast.
const L = preload("res://scripts/level_builder.gd")


static func build(game, root: Node3D, m: Dictionary) -> void:
	var holder := Node3D.new()
	holder.name = "breach_dressing"
	root.add_child(holder)

	var parts := {
		"stone": [],
		"dark": [],
		"paving": [],
		"iron": [],
		"brass": [],
		"timber": [],
		"ember": [],
		"cloth": [],
	}
	var cyls := {
		"iron": [],
		"brass": [],
		"ember": [],
	}
	var rng := RandomNumberGenerator.new()
	rng.seed = 1010

	_battlements(parts, rng)
	_south_lift_portal(parts, cyls)
	_courtyard_grounding(parts, cyls, rng)
	_middle_bridge(parts, cyls)
	_foundry_works(parts, cyls)
	_rampart_and_bell(root, m, parts, cyls, rng)

	var block := BoxMesh.new()
	var rod := CylinderMesh.new()
	rod.top_radius = 0.5
	rod.bottom_radius = 0.5
	rod.height = 1.0
	rod.radial_segments = 8

	var stone_trim := _trim_mat(m.stone, Color(0.82, 0.78, 0.77), false)
	var dark_trim := _trim_mat(m.dark, Color(0.78, 0.76, 0.80), false)
	var iron_mat := _trim_mat(m.iron, Color.WHITE, false)
	var brass_mat := _trim_mat(m.brass, Color.WHITE, false)
	var oak_mat := _trim_mat(m.timber if m.has("timber") else m.dark, Color(0.62, 0.50, 0.44), false)
	var ember_mat := StandardMaterial3D.new()
	ember_mat.albedo_color = Color("5a1c0a")
	ember_mat.emission_enabled = true
	ember_mat.emission = Color("ff6c22")
	ember_mat.emission_energy_multiplier = 1.65
	var cloth_mat := StandardMaterial3D.new()
	cloth_mat.albedo_color = Color("6e1529")
	cloth_mat.roughness = 0.92

	# Merge paving kerbs into stone_trim to reduce distinct materials & draw calls.
	parts.stone.append_array(parts.paving)
	# Split MultiMeshes by ward (south / mid / north) so Godot frustum-culls out-of-view wards.
	_batch_zoned(holder, "breach_stone_trim", block, stone_trim, parts.stone)
	_batch_zoned(holder, "breach_dark_trim", block, dark_trim, parts.dark)
	_batch_zoned(holder, "breach_iron_work", block, iron_mat, parts.iron)
	_batch_zoned(holder, "breach_brass_work", block, brass_mat, parts.brass)
	_batch_zoned(holder, "breach_timber_work", block, oak_mat, parts.timber)
	_batch_zoned(holder, "breach_embers", block, ember_mat, parts.ember)
	_batch_zoned(holder, "breach_cloth", block, cloth_mat, parts.cloth)

	_batch_zoned(holder, "breach_iron_cyls", rod, iron_mat, cyls.iron)
	_batch_zoned(holder, "breach_brass_cyls", rod, brass_mat, cyls.brass)
	_batch_zoned(holder, "breach_ember_cyls", rod, ember_mat, cyls.ember)


static func _trim_mat(source: StandardMaterial3D, shade: Color, keep_normal: bool) -> StandardMaterial3D:
	var mat: StandardMaterial3D = source.duplicate()
	mat.remove_meta(&"surface_kind")
	mat.albedo_color = Color(
		source.albedo_color.r * shade.r,
		source.albedo_color.g * shade.g,
		source.albedo_color.b * shade.b
	)
	mat.uv1_triplanar = false
	mat.uv1_world_triplanar = false
	mat.normal_enabled = keep_normal
	return mat


static func _batch_zoned(parent: Node3D, label: String, mesh: Mesh, mat: Material, list: Array) -> void:
	if list.is_empty():
		return
	var buckets := [[], [], []]
	for item in list:
		var t: Transform3D = item
		var idx := 0 if t.origin.z > 16.0 else (1 if t.origin.z >= -27.5 else 2)
		buckets[idx].append(t)
	var names := ["s", "m", "n"]
	for i in 3:
		if buckets[i].is_empty():
			continue
		var frames: Array[Transform3D] = []
		frames.assign(buckets[i])
		var batch := L.instances(parent, "%s_%s" % [label, names[i]], mesh, mat, frames)
		batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func _add(list: Array, pos: Vector3, size: Vector3, rot := Vector3.ZERO) -> void:
	var b := Basis.from_euler(rot) * Basis.from_scale(size)
	list.append(Transform3D(b, pos))


## Continuous battlements, wall-walk hoardings and stepped buttresses along all
## 8 m perimeter walls so the skyline and upper walls read as a real fortress.
static func _battlements(parts: Dictionary, rng: RandomNumberGenerator) -> void:
	for side: float in [-1.0, 1.0]:
		var wx := 14.5 * side
		var inner_x := 14.0 * side
		for span: Array in [[26.5, 52.5], [-26.0, 13.5]]:
			var z0: float = span[0]
			var z1: float = span[1]
			var zmid := (z0 + z1) * 0.5
			var zlen := z1 - z0
			_add(parts.stone, Vector3(wx, 8.14, zmid), Vector3(1.26, 0.24, zlen))
			_add(parts.dark, Vector3(inner_x - side * 0.28, 7.62, zmid), Vector3(0.42, 0.34, zlen))
			var z := z0 + 0.9
			while z <= z1 - 0.8:
				var chip := rng.randf()
				if chip > 0.08:
					var h := 1.08 if chip > 0.22 else rng.randf_range(0.55, 0.85)
					_add(parts.stone, Vector3(wx + side * 0.10, 8.26 + h * 0.5, z), Vector3(0.84, h, 1.08))
					if chip > 0.22:
						_add(parts.dark, Vector3(wx + side * 0.10, 8.26 + h + 0.08, z), Vector3(0.96, 0.16, 1.18))
				_add(parts.stone, Vector3(inner_x - side * 0.34, 7.30, z), Vector3(0.48, 0.44, 0.42))
				z += 2.05

		# Timber defensive wall-walk hoarding beam & knee braces high on inner face.
		for span: Array in [[27.5, 50.5], [-1.0, 13.5]]:
			var z0: float = span[0]
			var z1: float = span[1]
			var zmid := (z0 + z1) * 0.5
			var zlen := z1 - z0
			_add(parts.timber, Vector3(inner_x - side * 0.42, 6.25, zmid), Vector3(0.32, 0.36, zlen))
			_add(parts.timber, Vector3(inner_x - side * 0.56, 6.92, zmid), Vector3(0.14, 0.18, zlen))
			var z := z0 + 1.5
			while z <= z1 - 1.0:
				_add(parts.dark, Vector3(inner_x - side * 0.26, 3.05, z), Vector3(0.52, 6.08, 0.96))
				_add(parts.stone, Vector3(inner_x - side * 0.34, 0.72, z), Vector3(0.68, 1.44, 1.18))
				_add(parts.timber, Vector3(inner_x - side * 0.58, 5.55, z), Vector3(0.24, 1.55, 0.24), Vector3(0.0, 0.0, 0.42 * side))
				_add(parts.iron, Vector3(inner_x - side * 0.46, 6.25, z), Vector3(0.38, 0.42, 0.26))
				z += 5.4

	# South wall battlements (z = 52.5, x in [-14.5, 14.5]).
	_add(parts.stone, Vector3(0.0, 8.14, 52.5), Vector3(29.8, 0.24, 1.26))
	for i in range(-7, 8):
		var mx := float(i) * 2.0
		var mh := 1.15 if absf(mx) < 4.5 else 1.02
		_add(parts.stone, Vector3(mx, 8.26 + mh * 0.5, 52.58), Vector3(1.06, mh, 0.84))
		_add(parts.dark, Vector3(mx, 8.26 + mh + 0.08, 52.58), Vector3(1.18, 0.16, 0.96))

	# North foundry wall battlements (z = -26.5, flanking the rampart opening x = ±6..±14.5).
	for side: float in [-1.0, 1.0]:
		_add(parts.stone, Vector3(10.5 * side, 8.14, -26.5), Vector3(9.4, 0.24, 1.26))
		for k in 4:
			var mx := (7.3 + float(k) * 2.15) * side
			_add(parts.stone, Vector3(mx, 8.80, -26.58), Vector3(1.04, 1.08, 0.84))
			_add(parts.dark, Vector3(mx, 9.42, -26.58), Vector3(1.16, 0.16, 0.96))


## Monumental Gothic frame for the south return lift and corner siege stores.
static func _south_lift_portal(parts: Dictionary, cyls: Dictionary) -> void:
	for side: float in [-1.0, 1.0]:
		_add(parts.stone, Vector3(2.48 * side, 3.85, 51.76), Vector3(0.60, 7.68, 0.48))
		_add(parts.dark, Vector3(2.48 * side, 0.72, 51.70), Vector3(0.76, 1.44, 0.60))
		_add(parts.brass, Vector3(2.48 * side, 4.35, 51.72), Vector3(0.70, 0.22, 0.56))
		_add(parts.stone, Vector3(2.48 * side, 7.62, 51.68), Vector3(0.82, 0.44, 0.68))
		var nx := 7.8 * side
		_add(parts.stone, Vector3(nx, 3.15, 51.88), Vector3(3.1, 4.2, 0.24))
		for j: float in [-1.68, 1.68]:
			_add(parts.stone, Vector3(nx + j, 3.15, 51.70), Vector3(0.46, 4.5, 0.50))
		_add(parts.stone, Vector3(nx, 5.56, 51.66), Vector3(4.10, 0.46, 0.60))
		_add(parts.brass, Vector3(nx, 5.56, 51.34), Vector3(0.56, 0.62, 0.12))
		_add(parts.stone, Vector3(nx, 0.92, 51.70), Vector3(4.00, 0.34, 0.52))
		for b in 5:
			var bx := nx - 1.08 + float(b) * 0.54
			_add(parts.iron, Vector3(bx, 3.15, 51.72), Vector3(0.08, 4.05, 0.08))
		for by: float in [2.1, 3.4, 4.5]:
			_add(parts.iron, Vector3(nx, by, 51.70), Vector3(2.75, 0.09, 0.10))
		_add(parts.iron, Vector3(nx, 5.95, 51.28), Vector3(0.14, 0.14, 1.25))
		_add(parts.iron, Vector3(nx, 5.58, 51.50), Vector3(0.12, 0.84, 0.12), Vector3(0.65, 0.0, 0.0))
		_add(cyls.iron, Vector3(nx, 5.15, 50.82), Vector3(0.06, 1.45, 0.06))
		_add(cyls.iron, Vector3(nx, 4.52, 50.82), Vector3(0.58, 0.14, 0.58))
		_add(cyls.iron, Vector3(nx, 4.04, 50.82), Vector3(0.44, 0.10, 0.44))
		_add(cyls.ember, Vector3(nx, 4.28, 50.82), Vector3(0.32, 0.38, 0.32))

	_add(parts.stone, Vector3(0.0, 4.56, 51.70), Vector3(5.6, 0.52, 0.62))
	_add(parts.dark, Vector3(0.0, 5.85, 51.76), Vector3(4.4, 2.05, 0.48))
	_add(parts.stone, Vector3(0.0, 7.12, 51.66), Vector3(5.4, 0.48, 0.72))
	_add(parts.brass, Vector3(0.0, 4.56, 51.38), Vector3(1.15, 0.72, 0.14))
	_add(cyls.iron, Vector3(0.0, 6.05, 51.38), Vector3(0.44, 3.6, 0.44), Vector3(0.0, 0.0, PI * 0.5))
	for side: float in [-1.0, 1.0]:
		_add(cyls.brass, Vector3(1.75 * side, 6.05, 51.38), Vector3(0.72, 0.16, 0.72), Vector3(0.0, 0.0, PI * 0.5))
		_add(parts.iron, Vector3(1.75 * side, 5.15, 51.38), Vector3(0.10, 1.75, 0.10))

	for side: float in [-1.0, 1.0]:
		var cx := 11.4 * side
		_add(parts.timber, Vector3(cx, 0.48, 50.6), Vector3(1.45, 0.96, 1.15), Vector3(0.0, 0.08 * side, 0.0))
		_add(parts.iron, Vector3(cx, 0.48, 50.6), Vector3(1.50, 0.14, 1.20), Vector3(0.0, 0.08 * side, 0.0))
		_add(parts.timber, Vector3(cx - side * 1.35, 0.36, 50.85), Vector3(0.95, 0.72, 0.95), Vector3(0.0, -0.15 * side, 0.0))
		_add(parts.timber, Vector3(cx + side * 0.35, 1.32, 50.72), Vector3(0.88, 0.72, 0.88), Vector3(0.0, 0.22 * side, 0.0))
		for k in 3:
			_add(parts.timber, Vector3(12.85 * side, 0.18 + float(k) * 0.30, 46.8), Vector3(0.32, 0.28, 3.8))
			_add(parts.iron, Vector3(12.85 * side, 0.18 + float(k) * 0.30, 45.4), Vector3(0.36, 0.32, 0.16))
			_add(parts.iron, Vector3(12.85 * side, 0.18 + float(k) * 0.30, 48.2), Vector3(0.36, 0.32, 0.16))


## Central siege roadway, gutter drains, rubble footings and flanking barricades.
static func _courtyard_grounding(parts: Dictionary, cyls: Dictionary, rng: RandomNumberGenerator) -> void:
	# Split causeway kerbs into south [19.5..50.4] and mid [-25.2..16.5] for clean frustum culling.
	for span: Array in [[19.5, 50.4], [-25.2, 16.5]]:
		var zmid := (float(span[0]) + float(span[1])) * 0.5
		var zlen := float(span[1]) - float(span[0])
		for side: float in [-1.0, 1.0]:
			_add(parts.paving, Vector3(2.55 * side, 0.012, zmid), Vector3(0.46, 0.024, zlen))
			_add(parts.brass, Vector3(2.30 * side, 0.014, zmid), Vector3(0.06, 0.018, zlen))
	var z := 49.0
	while z >= -24.5:
		if absf(z - 18.0) > 1.8 and absf(z - (-2.0)) > 1.2 and absf(z - (-10.0)) > 0.9 and absf(z - (-14.0)) > 0.9 and absf(z - (-18.0)) > 0.9:
			_add(parts.paving, Vector3(0.0, 0.010, z), Vector3(4.52, 0.020, 0.42))
		z -= 4.5

	for gz: float in [44.0, 38.0, 30.0, 12.0, 4.0]:
		for side: float in [-1.0, 1.0]:
			var gx := 9.2 * side
			_add(parts.paving, Vector3(gx, 0.012, gz), Vector3(1.55, 0.024, 1.55))
			for bar in 5:
				_add(parts.iron, Vector3(gx - 0.52 + float(bar) * 0.26, 0.022, gz), Vector3(0.07, 0.020, 1.25))

	var rubble_zones := [
		Vector2(-13.1, 43.0), Vector2(13.1, 43.0),
		Vector2(-13.1, 37.5), Vector2(13.1, 37.5),
		Vector2(-13.1, 13.5), Vector2(-13.1, 3.0),
		Vector2(13.1, 10.5), Vector2(13.1, 2.5),
		Vector2(-10.5, -25.4), Vector2(10.5, -25.4),
	]
	for rz: Vector2 in rubble_zones:
		for k in 4:
			var ox := rng.randf_range(-0.55, 0.55)
			var oz := rng.randf_range(-1.4, 1.4)
			var sx := rng.randf_range(0.28, 0.68)
			var sy := rng.randf_range(0.16, 0.42)
			var sz := rng.randf_range(0.28, 0.72)
			_add(parts.stone if k % 2 == 0 else parts.dark,
				Vector3(rz.x + ox, sy * 0.5, rz.y + oz),
				Vector3(sx, sy, sz),
				Vector3(0.0, rng.randf_range(-0.4, 0.4), 0.0))

	_add(parts.timber, Vector3(-12.55, 0.72, 13.8), Vector3(0.22, 1.44, 3.2), Vector3(0.0, 0.14, 0.18))
	_add(parts.iron, Vector3(-12.48, 0.42, 13.8), Vector3(0.28, 0.12, 3.26), Vector3(0.0, 0.14, 0.18))
	_add(parts.iron, Vector3(-12.48, 1.06, 13.8), Vector3(0.28, 0.12, 3.26), Vector3(0.0, 0.14, 0.18))
	for bz: float in [12.7, 14.9]:
		_add(parts.timber, Vector3(-13.05, 0.55, bz), Vector3(0.20, 1.25, 0.20), Vector3(0.0, 0.0, -0.58))

	for dz: float in [5.4, 6.4]:
		_add(cyls.iron, Vector3(12.75, 0.48, dz), Vector3(0.76, 0.96, 0.76))
		_add(cyls.brass, Vector3(12.75, 0.74, dz), Vector3(0.80, 0.08, 0.80))
		_add(cyls.brass, Vector3(12.75, 0.22, dz), Vector3(0.80, 0.08, 0.80))


## Fortified wall-bridge across the middle courtyard (z = 6.5) that breaks up
## the empty middle distance with warm wrought-iron lanterns.
static func _middle_bridge(parts: Dictionary, cyls: Dictionary) -> void:
	var bz := 6.5
	for side: float in [-1.0, 1.0]:
		_add(parts.stone, Vector3(13.35 * side, 3.9, bz), Vector3(1.30, 7.8, 1.95))
		_add(parts.dark, Vector3(13.25 * side, 0.85, bz), Vector3(1.52, 1.70, 2.25))
		_add(parts.brass, Vector3(13.25 * side, 7.25, bz), Vector3(1.48, 0.24, 2.15))
		_add(parts.iron, Vector3(10.65 * side, 6.15, bz), Vector3(5.2, 0.42, 0.48), Vector3(0.0, 0.0, -0.50 * side))
		_add(parts.timber, Vector3(11.15 * side, 5.65, bz), Vector3(3.8, 0.28, 0.34), Vector3(0.0, 0.0, -0.50 * side))
		var bx := 8.8 * side
		_add(parts.brass, Vector3(bx, 7.12, bz + 0.78), Vector3(2.15, 0.12, 0.14))
		_add(parts.cloth, Vector3(bx, 5.82, bz + 0.74), Vector3(1.62, 2.52, 0.05))
		_add(parts.brass, Vector3(bx, 5.85, bz + 0.78), Vector3(0.10, 1.65, 0.04))
		_add(parts.brass, Vector3(bx, 5.45, bz + 0.78), Vector3(0.68, 0.10, 0.04))
		# Batched wrought-iron hanging bridge lanterns (no extra transparent shader passes).
		var lx := 4.6 * side
		_add(cyls.iron, Vector3(lx, 6.45, bz), Vector3(0.08, 1.55, 0.08))
		_add(cyls.iron, Vector3(lx, 5.75, bz), Vector3(0.76, 0.16, 0.76))
		_add(cyls.iron, Vector3(lx, 5.15, bz), Vector3(0.56, 0.12, 0.56))
		_add(cyls.ember, Vector3(lx, 5.45, bz), Vector3(0.42, 0.48, 0.42))
		for bar in 4:
			var a := TAU * float(bar) / 4.0
			_add(parts.iron, Vector3(lx + cos(a) * 0.26, 5.45, bz + sin(a) * 0.26), Vector3(0.06, 0.56, 0.06))

	_add(parts.timber, Vector3(0.0, 7.42, bz), Vector3(27.2, 0.44, 1.85))
	for dz: float in [-0.78, 0.78]:
		_add(parts.iron, Vector3(0.0, 7.36, bz + dz), Vector3(27.4, 0.56, 0.22))
		_add(parts.stone, Vector3(0.0, 8.08, bz + dz), Vector3(27.2, 0.88, 0.28))
		for mx in range(-6, 7):
			_add(parts.stone, Vector3(float(mx) * 2.1, 8.82, bz + dz), Vector3(0.92, 0.62, 0.32))
	for sx: float in [-9.0, -4.5, 0.0, 4.5, 9.0]:
		_add(parts.brass, Vector3(sx, 7.36, bz), Vector3(0.32, 0.64, 1.92))


## Six wall forge furnaces with tall chimneys, overhead iron crane trusses,
## suspended slag crucibles and the north foundry portal framing the Rampart.
static func _foundry_works(parts: Dictionary, cyls: Dictionary) -> void:
	for vz: float in [-10.0, -14.0, -18.0]:
		for dz: float in [-0.34, 0.34]:
			_add(parts.iron, Vector3(0.0, 0.014, vz + dz), Vector3(20.6, 0.028, 0.16))

		for side: float in [-1.0, 1.0]:
			var fx := 13.42 * side
			_add(parts.dark, Vector3(fx, 4.2, vz), Vector3(1.16, 8.4, 2.75))
			_add(parts.stone, Vector3(fx + side * 0.18, 9.9, vz), Vector3(1.42, 3.2, 2.05))
			_add(parts.iron, Vector3(fx + side * 0.18, 11.72, vz), Vector3(1.66, 0.44, 2.28))
			_add(parts.iron, Vector3(fx + side * 0.18, 12.18, vz), Vector3(1.05, 0.52, 1.48))
			_add(parts.stone, Vector3(fx - side * 0.36, 1.35, vz - 1.15), Vector3(0.86, 2.7, 0.52))
			_add(parts.stone, Vector3(fx - side * 0.36, 1.35, vz + 1.15), Vector3(0.86, 2.7, 0.52))
			_add(parts.iron, Vector3(fx - side * 0.42, 2.86, vz), Vector3(1.02, 0.52, 2.95))
			_add(parts.brass, Vector3(fx - side * 0.52, 2.86, vz), Vector3(0.92, 0.14, 2.75))
			_add(parts.ember, Vector3(fx - side * 0.48, 1.05, vz), Vector3(0.18, 1.45, 1.65))
			for bar in 4:
				_add(parts.iron, Vector3(fx - side * 0.62, 1.30, vz - 0.60 + float(bar) * 0.40), Vector3(0.10, 2.15, 0.10))
			_add(parts.iron, Vector3(12.05 * side, 0.14, vz), Vector3(1.75, 0.24, 0.58))
			_add(parts.brass, Vector3(11.75 * side, 0.15, vz), Vector3(0.16, 0.28, 0.66))
			_add(parts.brass, Vector3(12.45 * side, 0.15, vz), Vector3(0.16, 0.28, 0.66))

	# Three overhead industrial iron gantry trusses spanning the Foundry (y = 7.6..8.8).
	for tz: float in [-6.0, -14.0, -22.0]:
		_add(parts.iron, Vector3(0.0, 7.75, tz), Vector3(28.0, 0.34, 0.42))
		_add(parts.iron, Vector3(0.0, 8.75, tz), Vector3(28.0, 0.30, 0.38))
		for ix in range(-4, 5):
			var tx := float(ix) * 3.1
			_add(parts.iron, Vector3(tx, 8.25, tz), Vector3(0.18, 0.96, 0.28))
			if ix < 4:
				_add(parts.iron, Vector3(tx + 1.55, 8.25, tz), Vector3(0.14, 1.55, 0.20), Vector3(0.0, 0.0, 0.95 if ix % 2 == 0 else -0.95))
		for side: float in [-1.0, 1.0]:
			_add(parts.iron, Vector3(11.8 * side, 6.65, tz), Vector3(4.2, 0.34, 0.34), Vector3(0.0, 0.0, -0.52 * side))

	# Four suspended iron slag crucibles hanging high over the foundry flanks.
	for cz: float in [-6.0, -22.0]:
		for side: float in [-1.0, 1.0]:
			var cx := 8.4 * side
			_add(parts.iron, Vector3(cx, 7.45, cz), Vector3(1.15, 0.32, 0.72))
			_add(cyls.iron, Vector3(cx, 6.45, cz), Vector3(0.12, 2.0, 0.12))
			_add(cyls.iron, Vector3(cx, 5.15, cz), Vector3(1.48, 1.08, 1.48))
			_add(cyls.brass, Vector3(cx, 5.56, cz), Vector3(1.56, 0.14, 1.56))
			_add(cyls.ember, Vector3(cx, 5.66, cz), Vector3(1.18, 0.10, 1.18))

	# North Foundry Threshold Portal at z = -26.0 framing the Last Rampart.
	for side: float in [-1.0, 1.0]:
		var px := 6.45 * side
		_add(parts.stone, Vector3(px, 4.85, -26.0), Vector3(1.45, 9.7, 1.85))
		_add(parts.dark, Vector3(px, 0.88, -26.0), Vector3(1.72, 1.76, 2.15))
		_add(parts.brass, Vector3(px, 7.65, -26.0), Vector3(1.62, 0.26, 2.05))
		_add(parts.stone, Vector3(px, 9.85, -26.0), Vector3(1.78, 0.42, 2.18))
		_add(cyls.iron, Vector3(px, 10.38, -26.0), Vector3(1.12, 0.62, 1.12))
		_add(cyls.ember, Vector3(px, 10.68, -26.0), Vector3(0.86, 0.22, 0.86))
		_add(parts.dark, Vector3(10.6 * side, 4.0, -25.72), Vector3(1.05, 7.9, 0.56))
		_add(parts.stone, Vector3(10.6 * side, 0.72, -25.64), Vector3(1.28, 1.44, 0.72))
		_add(parts.iron, Vector3(4.55 * side, 7.12, -26.0), Vector3(3.2, 0.36, 0.44), Vector3(0.0, 0.0, -0.58 * side))

	_add(parts.iron, Vector3(0.0, 8.15, -26.0), Vector3(13.2, 0.76, 0.92))
	_add(parts.stone, Vector3(0.0, 8.85, -26.0), Vector3(13.4, 0.68, 1.08))
	_add(parts.brass, Vector3(0.0, 8.15, -25.52), Vector3(1.35, 0.92, 0.16))
	for mx in range(-2, 3):
		_add(parts.stone, Vector3(float(mx) * 2.2, 9.52, -26.0), Vector3(0.95, 0.68, 0.84))


## Rampart merlons, broken parapet teeth, detailed capstone gantry & Diving Bell deck.
static func _rampart_and_bell(root: Node3D, m: Dictionary, parts: Dictionary, cyls: Dictionary, rng: RandomNumberGenerator) -> void:
	var east_spans := [[-30.2, -27.2], [-51.4, -33.9]]
	var west_spans := [[-39.1, -27.2], [-51.4, -42.9]]
	for side_info: Array in [[1.0, east_spans], [-1.0, west_spans]]:
		var side: float = side_info[0]
		var spans: Array = side_info[1]
		for span: Array in spans:
			var z: float = float(span[1]) - 0.55
			while z >= float(span[0]) + 0.55:
				if absf(z - (-36.0)) > 1.15:
					_add(parts.stone, Vector3(6.22 * side, 1.02, z), Vector3(0.46, 0.64, 0.96))
					_add(parts.dark, Vector3(6.22 * side, 1.38, z), Vector3(0.54, 0.12, 1.06))
				z -= 2.15

	for breach: Dictionary in [
		{"x": 6.22, "z": -32.0, "out": 1.0},
		{"x": -6.22, "z": -41.0, "out": -1.0},
	]:
		var bx: float = breach.x
		var bz: float = breach.z
		var out: float = breach.out
		for end_z: float in [bz - 1.52, bz + 1.52]:
			_add(parts.dark, Vector3(bx, 0.52, end_z), Vector3(0.44, 0.42, 0.36), Vector3(0.18, 0.0, 0.12 * out))
			_add(parts.iron, Vector3(bx, 0.32, end_z - signf(end_z - bz) * 0.25), Vector3(0.06, 0.06, 0.45), Vector3(0.1, 0.2 * out, 0.0))
		for k in 3:
			var rz := bz + rng.randf_range(-1.1, 1.1)
			_add(parts.stone, Vector3(bx + out * 0.46, -0.05 - float(k) * 0.08, rz),
				Vector3(0.32, 0.22, 0.42), Vector3(0.2, rng.randf(), 0.3 * out))

	for zspan: Array in [[-32.2, -26.4], [-51.0, -40.0]]:
		var zmid := (float(zspan[0]) + float(zspan[1])) * 0.5
		var zlen := float(zspan[1]) - float(zspan[0])
		for side: float in [-1.0, 1.0]:
			_add(parts.paving, Vector3(2.65 * side, 0.010, zmid), Vector3(0.34, 0.020, zlen))

	for side: float in [-1.0, 1.0]:
		_add(parts.stone, Vector3(6.22 * side, 1.25, -36.0), Vector3(0.92, 1.15, 1.28))
		_add(parts.iron, Vector3(6.22 * side, 1.92, -36.0), Vector3(0.76, 0.28, 1.05))
		_add(parts.iron, Vector3(4.55 * side, 17.65, -36.0), Vector3(4.2, 0.34, 0.42), Vector3(0.0, 0.0, 0.68 * side))
		_add(parts.brass, Vector3(6.22 * side, 19.3, -36.0), Vector3(0.68, 0.76, 0.76))
		_add(cyls.iron, Vector3(0.55 * side, 18.65, -36.0), Vector3(1.18, 0.16, 1.18), Vector3(PI * 0.5, 0.0, 0.0))
		_add(cyls.brass, Vector3(0.55 * side, 18.65, -36.0), Vector3(0.32, 0.26, 0.32), Vector3(PI * 0.5, 0.0, 0.0))
	_add(parts.iron, Vector3(0.0, 18.95, -36.0), Vector3(1.65, 0.52, 0.78))

	var cap: Node3D = root.get_meta("breach_capstone", null)
	if is_instance_valid(cap):
		var c_iron: Array[Transform3D] = []
		var c_brass: Array[Transform3D] = []
		for sx: float in [-2.46, 2.46]:
			for sz: float in [-2.46, 2.46]:
				c_iron.append(Transform3D(Basis.from_scale(Vector3(0.28, 3.08, 0.28)), Vector3(sx, 0.0, sz)))
		for dy: float in [-1.42, 1.42]:
			c_iron.append(Transform3D(Basis.from_scale(Vector3(5.22, 0.22, 5.22)), Vector3(0.0, dy, 0.0)))
		for sx: float in [-1.25, 1.25]:
			c_iron.append(Transform3D(Basis.from_scale(Vector3(0.24, 3.06, 5.14)), Vector3(sx, 0.0, 0.0)))
			c_iron.append(Transform3D(Basis.from_scale(Vector3(5.14, 3.06, 0.24)), Vector3(0.0, 0.0, sx)))
		c_brass.append(Transform3D(Basis.from_scale(Vector3(1.15, 0.42, 1.15)), Vector3(0.0, 1.68, 0.0)))
		c_iron.append(Transform3D(Basis.from_scale(Vector3(0.32, 0.75, 0.85)), Vector3(0.0, 1.92, 0.0)))
		L.instances(cap, "capstone_straps", BoxMesh.new(), _trim_mat(m.iron, Color.WHITE, false), c_iron).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		L.instances(cap, "capstone_shackle", BoxMesh.new(), _trim_mat(m.brass, Color.WHITE, false), c_brass).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	_add(parts.paving, Vector3(0.0, 0.018, -51.45), Vector3(8.6, 0.036, 0.95))
	for side: float in [-1.0, 1.0]:
		_add(cyls.iron, Vector3(4.45 * side, 0.36, -51.45), Vector3(0.36, 0.72, 0.36))
		_add(cyls.brass, Vector3(4.45 * side, 0.74, -51.45), Vector3(0.46, 0.10, 0.46))
		_add(parts.iron, Vector3(3.0 * side, 4.85, -53.65), Vector3(0.26, 1.65, 0.26), Vector3(-0.62, 0.0, 0.0))
		_add(parts.brass, Vector3(3.0 * side, 5.55, -53.0), Vector3(0.62, 0.34, 0.62))
