extends RefCounted

## Architectural dressing for Chapter VII — The Long Relay.
## Dresses the arrival & junction green ironwork walls, Dispatch hall, Pneumatic
## Exchange shell and Last Line counters/walls using zoned MultiMesh batches with
## zero collision and zero extra Light3D nodes.
const L = preload("res://scripts/level_builder.gd")


static func build(game, root: Node3D, _st: Dictionary, r: Dictionary) -> void:
	var m: Dictionary = game.mats
	var holder := Node3D.new()
	holder.name = "relay_dressing"
	root.add_child(holder)

	var parts := {
		"iron": [],
		"brass": [],
		"copper": [],
		"timber": [],
		"stone": [],
		"paint": [],
		"cream": [],
	}
	var cyls := {
		"brass": [],
		"copper": [],
		"iron": [],
	}

	_station_walls_and_decks(parts, cyls)
	_shift_hall(parts, cyls)
	_exchange_hall(parts, cyls)
	_last_line_hall(parts, cyls)

	var block := BoxMesh.new()
	var rod := CylinderMesh.new()
	rod.top_radius = 0.5
	rod.bottom_radius = 0.5
	rod.height = 1.0
	rod.radial_segments = 8

	var iron_mat := _trim(m.iron, Color(1.08, 1.12, 1.16))
	var brass_mat := _trim(m.brass, Color.WHITE)
	var copper_mat := _trim(m.copper, Color.WHITE)
	var timber_mat := _trim(m.timber, Color(0.76, 0.68, 0.62))
	var stone_mat := _trim(m.stone, Color(0.84, 0.86, 0.86))
	var paint_mat := _trim(r.paint, Color(0.74, 0.80, 0.82))
	var cream_mat := StandardMaterial3D.new()
	cream_mat.albedo_color = Color("d8cfb8")
	cream_mat.roughness = 0.72

	_batch_zoned(holder, "relay_iron_trim", block, iron_mat, parts.iron)
	_batch_zoned(holder, "relay_brass_trim", block, brass_mat, parts.brass)
	_batch_zoned(holder, "relay_copper_trim", block, copper_mat, parts.copper)
	_batch_zoned(holder, "relay_timber_trim", block, timber_mat, parts.timber)
	_batch_zoned(holder, "relay_stone_trim", block, stone_mat, parts.stone)
	_batch_zoned(holder, "relay_paint_trim", block, paint_mat, parts.paint)
	_batch_zoned(holder, "relay_cream_trim", block, cream_mat, parts.cream)

	_batch_zoned(holder, "relay_brass_cyls", rod, brass_mat, cyls.brass)
	_batch_zoned(holder, "relay_copper_cyls", rod, copper_mat, cyls.copper)
	_batch_zoned(holder, "relay_iron_cyls", rod, iron_mat, cyls.iron)


static func _trim(source: StandardMaterial3D, shade: Color) -> StandardMaterial3D:
	var mat: StandardMaterial3D = source.duplicate()
	mat.remove_meta(&"surface_kind")
	mat.albedo_color = Color(
		source.albedo_color.r * shade.r,
		source.albedo_color.g * shade.g,
		source.albedo_color.b * shade.b
	)
	mat.uv1_triplanar = false
	mat.uv1_world_triplanar = false
	mat.normal_enabled = false
	return mat


static func _batch_zoned(parent: Node3D, label: String, mesh: Mesh, mat: Material, list: Array) -> void:
	if list.is_empty():
		return
	# 4 spatial buckets: 0=stations (z>38), 1=shift (6<=z<=38 & x<26), 2=exchange (z<6 & x<26), 3=last line (x>=26).
	var buckets := [[], [], [], []]
	for item in list:
		var t: Transform3D = item
		var p := t.origin
		var idx := 3 if p.x >= 26.0 else (0 if p.z > 38.0 else (1 if p.z >= 6.0 else 2))
		buckets[idx].append(t)
	var tags := ["st", "sh", "ex", "ln"]
	for i in 4:
		if buckets[i].is_empty():
			continue
		var frames: Array[Transform3D] = []
		frames.assign(buckets[i])
		var batch := L.instances(parent, "%s_%s" % [label, tags[i]], mesh, mat, frames)
		batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func _add(list: Array, pos: Vector3, size: Vector3, rot := Vector3.ZERO) -> void:
	list.append(Transform3D(Basis.from_euler(rot) * Basis.from_scale(size), pos))


## Panelled ironwork framing for all flat green arrival/junction wing walls,
## platform edge curbs, station timetables, luggage crates and return-walk braces.
static func _station_walls_and_decks(parts: Dictionary, cyls: Dictionary) -> void:
	# Dress every green wing wall along z = 77, 56 (Register & Junction north/south) and z = 46.
	for spec: Array in [
		[4.4, 77.0, 3.2, 2.5], [-4.4, 77.0, 3.2, 2.5],
		[4.4, 56.0, 3.2, 2.5], [-4.4, 56.0, 3.2, 2.5],
		[5.0, 46.0, 2.0, 2.6], [-5.0, 46.0, 2.0, 2.6],
		[57.0, 46.0, 2.0, 2.4], [47.0, 46.0, 2.0, 2.4],
	]:
		var wx: float = spec[0]
		var wz: float = spec[1]
		var ww: float = spec[2]
		var wh: float = spec[3]
		# Dark iron base plinth, mid brass dado rail & wide brass coping cap.
		_add(parts.iron, Vector3(wx, 0.16, wz), Vector3(ww + 0.08, 0.32, 0.42))
		_add(parts.brass, Vector3(wx, wh * 0.52, wz), Vector3(ww + 0.06, 0.12, 0.38))
		_add(parts.brass, Vector3(wx, wh + 0.06, wz), Vector3(ww + 0.18, 0.14, 0.48))
		_add(parts.iron, Vector3(wx, wh - 0.14, wz), Vector3(ww + 0.08, 0.10, 0.40))
		# Vertical riveted iron corner & center pilasters breaking the flat green slab.
		for dx: float in [-ww * 0.46, 0.0, ww * 0.46]:
			_add(parts.iron, Vector3(wx + dx, wh * 0.5, wz), Vector3(0.18, wh + 0.04, 0.42))
			_add(parts.brass, Vector3(wx + dx, wh + 0.16, wz), Vector3(0.24, 0.08, 0.50))
		# Recessed darker teal panel insets proud of both wall faces (zero z-fighting).
		for face: float in [-1.0, 1.0]:
			for px: float in [-ww * 0.23, ww * 0.23]:
				_add(parts.paint, Vector3(wx + px, wh * 0.76, wz + face * 0.16), Vector3(ww * 0.34, wh * 0.34, 0.05))
				_add(parts.paint, Vector3(wx + px, wh * 0.30, wz + face * 0.16), Vector3(ww * 0.34, wh * 0.28, 0.05))

	# Dress east/west green wing walls at Junction (x = 6) and Outfall (x = 46), z = 52 ± 4.4.
	for x: float in [6.0, 46.0]:
		for side: float in [-1.0, 1.0]:
			var wz := 52.0 + side * 4.4
			_add(parts.iron, Vector3(x, 0.16, wz), Vector3(0.40, 0.32, 3.26))
			_add(parts.brass, Vector3(x, 1.26, wz), Vector3(0.36, 0.12, 3.24))
			_add(parts.brass, Vector3(x, 2.50, wz), Vector3(0.46, 0.14, 3.36))
			for dz: float in [-1.45, 0.0, 1.45]:
				_add(parts.iron, Vector3(x, 1.22, wz + dz), Vector3(0.40, 2.46, 0.18))

	# Dress the green platform guard walls flanking Dispatch Walk (z = 42) and Interlock (z = 4).
	for side: float in [-1.0, 1.0]:
		var gx := 3.95 * side
		for spec: Array in [[42.0, 8.25], [4.0, 4.25]]:
			var gz: float = spec[0]
			var glen: float = spec[1]
			_add(parts.iron, Vector3(gx, 0.18, gz), Vector3(0.40, 0.36, glen + 0.08))
			_add(parts.brass, Vector3(gx, 1.85, gz), Vector3(0.38, 0.12, glen + 0.06))
			_add(parts.brass, Vector3(gx, 3.66, gz), Vector3(0.46, 0.14, glen + 0.16))
			var posts := 4 if glen > 6.0 else 3
			for i in posts:
				var pz := gz - glen * 0.45 + float(i) * (glen * 0.9 / float(posts - 1))
				_add(parts.iron, Vector3(gx, 1.80, pz), Vector3(0.40, 3.62, 0.22))

	# Register Stop (z = 77..84) arrival deck framing: brass platform edge curb,
	# timetable notice frames on side walls & neatly tucked mail canister crates.
	_add(parts.brass, Vector3(0.0, 0.015, 77.22), Vector3(5.6, 0.03, 0.24))
	_add(parts.brass, Vector3(0.0, 0.015, 55.78), Vector3(5.6, 0.03, 0.24))
	_add(parts.brass, Vector3(0.0, 0.015, 46.22), Vector3(7.8, 0.03, 0.24))
	# Overhead iron roof purlins tying the Junction vaulted ribs (z = 47.6..54.8).
	for px: float in [-4.2, -2.0, 2.0, 4.2]:
		_add(parts.iron, Vector3(px, 5.95, 51.2), Vector3(0.16, 0.20, 7.6))
	# Framed timetable boards on Register arrival side walls (clear of surface ladder at x=4.65, z=80).
	_add(parts.iron, Vector3(-5.70, 2.15, 79.8), Vector3(0.10, 1.55, 2.45))
	_add(parts.brass, Vector3(-5.65, 2.15, 79.8), Vector3(0.06, 1.40, 2.30))
	_add(parts.cream, Vector3(-5.62, 2.15, 79.8), Vector3(0.04, 1.24, 2.12))
	for row in 4:
		_add(parts.iron, Vector3(-5.59, 1.72 + float(row) * 0.28, 79.8), Vector3(0.03, 0.04, 1.92))
	# Stacked brass pneumatic mail canisters & timber crate in Register SW corner (clear of walk & return).
	_add(parts.timber, Vector3(-4.85, 0.36, 81.9), Vector3(1.15, 0.72, 0.95), Vector3(0.0, 0.12, 0.0))
	_add(parts.iron, Vector3(-4.85, 0.36, 81.9), Vector3(1.20, 0.10, 1.00), Vector3(0.0, 0.12, 0.0))
	for cx: float in [-5.15, -4.65]:
		_add(cyls.brass, Vector3(cx, 0.96, 81.85), Vector3(0.24, 0.52, 0.24))
		_add(cyls.copper, Vector3(cx, 0.96, 81.85), Vector3(0.28, 0.08, 0.28))

	# Junction writing desk panel trim & brass inkwell/canisters (at TICKET = (-4.4, 0, 50)).
	_add(parts.iron, Vector3(-4.4, 0.12, 50.0), Vector3(1.58, 0.24, 1.28))
	_add(parts.brass, Vector3(-3.63, 0.55, 50.0), Vector3(0.06, 0.64, 0.96))
	# Outfall Return Walk (x = 48..56, z = 2..46): knee-braces tying voice_main pipes to ribs.
	for i in 4:
		var rz := 3.5 + float(i * 3) * 3.7
		for side: float in [-1.0, 1.0]:
			_add(parts.brass, Vector3(52.0 + side * 3.55, 3.65, rz), Vector3(0.85, 0.16, 0.18), Vector3(0.0, 0.0, side * 0.65))
		_add(parts.iron, Vector3(52.0, 5.20, rz), Vector3(7.6, 0.18, 0.22))


## RelayShift / Dispatch Hall (x -16..16, z 6..38): inlaid aisle grates, ceiling
## ribs, dado molding, framed motto plaque and perimeter mail-sorting cubbies.
static func _shift_hall(parts: Dictionary, cyls: Dictionary) -> void:
	# Central dispatch walkway inlaid framing & recessed brass tube-trench grates.
	for side: float in [-1.0, 1.0]:
		_add(parts.stone, Vector3(3.95 * side, 0.012, 22.0), Vector3(0.36, 0.024, 24.4))
		_add(parts.brass, Vector3(3.76 * side, 0.014, 22.0), Vector3(0.06, 0.018, 24.4))
	for gz: float in [16.5, 22.0, 27.5]:
		_add(parts.iron, Vector3(0.0, 0.012, gz), Vector3(6.8, 0.024, 0.72))
		for bx in range(-4, 5):
			_add(parts.brass, Vector3(float(bx) * 0.76, 0.018, gz), Vector3(0.06, 0.020, 0.64))

	# Molded brass chair-rail & iron kickboard running along east & west wainscot.
	for side: float in [-1.0, 1.0]:
		var wx := (16.0 - 0.64) * side
		_add(parts.brass, Vector3(wx, 1.22, 22.0), Vector3(0.10, 0.08, 30.8))
		_add(parts.iron, Vector3(wx, 0.09, 22.0), Vector3(0.10, 0.18, 30.8))
		# Overhead iron cornice beam & copper conduit runs along upper side walls.
		_add(parts.iron, Vector3(wx - side * 0.14, 6.26, 22.0), Vector3(0.32, 0.34, 30.8))
		_add(cyls.copper, Vector3(wx - side * 0.22, 5.65, 22.0), Vector3(0.18, 30.6, 0.18), Vector3(PI * 0.5, 0.0, 0.0))

	# Transverse iron ceiling beams & angled knee-braces tying every brass wall pilaster together.
	for z: float in [10.0, 16.0, 22.0, 28.0, 34.0]:
		_add(parts.iron, Vector3(0.0, 6.32, z), Vector3(30.6, 0.28, 0.34))
		for side: float in [-1.0, 1.0]:
			_add(parts.iron, Vector3(14.35 * side, 5.55, z), Vector3(2.2, 0.22, 0.24), Vector3(0.0, 0.0, -0.58 * side))
			_add(parts.brass, Vector3(15.25 * side, 1.24, z), Vector3(0.36, 0.12, 0.58))
			_add(parts.brass, Vector3(15.25 * side, 6.18, z), Vector3(0.38, 0.16, 0.60))

	# Brass-framed mounting plaque behind "A VOICE ANSWERED IS A CITY KEPT" at (15.36, 3.4, 25.0).
	_add(parts.timber, Vector3(15.39, 3.40, 25.0), Vector3(0.05, 0.82, 4.10))
	_add(parts.brass, Vector3(15.38, 3.84, 25.0), Vector3(0.08, 0.07, 4.20))
	_add(parts.brass, Vector3(15.38, 2.96, 25.0), Vector3(0.08, 0.07, 4.20))

	# Perimeter pneumatic sorting cabinets in the quiet south corners of Dispatch Hall.
	for side: float in [-1.0, 1.0]:
		var sx := 12.8 * side
		_add(parts.timber, Vector3(sx, 1.05, 36.85), Vector3(2.4, 2.1, 0.72))
		_add(parts.brass, Vector3(sx, 2.14, 36.85), Vector3(2.52, 0.10, 0.80))
		_add(parts.iron, Vector3(sx, 0.10, 36.85), Vector3(2.48, 0.20, 0.78))
		for row in 3:
			_add(parts.brass, Vector3(sx, 0.65 + float(row) * 0.52, 36.47), Vector3(2.2, 0.05, 0.06))


## Pneumatic Exchange (x -26..24, z -44..2): industrial wall buttresses, high
## copper steam mains and riveted pit rim coping.
static func _exchange_hall(parts: Dictionary, cyls: Dictionary) -> void:
	# High copper pressure mains wrapping the West, North and East walls (proud of stonework.gd).
	_add(cyls.copper, Vector3(-24.85, 7.2, -21.0), Vector3(0.46, 44.0, 0.46), Vector3(PI * 0.5, 0.0, 0.0))
	_add(cyls.copper, Vector3(-24.85, 8.2, -21.0), Vector3(0.32, 44.0, 0.32), Vector3(PI * 0.5, 0.0, 0.0))
	_add(cyls.copper, Vector3(22.85, 7.2, -35.0), Vector3(0.44, 16.5, 0.44), Vector3(PI * 0.5, 0.0, 0.0))
	_add(cyls.copper, Vector3(22.85, 7.2, -8.0), Vector3(0.44, 18.0, 0.44), Vector3(PI * 0.5, 0.0, 0.0))
	_add(cyls.copper, Vector3(-1.0, 11.4, -42.85), Vector3(0.52, 47.0, 0.52), Vector3(0.0, 0.0, PI * 0.5))

	# Riveted dark-iron structural wall piers & arch braces along West, East & North walls.
	for rz: float in [-4.0, -12.0, -20.0, -28.0, -36.0]:
		_add(parts.iron, Vector3(-25.02, 6.7, rz), Vector3(0.56, 13.4, 0.88))
		_add(parts.brass, Vector3(-24.92, 7.2, rz), Vector3(0.76, 0.24, 1.02))
		if absf(rz - (-20.0)) > 2.5:
			_add(parts.iron, Vector3(23.02, 6.7, rz), Vector3(0.56, 13.4, 0.88))
			_add(parts.brass, Vector3(22.92, 7.2, rz), Vector3(0.76, 0.24, 1.02))
	for nx: float in [-18.0, -10.0, 0.0, 10.0, 18.0]:
		_add(parts.iron, Vector3(nx, 6.7, -43.02), Vector3(0.92, 13.4, 0.56))
		_add(parts.brass, Vector3(nx, 9.4, -42.90), Vector3(1.08, 0.24, 0.78))

	# Heavy brass-topped coping curb along the Exchange South & East pit edges.
	_add(parts.iron, Vector3(2.0, 0.025, -10.12), Vector3(20.0, 0.05, 0.34))
	_add(parts.brass, Vector3(2.0, 0.052, -10.12), Vector3(20.0, 0.02, 0.14))


## The Last Line (x 30..74, z -46..2): dress the bare dark counters (routing table,
## signal desk, vestibule walls), Lung crown pipes, wall buttresses & floor drains.
static func _last_line_hall(parts: Dictionary, cyls: Dictionary) -> void:
	# 1. Dress the Routing Table (43, 0, -24, size 6 x 1 x 4) so it reads as a rich brass-bound console.
	var tc := Vector3(43.0, 0.0, -24.0)
	_add(parts.iron, tc + Vector3(0.0, 0.08, 0.0), Vector3(6.24, 0.16, 4.24))
	_add(parts.brass, tc + Vector3(0.0, 1.02, 0.0), Vector3(6.18, 0.08, 4.18))
	for sx: float in [-2.98, 2.98]:
		for sz: float in [-1.98, 1.98]:
			_add(parts.brass, tc + Vector3(sx, 0.52, sz), Vector3(0.18, 1.04, 0.18))
	for sz: float in [-2.02, 2.02]:
		for px: float in [-1.8, 0.0, 1.8]:
			_add(parts.timber, tc + Vector3(px, 0.54, sz), Vector3(1.42, 0.64, 0.06))
			_add(parts.brass, tc + Vector3(px, 0.54, sz + signf(sz) * 0.03), Vector3(1.26, 0.06, 0.04))
	for sx: float in [-3.02, 3.02]:
		for pz: float in [-1.0, 1.0]:
			_add(parts.timber, tc + Vector3(sx, 0.54, pz), Vector3(0.06, 0.64, 1.45))
	# Brass message canisters & ledger tray resting on the far table corners (clear of brass map!).
	_add(parts.cream, tc + Vector3(-2.35, 1.07, -1.42), Vector3(0.72, 0.04, 0.52), Vector3(0.0, 0.18, 0.0))
	for k in 3:
		_add(cyls.brass, tc + Vector3(2.38, 1.12, -1.52 + float(k) * 0.24), Vector3(0.12, 0.42, 0.12), Vector3(0.0, 0.15, PI * 0.5))

	# 2. Dress the Fitters' Signal Desk (36, 0, -32.9, size 2.6 x 1 x 1).
	var sd := Vector3(36.0, 0.0, -32.9)
	_add(parts.iron, sd + Vector3(0.0, 0.08, 0.0), Vector3(2.76, 0.16, 1.16))
	_add(parts.brass, sd + Vector3(0.0, 1.02, 0.0), Vector3(2.74, 0.07, 1.14))
	for sx: float in [-1.28, 1.28]:
		_add(parts.brass, sd + Vector3(sx, 0.52, 0.50), Vector3(0.14, 1.02, 0.14))
	_add(parts.cream, sd + Vector3(-0.62, 1.06, 0.04), Vector3(0.68, 0.04, 0.48))
	_add(cyls.brass, sd + Vector3(0.85, 1.14, 0.10), Vector3(0.24, 0.16, 0.24))

	# 3. Dress the dark basalt Entry Vestibule counter/walls (34, 2.25, -26.5 and -17.5).
	for vz: float in [-26.5, -17.5]:
		_add(parts.stone, Vector3(34.0, 0.22, vz), Vector3(8.22, 0.44, 1.24))
		_add(parts.brass, Vector3(34.0, 4.54, vz), Vector3(8.26, 0.14, 1.28))
		_add(parts.brass, Vector3(34.0, 2.35, vz), Vector3(8.16, 0.10, 1.14))
		for vx: float in [30.4, 34.0, 37.6]:
			_add(parts.iron, Vector3(vx, 2.25, vz), Vector3(0.28, 4.52, 1.22))

	# 4. Dress The Lung (52, 0, -24): bolted iron collar, vertical brass manifold pipes & ceiling feed.
	var lg := Vector3(52.0, 0.0, -24.0)
	_add(cyls.brass, lg + Vector3(0.0, 0.84, 0.0), Vector3(6.24, 0.14, 6.24))
	_add(cyls.iron, lg + Vector3(0.0, 7.75, 0.0), Vector3(5.90, 0.18, 5.90))
	_add(cyls.copper, lg + Vector3(0.0, 8.35, 0.0), Vector3(1.65, 1.45, 1.65))
	for a in 6:
		var ang := float(a) * TAU / 6.0
		var rx := cos(ang) * 2.86
		var rz := sin(ang) * 2.86
		_add(cyls.brass, lg + Vector3(rx, 0.92, rz), Vector3(0.24, 0.24, 0.24))
		_add(cyls.iron, lg + Vector3(rx * 0.95, 7.12, rz * 0.95), Vector3(0.26, 0.18, 0.26))

	# 5. Architectural wall piers, horizontal copper pipe banks & ceiling knee-braces in Last Line.
	for z: float in [-40.0, -32.0, -24.0, -16.0, -8.0]:
		# East wall (x = 74.0) & West wall (x = 30.0, skipping entry gap z -26..-18).
		_add(parts.iron, Vector3(73.72, 4.5, z), Vector3(0.56, 9.0, 0.82))
		_add(parts.brass, Vector3(73.65, 6.2, z), Vector3(0.68, 0.20, 0.96))
		_add(parts.iron, Vector3(72.6, 8.05, z), Vector3(2.4, 0.24, 0.28), Vector3(0.0, 0.0, -0.58))
		if absf(z - (-22.0)) > 4.5:
			_add(parts.iron, Vector3(30.28, 4.5, z), Vector3(0.56, 9.0, 0.82))
			_add(parts.brass, Vector3(30.35, 6.2, z), Vector3(0.68, 0.20, 0.96))
			_add(parts.iron, Vector3(31.4, 8.05, z), Vector3(2.4, 0.24, 0.28), Vector3(0.0, 0.0, 0.58))
	for x: float in [36.0, 44.0, 52.0, 60.0, 68.0]:
		# North wall (z = -46.0) & South wall (z = 2.0, skipping Outfall gap x 48..56).
		_add(parts.iron, Vector3(x, 4.5, -45.72), Vector3(0.82, 9.0, 0.56))
		_add(parts.brass, Vector3(x, 6.2, -45.65), Vector3(0.96, 0.20, 0.68))
		if absf(x - 52.0) > 4.5:
			_add(parts.iron, Vector3(x, 4.5, 1.72), Vector3(0.82, 9.0, 0.56))
			_add(parts.brass, Vector3(x, 6.2, 1.65), Vector3(0.96, 0.20, 0.68))

	# Horizontal copper pressure conduits wrapping the upper walls of Last Line.
	_add(cyls.copper, Vector3(52.0, 6.45, -45.45), Vector3(0.34, 43.0, 0.34), Vector3(0.0, 0.0, PI * 0.5))
	_add(cyls.copper, Vector3(73.45, 6.45, -22.0), Vector3(0.34, 46.0, 0.34), Vector3(PI * 0.5, 0.0, 0.0))

	# Floor drainage grates flanking the central muster/Lung corridor.
	for gz: float in [-34.0, -14.0]:
		for gx: float in [46.5, 57.5]:
			_add(parts.iron, Vector3(gx, 0.012, gz), Vector3(1.5, 0.024, 1.5))
			for bar in 4:
				_add(parts.brass, Vector3(gx - 0.45 + float(bar) * 0.30, 0.020, gz), Vector3(0.06, 0.018, 1.25))
