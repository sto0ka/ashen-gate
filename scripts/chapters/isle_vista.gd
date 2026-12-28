extends RefCounted

## Chapter XVIII (ch18_isle) — The Isle of Two Blades: Cinematic Windblown Autumn Maritime Mountain Vista.
##
## Builds an original Ghost of Tsushima / Yotei–inspired coastal mountain island landscape surrounding
## the four playable footprints under a pale blue & warm honey sky with high white clouds:
##   - Fluted snow-striped volcanic stratovolcano peak rising across the northern strait
##   - Massive sweeping crimson red maple & luminous golden autumn tree groves
##   - Stratified volcanic sea cliffs, sea stacks & sheltered turquoise coves
##   - Rolling azure maritime ocean with gust-driven whitecaps & foaming cliff surf
##   - Traditional curved-hull coastal sailing boats with gust-billowing ribbed sails
##   - Original curved-eave cliffside pagoda silhouettes & stone lanterns
##   - Silky mountain-foot & sea-cliff mist ribbons streaming northward
##   - Camera-wrapping sweeping maple/ginkgo leaves & luminous drifting wind-seeds
##
## Strictly non-colliding, zero Light3D, zero Environment/Sky edits, zero overhead spans,
## zero gameplay or save-state mutations.
##
## Spatial clearance contract (ALL non-particle scenery strictly outside the 4 playable rectangles):
##   - Hub:   x in [-14, +14], z in [-32, +62]
##   - West:  x in [-56, -14], z in [+12, +48]
##   - East:  x in [+14, +56], z in [-26, +10]
##   - North: x in [-22, +22], z in [-76, -32]
##
## Dynamic reactivity:
##   - st.gust (0..1 repeating every 12s, strongest 0.65..1.0, wind toward -Z):
##     surges sweeping maple/ginkgo leaves & drifting seeds, sweeps tree canopies northward,
##     steepens rolling azure swells & whitecaps, billows sails, and drives coastal mist.
##     (Falls back gracefully to an internal 12s wind cycle if st.gust is absent.)
##   - st.isle_done (bool): smoothly transforms the pale-blue & honey autumn afternoon into a
##     radiant warm rose-apricot & golden dawn with volcanic alpenglow and kindled pagoda lanterns.
##
## Public API:
##   static func build(game, root: Node3D, st) -> void
##   static func step(game, st, delta: float) -> void

const TERRAIN_SHADER := preload("res://shaders/isle_terrain.gdshader")
const FOLIAGE_SHADER := preload("res://shaders/isle_foliage.gdshader")
const OCEAN_SHADER := preload("res://shaders/isle_ocean.gdshader")
const SKY_ATMOS_SHADER := preload("res://shaders/isle_sky_atmos.gdshader")
const PARTICLES_SHADER := preload("res://shaders/isle_particles.gdshader")

const META := &"isle_vista"

# Material bands for isle_terrain.gdshader (UV2.x)
const MAT_ROCK := 0.00
const MAT_TURF := 0.18
const MAT_BARK := 0.36
const MAT_PAGODA := 0.52
const MAT_STONE := 0.68
const MAT_WOOD := 0.82
const MAT_SAIL := 0.94

# Emissive modes for isle_terrain.gdshader (UV2.y)
const EM_NONE := 0.00
const EM_SHOJI := 0.35
const EM_LANTERN := 0.75

# Hero framing anchors (all strictly within camera.far = 180m from (0, 1.65, 55))
const HERO_CAM := Vector3(0.0, 1.65, 55.0)
const SUN_POS := Vector3(52.0, 48.0, -96.0)
const SUN_DIR := Vector3(0.320, 0.275, -0.907)
const SEA_Y := -11.5

# Palette (ACES-tuned coastal basalt, volcanic obsidian, golden autumn turf, dark cedar, vermilion, ivory sail)
const COL_CLIFF_DARK := Color(0.15, 0.16, 0.19, 0.0)
const COL_CLIFF_MID := Color(0.24, 0.23, 0.25, 0.0)
const COL_CLIFF_WARM := Color(0.32, 0.28, 0.25, 0.0)
const COL_VOLCANO_BASE := Color(0.19, 0.20, 0.25, 0.0)
const COL_TURF_GOLD := Color(0.56, 0.44, 0.18, 0.0)
const COL_TURF_RUSSET := Color(0.46, 0.28, 0.14, 0.0)
const COL_BARK := Color(0.16, 0.12, 0.10, 0.0)
const COL_PAGODA_TIMBER := Color(0.13, 0.10, 0.09, 0.0)
const COL_PAGODA_ROOF := Color(0.12, 0.15, 0.20, 0.0)
const COL_PAGODA_PLASTER := Color(0.76, 0.72, 0.64, 0.0)
const COL_PAGODA_VERMILION := Color(0.58, 0.14, 0.10, 0.0)
const COL_STONE := Color(0.36, 0.35, 0.34, 0.0)
const COL_HULL := Color(0.22, 0.14, 0.09, 0.0)
const COL_SAIL := Color(0.92, 0.87, 0.76, 0.0)

# Cached lightweight procedural meshes for MultiMeshInstance3D
static var _unit_quad: QuadMesh
static var _canopy_bough_mesh: ArrayMesh


# ---------------------------------------------------------------------------
# Public API
# ---------------------------------------------------------------------------

static func build(game, root: Node3D, st) -> void:
	if not is_instance_valid(root):
		return
	_ensure_cached_meshes()

	var container := Node3D.new()
	container.name = "isle_vista"
	root.add_child(container)

	var rng := RandomNumberGenerator.new()
	rng.seed = 180818

	var sun_n := SUN_DIR.normalized()

	var terrain_mat := ShaderMaterial.new()
	terrain_mat.shader = TERRAIN_SHADER
	terrain_mat.set_shader_parameter("u_sun_dir", sun_n)

	var foliage_mat := ShaderMaterial.new()
	foliage_mat.shader = FOLIAGE_SHADER
	foliage_mat.set_shader_parameter("u_sprig", preload("res://scripts/foliage.gd").sprig())
	foliage_mat.set_shader_parameter("u_sun_dir", sun_n)

	var ocean_mat := ShaderMaterial.new()
	ocean_mat.shader = OCEAN_SHADER
	ocean_mat.set_shader_parameter("u_sun_dir", sun_n)

	var sky_atmos_mat := ShaderMaterial.new()
	sky_atmos_mat.shader = SKY_ATMOS_SHADER
	sky_atmos_mat.set_shader_parameter("u_sun_pos", SUN_POS)

	var particles_mat := ShaderMaterial.new()
	particles_mat.shader = PARTICLES_SHADER

	# 8 spatially disjoint solid terrain sectors so every sector stays strictly outside
	# the four playable rectangles in XZ (no overhead spans, zero collision).
	var sectors := {
		"se_promontory": _new_sec(),
		"sw_cliff": _new_sec(),
		"nw_headland": _new_sec(),
		"ne_headland": _new_sec(),
		"north_volcano": _new_sec(),
		"west_outer": _new_sec(),
		"east_outer": _new_sec(),
		"south_outer": _new_sec(),
	}

	var sky_sec := _new_sec()
	var mist_sec := _new_sec()

	# 4 spatially disjoint foliage MultiMeshInstance3D clusters (shared ShaderMaterial)
	var boughs := {
		"se": [] as Array[Dictionary],
		"nw": [] as Array[Dictionary],
		"ne_north": [] as Array[Dictionary],
		"outer": [] as Array[Dictionary],
	}

	# Coastal surf & shallows anchor points (pos_xz, radius) collected as cliffs & stacks are placed
	var coastal_anchors: Array[Vector3] = []

	# 1. Southeast Hero Promontory (x >= 16.5, z >= 12.5):
	#    Sweeping red maple & golden groves, coastal cliffs, 3-tier shrine pagoda & stone lanterns
	_build_se_promontory(sectors.se_promontory, boughs.se, coastal_anchors, rng)

	# 2. Southwest Framing Cliff & Maple Grove (x <= -16.5, z >= 50.5)
	_build_sw_cliff(sectors.sw_cliff, boughs.outer, coastal_anchors, rng)

	# 3. Northwest Midground Maple Headland (x <= -16.5/-24.5, z in [-74, +9.8]):
	#    Massive red & gold mountain ridge, plunging sea cliffs & 5-tier pagoda silhouette
	_build_nw_headland(sectors.nw_headland, boughs.nw, coastal_anchors, rng)

	# 4. Northeast Headland & Cove (x >= 24.5, z in [-75, -28.5]):
	#    Sea-cliff beacon pagoda, golden/scarlet coastal forest & basalt sea stacks
	_build_ne_headland(sectors.ne_headland, boughs.ne_north, coastal_anchors, rng)

	# 5. Hero Far-North Snow-Striped Volcanic Peak & Shoulder Massifs (strictly z <= -78.5)
	_build_north_volcano_range(sectors.north_volcano, boughs.ne_north, coastal_anchors, rng)

	# 6. Far-West, Far-East & Far-South Sea Cliffs, Sea Stacks & Sailing Vessels (360° horizon)
	_build_outer_west(sectors.west_outer, boughs.outer, coastal_anchors, rng)
	_build_outer_east(sectors.east_outer, boughs.outer, coastal_anchors, rng)
	_build_outer_south(sectors.south_outer, boughs.outer, coastal_anchors, rng)

	# 7. Rolling Azure Maritime Ocean with Playable-Rect Cutouts & Cliffside Surf Zones (1 draw call)
	var ocean_sec := _build_ocean_mesh(coastal_anchors)

	# 8. Pale-Blue & Honey Sky Wash, Autumn Sun, High White Clouds & Drifting Mist (2 draw calls)
	_build_sky_and_clouds(sky_sec, rng)
	_build_coastal_and_mountain_mist(mist_sec, rng)

	# Commit 8 batched static solid terrain sectors (8 draw calls)
	for sname: String in sectors.keys():
		var mi := _commit_sec(container, sname, sectors[sname], terrain_mat)
		if mi != null:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# Commit rolling azure ocean (1 draw call)
	var ocean_mi := _commit_sec(container, "azure_ocean", ocean_sec, ocean_mat)
	if ocean_mi != null:
		ocean_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ocean_mi.custom_aabb = AABB(Vector3(-138.0, -16.0, -124.0), Vector3(276.0, 12.0, 228.0))

	# Commit 4 sweeping red maple & golden tree grove MultiMesh clusters (4 draw calls)
	for bkey: String in boughs.keys():
		_commit_foliage_cluster(container, "grove_" + bkey, boughs[bkey], foliage_mat)

	# Commit pale blue/honey sky wash, sun & high white clouds (1 draw call)
	var sky_mi := _commit_sec(container, "sky_and_high_clouds", sky_sec, sky_atmos_mat)
	if sky_mi != null:
		sky_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sky_mi.custom_aabb = AABB(Vector3(-135.0, -16.0, -125.0), Vector3(270.0, 130.0, 240.0))

	# Commit drifting coastal & mountain mist ribbons (1 draw call)
	var mist_mi := _commit_sec(container, "coastal_and_mountain_mist", mist_sec, sky_atmos_mat)
	if mist_mi != null:
		mist_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mist_mi.custom_aabb = AABB(Vector3(-120.0, -14.0, -116.0), Vector3(240.0, 48.0, 200.0))

	# Commit camera-wrapping sweeping maple/ginkgo leaves & drifting wind-seeds (1 draw call)
	_build_windblown_particles(container, particles_mat, rng)

	var init_done := 1.0 if _read_isle_done(st) else 0.0
	var init_gust := _read_gust(st, 0.0)
	var runtime := {
		"container": container,
		"terrain_mat": terrain_mat,
		"foliage_mat": foliage_mat,
		"ocean_mat": ocean_mat,
		"sky_atmos_mat": sky_atmos_mat,
		"particles_mat": particles_mat,
		"time": 0.0,
		"wind_dist": 0.0,
		"gust": init_gust,
		"done": init_done,
	}

	root.set_meta(META, runtime)
	if game != null and game is Object:
		var lr = game.get("level_root")
		if lr is Node3D and is_instance_valid(lr) and lr != root:
			lr.set_meta(META, runtime)

	_apply_runtime(runtime)


static func step(game, st, delta: float) -> void:
	var runtime := _resolve_runtime(game)
	if runtime.is_empty():
		return
	var container: Node3D = runtime.get("container")
	if not is_instance_valid(container):
		return

	var dt := clampf(delta, 0.0, 0.1)
	var t := float(runtime.time) + dt
	runtime.time = t

	var target_gust := _read_gust(st, t)
	var g := lerpf(float(runtime.gust), target_gust, 1.0 - exp(-dt * 7.5))
	runtime.gust = clampf(g, 0.0, 1.0)

	# Monotonically integrate wind travel distance along -Z so leaves/seeds/mist/waves
	# surge smoothly in strong gusts (0.65..1.0) without ever reversing when gusts subside!
	var surge := _smoothstep(0.62, 1.0, float(runtime.gust))
	var wind_speed := 0.55 + 1.85 * float(runtime.gust) + 1.45 * surge
	runtime.wind_dist = float(runtime.wind_dist) + dt * wind_speed

	var target_done := 1.0 if _read_isle_done(st) else 0.0
	runtime.done = move_toward(float(runtime.done), target_done, dt * 0.40)

	_apply_runtime(runtime)


# ---------------------------------------------------------------------------
# State Readers & Runtime Shader Updates
# ---------------------------------------------------------------------------

static func _resolve_runtime(game) -> Dictionary:
	if game == null:
		return {}
	if game is Object:
		var lr = game.get("level_root")
		if lr is Node3D and is_instance_valid(lr) and lr.has_meta(META):
			var d = lr.get_meta(META)
			return d if d is Dictionary else {}
		if game.has_meta(META):
			var d2 = game.get_meta(META)
			return d2 if d2 is Dictionary else {}
	return {}


static func _read_isle_done(st) -> bool:
	if st == null:
		return false
	if st is Dictionary:
		return bool(st.get("isle_done", false))
	if st is Object:
		return bool(st.get("isle_done"))
	return false


static func _read_gust(st, fallback_time: float) -> float:
	if st is Dictionary and st.has("gust"):
		return clampf(float(st["gust"]), 0.0, 1.0)
	if st is Object:
		var v = st.get("gust")
		if v != null:
			return clampf(float(v), 0.0, 1.0)
	# Default 12-second maritime autumn gust cycle (0..1, surging strongly through 0.65..1.0)
	var cyc := fposmod(fallback_time, 12.0) / 12.0
	var base := 0.16 + 0.16 * sin(cyc * TAU)
	var peak := exp(-pow((cyc - 0.68) * 6.2, 2.0)) * 0.84
	return clampf(base + peak, 0.0, 1.0)


static func _apply_runtime(rt: Dictionary) -> void:
	var t := float(rt.time)
	var g := float(rt.gust)
	var wd := float(rt.wind_dist)
	var done := _smoothstep(0.0, 1.0, float(rt.done))

	for key: String in ["terrain_mat", "foliage_mat", "ocean_mat", "sky_atmos_mat", "particles_mat"]:
		var mat: ShaderMaterial = rt[key]
		mat.set_shader_parameter("u_time", t)
		mat.set_shader_parameter("u_gust", g)
		mat.set_shader_parameter("u_wind_dist", wd)
		mat.set_shader_parameter("u_done", done)


# ---------------------------------------------------------------------------
# Strict Playable Rectangle Clearance Guard
#   Hub:   x in [-14, +14], z in [-32, +62]
#   West:  x in [-56, -14], z in [+12, +48]
#   East:  x in [+14, +56], z in [-26, +10]
#   North: x in [-22, +22], z in [-76, -32]
# ---------------------------------------------------------------------------

static func _in_playable_rect(x: float, z: float, margin: float = 1.8) -> bool:
	if x > -14.0 - margin and x < 14.0 + margin and z > -32.0 - margin and z < 62.0 + margin:
		return true
	if x > -56.0 - margin and x < -14.0 + margin and z > 12.0 - margin and z < 48.0 + margin:
		return true
	if x > 14.0 - margin and x < 56.0 + margin and z > -26.0 - margin and z < 10.0 + margin:
		return true
	if x > -22.0 - margin and x < 22.0 + margin and z > -76.0 - margin and z < -32.0 + margin:
		return true
	return false


static func _clamp_point_outside_playable(p: Vector3, margin: float = 1.6) -> Vector3:
	if not _in_playable_rect(p.x, p.z, margin):
		return p
	# Push radially outward toward nearest clear boundary
	var rects := [
		Rect2(-14.0 - margin, -32.0 - margin, 28.0 + margin * 2.0, 94.0 + margin * 2.0),
		Rect2(-56.0 - margin, 12.0 - margin, 42.0 + margin * 2.0, 36.0 + margin * 2.0),
		Rect2(14.0 - margin, -26.0 - margin, 42.0 + margin * 2.0, 36.0 + margin * 2.0),
		Rect2(-22.0 - margin, -76.0 - margin, 44.0 + margin * 2.0, 44.0 + margin * 2.0),
	]
	var out := p
	for _iter in 3:
		var moved := false
		for r: Rect2 in rects:
			if r.has_point(Vector2(out.x, out.z)):
				var dl := absf(out.x - r.position.x)
				var dr := absf(r.end.x - out.x)
				var dt := absf(out.z - r.position.y)
				var db := absf(r.end.y - out.z)
				var m := minf(minf(dl, dr), minf(dt, db))
				if m == dl:
					out.x = r.position.x - 0.15
				elif m == dr:
					out.x = r.end.x + 0.15
				elif m == dt:
					out.z = r.position.y - 0.15
				else:
					out.z = r.end.y + 0.15
				moved = true
		if not moved:
			break
	return out


# ---------------------------------------------------------------------------
# 1. Southeast Hero Promontory (x >= 16.5, z >= 12.5)
#    Prime right-hand framing from camera (0, 1.65, 55) looking -Z!
# ---------------------------------------------------------------------------

static func _build_se_promontory(
	sec: Dictionary,
	boughs: Array[Dictionary],
	anchors: Array[Vector3],
	rng: RandomNumberGenerator
) -> void:
	# Stepped coastal basalt cliff headland & golden autumn hillside terraces
	var mounds := [
		# [x, base_y, z, rx, rz, top_y, turf_cap]
		[28.0, SEA_Y - 1.5, 44.0, 10.5, 11.5, 5.2, true],
		[34.0, SEA_Y - 1.5, 25.0, 13.5, 10.5, 8.8, true],
		[44.0, SEA_Y - 1.5, 39.0, 11.5, 12.0, 6.4, true],
		[24.0, SEA_Y - 1.5, 24.0, 7.2, 8.5, 3.6, true],
		[46.0, SEA_Y - 1.5, 22.0, 9.5, 8.0, 5.0, true],
		[36.0, SEA_Y - 1.5, 56.0, 11.0, 9.5, 4.2, true],
		[55.0, SEA_Y - 1.5, 48.0, 8.0, 8.5, 2.2, false],
	]
	for m in mounds:
		_sec_coastal_cliff_mound(sec, Vector3(m[0], m[1], m[2]), m[3], m[4], m[5], 12, rng, m[6])
		anchors.append(Vector3(m[0], m[2], maxf(m[3], m[4]) + 5.0))

	# Dramatic jutting sea stacks off the SE headland (x >= 60, z >= 18)
	var stacks := [
		[63.0, 26.0, 5.2, 16.5],
		[72.0, 38.0, 6.5, 21.0],
		[66.0, 58.0, 5.8, 17.5],
	]
	for sk in stacks:
		_sec_sea_stack(sec, Vector3(sk[0], SEA_Y - 1.5, sk[1]), sk[2], sk[3], rng)
		anchors.append(Vector3(sk[0], sk[1], sk[2] + 5.5))

	# Hero Right-Third 3-Tier Curved-Eave Pagoda perched on the maple promontory!
	_sec_pagoda(sec, Vector3(34.5, 8.6, 23.0), 3, 1.12, -0.42, true)
	# Weathered stone lanterns flanking the cliff overlook path
	_sec_stone_lantern(sec, Vector3(26.5, 4.5, 28.0), 1.15)
	_sec_stone_lantern(sec, Vector3(29.0, 6.2, 19.5), 1.05)

	# Massive sweeping red maple & golden ginkgo groves blanketing the SE promontory!
	var grove_trees := [
		# Red Maple foreground & pagoda frame (species ~ 0.10..0.38)
		[21.5, 3.0, 44.0, 1.18, 0.14],
		[25.5, 4.6, 48.0, 1.32, 0.24],
		[22.5, 3.2, 34.0, 1.25, 0.18],
		[27.5, 5.4, 37.5, 1.38, 0.30],
		[23.0, 3.4, 21.5, 1.22, 0.12],
		[29.5, 7.6, 29.0, 1.30, 0.22],
		[39.5, 7.2, 26.5, 1.42, 0.16],
		[37.0, 6.8, 17.5, 1.28, 0.28],
		[43.0, 5.8, 33.5, 1.35, 0.20],
		[31.5, 4.4, 53.0, 1.26, 0.34],
		# Golden Ginkgo & Persimmon sweeping ridges (species ~ 0.50..0.92)
		[31.5, 5.2, 42.5, 1.44, 0.58],
		[37.5, 6.0, 46.0, 1.36, 0.68],
		[45.5, 6.2, 42.5, 1.48, 0.54],
		[49.0, 4.8, 25.0, 1.30, 0.62],
		[41.5, 5.0, 52.0, 1.28, 0.74],
		[25.5, 4.0, 56.5, 1.16, 0.86],
		[48.5, 4.5, 36.5, 1.24, 0.88],
		[33.5, 6.4, 33.0, 1.32, 0.64],
		[26.5, 4.2, 16.5, 1.12, 0.56],
		[43.5, 4.6, 17.5, 1.18, 0.72],
		[52.0, 3.2, 45.5, 1.15, 0.22],
		[39.5, 4.2, 58.5, 1.20, 0.60],
	]
	for tr in grove_trees:
		_add_sweeping_tree(sec, boughs, Vector3(tr[0], tr[1], tr[2]), tr[3], tr[4], rng)


# ---------------------------------------------------------------------------
# 2. Southwest Framing Cliff & Autumn Grove (x <= -16.5, z >= 50.5)
# ---------------------------------------------------------------------------

static func _build_sw_cliff(
	sec: Dictionary,
	boughs: Array[Dictionary],
	anchors: Array[Vector3],
	rng: RandomNumberGenerator
) -> void:
	var mounds := [
		[-28.0, SEA_Y - 1.5, 62.0, 10.0, 9.5, 5.0, true],
		[-44.0, SEA_Y - 1.5, 64.0, 12.5, 10.5, 6.8, true],
		[-62.0, SEA_Y - 1.5, 62.0, 11.0, 10.5, 5.5, false],
	]
	for m in mounds:
		_sec_coastal_cliff_mound(sec, Vector3(m[0], m[1], m[2]), m[3], m[4], m[5], 10, rng, m[6])
		anchors.append(Vector3(m[0], m[2], maxf(m[3], m[4]) + 5.0))

	var trees := [
		[-22.5, 3.6, 56.5, 1.18, 0.16],
		[-29.5, 4.8, 60.5, 1.32, 0.62],
		[-38.5, 5.8, 59.0, 1.36, 0.24],
		[-46.5, 6.4, 63.5, 1.40, 0.58],
		[-53.5, 5.2, 57.5, 1.24, 0.86],
		[-34.0, 4.4, 67.5, 1.28, 0.18],
	]
	for tr in trees:
		_add_sweeping_tree(sec, boughs, Vector3(tr[0], tr[1], tr[2]), tr[3], tr[4], rng)


# ---------------------------------------------------------------------------
# 3. Northwest Midground Maple Headland & 5-Tier Pagoda (x <= -16.5/-24.5, z in [-74, +9.8])
#    Prime left-midground hero framing from (0, 1.65, 55)!
# ---------------------------------------------------------------------------

static func _build_nw_headland(
	sec: Dictionary,
	boughs: Array[Dictionary],
	anchors: Array[Vector3],
	rng: RandomNumberGenerator
) -> void:
	var mounds := [
		# [x, base_y, z, rx, rz, top_y, turf_cap]
		[-32.0, SEA_Y - 1.5, -2.0, 13.0, 10.5, 9.2, true],
		[-42.0, SEA_Y - 1.5, -18.0, 15.0, 14.0, 14.8, true],
		[-54.0, SEA_Y - 1.5, -4.0, 13.0, 11.5, 11.5, true],
		[-39.0, SEA_Y - 1.5, -44.0, 13.5, 14.5, 13.2, true],
		[-56.0, SEA_Y - 1.5, -36.0, 14.0, 15.0, 16.5, true],
		[-42.0, SEA_Y - 1.5, -64.0, 13.5, 10.5, 9.8, true],
		[-64.0, SEA_Y - 1.5, -60.0, 12.0, 13.0, 11.0, false],
		[-23.5, SEA_Y - 1.5, -18.0, 6.2, 11.0, 6.2, true],
	]
	for m in mounds:
		_sec_coastal_cliff_mound(sec, Vector3(m[0], m[1], m[2]), m[3], m[4], m[5], 12, rng, m[6])
		anchors.append(Vector3(m[0], m[2], maxf(m[3], m[4]) + 5.5))

	# Hero Left-Third 5-Tier Mountain-Shrine Pagoda silhouetted above the sweeping scarlet & gold ridge!
	_sec_pagoda(sec, Vector3(-39.0, 14.5, -16.0), 5, 1.18, 0.36, true)
	# Distant Misty NW Islet 3-Tier Pagoda overlooking the northern strait
	_sec_pagoda(sec, Vector3(-62.0, 10.8, -60.0), 3, 1.05, 0.62, false)
	# Coastal stone lanterns on the lower promontory ledge
	_sec_stone_lantern(sec, Vector3(-24.5, 6.0, -4.5), 1.15)
	_sec_stone_lantern(sec, Vector3(-28.0, 8.2, -14.0), 1.10)

	# Massive sweeping crimson maple & golden groves carpeting the NW mountain headland!
	var grove_trees := [
		# Front-facing crimson maple cascade (visible straight down the left flank from spawn!)
		[-22.0, 5.2, 2.0, 1.24, 0.14],
		[-27.5, 8.2, 3.5, 1.38, 0.22],
		[-35.0, 9.0, 2.0, 1.45, 0.18],
		[-45.0, 10.2, 1.0, 1.48, 0.28],
		[-23.5, 6.0, -9.5, 1.28, 0.12],
		[-31.0, 11.2, -9.0, 1.42, 0.32],
		[-46.0, 13.8, -11.5, 1.52, 0.16],
		[-32.0, 12.0, -24.0, 1.44, 0.24],
		[-48.0, 14.5, -24.0, 1.56, 0.20],
		[-35.0, 11.8, -38.0, 1.48, 0.15],
		[-48.0, 15.2, -39.0, 1.54, 0.26],
		[-38.0, 9.2, -59.0, 1.38, 0.18],
		# Sweeping golden ginkgo & luminous amber groves weaving through the red maples!
		[-29.5, 8.5, -2.5, 1.40, 0.56],
		[-39.5, 10.5, -4.5, 1.50, 0.64],
		[-52.0, 11.4, -7.0, 1.55, 0.52],
		[-24.5, 5.8, -21.0, 1.26, 0.68],
		[-36.5, 13.2, -29.0, 1.46, 0.60],
		[-55.0, 15.8, -29.0, 1.62, 0.72],
		[-44.0, 13.0, -49.0, 1.50, 0.58],
		[-31.5, 10.4, -48.0, 1.38, 0.86],
		[-52.0, 14.0, -47.0, 1.48, 0.66],
		[-46.0, 9.4, -66.0, 1.42, 0.54],
		[-32.5, 8.6, -65.0, 1.34, 0.88],
		[-59.0, 10.5, -16.0, 1.45, 0.62],
	]
	for tr in grove_trees:
		_add_sweeping_tree(sec, boughs, Vector3(tr[0], tr[1], tr[2]), tr[3], tr[4], rng)


# ---------------------------------------------------------------------------
# 4. Northeast Headland, Beacon Pagoda & Sheltered Bay (x >= 24.5, z in [-75, -28.5])
# ---------------------------------------------------------------------------

static func _build_ne_headland(
	sec: Dictionary,
	boughs: Array[Dictionary],
	anchors: Array[Vector3],
	rng: RandomNumberGenerator
) -> void:
	var mounds := [
		[40.0, SEA_Y - 1.5, -42.0, 13.5, 11.5, 12.2, true],
		[52.0, SEA_Y - 1.5, -56.0, 15.0, 13.5, 15.2, true],
		[36.0, SEA_Y - 1.5, -62.0, 10.5, 10.5, 9.5, true],
		[66.0, SEA_Y - 1.5, -46.0, 12.0, 12.5, 10.5, false],
	]
	for m in mounds:
		_sec_coastal_cliff_mound(sec, Vector3(m[0], m[1], m[2]), m[3], m[4], m[5], 12, rng, m[6])
		anchors.append(Vector3(m[0], m[2], maxf(m[3], m[4]) + 5.5))

	# Sea stacks guarding the NE cove
	var stacks := [
		[30.0, -34.0, 3.8, 14.0],
		[78.0, -58.0, 6.2, 20.0],
		[70.0, -68.0, 5.0, 16.5],
	]
	for sk in stacks:
		_sec_sea_stack(sec, Vector3(sk[0], SEA_Y - 1.5, sk[1]), sk[2], sk[3], rng)
		anchors.append(Vector3(sk[0], sk[1], sk[2] + 5.0))

	# NE Coastal Beacon 3-Tier Pagoda high on the eastern sea-cliff!
	_sec_pagoda(sec, Vector3(50.0, 14.8, -54.0), 3, 1.15, -0.55, true)
	_sec_stone_lantern(sec, Vector3(36.0, 10.5, -44.0), 1.15)

	# Sweeping golden & crimson groves along the NE headland
	var grove_trees := [
		[33.0, 9.6, -37.5, 1.32, 0.16],
		[42.0, 11.8, -39.0, 1.44, 0.58],
		[49.5, 12.6, -44.5, 1.48, 0.22],
		[35.5, 9.2, -55.0, 1.36, 0.64],
		[43.5, 13.4, -52.0, 1.46, 0.14],
		[57.5, 13.8, -59.0, 1.52, 0.68],
		[48.5, 12.2, -64.5, 1.40, 0.26],
		[34.0, 8.8, -66.0, 1.30, 0.86],
		[61.5, 10.4, -47.0, 1.38, 0.54],
		[39.0, 10.8, -47.5, 1.42, 0.20],
	]
	for tr in grove_trees:
		_add_sweeping_tree(sec, boughs, Vector3(tr[0], tr[1], tr[2]), tr[3], tr[4], rng)


# ---------------------------------------------------------------------------
# 5. Hero Far-North Snow-Striped Volcanic Peak & Shoulder Massifs (strictly z <= -78.5)
#    All vertices strictly inside z in [-119.5, -79.0] and dist <= 176m from (0, 1.65, 55)!
# ---------------------------------------------------------------------------

static func _build_north_volcano_range(
	sec: Dictionary,
	boughs: Array[Dictionary],
	anchors: Array[Vector3],
	rng: RandomNumberGenerator
) -> void:
	# THE GREAT SNOW-STRIPED VOLCANIC PEAK (centered at x=2, z=-103, summit y=63.0!)
	# Wide sweeping east-west catenary foothills (rx=52m) with north-south extent strictly in [-119, -80]
	_sec_volcanic_peak(
		sec,
		Vector3(2.0, SEA_Y - 1.5, -103.0),
		52.0,    # rx (east-west majestic sweeping breadth)
		22.5,    # rz_south (front foot at z = -80.5, safely north of -76!)
		15.5,    # rz_north (back edge at z = -118.5, well within 180m far plane!)
		74.5,    # height from SEA_Y - 1.5 (-13.0) up to y = 61.5!
		36,      # radial segments for crisp fluted snow-striped gullies
		16,      # vertical catenary rings
		true,    # caldera notch & twin volcanic shoulders
		rng
	)
	anchors.append(Vector3(2.0, -96.0, 44.0))

	# Flanking West & East Volcanic Shoulder Peaks framing the central summit across the strait
	_sec_volcanic_peak(
		sec,
		Vector3(-58.0, SEA_Y - 1.5, -99.0),
		32.0, 18.0, 14.0, 49.0, 24, 12, false, rng
	)
	anchors.append(Vector3(-58.0, -94.0, 28.0))

	_sec_volcanic_peak(
		sec,
		Vector3(62.0, SEA_Y - 1.5, -99.0),
		30.0, 18.0, 14.0, 45.0, 24, 12, false, rng
	)
	anchors.append(Vector3(62.0, -94.0, 26.0))

	# Rugged basalt sea stacks in the northern strait framing the volcano's reflection
	var stacks := [
		[-34.0, -83.0, 4.4, 15.5],
		[38.0, -82.0, 4.8, 17.0],
		[-82.0, -86.0, 6.2, 22.0],
		[84.0, -86.0, 5.8, 19.5],
	]
	for sk in stacks:
		_sec_sea_stack(sec, Vector3(sk[0], SEA_Y - 1.5, sk[1]), sk[2], sk[3], rng)
		anchors.append(Vector3(sk[0], sk[1], sk[2] + 5.5))

	# Crimson & golden foothill groves hugging the lower skirts of the northern volcanic foothills (z <= -81)
	var foothill_trees := [
		[-22.0, 4.2, -84.0, 1.38, 0.18],
		[-12.0, 6.5, -83.5, 1.42, 0.62],
		[0.0, 7.2, -83.0, 1.46, 0.22],
		[14.0, 6.2, -83.5, 1.40, 0.58],
		[25.0, 4.5, -84.5, 1.38, 0.14],
		[-42.0, 5.8, -85.5, 1.45, 0.66],
		[-54.0, 7.6, -84.5, 1.52, 0.20],
		[48.0, 6.8, -85.0, 1.46, 0.56],
		[60.0, 7.2, -84.5, 1.48, 0.24],
		[-30.0, 4.8, -87.0, 1.36, 0.86],
		[32.0, 4.6, -87.0, 1.36, 0.72],
	]
	for tr in foothill_trees:
		_add_sweeping_tree(sec, boughs, Vector3(tr[0], tr[1], tr[2]), tr[3], tr[4], rng)

	# Distant traditional wooden sailing vessels gliding across the northern strait!
	_sec_sailing_vessel(sec, Vector3(-28.0, SEA_Y + 0.1, -80.5), 1.05, 0.35)
	_sec_sailing_vessel(sec, Vector3(31.0, SEA_Y + 0.1, -79.5), 0.95, -0.45)


# ---------------------------------------------------------------------------
# 6. Far-West, Far-East & Far-South Sea Cliffs, Outer Headlands & Sails (360°)
# ---------------------------------------------------------------------------

static func _build_outer_west(
	sec: Dictionary,
	boughs: Array[Dictionary],
	anchors: Array[Vector3],
	rng: RandomNumberGenerator
) -> void:
	# Sheer western coastal cliffs just beyond the West playable rect (x <= -58.5)
	var mounds := [
		[-70.0, SEA_Y - 1.5, 30.0, 10.5, 16.0, 8.2, true],
		[-74.0, SEA_Y - 1.5, 10.0, 11.5, 12.5, 10.0, true],
		[-82.0, SEA_Y - 1.5, -24.0, 12.5, 15.0, 12.5, false],
		[-96.0, SEA_Y - 1.5, 42.0, 13.0, 14.0, 11.0, false],
	]
	for m in mounds:
		_sec_coastal_cliff_mound(sec, Vector3(m[0], m[1], m[2]), m[3], m[4], m[5], 10, rng, m[6])
		anchors.append(Vector3(m[0], m[2], maxf(m[3], m[4]) + 5.0))

	var stacks := [
		[-88.0, 16.0, 5.5, 18.0],
		[-94.0, -6.0, 6.2, 22.0],
		[-80.0, 56.0, 5.0, 16.0],
	]
	for sk in stacks:
		_sec_sea_stack(sec, Vector3(sk[0], SEA_Y - 1.5, sk[1]), sk[2], sk[3], rng)
		anchors.append(Vector3(sk[0], sk[1], sk[2] + 5.0))

	var trees := [
		[-65.0, 7.2, 34.0, 1.38, 0.22],
		[-68.0, 7.8, 22.0, 1.44, 0.62],
		[-69.0, 9.4, 12.0, 1.48, 0.16],
		[-74.0, 8.8, 28.0, 1.42, 0.68],
		[-76.0, 10.8, -18.0, 1.50, 0.24],
	]
	for tr in trees:
		_add_sweeping_tree(sec, boughs, Vector3(tr[0], tr[1], tr[2]), tr[3], tr[4], rng)

	# Western maritime sails riding the azure swells
	_sec_sailing_vessel(sec, Vector3(-92.0, SEA_Y + 0.1, 28.0), 1.15, 0.22)
	_sec_sailing_vessel(sec, Vector3(-86.0, SEA_Y + 0.1, -46.0), 1.05, 0.50)


static func _build_outer_east(
	sec: Dictionary,
	boughs: Array[Dictionary],
	anchors: Array[Vector3],
	rng: RandomNumberGenerator
) -> void:
	# Eastern coastal cliffs & sea stacks beyond the East playable rect (x >= +58.5)
	var mounds := [
		[70.0, SEA_Y - 1.5, -8.0, 10.5, 15.0, 8.8, true],
		[76.0, SEA_Y - 1.5, -28.0, 12.0, 12.0, 10.2, true],
		[92.0, SEA_Y - 1.5, 14.0, 13.0, 15.0, 11.5, false],
	]
	for m in mounds:
		_sec_coastal_cliff_mound(sec, Vector3(m[0], m[1], m[2]), m[3], m[4], m[5], 10, rng, m[6])
		anchors.append(Vector3(m[0], m[2], maxf(m[3], m[4]) + 5.0))

	var stacks := [
		[84.0, -18.0, 5.6, 19.5],
		[88.0, 34.0, 6.0, 21.0],
		[96.0, -44.0, 6.5, 22.5],
	]
	for sk in stacks:
		_sec_sea_stack(sec, Vector3(sk[0], SEA_Y - 1.5, sk[1]), sk[2], sk[3], rng)
		anchors.append(Vector3(sk[0], sk[1], sk[2] + 5.0))

	var trees := [
		[66.0, 8.2, -10.0, 1.42, 0.18],
		[70.0, 8.6, -2.0, 1.38, 0.64],
		[72.0, 9.6, -24.0, 1.46, 0.24],
		[76.0, 9.4, -32.0, 1.42, 0.58],
	]
	for tr in trees:
		_add_sweeping_tree(sec, boughs, Vector3(tr[0], tr[1], tr[2]), tr[3], tr[4], rng)

	# Hero Eastern Bay Sailing Vessels catching the golden sun-glitter path!
	_sec_sailing_vessel(sec, Vector3(74.0, SEA_Y + 0.1, 16.0), 1.22, -0.28)
	_sec_sailing_vessel(sec, Vector3(84.0, SEA_Y + 0.1, -36.0), 1.08, -0.42)


static func _build_outer_south(
	sec: Dictionary,
	boughs: Array[Dictionary],
	anchors: Array[Vector3],
	rng: RandomNumberGenerator
) -> void:
	# Distant southern coastal cliff & sea stacks behind spawn (strictly z >= +65.5)
	var mounds := [
		[0.0, SEA_Y - 1.5, 84.0, 18.0, 11.5, 7.2, true],
		[-38.0, SEA_Y - 1.5, 86.0, 16.0, 12.0, 9.4, false],
		[44.0, SEA_Y - 1.5, 82.0, 15.0, 12.0, 8.5, false],
	]
	for m in mounds:
		_sec_coastal_cliff_mound(sec, Vector3(m[0], m[1], m[2]), m[3], m[4], m[5], 10, rng, m[6])
		anchors.append(Vector3(m[0], m[2], maxf(m[3], m[4]) + 5.0))

	var trees := [
		[-8.0, 6.4, 80.5, 1.34, 0.20],
		[9.0, 6.2, 81.5, 1.36, 0.62],
		[38.0, 7.5, 79.0, 1.40, 0.16],
		[-34.0, 8.2, 82.0, 1.42, 0.58],
	]
	for tr in trees:
		_add_sweeping_tree(sec, boughs, Vector3(tr[0], tr[1], tr[2]), tr[3], tr[4], rng)


# ---------------------------------------------------------------------------
# 7. Rolling Azure Ocean Grid (Strictly Outside the 4 Playable Rectangles!)
# ---------------------------------------------------------------------------

static func _build_ocean_mesh(coastal_anchors: Array[Vector3]) -> Dictionary:
	var sec := _new_sec()
	var verts: PackedVector3Array = sec.verts
	var norms: PackedVector3Array = sec.norms
	var uvs: PackedVector2Array = sec.uvs
	var uv2s: PackedVector2Array = sec.uv2s
	var cols: PackedColorArray = sec.cols
	var idxs: PackedInt32Array = sec.idxs

	var step := 4.5
	var x_min := -135.0
	var x_max := 135.0
	var z_min := -121.5
	var z_max := 99.0
	var nx := int((x_max - x_min) / step)
	var nz := int((z_max - z_min) / step)

	# Precompute grid vertex coastal shallows (r) and cliffside surf foam (g)
	for iz in nz:
		var z0 := z_min + float(iz) * step
		var z1 := z0 + step
		for ix in nx:
			var x0 := x_min + float(ix) * step
			var x1 := x0 + step

			# Skip any quad touching the 4 playable rectangles (+ 1.6m safety margin)
			if _in_playable_rect(x0, z0, 1.6) or _in_playable_rect(x1, z0, 1.6) \
				or _in_playable_rect(x1, z1, 1.6) or _in_playable_rect(x0, z1, 1.6) \
				or _in_playable_rect((x0 + x1) * 0.5, (z0 + z1) * 0.5, 1.6):
				continue

			var p00 := Vector3(x0, SEA_Y, z0)
			var p10 := Vector3(x1, SEA_Y, z0)
			var p11 := Vector3(x1, SEA_Y, z1)
			var p01 := Vector3(x0, SEA_Y, z1)

			var c00 := _ocean_coastal_color(x0, z0, coastal_anchors)
			var c10 := _ocean_coastal_color(x1, z0, coastal_anchors)
			var c11 := _ocean_coastal_color(x1, z1, coastal_anchors)
			var c01 := _ocean_coastal_color(x0, z1, coastal_anchors)

			var bi := verts.size()
			verts.append_array([p00, p10, p11, p01])
			norms.append_array([Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP])
			uvs.append_array([
				Vector2((x0 - x_min) / (x_max - x_min), (z0 - z_min) / (z_max - z_min)),
				Vector2((x1 - x_min) / (x_max - x_min), (z0 - z_min) / (z_max - z_min)),
				Vector2((x1 - x_min) / (x_max - x_min), (z1 - z_min) / (z_max - z_min)),
				Vector2((x0 - x_min) / (x_max - x_min), (z1 - z_min) / (z_max - z_min)),
			])
			for _k in 4:
				uv2s.append(Vector2.ZERO)
			cols.append_array([c00, c10, c11, c01])
			# Upward-facing CW winding when viewed from +Y: p00(NW)->p10(NE)->p11(SE)->p01(SW)
			idxs.append_array([bi, bi + 1, bi + 2, bi, bi + 2, bi + 3])

	return sec


static func _ocean_coastal_color(x: float, z: float, anchors: Array[Vector3]) -> Color:
	var min_d := 999.0
	for a: Vector3 in anchors:
		var d := Vector2(x - a.x, z - a.y).length() - a.z
		if d < min_d:
			min_d = d
	# Also compute gentle surf proximity around the outer island cliff drop
	var play_d := _dist_to_playable_edge(x, z)
	min_d = minf(min_d, play_d)

	var shallow := 1.0 - _smoothstep(-2.0, 20.0, min_d)
	var surf := 1.0 - _smoothstep(-1.5, 6.2, min_d)
	return Color(clampf(shallow, 0.0, 1.0), clampf(surf, 0.0, 1.0), 0.0, 1.0)


const PLAYABLE_RECTS := [
	Rect2(-14.0, -32.0, 28.0, 94.0),
	Rect2(-56.0, 12.0, 42.0, 36.0),
	Rect2(14.0, -26.0, 42.0, 36.0),
	Rect2(-22.0, -76.0, 44.0, 44.0),
]


static func _dist_to_playable_edge(x: float, z: float) -> float:
	var best := 999.0
	for r: Rect2 in PLAYABLE_RECTS:
		var dx := maxf(maxf(r.position.x - x, 0.0), x - r.end.x)
		var dz := maxf(maxf(r.position.y - z, 0.0), z - r.end.y)
		best = minf(best, sqrt(dx * dx + dz * dz))
	return best


# ---------------------------------------------------------------------------
# 8. Pale-Blue & Honey Sky Wash, Autumn Sun, High White Clouds & Drifting Mist
#    ALL vertices strictly outside the 4 playable rectangles in XZ and within far = 180m!
# ---------------------------------------------------------------------------

static func _build_sky_and_clouds(sec: Dictionary, rng: RandomNumberGenerator) -> void:
	# 1) Curved panoramic pale-blue & warm-honey sky backdrop band (mode alpha = 0.12)
	#    Positioned along a curved horizon shell around the playable world (radius ~164m from HERO_CAM),
	#    strictly skipping any quad whose vertices would enter the playable rects!
	var segs_az := 32
	var segs_el := 6
	var r_dome := 165.0
	var el_min := -0.09
	var el_max := 0.56 # ~32 degrees up, stays strictly north of z = -76 on the north side!

	var verts: PackedVector3Array = sec.verts
	var norms: PackedVector3Array = sec.norms
	var uvs: PackedVector2Array = sec.uvs
	var uv2s: PackedVector2Array = sec.uv2s
	var cols: PackedColorArray = sec.cols
	var idxs: PackedInt32Array = sec.idxs

	for ie in segs_el:
		var v0 := float(ie) / float(segs_el)
		var v1 := float(ie + 1) / float(segs_el)
		var e0 := lerpf(el_min, el_max, v0)
		var e1 := lerpf(el_min, el_max, v1)
		for ia in segs_az:
			var u0 := float(ia) / float(segs_az)
			var u1 := float(ia + 1) / float(segs_az)
			var a0 := u0 * TAU
			var a1 := u1 * TAU

			var p00 := _dome_pt(r_dome, a0, e0)
			var p10 := _dome_pt(r_dome, a1, e0)
			var p11 := _dome_pt(r_dome, a1, e1)
			var p01 := _dome_pt(r_dome, a0, e1)

			if _in_playable_rect(p00.x, p00.z, 2.0) or _in_playable_rect(p10.x, p10.z, 2.0) \
				or _in_playable_rect(p11.x, p11.z, 2.0) or _in_playable_rect(p01.x, p01.z, 2.0):
				continue

			var col := Color(0.76, 1.0, 0.0, 0.12)
			var n := (HERO_CAM - (p00 + p11) * 0.5).normalized()
			var bi := verts.size()
			verts.append_array([p00, p10, p11, p01])
			norms.append_array([n, n, n, n])
			uvs.append_array([Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1), Vector2(u0, v1)])
			for _k in 4:
				uv2s.append(Vector2.ZERO)
				cols.append(col)
			idxs.append_array([bi, bi + 2, bi + 1, bi, bi + 3, bi + 2])

	# 2) Luminous honey autumn sun disc & dawn aureole (mode alpha = 0.36)
	var sun_face := (HERO_CAM - SUN_POS).normalized()
	_sec_billboard_quad(sec, SUN_POS, Vector2(56.0, 56.0), sun_face, Color(1.0, 1.0, 0.0, 0.36))

	# 3) High wind-combed white clouds across the pale-blue sky (mode alpha = 0.62)
	#    Every cloud quad center & corners verified strictly outside the 4 playable rectangles!
	var cloud_specs := [
		# Hero northern sky above the snow-striped volcanic peak (z in [-106, -86], y in [56, 90])
		[Vector3(-34.0, 74.0, -96.0), Vector2(68.0, 24.0), 0.78, 0.85],
		[Vector3(16.0, 82.0, -92.0), Vector2(76.0, 26.0), 0.74, 0.95],
		[Vector3(64.0, 68.0, -94.0), Vector2(64.0, 22.0), 0.72, 1.00],
		[Vector3(-76.0, 62.0, -96.0), Vector2(60.0, 21.0), 0.70, 0.75],
		[Vector3(-6.0, 64.0, -104.0), Vector2(82.0, 24.0), 0.66, 0.90],
		[Vector3(38.0, 56.0, -106.0), Vector2(58.0, 19.0), 0.62, 1.00],
		# Upper-left & upper-right framing high white cirrus/cumulus decks (NW, NE, SE, W, E)
		[Vector3(-68.0, 64.0, -44.0), Vector2(54.0, 18.0), 0.68, 0.70],
		[Vector3(-72.0, 58.0, 12.0), Vector2(52.0, 18.0), 0.64, 0.65],
		[Vector3(70.0, 66.0, -48.0), Vector2(56.0, 19.0), 0.72, 0.95],
		[Vector3(68.0, 60.0, 26.0), Vector2(52.0, 18.0), 0.68, 0.88],
		[Vector3(44.0, 52.0, 34.0), Vector2(38.0, 14.0), 0.56, 0.82],
		[Vector3(-42.0, 56.0, -24.0), Vector2(36.0, 14.0), 0.58, 0.72],
		# Southern sky clouds behind spawn (360° completion)
		[Vector3(-18.0, 58.0, 90.0), Vector2(62.0, 20.0), 0.60, 0.70],
		[Vector3(42.0, 54.0, 88.0), Vector2(58.0, 19.0), 0.58, 0.76],
	]
	for cs in cloud_specs:
		var cpos: Vector3 = cs[0]
		var csz: Vector2 = cs[1]
		var face := (HERO_CAM - cpos).normalized()
		var col := Color(float(cs[2]), float(cs[3]), rng.randf(), 0.62)
		_sec_safe_billboard_quad(sec, cpos, csz, face, col)


static func _dome_pt(radius: float, az: float, elev: float) -> Vector3:
	# Centered slightly north of origin so the northern sky band sits inside far=180 from HERO_CAM
	var center := Vector3(0.0, 4.0, 48.0)
	var ce := cos(elev)
	return center + Vector3(sin(az) * ce * radius, sin(elev) * radius, -cos(az) * ce * radius)


static func _build_coastal_and_mountain_mist(sec: Dictionary, rng: RandomNumberGenerator) -> void:
	# Silky drifting mist ribbons curling along the northern strait, volcano foothills & sea cliffs
	# (mode alpha = 0.88; COLOR.r = opacity, COLOR.g = honey warmth, COLOR.b = seed)
	var mist_specs := [
		# Northern strait & volcanic foothill mist layer separating island from snow-striped peak
		[Vector3(0.0, 4.0, -84.0), Vector2(68.0, 18.0), Vector3(0.0, 0.08, 0.99), 0.34, 0.55],
		[Vector3(-34.0, 7.5, -86.0), Vector2(56.0, 16.0), Vector3(0.22, 0.08, 0.97), 0.32, 0.45],
		[Vector3(36.0, 7.0, -86.0), Vector2(56.0, 16.0), Vector3(-0.22, 0.08, 0.97), 0.34, 0.72],
		[Vector3(-2.0, 18.0, -92.0), Vector2(74.0, 15.0), Vector3(0.0, 0.05, 0.99), 0.24, 0.65],
		# NW headland sea-cliff & maple-valley mist
		[Vector3(-36.0, 2.0, -10.0), Vector2(36.0, 12.0), Vector3(0.55, 0.08, 0.83), 0.26, 0.48],
		[Vector3(-48.0, 5.0, -48.0), Vector2(44.0, 14.0), Vector3(0.42, 0.08, 0.90), 0.28, 0.52],
		# SE coastal cliff & cove mist
		[Vector3(38.0, 0.5, 32.0), Vector2(36.0, 11.0), Vector3(-0.62, 0.08, 0.78), 0.24, 0.68],
		[Vector3(56.0, -3.0, 24.0), Vector2(40.0, 12.0), Vector3(-0.78, 0.08, 0.62), 0.28, 0.75],
		# NE sheltered cove & beacon-cliff mist
		[Vector3(46.0, 4.0, -46.0), Vector2(42.0, 14.0), Vector3(-0.48, 0.08, 0.87), 0.28, 0.78],
		[Vector3(68.0, -2.5, -56.0), Vector2(44.0, 13.0), Vector3(-0.65, 0.08, 0.75), 0.26, 0.72],
		# Outer west & east sea-cliff mist
		[Vector3(-76.0, -1.5, 16.0), Vector2(46.0, 14.0), Vector3(0.92, 0.08, 0.38), 0.26, 0.45],
		[Vector3(78.0, -1.5, -14.0), Vector2(46.0, 14.0), Vector3(-0.92, 0.08, 0.38), 0.26, 0.74],
	]
	for ms in mist_specs:
		var mcol := Color(float(ms[3]), float(ms[4]), rng.randf(), 0.88)
		_sec_safe_billboard_quad(sec, ms[0], ms[1], (ms[2] as Vector3).normalized(), mcol)


# ---------------------------------------------------------------------------
# 9. MultiMesh Builders: Sweeping Maple/Gold Groves & Camera-Wrapping Leaves/Seeds
# ---------------------------------------------------------------------------

# Fit each rotated crown around its branch tip. At full gust isle_foliage.gdshader
# moves tips up to 0.528 * flex sideways and 2.52 * flex north.
static func _fit_bough(pos: Vector3, basis: Basis) -> Basis:
	var bounds := Transform3D(basis, Vector3.ZERO) * _canopy_bough_mesh.get_aabb()
	var fit := 1.0
	for area: Rect2 in PLAYABLE_RECTS:
		var r := area.grow_individual(0.73, 0.02, 0.73, 3.43)
		# Staying clear on either horizontal axis separates the entire bough.
		var fit_x := maxf((r.position.x - pos.x) / bounds.end.x, (r.end.x - pos.x) / bounds.position.x)
		var fit_z := maxf((r.position.y - pos.z) / bounds.end.z, (r.end.y - pos.z) / bounds.position.z)
		fit = minf(fit, maxf(fit_x, fit_z))
	return basis.scaled(Vector3.ONE * fit)


static func _commit_foliage_cluster(
	parent: Node3D,
	node_name: String,
	spots: Array[Dictionary],
	foliage_mat: Material
) -> void:
	if spots.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = _canopy_bough_mesh
	mm.instance_count = spots.size()

	var min_v := Vector3(INF, INF, INF)
	var max_v := Vector3(-INF, -INF, -INF)
	for i in spots.size():
		var sp: Dictionary = spots[i]
		var pos: Vector3 = sp.pos
		var sc: Vector3 = sp.scale
		var b := Basis(Vector3.UP, float(sp.rot_y)) * Basis(Vector3.RIGHT, float(sp.tilt_x)).scaled(sc)
		mm.set_instance_transform(i, Transform3D(_fit_bough(pos, b), pos))
		mm.set_instance_custom_data(i, Color(float(sp.species), float(sp.phase), float(sp.flex), float(sp.tint)))
		var pad := Vector3(sc.x * 2.2, sc.y * 1.4, sc.z * 2.2)
		min_v = min_v.min(pos - pad)
		max_v = max_v.max(pos + pad)

	var mmi := MultiMeshInstance3D.new()
	mmi.name = node_name
	mmi.multimesh = mm
	mmi.material_override = foliage_mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.custom_aabb = AABB(min_v, (max_v - min_v).max(Vector3(1.0, 1.0, 1.0)))
	parent.add_child(mmi)


static func _build_windblown_particles(
	parent: Node3D,
	particles_mat: Material,
	rng: RandomNumberGenerator
) -> void:
	var count := 920
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = _unit_quad
	mm.instance_count = count

	for i in count:
		mm.set_instance_transform(i, Transform3D.IDENTITY)
		mm.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), rng.randf()))

	var mmi := MultiMeshInstance3D.new()
	mmi.name = "windblown_leaves_and_seeds"
	mmi.multimesh = mm
	mmi.material_override = particles_mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.custom_aabb = AABB(Vector3(-135.0, -16.0, -125.0), Vector3(270.0, 110.0, 235.0))
	parent.add_child(mmi)


# ---------------------------------------------------------------------------
# Sculptural Landscape Builders:
#   - Snow-Striped Volcanic Peak
#   - Coastal Basalt Cliffs & Sea Stacks
#   - Curved-Eave Pagoda Silhouettes & Stone Lanterns
#   - Sweeping Red Maple & Golden Autumn Trees
#   - Coastal Sailing Vessels with Gust-Billowing Ribbed Sails
# ---------------------------------------------------------------------------

static func _sec_volcanic_peak(
	sec: Dictionary,
	base_center: Vector3,
	rx: float,
	rz_south: float,
	rz_north: float,
	height: float,
	radial_segs: int,
	rings: int,
	caldera_notch: bool,
	rng: RandomNumberGenerator
) -> void:
	# High-resolution sculpted volcanic stratovolcano with graceful concave catenary slopes,
	# deeply fluted radial lava ribs & snow-catching gullies, and a notched caldera summit!
	var verts: PackedVector3Array = sec.verts
	var norms: PackedVector3Array = sec.norms
	var uvs: PackedVector2Array = sec.uvs
	var uv2s: PackedVector2Array = sec.uv2s
	var cols: PackedColorArray = sec.cols
	var idxs: PackedInt32Array = sec.idxs
	var uv2 := Vector2(MAT_ROCK, EM_NONE)

	var grid_pts: Array[Array] = []
	var grid_gully: Array[Array] = []
	var phase_off := rng.randf_range(0.0, TAU)

	for ir in range(rings + 1):
		var v := float(ir) / float(rings) # 0 = sea base, 1 = crater rim
		# Classic volcanic catenary profile (sweeping broad foothills curving smoothly up to summit)
		var profile_r := pow(1.0 - v, 1.24) * 0.88 + (1.0 - v) * 0.12
		if ir == rings:
			profile_r = 0.09 if caldera_notch else 0.025
		var y_base := base_center.y + height * pow(v, 0.86)

		var row_pts: Array[Vector3] = []
		var row_gul: Array[float] = []
		for ia in radial_segs:
			var u := float(ia) / float(radial_segs)
			var ang := u * TAU
			var ca := cos(ang)
			var sa := sin(ang)

			# Radial fluted volcanic gullies (16 major chutes + 32 secondary lava ribs!)
			var g1 := 0.5 + 0.5 * sin(ang * 16.0 + phase_off + v * 1.4)
			var g2 := 0.5 + 0.5 * sin(ang * 32.0 - phase_off * 1.3 - v * 2.2)
			var gully_depth := g1 * 0.68 + g2 * 0.32
			# Sculpt geometric flutes strongest on mid-to-upper slopes (v = 0.25..0.95)
			var flute_env := sin(clampf(v, 0.0, 1.0) * PI)
			var flute_scale := 1.0 - gully_depth * 0.095 * flute_env

			# Broad asymmetric shoulder undulation so silhouette feels organically volcanic
			var shoulder := 1.0 + 0.10 * sin(ang * 3.0 + 0.6) + 0.06 * cos(ang * 5.0 - 0.9)
			var r_cur_x := rx * profile_r * flute_scale * shoulder
			var rz_side := rz_south if sa > 0.0 else rz_north
			var r_cur_z := rz_side * profile_r * flute_scale * (0.94 + 0.06 * shoulder)

			# Sculpt notched volcanic caldera rim at top (twin high shoulders & dipped central saddle)
			var rim_y := 0.0
			if caldera_notch:
				rim_y = (sin(ang * 2.0 + 0.45) * 2.8 + cos(ang * 3.0 - 0.7) * 1.6) * pow(v, 2.2)
			else:
				rim_y = sin(ang * 3.0 + phase_off) * 2.2 * pow(v, 2.0)

			var px := base_center.x + ca * r_cur_x
			var pz := base_center.z + sa * r_cur_z
			# Hard safety clamp strictly north of the North playable zone (z <= -78.8)
			pz = minf(pz, -78.8)
			var py := y_base + rim_y - gully_depth * 1.15 * flute_env

			row_pts.append(Vector3(px, py, pz))
			row_gul.append(gully_depth)
		grid_pts.append(row_pts)
		grid_gully.append(row_gul)

	# Emit outward CW quads with smooth outward normals & gully-snow channel in COLOR.a
	for ir in rings:
		var r0: Array = grid_pts[ir]
		var r1: Array = grid_pts[ir + 1]
		var g0: Array = grid_gully[ir]
		var g1: Array = grid_gully[ir + 1]
		var v0 := float(ir) / float(rings)
		var v1 := float(ir + 1) / float(rings)
		for ia in radial_segs:
			var ian := (ia + 1) % radial_segs
			var p00: Vector3 = r0[ia]
			var p10: Vector3 = r0[ian]
			var p11: Vector3 = r1[ian]
			var p01: Vector3 = r1[ia]
			var fn := (p01 - p00).cross(p10 - p00).normalized()
			if fn.length_squared() < 0.001:
				fn = Vector3.UP
			var u0 := float(ia) / float(radial_segs)
			var u1 := float(ia + 1) / float(radial_segs)

			var c00 := Color(COL_VOLCANO_BASE.r, COL_VOLCANO_BASE.g, COL_VOLCANO_BASE.b, float(g0[ia]))
			var c10 := Color(COL_VOLCANO_BASE.r, COL_VOLCANO_BASE.g, COL_VOLCANO_BASE.b, float(g0[ian]))
			var c11 := Color(COL_VOLCANO_BASE.r, COL_VOLCANO_BASE.g, COL_VOLCANO_BASE.b, float(g1[ian]))
			var c01 := Color(COL_VOLCANO_BASE.r, COL_VOLCANO_BASE.g, COL_VOLCANO_BASE.b, float(g1[ia]))

			var bi := verts.size()
			verts.append_array([p00, p10, p11, p01])
			norms.append_array([fn, fn, fn, fn])
			uvs.append_array([Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1), Vector2(u0, v1)])
			for _k in 4:
				uv2s.append(uv2)
			cols.append_array([c00, c10, c11, c01])
			idxs.append_array([bi, bi + 1, bi + 2, bi, bi + 2, bi + 3])

	# Crater cap (sunken snow-dusted caldera bowl on main volcano, craggy apex on shoulder peaks)
	var top_ring: Array = grid_pts[rings]
	var cap_y := base_center.y + height - (2.6 if caldera_notch else -1.4)
	var cap_center := Vector3(base_center.x, cap_y, minf(base_center.z, -86.0))
	var cap_col := Color(COL_VOLCANO_BASE.r, COL_VOLCANO_BASE.g, COL_VOLCANO_BASE.b, 0.95)
	for ia in radial_segs:
		var ian := (ia + 1) % radial_segs
		var p0: Vector3 = top_ring[ia]
		var p1: Vector3 = top_ring[ian]
		var fn := (cap_center - p0).cross(p1 - p0).normalized()
		if fn.length_squared() < 0.001:
			fn = Vector3.UP
		var bi := verts.size()
		verts.append_array([p0, p1, cap_center])
		norms.append_array([fn, fn, fn])
		uvs.append_array([Vector2(0.0, 1.0), Vector2(1.0, 1.0), Vector2(0.5, 1.0)])
		for _k in 3:
			uv2s.append(uv2)
			cols.append(cap_col)
		idxs.append_array([bi, bi + 1, bi + 2])


static func _sec_coastal_cliff_mound(
	sec: Dictionary,
	base_center: Vector3,
	rx: float,
	rz: float,
	top_y: float,
	sides: int,
	rng: RandomNumberGenerator,
	turf_cap: bool
) -> void:
	# Multi-tiered coastal volcanic basalt sea-cliff promontory plunging into the azure ocean
	# with an undulating golden autumn hillside turf cap on top!
	var height := top_y - base_center.y
	if height <= 1.0:
		return
	var tier_r := [1.08, 0.96, 0.84, 0.72, 0.58]
	var tier_y := [0.0, 0.25, 0.56, 0.86, 1.0]

	var verts: PackedVector3Array = sec.verts
	var norms: PackedVector3Array = sec.norms
	var uvs: PackedVector2Array = sec.uvs
	var uv2s: PackedVector2Array = sec.uv2s
	var cols: PackedColorArray = sec.cols
	var idxs: PackedInt32Array = sec.idxs

	var ang_jit: Array[float] = []
	var rad_jit: Array[float] = []
	for s in sides:
		ang_jit.append(rng.randf_range(-0.14, 0.14))
		rad_jit.append(rng.randf_range(0.84, 1.14))

	var rings: Array[Array] = []
	for t in tier_r.size():
		var ring: Array[Vector3] = []
		var rf: float = tier_r[t]
		var yf := base_center.y + height * float(tier_y[t])
		for s in sides:
			var a := float(s) * TAU / float(sides) + ang_jit[s]
			var j := rad_jit[s] * rng.randf_range(0.94, 1.06)
			var pt := Vector3(
				base_center.x + cos(a) * rx * rf * j,
				yf + rng.randf_range(-0.35, 0.35),
				base_center.z + sin(a) * rz * rf * j
			)
			pt = _clamp_point_outside_playable(pt, 1.65)
			ring.append(pt)
		rings.append(ring)

	# Faceted basalt sea-cliff sides
	var uv2_rock := Vector2(MAT_ROCK, EM_NONE)
	for t in range(tier_r.size() - 1):
		var r0: Array = rings[t]
		var r1: Array = rings[t + 1]
		var col := COL_CLIFF_DARK if t == 0 else (COL_CLIFF_MID if t < 3 else COL_CLIFF_WARM)
		for s in sides:
			var sn := (s + 1) % sides
			var p00: Vector3 = r0[s]
			var p10: Vector3 = r0[sn]
			var p11: Vector3 = r1[sn]
			var p01: Vector3 = r1[s]
			var fn := (p01 - p00).cross(p10 - p00).normalized()
			if fn.length_squared() < 0.001:
				fn = Vector3.UP
			var bi := verts.size()
			verts.append_array([p00, p10, p11, p01])
			norms.append_array([fn, fn, fn, fn])
			uvs.append_array([Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0)])
			for _k in 4:
				uv2s.append(uv2_rock)
				cols.append(col)
			idxs.append_array([bi, bi + 1, bi + 2, bi, bi + 2, bi + 3])

	# Gently domed autumn hillside turf (or weathered basalt rock) summit plateau
	var top_ring: Array = rings[rings.size() - 1]
	var center_top := _clamp_point_outside_playable(Vector3(base_center.x, top_y + rng.randf_range(0.5, 1.3), base_center.z), 1.65)
	var cap_uv2 := Vector2(MAT_TURF if turf_cap else MAT_ROCK, EM_NONE)
	var cap_col := (COL_TURF_GOLD if rng.randf() < 0.65 else COL_TURF_RUSSET) if turf_cap else COL_CLIFF_WARM
	for s in sides:
		var sn := (s + 1) % sides
		var p0: Vector3 = top_ring[s]
		var p1: Vector3 = top_ring[sn]
		var fn := (center_top - p0).cross(p1 - p0).normalized()
		if fn.length_squared() < 0.001:
			fn = Vector3.UP
		var bi := verts.size()
		verts.append_array([p0, p1, center_top])
		norms.append_array([fn, fn, fn])
		uvs.append_array([Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(0.5, 1.0)])
		for _k in 3:
			uv2s.append(cap_uv2)
			cols.append(cap_col)
		idxs.append_array([bi, bi + 1, bi + 2])


static func _sec_sea_stack(
	sec: Dictionary,
	base: Vector3,
	radius: float,
	height: float,
	rng: RandomNumberGenerator
) -> void:
	# Dramatic jagged basalt maritime sea stack rising out of foaming white surf!
	var sides := 7
	var tiers := 4
	var tier_r := [radius * 1.15, radius * 0.85, radius * 0.62, radius * 0.34, 0.45]
	var tier_y := [0.0, height * 0.28, height * 0.58, height * 0.86, height]
	var tilt := Basis.from_euler(Vector3(rng.randf_range(-0.10, 0.10), rng.randf_range(0.0, TAU), rng.randf_range(-0.10, 0.10)))

	var verts: PackedVector3Array = sec.verts
	var norms: PackedVector3Array = sec.norms
	var uvs: PackedVector2Array = sec.uvs
	var uv2s: PackedVector2Array = sec.uv2s
	var cols: PackedColorArray = sec.cols
	var idxs: PackedInt32Array = sec.idxs
	var uv2 := Vector2(MAT_ROCK, EM_NONE)

	var rings: Array[Array] = []
	var rad_j: Array[float] = []
	for s in sides:
		rad_j.append(rng.randf_range(0.75, 1.25))
	for t in range(tiers + 1):
		var ring: Array[Vector3] = []
		for s in sides:
			var a := float(s) * TAU / float(sides) + float(t) * 0.12
			var rr: float = tier_r[t] * rad_j[s] * rng.randf_range(0.90, 1.10)
			var pt := base + tilt * Vector3(cos(a) * rr, float(tier_y[t]), sin(a) * rr)
			pt = _clamp_point_outside_playable(pt, 1.8)
			ring.append(pt)
		rings.append(ring)

	for t in tiers:
		var r0: Array = rings[t]
		var r1: Array = rings[t + 1]
		var col := COL_CLIFF_DARK if t < 2 else COL_CLIFF_MID
		for s in sides:
			var sn := (s + 1) % sides
			var p00: Vector3 = r0[s]
			var p10: Vector3 = r0[sn]
			var p11: Vector3 = r1[sn]
			var p01: Vector3 = r1[s]
			var fn := (p01 - p00).cross(p10 - p00).normalized()
			if fn.length_squared() < 0.001:
				fn = Vector3.UP
			var bi := verts.size()
			verts.append_array([p00, p10, p11, p01])
			norms.append_array([fn, fn, fn, fn])
			uvs.append_array([Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0)])
			for _k in 4:
				uv2s.append(uv2)
				cols.append(col)
			idxs.append_array([bi, bi + 1, bi + 2, bi, bi + 2, bi + 3])

	var apex := _clamp_point_outside_playable(base + tilt * Vector3(0.0, height + 1.2, 0.0), 1.8)
	var top_ring: Array = rings[tiers]
	for s in sides:
		var sn := (s + 1) % sides
		var p0: Vector3 = top_ring[s]
		var p1: Vector3 = top_ring[sn]
		var fn := (apex - p0).cross(p1 - p0).normalized()
		if fn.length_squared() < 0.001:
			fn = Vector3.UP
		var bi := verts.size()
		verts.append_array([p0, p1, apex])
		norms.append_array([fn, fn, fn])
		uvs.append_array([Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(0.5, 1.0)])
		for _k in 3:
			uv2s.append(uv2)
			cols.append(COL_CLIFF_MID)
		idxs.append_array([bi, bi + 1, bi + 2])


static func _sec_pagoda(
	sec: Dictionary,
	base: Vector3,
	tiers: int,
	scale_f: float,
	yaw: float,
	vermilion_accent: bool
) -> void:
	# Original multi-tiered coastal mountain pagoda silhouette:
	# battered ishigaki stone plinth, recessed timber & pale plaster stories, warm shoji lattice
	# strips, broad sweeping upturned curved-eave tiled roofs, and a tall slender finial spire!
	var b := Basis(Vector3.UP, yaw)
	var y_cur := base.y

	# Battered stone foundation plinth extending down into the hillside so it never floats
	var plinth_h := 3.6 * scale_f
	var plinth_w := 5.8 * scale_f
	_sec_prism(sec, Vector3(base.x, y_cur - plinth_h * 0.30, base.z), plinth_w * 0.78, plinth_w * 0.62, plinth_h, 4, Vector3(0.0, yaw + PI * 0.25, 0.0), COL_STONE, MAT_STONE, EM_NONE)
	y_cur += plinth_h * 0.20

	var story_w := 4.4 * scale_f
	var story_h := 2.45 * scale_f
	var trim_col := COL_PAGODA_VERMILION if vermilion_accent else COL_PAGODA_TIMBER

	for t in tiers:
		var frac := float(t) / float(maxi(tiers - 1, 1))
		var w := story_w * lerpf(1.0, 0.56, frac)
		var h := story_h * lerpf(1.0, 0.78, frac)

		# Recessed pale plaster core + dark corner pillars + vermilion/cedar lintel
		_sec_box(sec, Vector3(base.x, y_cur + h * 0.5, base.z), Vector3(w * 0.86, h, w * 0.86), Vector3(0.0, yaw, 0.0), COL_PAGODA_PLASTER, MAT_PAGODA, EM_NONE)
		# Subtle glowing shoji lattice window band on each story (kindles warmly at dawn!)
		_sec_box(sec, Vector3(base.x, y_cur + h * 0.52, base.z), Vector3(w * 0.89, h * 0.34, w * 0.42), Vector3(0.0, yaw, 0.0), Color(0.95, 0.72, 0.36, 0.0), MAT_PAGODA, EM_SHOJI)
		_sec_box(sec, Vector3(base.x, y_cur + h * 0.52, base.z), Vector3(w * 0.42, h * 0.34, w * 0.89), Vector3(0.0, yaw, 0.0), Color(0.95, 0.72, 0.36, 0.0), MAT_PAGODA, EM_SHOJI)
		# Dark corner posts & eaves bracket beam
		for sx: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				var cp := Vector3(base.x, y_cur + h * 0.5, base.z) + b * Vector3(sx * w * 0.44, 0.0, sz * w * 0.44)
				_sec_box(sec, cp, Vector3(0.26 * scale_f, h * 1.04, 0.26 * scale_f), Vector3(0.0, yaw, 0.0), trim_col, MAT_WOOD, EM_NONE)

		# Broad sweeping upturned curved-eave tiled roof (iconic pagoda silhouette!)
		var roof_y := y_cur + h
		var eave_span := w * 1.76
		var roof_h := (1.35 if t < tiers - 1 else 2.25) * scale_f * lerpf(1.0, 0.76, frac)
		_sec_curved_pagoda_roof(sec, Vector3(base.x, roof_y, base.z), eave_span, w * 0.86, roof_h, yaw, t == tiers - 1)
		y_cur = roof_y + roof_h * 0.76

	# Slender bronze finial spire (sorin) crowning the top curved roof
	var spire_h := 4.4 * scale_f
	_sec_prism(sec, Vector3(base.x, y_cur + spire_h * 0.52, base.z), 0.24 * scale_f, 0.04 * scale_f, spire_h, 6, Vector3(0.0, yaw, 0.0), COL_PAGODA_TIMBER, MAT_PAGODA, EM_NONE)
	for ri in 3:
		var ry := y_cur + spire_h * (0.28 + float(ri) * 0.16)
		_sec_prism(sec, Vector3(base.x, ry, base.z), (0.42 - float(ri) * 0.07) * scale_f, (0.42 - float(ri) * 0.07) * scale_f, 0.12 * scale_f, 6, Vector3(0.0, yaw, 0.0), COL_PAGODA_VERMILION, MAT_PAGODA, EM_NONE)


static func _sec_curved_pagoda_roof(
	sec: Dictionary,
	base_center: Vector3,
	eave_w: float,
	top_w: float,
	height: float,
	yaw: float,
	is_crown: bool
) -> void:
	# Builds a crisp 2-stage concave swept roof with upturned corner eaves (sori)!
	var b := Basis(Vector3.UP, yaw)
	var he := eave_w * 0.5
	var hm := lerpf(eave_w, top_w, 0.45) * 0.5
	var ht := (0.14 if is_crown else top_w * 0.48)

	# Upturned outer corner eave tips (y lifted +0.34 at the 4 corners!)
	var e_y := 0.26
	var e_mid_y := -0.10
	var m_y := height * 0.36
	var t_y := height

	var dirs := [
		[Vector2(-1, 1), Vector2(1, 1)],
		[Vector2(1, 1), Vector2(1, -1)],
		[Vector2(1, -1), Vector2(-1, -1)],
		[Vector2(-1, -1), Vector2(-1, 1)],
	]
	for pair in dirs:
		var d0: Vector2 = pair[0]
		var d1: Vector2 = pair[1]
		var dm := (d0 + d1) * 0.5

		# Outer sweeping upturned skirt (split at mid-eave so corners curve genuinely upward!)
		var c0 := base_center + b * Vector3(d0.x * he, e_y, d0.y * he)
		var cm := base_center + b * Vector3(dm.x * he * 0.96, e_mid_y, dm.y * he * 0.96)
		var c1 := base_center + b * Vector3(d1.x * he, e_y, d1.y * he)

		var m0 := base_center + b * Vector3(d0.x * hm, m_y, d0.y * hm)
		var mm := base_center + b * Vector3(dm.x * hm, m_y, dm.y * hm)
		var m1 := base_center + b * Vector3(d1.x * hm, m_y, d1.y * hm)

		var t0 := base_center + b * Vector3(d0.x * ht, t_y, d0.y * ht)
		var t1 := base_center + b * Vector3(d1.x * ht, t_y, d1.y * ht)

		# Lower upturned roof slope (outward CW) + dark shadowed underside
		_sec_quad_out(sec, c0, cm, mm, m0, COL_PAGODA_ROOF, MAT_PAGODA, EM_NONE)
		_sec_quad_out(sec, cm, c1, m1, mm, COL_PAGODA_ROOF, MAT_PAGODA, EM_NONE)
		_sec_quad_out(sec, cm, c0, m0, mm, COL_PAGODA_TIMBER, MAT_PAGODA, EM_NONE)
		_sec_quad_out(sec, c1, cm, mm, m1, COL_PAGODA_TIMBER, MAT_PAGODA, EM_NONE)
		# Upper steeper tiled slope
		_sec_quad_out(sec, m0, m1, t1, t0, COL_PAGODA_ROOF, MAT_PAGODA, EM_NONE)


static func _sec_stone_lantern(sec: Dictionary, base: Vector3, scale_f: float) -> void:
	# Traditional coastal stone lantern (toro) with warm hearth glow
	_sec_prism(sec, base + Vector3(0.0, 0.35 * scale_f, 0.0), 0.72 * scale_f, 0.55 * scale_f, 0.7 * scale_f, 6, Vector3.ZERO, COL_STONE, MAT_STONE, EM_NONE)
	_sec_prism(sec, base + Vector3(0.0, 1.35 * scale_f, 0.0), 0.28 * scale_f, 0.24 * scale_f, 1.45 * scale_f, 6, Vector3.ZERO, COL_STONE, MAT_STONE, EM_NONE)
	_sec_prism(sec, base + Vector3(0.0, 2.30 * scale_f, 0.0), 0.44 * scale_f, 0.44 * scale_f, 0.58 * scale_f, 6, Vector3.ZERO, Color(1.0, 0.74, 0.32, 0.0), MAT_STONE, EM_LANTERN)
	_sec_prism(sec, base + Vector3(0.0, 2.86 * scale_f, 0.0), 0.96 * scale_f, 0.16 * scale_f, 0.62 * scale_f, 6, Vector3.ZERO, COL_STONE, MAT_STONE, EM_NONE)


## A tree pushed clear of the paths can lose the hill under it. It gets a crag of its own.
static func _root_on_rock(sec: Dictionary, base: Vector3, scale_f: float) -> void:
	if _ground_under(sec, base) > base.y - 1.6:
		return
	var rock := RandomNumberGenerator.new()
	rock.seed = hash(Vector2i(roundi(base.x * 10.0), roundi(base.z * 10.0)))
	var wide := rock.randf_range(2.9, 3.8) * scale_f
	_sec_coastal_cliff_mound(sec, Vector3(base.x, SEA_Y - 1.5, base.z), wide, wide * rock.randf_range(0.85, 1.15), base.y - 1.1, 7, rock, true)


static func _ground_under(sec: Dictionary, at: Vector3) -> float:
	var verts: PackedVector3Array = sec.verts
	var idxs: PackedInt32Array = sec.idxs
	var spot := Vector2(at.x, at.z)
	var best := -INF
	for i in range(0, idxs.size(), 3):
		var a := verts[idxs[i]]
		if absf(a.x - at.x) > 16.0 or absf(a.z - at.z) > 16.0 or a.y > at.y + 4.0:
			continue
		var b := verts[idxs[i + 1]]
		var c := verts[idxs[i + 2]]
		if Geometry2D.point_is_inside_triangle(spot, Vector2(a.x, a.z), Vector2(b.x, b.z), Vector2(c.x, c.z)):
			best = maxf(best, minf(a.y, minf(b.y, c.y)))
	return best


static func _add_sweeping_tree(
	sec: Dictionary,
	boughs: Array[Dictionary],
	base: Vector3,
	scale_f: float,
	species: float,
	rng: RandomNumberGenerator
) -> void:
	# Sculpted wind-swept Japanese red maple or golden ginkgo tree:
	# leaning gnarled cedar-brown trunk + cantilevered branches leaning gently toward -Z,
	# crowned with 5 broad overlapping tiered foliage bough clusters!
	var safe_base := _clamp_point_outside_playable(base, 3.6 * scale_f)
	if _in_playable_rect(safe_base.x, safe_base.z, 2.6 * scale_f):
		return

	_root_on_rock(sec, safe_base, scale_f)
	var trunk_h := rng.randf_range(4.2, 6.4) * scale_f
	var lean_z := -rng.randf_range(0.85, 1.85) * scale_f # Wind-sculpted lean toward -Z!
	var lean_x := rng.randf_range(-0.75, 0.75) * scale_f

	var p0 := safe_base + Vector3(0.0, -1.6, 0.0) # Rooted deep into cliffside turf
	var p1 := safe_base + Vector3(lean_x * 0.45, trunk_h * 0.52, lean_z * 0.40)
	var p2 := safe_base + Vector3(lean_x, trunk_h, lean_z)

	_sec_tapered_limb(sec, p0, p1, 0.48 * scale_f, 0.32 * scale_f, COL_BARK)
	_sec_tapered_limb(sec, p1, p2, 0.32 * scale_f, 0.18 * scale_f, COL_BARK)

	# 3 cantilevered wind-swept primary limbs + 5 tiered broad foliage cloud boughs!
	var crown_specs := [
		# [offset_local, scale_xyz]
		[Vector3(0.0, 0.65, -0.55), Vector3(3.1, 1.45, 3.2)],
		[Vector3(-2.1, -0.25, -0.95), Vector3(2.6, 1.25, 2.7)],
		[Vector3(2.0, -0.15, -1.05), Vector3(2.5, 1.22, 2.6)],
		[Vector3(0.3, -0.95, 1.15), Vector3(2.2, 1.15, 2.3)],
		[Vector3(-0.4, 0.15, -2.15), Vector3(2.4, 1.18, 2.5)],
	]
	for idx in crown_specs.size():
		var off: Vector3 = (crown_specs[idx][0] as Vector3) * scale_f
		var bsc: Vector3 = (crown_specs[idx][1] as Vector3) * scale_f * rng.randf_range(0.88, 1.16)
		var bpos := p2 + off + Vector3(rng.randf_range(-0.35, 0.35), rng.randf_range(-0.2, 0.25), rng.randf_range(-0.35, 0.35))
		var clearance := maxf(bsc.x, bsc.z) * 1.15 + 1.4
		if _in_playable_rect(bpos.x, bpos.z, clearance):
			continue
		if idx > 0 and idx <= 3:
			_sec_tapered_limb(sec, p1.lerp(p2, 0.65), bpos + Vector3(0.0, -0.45 * scale_f, 0.0), 0.18 * scale_f, 0.08 * scale_f, COL_BARK)
		boughs.append({
			"pos": bpos,
			"scale": bsc,
			"rot_y": rng.randf() * TAU,
			"tilt_x": -rng.randf_range(0.06, 0.18), # Wind-swept tilt toward -Z
			"species": clampf(species + rng.randf_range(-0.06, 0.06), 0.0, 1.0),
			"phase": rng.randf(),
			"flex": rng.randf_range(0.75, 1.35),
			"tint": rng.randf(),
		})


static func _sec_tapered_limb(
	sec: Dictionary,
	p0: Vector3,
	p1: Vector3,
	r0: float,
	r1: float,
	col: Color
) -> void:
	var diff := p1 - p0
	var length := diff.length()
	if length < 0.05:
		return
	var up := diff / length
	var ref := Vector3.FORWARD if absf(up.dot(Vector3.UP)) > 0.94 else Vector3.UP
	var right := ref.cross(up).normalized()
	var fwd := right.cross(up).normalized()
	var basis := Basis(right, up, fwd)
	_sec_prism(sec, (p0 + p1) * 0.5, r0, r1, length, 5, basis.get_euler(), col, MAT_BARK, EM_NONE)


static func _sec_sailing_vessel(
	sec: Dictionary,
	pos: Vector3,
	scale_f: float,
	yaw: float
) -> void:
	# Original coastal wooden boat / traditional ribbed-sail junk riding the azure ocean swells!
	# Hull carries COLOR.a = 0.70 (gentle ocean swell bob), sail carries COLOR.a = 0.0..1.0 (gust billow toward -Z!)
	var b := Basis(Vector3.UP, yaw)
	var hull_c := Color(COL_HULL.r, COL_HULL.g, COL_HULL.b, 0.70)
	var deck_c := Color(0.32, 0.22, 0.14, 0.70)

	# Curved-prow timber hull
	_sec_box(sec, pos + b * Vector3(0.0, 0.75 * scale_f, 0.0), Vector3(2.8 * scale_f, 1.5 * scale_f, 8.8 * scale_f), Vector3(0.0, yaw, 0.0), hull_c, MAT_WOOD, EM_NONE)
	# Swept upturned bow & stern
	_sec_box(sec, pos + b * Vector3(0.0, 1.45 * scale_f, -4.8 * scale_f), Vector3(1.6 * scale_f, 1.2 * scale_f, 2.8 * scale_f), Vector3(-0.34, yaw, 0.0), hull_c, MAT_WOOD, EM_NONE)
	_sec_box(sec, pos + b * Vector3(0.0, 1.65 * scale_f, 4.4 * scale_f), Vector3(2.4 * scale_f, 1.4 * scale_f, 2.4 * scale_f), Vector3(0.24, yaw, 0.0), deck_c, MAT_WOOD, EM_NONE)
	# Small dark-roofed deck cabin
	_sec_box(sec, pos + b * Vector3(0.0, 2.25 * scale_f, 2.2 * scale_f), Vector3(2.1 * scale_f, 1.2 * scale_f, 2.6 * scale_f), Vector3(0.0, yaw, 0.0), hull_c, MAT_WOOD, EM_NONE)

	# Tall cedar mast
	var mast_h := 11.2 * scale_f
	_sec_prism(sec, pos + b * Vector3(0.0, 1.2 * scale_f + mast_h * 0.5, -0.6 * scale_f), 0.18 * scale_f, 0.09 * scale_f, mast_h, 5, Vector3(0.0, yaw, 0.0), hull_c, MAT_WOOD, EM_NONE)

	# Curved horizontal-battened sail (subdivided 4x4 grid so wind billows the belly smoothly toward -Z!)
	var sail_w := 5.8 * scale_f
	var sail_h := 8.2 * scale_f
	var sail_y0 := 2.8 * scale_f
	var cols_n := 4
	var rows_n := 4
	for r in rows_n:
		var v0 := float(r) / float(rows_n)
		var v1 := float(r + 1) / float(rows_n)
		for c in cols_n:
			var u0 := float(c) / float(cols_n)
			var u1 := float(c + 1) / float(cols_n)
			var pts := [
				_sail_pt(pos, b, u0, v0, sail_w, sail_h, sail_y0, scale_f),
				_sail_pt(pos, b, u1, v0, sail_w, sail_h, sail_y0, scale_f),
				_sail_pt(pos, b, u1, v1, sail_w, sail_h, sail_y0, scale_f),
				_sail_pt(pos, b, u0, v1, sail_w, sail_h, sail_y0, scale_f),
			]
			var flex0 := sin(v0 * PI) * (0.35 + 0.65 * sin(u0 * PI))
			var flex1 := sin(v1 * PI) * (0.35 + 0.65 * sin(u1 * PI))
			var col_top := Color(COL_SAIL.r, COL_SAIL.g, COL_SAIL.b, clampf(flex1, 0.05, 1.0))
			var col_bot := Color(COL_SAIL.r, COL_SAIL.g, COL_SAIL.b, clampf(flex0, 0.05, 1.0))
			# Double-sided sail so it catches sunlight from every viewing angle
			_sec_quad_grad_uv(sec, pts[0], pts[1], pts[2], pts[3], Vector2(u0, v0), Vector2(u1, v1), col_bot, col_top, MAT_SAIL, EM_NONE)
			_sec_quad_grad_uv(sec, pts[1], pts[0], pts[3], pts[2], Vector2(u1, v0), Vector2(u0, v1), col_bot, col_top, MAT_SAIL, EM_NONE)


static func _sail_pt(
	origin: Vector3,
	b: Basis,
	u: float,
	v: float,
	sail_w: float,
	sail_h: float,
	sail_y0: float,
	scale_f: float
) -> Vector3:
	var w_taper := lerpf(1.0, 0.72, v)
	var lx := (u - 0.5) * sail_w * w_taper
	var ly := sail_y0 + v * sail_h
	# Built-in wind-belly curvature bulging toward -Z (boat's forward/windward belly)
	var belly := -sin(u * PI) * sin(v * PI) * 1.15 * scale_f
	var lz := -0.75 * scale_f + belly
	return origin + b * Vector3(lx, ly, lz)


# ---------------------------------------------------------------------------
# Cached MultiMesh Primitives (Unit Quad + Layered Sweeping Maple/Ginkgo Canopy Bough)
# ---------------------------------------------------------------------------

static func _ensure_cached_meshes() -> void:
	if _unit_quad != null and _canopy_bough_mesh != null:
		return

	_unit_quad = QuadMesh.new()
	_unit_quad.size = Vector2(1.0, 1.0)

	# Build a lush 5-frond arched layered foliage bough cluster (painterly Ghost of Tsushima
	# tiered maple/ginkgo silhouette; COLOR.r = vertical canopy AO, COLOR.a = wind-tip mobility)
	var sec := _new_sec()
	var frond_specs := [
		# [offset, yaw, pitch, roll, size_xz, arch_drop, ao_base, ao_top]
		[Vector3(0.0, 0.32, 0.0), 0.0, -0.06, 0.0, Vector2(2.3, 2.3), 0.34, 0.74, 1.00],
		[Vector3(-0.35, 0.06, -0.22), 1.15, 0.14, 0.18, Vector2(2.0, 1.9), 0.30, 0.58, 0.94],
		[Vector3(0.38, 0.02, -0.18), 2.38, 0.12, -0.16, Vector2(1.95, 1.85), 0.30, 0.56, 0.92],
		[Vector3(0.05, -0.22, 0.34), 3.72, 0.22, 0.12, Vector2(1.85, 1.75), 0.26, 0.44, 0.84],
		[Vector3(0.0, 0.12, -0.35), 0.42, 0.62, 0.05, Vector2(1.85, 1.45), 0.22, 0.62, 0.96],
	]
	for sp: Array in frond_specs:
		_add_canopy_frond(sec, sp[0], float(sp[1]), float(sp[2]), float(sp[3]), sp[4], float(sp[5]), float(sp[6]), float(sp[7]))
	_canopy_bough_mesh = _build_mesh_from_sec(sec)


static func _add_canopy_frond(
	sec: Dictionary,
	offset: Vector3,
	yaw: float,
	pitch: float,
	roll: float,
	sz: Vector2,
	arch_drop: float,
	ao_base: float,
	ao_top: float
) -> void:
	# 2x2 arched domed foliage card (9 verts, 8 tris) so each bough has soft 3D curvature
	# instead of looking like a flat billboard plane!
	var verts: PackedVector3Array = sec.verts
	var norms: PackedVector3Array = sec.norms
	var uvs: PackedVector2Array = sec.uvs
	var uv2s: PackedVector2Array = sec.uv2s
	var cols: PackedColorArray = sec.cols
	var idxs: PackedInt32Array = sec.idxs

	var b := Basis.from_euler(Vector3(pitch, yaw, roll))
	var bi := verts.size()
	for iy in 3:
		var v := float(iy) * 0.5
		var lz := (v - 0.5) * sz.y
		for ix in 3:
			var u := float(ix) * 0.5
			var lx := (u - 0.5) * sz.x
			var r2 := pow((u - 0.5) * 2.0, 2.0) + pow((v - 0.5) * 2.0, 2.0)
			var ly := -arch_drop * clampf(r2 * 0.5, 0.0, 1.0)
			var lp := Vector3(lx, ly, lz)
			var ln := Vector3(lx * 0.35, 1.0, lz * 0.35).normalized()
			var ao := lerpf(ao_top, ao_base, clampf(r2 * 0.5, 0.0, 1.0))
			var tip_mob := clampf(0.28 + 0.72 * sqrt(clampf(r2 * 0.5, 0.0, 1.0)), 0.0, 1.0)

			verts.append(offset + b * lp)
			norms.append((b * ln).normalized())
			uvs.append(Vector2(u, v))
			uv2s.append(Vector2.ZERO)
			cols.append(Color(ao, ao, ao, tip_mob))

	for iy in 2:
		for ix in 2:
			var a := bi + iy * 3 + ix
			idxs.append_array([a, a + 1, a + 4, a, a + 4, a + 3])


# ---------------------------------------------------------------------------
# Low-Level Batched ArrayMesh Builders
# ---------------------------------------------------------------------------

static func _new_sec() -> Dictionary:
	return {
		"verts": PackedVector3Array(),
		"norms": PackedVector3Array(),
		"uvs": PackedVector2Array(),
		"uv2s": PackedVector2Array(),
		"cols": PackedColorArray(),
		"idxs": PackedInt32Array(),
	}


static func _build_mesh_from_sec(sec: Dictionary) -> ArrayMesh:
	var verts: PackedVector3Array = sec.verts
	if verts.is_empty():
		return null
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = sec.norms
	arrays[Mesh.ARRAY_TEX_UV] = sec.uvs
	arrays[Mesh.ARRAY_TEX_UV2] = sec.uv2s
	arrays[Mesh.ARRAY_COLOR] = sec.cols
	arrays[Mesh.ARRAY_INDEX] = sec.idxs
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


static func _commit_sec(parent: Node3D, node_name: String, sec: Dictionary, mat: Material) -> MeshInstance3D:
	var mesh := _build_mesh_from_sec(sec)
	if mesh == null:
		return null
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.material_override = mat
	parent.add_child(mi)
	return mi


static func _sec_quad_out(
	sec: Dictionary,
	p0: Vector3,
	p1: Vector3,
	p2: Vector3,
	p3: Vector3,
	col: Color,
	mat_id: float,
	em_id: float
) -> void:
	_sec_quad_grad_uv(sec, p0, p1, p2, p3, Vector2.ZERO, Vector2.ONE, col, col, mat_id, em_id)


static func _sec_quad_grad_uv(
	sec: Dictionary,
	p0: Vector3,
	p1: Vector3,
	p2: Vector3,
	p3: Vector3,
	uv_min: Vector2,
	uv_max: Vector2,
	col_bot: Color,
	col_top: Color,
	mat_id: float,
	em_id: float
) -> void:
	var verts: PackedVector3Array = sec.verts
	var norms: PackedVector3Array = sec.norms
	var uvs: PackedVector2Array = sec.uvs
	var uv2s: PackedVector2Array = sec.uv2s
	var cols: PackedColorArray = sec.cols
	var idxs: PackedInt32Array = sec.idxs
	var n := (p1 - p0).cross(p2 - p0).normalized()
	if n.length_squared() < 0.001:
		n = Vector3.UP
	var uv2 := Vector2(mat_id, em_id)
	var bi := verts.size()
	verts.append_array([p0, p1, p2, p3])
	norms.append_array([n, n, n, n])
	uvs.append_array([
		Vector2(uv_min.x, uv_min.y),
		Vector2(uv_max.x, uv_min.y),
		Vector2(uv_max.x, uv_max.y),
		Vector2(uv_min.x, uv_max.y),
	])
	for _k in 4:
		uv2s.append(uv2)
	cols.append_array([col_bot, col_bot, col_top, col_top])
	idxs.append_array([bi, bi + 2, bi + 1, bi, bi + 3, bi + 2])


static func _sec_billboard_quad(
	sec: Dictionary,
	center: Vector3,
	size: Vector2,
	normal_dir: Vector3,
	col: Color
) -> void:
	var n := normal_dir.normalized()
	var ref := Vector3.RIGHT if absf(n.dot(Vector3.UP)) > 0.94 else Vector3.UP
	var right := ref.cross(n).normalized() * (size.x * 0.5)
	var up := n.cross(right.normalized()).normalized() * (size.y * 0.5)

	var verts: PackedVector3Array = sec.verts
	var norms: PackedVector3Array = sec.norms
	var uvs: PackedVector2Array = sec.uvs
	var uv2s: PackedVector2Array = sec.uv2s
	var cols: PackedColorArray = sec.cols
	var idxs: PackedInt32Array = sec.idxs
	var bi := verts.size()
	verts.append_array([
		center - right - up,
		center + right - up,
		center + right + up,
		center - right + up,
	])
	for _k in 4:
		norms.append(n)
		uv2s.append(Vector2.ZERO)
		cols.append(col)
	uvs.append_array([Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0)])
	idxs.append_array([bi, bi + 1, bi + 2, bi, bi + 2, bi + 3])


static func _sec_safe_billboard_quad(
	sec: Dictionary,
	center: Vector3,
	size: Vector2,
	normal_dir: Vector3,
	col: Color
) -> void:
	var n := normal_dir.normalized()
	var ref := Vector3.RIGHT if absf(n.dot(Vector3.UP)) > 0.94 else Vector3.UP
	var right := ref.cross(n).normalized() * (size.x * 0.5)
	var up := n.cross(right.normalized()).normalized() * (size.y * 0.5)

	var corners := [
		_clamp_point_outside_playable(center - right - up, 1.8),
		_clamp_point_outside_playable(center + right - up, 1.8),
		_clamp_point_outside_playable(center + right + up, 1.8),
		_clamp_point_outside_playable(center - right + up, 1.8),
	]
	var verts: PackedVector3Array = sec.verts
	var norms: PackedVector3Array = sec.norms
	var uvs: PackedVector2Array = sec.uvs
	var uv2s: PackedVector2Array = sec.uv2s
	var cols: PackedColorArray = sec.cols
	var idxs: PackedInt32Array = sec.idxs
	var bi := verts.size()
	verts.append_array(corners)
	for _k in 4:
		norms.append(n)
		uv2s.append(Vector2.ZERO)
		cols.append(col)
	uvs.append_array([Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0)])
	idxs.append_array([bi, bi + 1, bi + 2, bi, bi + 2, bi + 3])


static func _sec_box(
	sec: Dictionary,
	center: Vector3,
	size: Vector3,
	rot_euler: Vector3,
	col: Color,
	mat_id: float,
	em_id: float
) -> void:
	var b := Basis.from_euler(rot_euler)
	var hx := size.x * 0.5
	var hy := size.y * 0.5
	var hz := size.z * 0.5
	var uv2 := Vector2(mat_id, em_id)

	var verts: PackedVector3Array = sec.verts
	var norms: PackedVector3Array = sec.norms
	var uvs: PackedVector2Array = sec.uvs
	var uv2s: PackedVector2Array = sec.uv2s
	var cols: PackedColorArray = sec.cols
	var idxs: PackedInt32Array = sec.idxs

	var faces := [
		[Vector3(-hx, -hy, hz), Vector3(hx, -hy, hz), Vector3(hx, hy, hz), Vector3(-hx, hy, hz), Vector3.BACK],
		[Vector3(hx, -hy, -hz), Vector3(-hx, -hy, -hz), Vector3(-hx, hy, -hz), Vector3(hx, hy, -hz), Vector3.FORWARD],
		[Vector3(hx, -hy, hz), Vector3(hx, -hy, -hz), Vector3(hx, hy, -hz), Vector3(hx, hy, hz), Vector3.RIGHT],
		[Vector3(-hx, -hy, -hz), Vector3(-hx, -hy, hz), Vector3(-hx, hy, hz), Vector3(-hx, hy, -hz), Vector3.LEFT],
		[Vector3(-hx, hy, hz), Vector3(hx, hy, hz), Vector3(hx, hy, -hz), Vector3(-hx, hy, -hz), Vector3.UP],
		[Vector3(-hx, -hy, -hz), Vector3(hx, -hy, -hz), Vector3(hx, -hy, hz), Vector3(-hx, -hy, hz), Vector3.DOWN],
	]

	for f in faces:
		var bi := verts.size()
		var n: Vector3 = (b * (f[4] as Vector3)).normalized()
		for k in 4:
			verts.append(center + b * (f[k] as Vector3))
			norms.append(n)
			uv2s.append(uv2)
			cols.append(col)
		uvs.append_array([Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0)])
		idxs.append_array([bi, bi + 2, bi + 1, bi, bi + 3, bi + 2])


static func _sec_prism(
	sec: Dictionary,
	center: Vector3,
	r_bot: float,
	r_top: float,
	height: float,
	segs: int,
	rot_euler: Vector3,
	col: Color,
	mat_id: float,
	em_id: float
) -> void:
	var b := Basis.from_euler(rot_euler)
	var hh := height * 0.5
	var uv2 := Vector2(mat_id, em_id)

	var verts: PackedVector3Array = sec.verts
	var norms: PackedVector3Array = sec.norms
	var uvs: PackedVector2Array = sec.uvs
	var uv2s: PackedVector2Array = sec.uv2s
	var cols: PackedColorArray = sec.cols
	var idxs: PackedInt32Array = sec.idxs

	var slope := (r_bot - r_top) / maxf(height, 0.01)
	var bi := verts.size()
	for i in range(segs + 1):
		var u := float(i) / float(segs)
		var a := u * TAU
		var ca := cos(a)
		var sa := sin(a)
		var wn := (b * Vector3(ca, slope, sa).normalized()).normalized()

		verts.append(center + b * Vector3(ca * r_bot, -hh, sa * r_bot))
		norms.append(wn)
		uvs.append(Vector2(u, 0.0))
		uv2s.append(uv2)
		cols.append(col)

		verts.append(center + b * Vector3(ca * r_top, hh, sa * r_top))
		norms.append(wn)
		uvs.append(Vector2(u, 1.0))
		uv2s.append(uv2)
		cols.append(col)

	for i in segs:
		var a := bi + i * 2
		idxs.append_array([a, a + 2, a + 1, a + 2, a + 3, a + 1])

	if r_top > 0.02:
		var tc := verts.size()
		var tn := (b * Vector3.UP).normalized()
		verts.append(center + b * Vector3(0.0, hh, 0.0))
		norms.append(tn)
		uvs.append(Vector2(0.5, 0.5))
		uv2s.append(uv2)
		cols.append(col)
		for i in segs:
			var a := float(i) * TAU / float(segs)
			verts.append(center + b * Vector3(cos(a) * r_top, hh, sin(a) * r_top))
			norms.append(tn)
			uvs.append(Vector2(0.5 + cos(a) * 0.5, 0.5 + sin(a) * 0.5))
			uv2s.append(uv2)
			cols.append(col)
		for i in segs:
			var v1 := tc + 1 + i
			var v2 := tc + 1 + ((i + 1) % segs)
			idxs.append_array([tc, v1, v2])

	if r_bot > 0.02:
		var bc := verts.size()
		var bn := (b * Vector3.DOWN).normalized()
		verts.append(center + b * Vector3(0.0, -hh, 0.0))
		norms.append(bn)
		uvs.append(Vector2(0.5, 0.5))
		uv2s.append(uv2)
		cols.append(col)
		for i in segs:
			var a := float(i) * TAU / float(segs)
			verts.append(center + b * Vector3(cos(a) * r_bot, -hh, sin(a) * r_bot))
			norms.append(bn)
			uvs.append(Vector2(0.5 + cos(a) * 0.5, 0.5 + sin(a) * 0.5))
			uv2s.append(uv2)
			cols.append(col)
		for i in segs:
			var v1 := bc + 1 + i
			var v2 := bc + 1 + ((i + 1) % segs)
			idxs.append_array([bc, v2, v1])


static func _smoothstep(e0: float, e1: float, x: float) -> float:
	if is_equal_approx(e0, e1):
		return 1.0 if x >= e1 else 0.0
	var t := clampf((x - e0) / (e1 - e0), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)
