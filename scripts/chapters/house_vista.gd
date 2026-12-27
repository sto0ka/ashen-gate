extends RefCounted
## CHAPTER XII — THE HOUSE OF YESTERDAY (DISTANT GOTHIC MANOR VISTA)
##
## Pure scenery framing the drive approach: the hero stands at x0,z39,y1.6 and
## looks north over the open roof court toward the manor. The era is carried by
## `st.yesterday` and applied through materials, windows, lights and smoke —
## no colliders and no environment edits (the parent owns the WorldEnvironment).
##
##   · Yesterday (`st.yesterday == true`): living estate in warm sunset —
##     honey stone, amber windows, soft hearth steam, gilded light.
##   · Today (`st.yesterday == false`): burnt ruin in cold moonlight — ashen
##     stone, a few pale slivers and smouldering embers, grey smoke and sparks.
##
## Layout contract (nothing below y=24 inside the playable box, no colliders):
##   · Manor mass + chimney silhouettes sit north of z=-49.
##   · Ornate flanking towers & facades occupy the two empty corners:
##     15 < |x| < 54 with z in [17,40] (approach) and [-48,-17] (forecourt).
##   · Distant iron railway viaduct crosses the far north at z=-106.
##   · Landscape ridges / treeline stay outside x±55 or z<-49 / z>45.
##
## Runtime node references live under root metadata META_KEY (no cycles).

const Surfaces = preload("res://scripts/surfaces.gd")
const L = preload("res://scripts/level_builder.gd")

const META_KEY := &"house_vista"

# Era palettes, aligned with chapter_12_house._apply_hour and house_garden.
const ERA := {
	true: {
		"stone": Color("c09a6a"),
		"dark": Color("7a5a40"),
		"roof": Color("4a363c"),
		"iron": Color("6b5a50"),
		"ground": Color("3f3a33"),
		"glow": Color("ffb968"),
		"disc": Color("ffd9a0"),
	},
	false: {
		"stone": Color("4b525a"),
		"dark": Color("2b2726"),
		"roof": Color("14171d"),
		"iron": Color("2e343c"),
		"ground": Color("23272e"),
		"glow": Color("88baff"),
		"disc": Color("d0e2f4"),
	},
}


# ---------------------------------------------------------------------------
# Material / mesh helpers
# ---------------------------------------------------------------------------

static func _mat(color: Color, rough: float = 0.9) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	return m


static func _glow(color: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color.darkened(0.55)
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	m.roughness = 0.5
	return m


static func _mist(color: Color, alpha: float, additive := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(color.r, color.g, color.b, alpha)
	if additive:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


static func _no_shadows(node: Node) -> void:
	if node is GeometryInstance3D:
		(node as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for child: Node in node.get_children():
		_no_shadows(child)


static func _gable(parent: Node3D, name_: String, pos: Vector3, half_width: float, rise: float, length: float, mat: Material) -> Node3D:
	var holder := Node3D.new()
	holder.name = name_
	holder.position = pos
	holder.scale = Vector3(half_width, rise, 1.0)
	parent.add_child(holder)
	var prism := L.box(holder, "gable_prism", Vector3.ZERO, Vector3(1.4142, 1.4142, length), mat, false)
	prism.rotation.z = PI * 0.25
	return holder


static func _chimney(parent: Node3D, base: Vector3, shaft_h: float, stone: Material, iron: Material) -> Vector3:
	L.box(parent, "chimney_shaft", base + Vector3(0, shaft_h * 0.5, 0), Vector3(1.0, shaft_h, 1.0), stone, false)
	L.box(parent, "chimney_cap", base + Vector3(0, shaft_h + 0.3, 0), Vector3(1.3, 0.45, 1.3), iron, false)
	L.box(parent, "chimney_crown", base + Vector3(0, shaft_h + 0.62, 0), Vector3(0.9, 0.3, 0.9), stone, false)
	return base + Vector3(0, shaft_h + 0.9, 0)


static func _tower(parent: Node3D, name_: String, pos: Vector3, width: float, height: float, stone: Material, roof: Material, trim: Material) -> Node3D:
	var t := Node3D.new()
	t.name = name_
	t.position = pos
	parent.add_child(t)
	L.box(t, "shaft", Vector3(0, height * 0.5, 0), Vector3(width, height, width), stone, false)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			L.box(t, "quoin", Vector3(sx * (width * 0.5 - 0.18), height * 0.5 - 0.005, sz * (width * 0.5 - 0.18)), Vector3(0.34, height - 0.03, 0.34), trim, false)
	L.box(t, "corbel", Vector3(0, height - 0.15, 0), Vector3(width + 0.7, 0.5, width + 0.7), trim, false)
	L.box(t, "band", Vector3(0, height + 0.35, 0), Vector3(width + 0.4, 0.45, width + 0.4), stone, false)
	var cap := L.cone(t, "cap", Vector3(0, height + 2.2, 0), width * 0.82, 0.05, 3.8, roof, 4)
	cap.rotation.y = PI * 0.25
	L.cone(t, "finial", Vector3(0, height + 4.4, 0), 0.5, 0.02, 1.6, trim, 4)
	return t


static func _win_z(out: Array, x: float, y: float, z: float, w: float, h: float) -> void:
	out.append(Transform3D(Basis.from_scale(Vector3(w, h, 0.06)), Vector3(x, y, z)))


static func _win_x(out: Array, x: float, y: float, z: float, w: float, h: float) -> void:
	out.append(Transform3D(Basis.from_scale(Vector3(0.06, h, w)), Vector3(x, y, z)))


static func _panes(parent: Node3D, label: String, mat: Material, frames: Array) -> MultiMeshInstance3D:
	if frames.is_empty():
		return null
	var mi := L.instances(parent, label, BoxMesh.new(), mat, frames)
	_no_shadows(mi)
	return mi


static func _quad(parent: Node3D, name_: String, pos: Vector3, size: Vector2, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = name_
	var qm := QuadMesh.new()
	qm.size = size
	mi.mesh = qm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = pos
	parent.add_child(mi)
	return mi


static func _light(parent: Node3D, pos: Vector3, color: Color, energy: float, reach: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = color
	l.light_energy = energy
	l.omni_range = reach
	l.shadow_enabled = false
	parent.add_child(l)
	return l


static func runtime(game) -> Dictionary:
	if game == null:
		return {}
	var lr: Variant = game.get("level_root")
	if not (lr is Node3D) or not is_instance_valid(lr):
		return {}
	return (lr as Node3D).get_meta(META_KEY, {})


# ---------------------------------------------------------------------------
# Public API
# ---------------------------------------------------------------------------

static func build(game, root: Node3D, st: Dictionary) -> void:
	if root == null or not is_instance_valid(root):
		return
	if root.has_meta(META_KEY):
		var old: Dictionary = root.get_meta(META_KEY)
		if is_instance_valid(old.get("holder")):
			(old.holder as Node).queue_free()

	var holder := Node3D.new()
	holder.name = "HouseManorVista"
	root.add_child(holder)

	var manor := Node3D.new()
	manor.name = "Manor"
	holder.add_child(manor)
	var flank := Node3D.new()
	flank.name = "Forecourt"
	holder.add_child(flank)
	var viaduct := Node3D.new()
	viaduct.name = "Viaduct"
	holder.add_child(viaduct)
	var land := Node3D.new()
	land.name = "Landscape"
	holder.add_child(land)
	var sky := Node3D.new()
	sky.name = "SkyGlow"
	holder.add_child(sky)
	var era_today := Node3D.new()
	era_today.name = "TodayLights"
	holder.add_child(era_today)
	var era_yest := Node3D.new()
	era_yest.name = "YesterdayLights"
	holder.add_child(era_yest)

	# Era-varying materials start in the "today" palette; set_era re-tints them.
	var stone := Surfaces.grain(_mat(ERA[false].stone), "stone", 0.16)
	var dark := Surfaces.grain(_mat(ERA[false].dark), "basalt", 0.3)
	var roof := Surfaces.grain(_mat(ERA[false].roof), "dark", 0.25)
	var iron := Surfaces.grain(_mat(ERA[false].iron), "iron", 0.3)
	var ground := _mat(ERA[false].ground)
	var trim := _mat(Color("b09a6a"), 0.5)
	var silhouette := _mat(Color("14161a"), 1.0)
	var glow_mat := _mist(ERA[false].glow, 0.4)
	var disc_mat := _mist(ERA[false].disc, 0.9, true)
	var win_warm := _glow(Color("ffc078"), 3.0)
	var win_cold := _glow(Color("a8c8d8"), 1.8)
	var win_ember := _glow(Color("ff6e38"), 2.4)

	var warm_win: Array[Transform3D] = []
	var cold_win: Array[Transform3D] = []
	var ember_win: Array[Transform3D] = []
	var smoke_tops: Array[Vector3] = []
	var ember_tops: Array[Vector3] = []
	var win_yest: Array = []
	var win_today: Array = []
	var part_yest: Array = []
	var part_today: Array = []

	# --- distant manor (all z < -49): terrace, hall, keep, wings, towers ---
	L.box(manor, "terrace", Vector3(0, 1, -78), Vector3(46, 2, 26), stone, false)
	L.box(manor, "hall_body", Vector3(0, 13, -80), Vector3(20, 22, 13), stone, false)
	_gable(manor, "hall_roof", Vector3(0, 24, -80), 11.0, 7.0, 14.0, roof)
	L.box(manor, "keep_body", Vector3(0, 20, -90), Vector3(10, 36, 10), stone, false)
	var keep_cap := L.cone(manor, "keep_roof", Vector3(0, 38, -90), 8.0, 0.05, 9.0, roof, 4)
	keep_cap.rotation.y = PI * 0.25
	L.cone(manor, "keep_finial", Vector3(0, 47.5, -90), 0.45, 0.02, 2.0, trim, 4)
	for side in [-1.0, 1.0]:
		_tower(manor, "hall_tower", Vector3(side * 17, 16, -82), 7.0, 28.0, stone, roof, trim)
		L.box(manor, "wing_body", Vector3(side * 12.5, 11, -70), Vector3(6, 18, 22), stone, false)
		_gable(manor, "wing_roof", Vector3(side * 12.5, 20, -70), 3.8, 5.0, 23.0, roof)
		var dormer := _gable(manor, "dormer", Vector3(side * 9, 22, -76), 2.4, 4.0, 3.0, roof)
		dormer.rotation.y = PI * 0.5

	# Chimney silhouettes along the roofline + freestanding mill stacks.
	smoke_tops.append(_chimney(manor, Vector3(5, 24, -80), 5.0, stone, iron))
	smoke_tops.append(_chimney(manor, Vector3(-5, 24, -80), 5.0, stone, iron))
	smoke_tops.append(_chimney(manor, Vector3(0, 24, -84), 6.0, stone, iron))
	smoke_tops.append(_chimney(manor, Vector3(4, 40, -90), 7.0, stone, iron))
	smoke_tops.append(_chimney(manor, Vector3(12.5, 20, -66), 4.0, stone, iron))
	smoke_tops.append(_chimney(manor, Vector3(-12.5, 20, -66), 4.0, stone, iron))
	smoke_tops.append(_chimney(manor, Vector3(12.5, 20, -78), 4.0, stone, iron))
	smoke_tops.append(_chimney(manor, Vector3(-12.5, 20, -78), 4.0, stone, iron))
	ember_tops.append(Vector3(0, 24, -84))
	ember_tops.append(Vector3(4, 40, -90))
	for side in [-1.0, 1.0]:
		L.cylinder(manor, "mill_stack", Vector3(side * 34, 16, -62), 1.2, 32.0, stone, false, 8)
		L.cylinder(manor, "mill_cap", Vector3(side * 34, 33, -62), 1.5, 1.2, iron, false, 8)
		var stop := Vector3(side * 34, 34, -62)
		smoke_tops.append(stop)
		ember_tops.append(stop)

	# Manor windows — warm lanterns (yesterday), pale slivers + embers (today).
	for x in [-7.0, -5.0, -3.0, -1.0, 1.0, 3.0, 5.0, 7.0]:
		for y in [6.0, 10.0, 14.0, 18.0]:
			_win_z(warm_win, x, y, -73.4, 1.4, 2.8)
	for side in [-1.0, 1.0]:
		for x in [10.5, 12.0, 13.5, 15.0]:
			for y in [6.0, 11.0, 16.0]:
				_win_z(warm_win, side * x, y, -58.9, 1.2, 2.2)
		for z in [-63.0, -68.0, -73.0, -78.0]:
			for y in [6.0, 11.0, 16.0]:
				_win_x(warm_win, side * 9.45, y, z, 1.6, 2.2)
		for y in [8.0, 14.0, 20.0]:
			_win_z(warm_win, side * 17.0, y, -78.4, 0.9, 1.8)
	for y in [10.0, 16.0, 22.0, 28.0]:
		for x in [-3.0, 0.0, 3.0]:
			_win_z(warm_win, x, y, -84.9, 1.0, 2.0)
	for x in [-3.0, 0.0, 3.0]:
		for y in [6.0, 10.0, 14.0, 18.0]:
			_win_z(cold_win, x, y, -73.4, 1.2, 2.4)
	for y in [22.0, 28.0]:
		_win_z(cold_win, 0.0, y, -84.9, 0.9, 1.8)
	_win_z(ember_win, 5.0, 8.0, -73.4, 0.8, 1.6)
	_win_z(ember_win, -5.0, 20.0, -73.4, 0.8, 1.6)
	_win_z(ember_win, 0.0, 30.0, -84.9, 0.8, 1.6)
	_win_z(ember_win, 11.0, 7.0, -58.9, 0.7, 1.4)
	_win_z(ember_win, -11.0, 7.0, -58.9, 0.7, 1.4)

	# --- forecourt facades (15 < |x| < 54, z in [-48,-17]) ---
	for side in [-1.0, 1.0]:
		L.box(flank, "fore_wall", Vector3(side * 24, 6, -31), Vector3(3, 12, 26), stone, false)
		for z in [-22.0, -31.0, -40.0]:
			_gable(flank, "fore_gable", Vector3(side * 24, 12, z), 2.0, 3.5, 3.0, roof)
		_tower(flank, "fore_tower_s", Vector3(side * 24, 12, -21), 6.0, 24.0, stone, roof, trim)
		_tower(flank, "fore_tower_n", Vector3(side * 24, 11, -42), 6.0, 22.0, stone, roof, trim)
		for z in [-22.0, -26.0, -30.0, -34.0, -38.0, -42.0]:
			for y in [5.0, 9.0]:
				_win_x(warm_win, side * 22.45, y, z, 1.4, 1.8)
		for z in [-21.0, -42.0]:
			for y in [6.0, 11.0, 16.0]:
				_win_z(warm_win, side * 24.0, y, z + 2.9, 1.0, 1.8)
		_win_x(cold_win, side * 22.45, 7.0, -30.0, 1.2, 1.6)
		_win_x(ember_win, side * 22.45, 5.0, -22.0, 0.7, 1.4)

	# --- approach gate towers (15 < |x| < 54, z in [17,40]) ---
	for side in [-1.0, 1.0]:
		L.box(flank, "approach_wall", Vector3(side * 20, 3, 27), Vector3(2.5, 6, 20), stone, false)
		_tower(flank, "gate_tower", Vector3(side * 20, 11, 30), 6.0, 22.0, stone, roof, trim)
		for z in [20.0, 26.0, 32.0]:
			for y in [4.0, 7.0]:
				_win_x(warm_win, side * 18.7, y, z, 1.3, 1.6)
		for y in [6.0, 11.0, 16.0]:
			_win_z(warm_win, side * 20.0, y, 32.9, 0.9, 1.8)
		_win_x(cold_win, side * 18.7, 6.0, 26.0, 1.1, 1.4)

	# --- distant iron railway viaduct (z < -49) + drifting train ---
	L.box(viaduct, "deck", Vector3(0, 30, -106), Vector3(150, 2, 6), iron, false)
	for x in range(-65, 66, 13):
		L.box(viaduct, "pier", Vector3(x, 15, -106), Vector3(2.5, 30, 4), iron, false)
	L.box(viaduct, "rail_n", Vector3(0, 32.6, -108.5), Vector3(150, 0.7, 0.5), iron, false)
	L.box(viaduct, "rail_s", Vector3(0, 32.6, -103.5), Vector3(150, 0.7, 0.5), iron, false)
	var train := Node3D.new()
	train.name = "Train"
	train.position = Vector3(0, 32, -106)
	viaduct.add_child(train)
	L.box(train, "loco", Vector3(-16, 2.0, 0), Vector3(6, 4, 3.4), dark, false)
	L.box(train, "loco_cab", Vector3(-13, 3.4, 0), Vector3(3, 2.8, 3), silhouette, false)
	L.cylinder(train, "loco_chimney", Vector3(-18.5, 4.8, 0), 0.5, 2.0, iron, false, 8)
	for i in 3:
		L.box(train, "car", Vector3(-5.5 + i * 7.0, 2.3, 0), Vector3(6, 3.4, 3.2), dark, false)
		for wy in [2.2, 3.4]:
			win_yest.append(L.box(train, "car_window", Vector3(-5.5 + i * 7.0, wy, 1.62), Vector3(0.9, 0.9, 0.06), win_warm, false))
			win_yest.append(L.box(train, "car_window", Vector3(-5.5 + i * 7.0, wy, -1.62), Vector3(0.9, 0.9, 0.06), win_warm, false))
	win_today.append(L.box(train, "loco_ember", Vector3(-16, 1.5, 0), Vector3(2.0, 0.7, 0.08), win_ember, false))

	# --- landscape (outside x±55 or z<-49 / z>45) ---
	L.box(land, "north_ridge", Vector3(0, 2, -124), Vector3(240, 10, 30), ground, false)
	L.box(land, "east_ridge", Vector3(72, 2, 0), Vector3(30, 9, 150), ground, false)
	L.box(land, "west_ridge", Vector3(-72, 2, 0), Vector3(30, 9, 150), ground, false)
	L.box(land, "south_ridge", Vector3(0, 2, 60), Vector3(240, 8, 20), ground, false)
	for side in [-1.0, 1.0]:
		for i in 14:
			var z := -40.0 + i * 7.0
			var h := 7.0 + float(i % 4) * 2.0
			L.cone(land, "tree", Vector3(side * 58, h * 0.5 - 2, z), 2.6, 0.05, h, silhouette, 5)
			L.cylinder(land, "trunk", Vector3(side * 58, -2, z), 0.35, 3.0, silhouette, false, 5)

	# --- sky glow behind the manor (warm sun vs cold moon) ---
	_quad(sky, "glow", Vector3(0, 30, -132), Vector2(220, 80), glow_mat)
	_quad(sky, "disc", Vector3(0, 36, -126), Vector2(20, 20), disc_mat)

	# --- chimney / stack / train smoke, steam and sparks ---
	for top in smoke_tops:
		part_today.append(L.furnace_plume(era_today, top, 14, 3.0, Vector2(2.2, 4.5), 1.5, Color(0.5, 0.52, 0.56), Color(0.36, 0.38, 0.42, 0.55), false))
		part_yest.append(L.furnace_plume(era_yest, top, 12, 3.4, Vector2(1.6, 3.0), 1.4, Color(0.9, 0.85, 0.78), Color(0.78, 0.72, 0.64, 0.5), false))
	for top in ember_tops:
		part_today.append(L.furnace_plume(era_today, top, 20, 2.2, Vector2(3.0, 6.0), 0.4, Color(1.0, 0.55, 0.22), Color(1.0, 0.28, 0.08, 0.55), true))
	part_today.append(L.furnace_plume(train, Vector3(-18.5, 6.2, 0), 16, 2.6, Vector2(3.0, 5.5), 1.3, Color(0.5, 0.52, 0.56), Color(0.36, 0.38, 0.42, 0.5), false))
	part_today.append(L.furnace_plume(train, Vector3(-18.5, 6.2, 0), 22, 2.0, Vector2(3.5, 6.5), 0.35, Color(1.0, 0.55, 0.22), Color(1.0, 0.28, 0.08, 0.55), true))
	part_yest.append(L.furnace_plume(train, Vector3(-18.5, 6.2, 0), 14, 3.0, Vector2(2.0, 3.5), 1.3, Color(0.95, 0.9, 0.84), Color(0.85, 0.8, 0.74, 0.5), false))

	# --- era lights (warm sunset vs cold moonlight + embers) ---
	var lights_yest: Array[OmniLight3D] = []
	var lights_today: Array[OmniLight3D] = []
	var energy_yest: Array[float] = []
	var energy_today: Array[float] = []
	lights_yest.append(_light(era_yest, Vector3(0, 34, -70), Color("ffb968"), 1.6, 60)); energy_yest.append(1.6)
	lights_yest.append(_light(era_yest, Vector3(0, 9, 30), Color("ff9a55"), 1.1, 45)); energy_yest.append(1.1)
	lights_yest.append(_light(era_yest, Vector3(-20, 17, 34.5), Color("ffc075"), 1.0, 18)); energy_yest.append(1.0)
	lights_yest.append(_light(era_yest, Vector3(20, 17, 34.5), Color("ffc075"), 1.0, 18)); energy_yest.append(1.0)
	lights_today.append(_light(era_today, Vector3(0, 44, -70), Color("88baff"), 1.1, 70)); energy_today.append(1.1)
	lights_today.append(_light(era_today, Vector3(0, 9, 30), Color("6892cc"), 0.6, 45)); energy_today.append(0.6)
	lights_today.append(_light(era_today, Vector3(0, 22, -72), Color("ff6e38"), 1.0, 32)); energy_today.append(1.0)
	lights_today.append(_light(era_today, Vector3(-20, 17, 34.5), Color("88baff"), 0.5, 16)); energy_today.append(0.5)
	lights_today.append(_light(era_today, Vector3(20, 17, 34.5), Color("88baff"), 0.5, 16)); energy_today.append(0.5)

	# Window instancing (one MultiMesh per material, toggled per era).
	var warm_mi := _panes(holder, "warm_windows", win_warm, warm_win)
	var cold_mi := _panes(holder, "cold_windows", win_cold, cold_win)
	var ember_mi := _panes(holder, "ember_windows", win_ember, ember_win)
	if warm_mi != null:
		win_yest.append(warm_mi)
	if cold_mi != null:
		win_today.append(cold_mi)
	if ember_mi != null:
		win_today.append(ember_mi)

	var rt := {
		"holder": holder,
		"mats": {"stone": stone, "dark": dark, "roof": roof, "iron": iron, "ground": ground, "glow": glow_mat, "disc": disc_mat},
		"win_yest": win_yest,
		"win_today": win_today,
		"part_yest": part_yest,
		"part_today": part_today,
		"lights_yest": lights_yest,
		"lights_today": lights_today,
		"energy_yest": energy_yest,
		"energy_today": energy_today,
		"ember_mat": win_ember,
		"train": train,
		"time": 0.0,
		"yesterday": bool(st.get("yesterday", false)),
	}
	root.set_meta(META_KEY, rt)
	_apply_era(root, st)


static func set_era(game, st: Dictionary) -> void:
	if game == null:
		return
	_apply_era(game.level_root, st)


static func _apply_era(root: Node3D, st: Dictionary) -> void:
	if root == null or not is_instance_valid(root):
		return
	var rt: Dictionary = root.get_meta(META_KEY, {})
	if rt.is_empty():
		return
	var warm := bool(st.get("yesterday", false))
	rt["yesterday"] = warm
	var pal: Dictionary = ERA[warm]
	var mats: Dictionary = rt.mats
	mats.stone.albedo_color = pal.stone
	Surfaces.grain(mats.stone, "stone", 0.16)
	mats.dark.albedo_color = pal.dark
	Surfaces.grain(mats.dark, "basalt", 0.3)
	mats.roof.albedo_color = pal.roof
	Surfaces.grain(mats.roof, "dark", 0.25)
	mats.iron.albedo_color = pal.iron
	Surfaces.grain(mats.iron, "iron", 0.3)
	mats.ground.albedo_color = pal.ground
	var ga: float = mats.glow.albedo_color.a
	mats.glow.albedo_color = Color(pal.glow.r, pal.glow.g, pal.glow.b, ga)
	var da: float = mats.disc.albedo_color.a
	mats.disc.albedo_color = Color(pal.disc.r, pal.disc.g, pal.disc.b, da)
	for n in rt.win_yest:
		if is_instance_valid(n):
			n.visible = warm
	for n in rt.win_today:
		if is_instance_valid(n):
			n.visible = not warm
	for n in rt.part_yest:
		if is_instance_valid(n):
			n.emitting = warm
			n.visible = warm
	for n in rt.part_today:
		if is_instance_valid(n):
			n.emitting = not warm
			n.visible = not warm
	for i in rt.lights_yest.size():
		var l: OmniLight3D = rt.lights_yest[i]
		if is_instance_valid(l):
			l.light_energy = rt.energy_yest[i] if warm else 0.0
	for i in rt.lights_today.size():
		var l: OmniLight3D = rt.lights_today[i]
		if is_instance_valid(l):
			l.light_energy = rt.energy_today[i] if not warm else 0.0


static func step(game, st: Dictionary, delta: float) -> void:
	var rt := runtime(game)
	if rt.is_empty():
		return
	var dt := clampf(delta, 0.0, 0.1)
	rt.time = float(rt.time) + dt
	var t: float = rt.time
	# Safety net: honour an era flip even if the caller skipped set_era.
	if bool(rt.get("yesterday", false)) != bool(st.get("yesterday", false)):
		set_era(game, st)
	# Drift the far train across the viaduct.
	var train: Variant = rt.get("train")
	if train is Node3D and is_instance_valid(train):
		(train as Node3D).position.x = sin(t * 0.1) * 6.0
	# Flicker today's smouldering embers.
	if not bool(st.get("yesterday", false)):
		var ember: Variant = rt.get("ember_mat")
		if ember is StandardMaterial3D:
			(ember as StandardMaterial3D).emission_energy_multiplier = 2.2 + sin(t * 11.0) * 0.9 + sin(t * 23.0 + 1.7) * 0.5
