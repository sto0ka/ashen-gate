extends RefCounted

## Chapter XVII (ch17_briars) — The Crown of Briars: Monumental Souls-Inspired Mountain Kingdom Vista.
##
## Builds a vast, storm-lit dark-fantasy mountain kingdom surrounding the playable exterior under
## a copper-dusk eclipsed sun. Strictly non-colliding, zero Light3D, zero Environment/Sky edits,
## zero gameplay or save-state mutations.
##
## Spatial clearance contract (solid scenery & grass strictly outside footprints up to y = 22.0):
##   - Main route:           x in [-14, +14], z in [-18, +44]  -> solid sectors stay outside |x| >= 15.2, z >= 45.8
##   - West & East districts: x in [-60, -14] U [+14, +60], z in [-22, +22] -> stay outside |x| >= 61.8, |z| >= 23.2
##   - North arena:          x in [-21, +21], z in [-68, -18]  -> stay outside |x| >= 22.5, z <= -70.0
##   - High overhead arches: strictly y >= 24.8 everywhere.
##   - Hero framing from (0, 1.65, 36) looking North (-Z), camera.far = 180m.
##
## Dynamic reactivity:
##   - st.briars_done (bool): smoothly breaks the copper-dusk eclipse into a golden-amber twilight;
##     shifts analytical lighting across all crags, fortresses, collapsing bridges & the Broken
##     Crown, rekindles fortress lancet hearths & watch-braziers, awakens gilded veins in the
##     fractured thorn tines, widens crepuscular shafts, and calms the mountain gale on grasses
##     and windblown leaves.
##
## Public API:
##   static func build(game, root: Node3D, st) -> void
##   static func step(game, st, delta: float) -> void

const KINGDOM_SHADER := preload("res://shaders/briar_kingdom.gdshader")
const ECLIPSE_SHADER := preload("res://shaders/briar_eclipse.gdshader")
const ATMOS_SHADER := preload("res://shaders/briar_atmosphere.gdshader")
const GRASS_SHADER := preload("res://shaders/briar_grass.gdshader")
const LEAVES_SHADER := preload("res://shaders/briar_leaves.gdshader")

const META := &"briar_vista"

# Material bands for briar_kingdom.gdshader (UV2.x)
const MAT_CRAG := 0.00
const MAT_STONE := 0.18
const MAT_SLATE := 0.36
const MAT_THORN := 0.54
const MAT_IRON := 0.72
const MAT_BANNER := 0.88

# Emissive modes for briar_kingdom.gdshader (UV2.y)
const EM_NONE := 0.00
const EM_LANCET := 0.25
const EM_BRAZIER := 0.55
const EM_CROWN_VEIN := 0.85

# Hero spatial anchors (all well within 180m camera far from (0, 1.65, 36))
const SUN_POS := Vector3(0.0, 56.0, -112.0)
const CROWN_CENTER := Vector3(0.0, 52.0, -100.0)
const SUN_DIR := Vector3(0.0, 0.40, -0.9165)

# Color palette (ACES-tuned basalt crags, weathered Gothic ashlar, dark slate, iron-bark briar, crimson banners)
const COL_CRAG_DARK := Color(0.14, 0.13, 0.16, 0.0)
const COL_CRAG_MID := Color(0.21, 0.19, 0.22, 0.0)
const COL_CRAG_WARM := Color(0.27, 0.22, 0.21, 0.0)
const COL_STONE_DARK := Color(0.22, 0.21, 0.24, 0.0)
const COL_STONE_MID := Color(0.32, 0.30, 0.31, 0.0)
const COL_STONE_PALE := Color(0.40, 0.37, 0.36, 0.0)
const COL_SLATE := Color(0.12, 0.14, 0.19, 0.0)
const COL_THORN_DARK := Color(0.11, 0.08, 0.09, 0.0)
const COL_THORN_MID := Color(0.18, 0.12, 0.11, 0.0)
const COL_THORN_TIP := Color(0.25, 0.15, 0.11, 0.0)
const COL_IRON := Color(0.14, 0.13, 0.15, 0.0)
const COL_BANNER := Color(0.38, 0.10, 0.09, 0.0)
const COL_BANNER_GOLD := Color(0.46, 0.25, 0.11, 0.0)
const COL_BRAZIER := Color(1.00, 0.52, 0.16, 0.0)

# Cached lightweight procedural meshes for MultiMeshInstance3D
static var _unit_quad: QuadMesh
static var _grass_tuft_mesh: ArrayMesh


# ---------------------------------------------------------------------------
# Public API
# ---------------------------------------------------------------------------

static func build(game, root: Node3D, st) -> void:
	if not is_instance_valid(root):
		return
	_ensure_cached_meshes()

	var container := Node3D.new()
	container.name = "briar_vista"
	root.add_child(container)

	var rng := RandomNumberGenerator.new()
	rng.seed = 170717

	var kingdom_mat := ShaderMaterial.new()
	kingdom_mat.shader = KINGDOM_SHADER
	kingdom_mat.set_shader_parameter("u_sun_dir", SUN_DIR.normalized())

	var eclipse_mat := ShaderMaterial.new()
	eclipse_mat.shader = ECLIPSE_SHADER
	eclipse_mat.set_shader_parameter("u_sun_pos", SUN_POS)

	var atmos_mat := ShaderMaterial.new()
	atmos_mat.shader = ATMOS_SHADER

	var grass_mat := ShaderMaterial.new()
	grass_mat.shader = GRASS_SHADER
	grass_mat.set_shader_parameter("u_sun_dir", SUN_DIR.normalized())

	var leaves_mat := ShaderMaterial.new()
	leaves_mat.shader = LEAVES_SHADER

	# 9 spatially disjoint static solid sectors so EVERY sector AABB stays strictly
	# outside the 3 playable footprints up to y = 22.0!
	var sectors := {
		"sw_corner": _new_sec(),
		"se_corner": _new_sec(),
		"nw_corner": _new_sec(),
		"ne_corner": _new_sec(),
		"north_sovereign": _new_sec(),
		"west_outer": _new_sec(),
		"east_outer": _new_sec(),
		"south_outer": _new_sec(),
		"overhead_crown_arch": _new_sec(),
	}

	var eclipse_sec := _new_sec()
	var atmos_sec := _new_sec()
	var grass_spots := {
		"sw": [] as Array[Dictionary],
		"se": [] as Array[Dictionary],
		"nw": [] as Array[Dictionary],
		"ne": [] as Array[Dictionary],
		"north": [] as Array[Dictionary],
	}

	# 1. Foreground Storm-Lit Gorge Crags, Abandoned Gatehouses & Severed Bridge Stubs (SW & SE corners)
	_build_south_corner(sectors.sw_corner, atmos_sec, grass_spots.sw, -1.0, rng)
	_build_south_corner(sectors.se_corner, atmos_sec, grass_spots.se, 1.0, rng)

	# 2. Midground Chasm Crags, Abandoned Cliffside Fortresses & Monumental Collapsing Viaducts (NW & NE)
	_build_nw_fortress_and_bridge(sectors.nw_corner, atmos_sec, grass_spots.nw, rng)
	_build_ne_fortress_and_bridge(sectors.ne_corner, atmos_sec, grass_spots.ne, rng)

	# 3. Far-North Monumental Sovereign Crags, Ruined Sovereign Citadel, Shattered Causeway &
	#    THE BROKEN CROWN OF TWISTED THORNS (strictly z <= -70.0)
	_build_north_sovereign_and_crown(sectors.north_sovereign, atmos_sec, grass_spots.north, rng)

	# 4. 360-Degree Perimeter Enclosure: Far West, Far East & Far South Highland Ranges
	_build_outer_flank_range(sectors.west_outer, atmos_sec, -1.0, rng)
	_build_outer_flank_range(sectors.east_outer, atmos_sec, 1.0, rng)
	_build_south_pass_range(sectors.south_outer, atmos_sec, rng)

	# 5. High Sky-Vaulting Broken Rib-Arches & Gnarled Briar Boughs (strictly y >= 25.0)
	_build_overhead_thorn_arches(sectors.overhead_crown_arch, rng)

	# 6. Copper Dusk Eclipsed Sun Disc + Storm-Lit Mountain Cloud Veils
	_build_eclipse_and_clouds(eclipse_sec, rng)

	# 7. Crepuscular Copper-Dusk Godrays & Deep Chasm Valley Mist Ribbons
	_build_crepuscular_rays_and_mist(atmos_sec, rng)

	# Commit 9 batched static solid kingdom sectors (9 draw calls)
	for sname: String in sectors.keys():
		_commit_sec(container, sname, sectors[sname], kingdom_mat)

	# Commit Eclipsed Sun & Storm Cloud Veils (1 draw call)
	var eclipse_mi := _commit_sec(container, "eclipse_and_storm_clouds", eclipse_sec, eclipse_mat)
	if eclipse_mi != null:
		eclipse_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		eclipse_mi.custom_aabb = AABB(Vector3(-125.0, 14.0, -130.0), Vector3(250.0, 95.0, 120.0))

	# Commit Crepuscular Godrays, Chasm Mist & Brazier Halos (1 draw call)
	var atmos_mi := _commit_sec(container, "dusk_atmosphere_and_mist", atmos_sec, atmos_mat)
	if atmos_mi != null:
		atmos_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		atmos_mi.custom_aabb = AABB(Vector3(-120.0, -24.0, -125.0), Vector3(240.0, 118.0, 215.0))

	# Commit 5 disjoint swaying highland grass MultiMeshInstance3D clusters (5 draw calls)
	for gkey: String in grass_spots.keys():
		_commit_grass_cluster(container, "grass_" + gkey, grass_spots[gkey], grass_mat, rng)

	# Commit camera-wrapping windblown briar leaves, thorn-petals & copper embers (1 draw call)
	_build_windblown_leaves(container, leaves_mat, rng)

	var init_done := 1.0 if _read_briars_done(st) else 0.0
	var runtime := {
		"container": container,
		"kingdom_mat": kingdom_mat,
		"eclipse_mat": eclipse_mat,
		"atmos_mat": atmos_mat,
		"grass_mat": grass_mat,
		"leaves_mat": leaves_mat,
		"time": 0.0,
		"done": init_done,
		"storm_flash": 0.0,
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
	runtime.time = float(runtime.time) + dt

	var target_done := 1.0 if _read_briars_done(st) else 0.0
	runtime.done = move_toward(float(runtime.done), target_done, dt * 0.38)

	# Atmospheric distant storm-lightning pulse (subtle double-flicker every ~11s, fades cleanly on briars_done)
	var t := float(runtime.time)
	var cyc := fposmod(t, 11.4)
	var pulse1 := exp(-pow((cyc - 3.2) * 9.5, 2.0))
	var pulse2 := exp(-pow((cyc - 3.58) * 14.0, 2.0)) * 0.72
	var pulse3 := exp(-pow((cyc - 8.7) * 11.0, 2.0)) * 0.45
	runtime.storm_flash = clampf((pulse1 + pulse2 + pulse3) * (1.0 - float(runtime.done)), 0.0, 1.0)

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


static func _read_briars_done(st) -> bool:
	if st == null:
		return false
	if st is Dictionary:
		return bool(st.get("briars_done", false))
	if st is Object:
		return bool(st.get("briars_done"))
	return false


static func _apply_runtime(rt: Dictionary) -> void:
	var t := float(rt.time)
	var done := _smoothstep(0.0, 1.0, float(rt.done))
	var flash := float(rt.storm_flash)

	var kmat: ShaderMaterial = rt.kingdom_mat
	kmat.set_shader_parameter("u_time", t)
	kmat.set_shader_parameter("u_done", done)
	kmat.set_shader_parameter("u_storm_flash", flash)

	var emat: ShaderMaterial = rt.eclipse_mat
	emat.set_shader_parameter("u_time", t)
	emat.set_shader_parameter("u_done", done)
	emat.set_shader_parameter("u_storm_flash", flash)

	var amat: ShaderMaterial = rt.atmos_mat
	amat.set_shader_parameter("u_time", t)
	amat.set_shader_parameter("u_done", done)
	amat.set_shader_parameter("u_storm_flash", flash)

	var gmat: ShaderMaterial = rt.grass_mat
	gmat.set_shader_parameter("u_time", t)
	gmat.set_shader_parameter("u_done", done)

	var lmat: ShaderMaterial = rt.leaves_mat
	lmat.set_shader_parameter("u_time", t)
	lmat.set_shader_parameter("u_done", done)


# ---------------------------------------------------------------------------
# 1. Foreground Gorge Crags, Abandoned Gatehouses & Severed Bridge Stubs (SW / SE)
#    Strictly |x| >= 15.4, z >= 23.4
# ---------------------------------------------------------------------------

static func _build_south_corner(
	sec: Dictionary,
	atmos_sec: Dictionary,
	grass_list: Array[Dictionary],
	side: float,
	rng: RandomNumberGenerator
) -> void:
	# Rocky terraced embankment right beside the approach road (grounds foreground grass & gatehouse)
	var shelf_x := side * 23.4
	var shelf_z := 35.8
	_sec_crag_ledge(sec, Vector3(shelf_x, -2.2, shelf_z), Vector3(11.0, 6.0, 18.0), rng, COL_CRAG_MID)
	_sec_crag_ledge(sec, Vector3(side * 36.0, 1.5, 41.5), Vector3(16.5, 14.0, 20.0), rng, COL_CRAG_DARK)
	# Deep mountain skirt anchoring the entire foreground cliff massif to y = -26
	_sec_box(sec, Vector3(side * 38.0, -14.0, 42.0), Vector3(32.0, 26.0, 30.0), Vector3.ZERO, COL_CRAG_DARK, MAT_CRAG, EM_NONE)

	# Monumental Storm-Lit Foreground Crag Massifs framing the arrival gorge (broad connected ridges!)
	var h_var := 4.5 if side > 0.0 else 0.0
	_sec_crag_spire(sec, Vector3(side * 40.0, -16.0, 47.0), 15.5, 44.0 + h_var, 8, rng, COL_CRAG_DARK, Vector3(side * -0.10, 0.0, -0.05))
	_sec_crag_spire(sec, Vector3(side * 54.0, -18.0, 46.0), 17.0, 52.0 - h_var * 0.5, 8, rng, COL_CRAG_MID, Vector3(side * -0.08, 0.0, 0.03))
	_sec_crag_spire(sec, Vector3(side * 31.0, -14.0, 55.0), 13.5, 36.0 + h_var * 0.4, 7, rng, COL_CRAG_WARM, Vector3(side * -0.06, 0.0, -0.08))
	_sec_crag_spire(sec, Vector3(side * 62.0, -20.0, 55.0), 18.5, 58.0, 8, rng, COL_CRAG_DARK, Vector3(0.0, 0.0, -0.07))
	_sec_crag_spire(sec, Vector3(side * 47.0, -18.0, 56.0), 15.0, 38.0, 7, rng, COL_CRAG_DARK, Vector3(side * -0.05, 0.0, -0.04))

	# Abandoned Approach Gatehouse Bastion perched on the inner gorge crag
	var bx := side * (24.5 if side < 0.0 else 25.5)
	var bz := 31.0 if side < 0.0 else 32.5
	var by := 0.2

	# Deep cyclopean bastion plinth anchored into the cliff face to y = -22
	_sec_box(sec, Vector3(bx, -10.5, bz), Vector3(11.4, 22.0, 12.6), Vector3.ZERO, COL_STONE_DARK, MAT_STONE, EM_NONE)
	_sec_box(sec, Vector3(bx, by + 5.5, bz), Vector3(9.6, 11.4, 11.2), Vector3.ZERO, COL_STONE_MID, MAT_STONE, EM_LANCET)
	_sec_box(sec, Vector3(bx + side * 4.5, by + 4.0, bz + 5.8), Vector3(8.0, 8.6, 8.4), Vector3(0.0, side * 0.14, 0.0), COL_STONE_DARK, MAT_STONE, EM_NONE)
	# Corner buttress ribs
	for dz_sign: float in [-1.0, 1.0]:
		_sec_prism(sec, Vector3(bx - side * 4.9, by + 5.0, bz + dz_sign * 4.4), 1.4, 0.85, 10.6, 4, Vector3.ZERO, COL_STONE_DARK, MAT_STONE, EM_NONE)
	# Shattered crenellations / broken merlons along the bastion parapet
	for m in 5:
		if m == 2 and side < 0.0:
			continue # ragged breach in battlement
		var mz := bz - 4.4 + float(m) * 2.2
		var mh := 1.4 + rng.randf_range(0.0, 1.1)
		_sec_box(sec, Vector3(bx - side * 4.2, by + 11.2 + mh * 0.5, mz), Vector3(1.1, mh, 1.3), Vector3(0.0, 0.0, side * rng.randf_range(-0.08, 0.06)), COL_STONE_PALE, MAT_STONE, EM_NONE)

	# Leaning Gothic Watch-Turret with broken slate spire
	var tx := bx + side * 2.4
	var tz := bz - 3.6
	var lean := Vector3(0.04, 0.0, side * 0.055)
	_sec_prism(sec, Vector3(tx, by + 11.5, tz), 3.3, 2.85, 22.8, 8, lean, COL_STONE_MID, MAT_STONE, EM_LANCET)
	_sec_prism(sec, Vector3(tx - side * 0.35, by + 25.4, tz + 0.25), 3.5, 0.45, 7.6, 8, lean + Vector3(0.03, 0.0, side * 0.04), COL_SLATE, MAT_SLATE, EM_NONE)

	# Severed Gorge Viaduct Bridge Stub jutting toward the approach from the outer cliff
	var stub_y := 13.6 if side < 0.0 else 15.2
	var stub_z := 26.8 if side < 0.0 else 27.6
	# Tall ruined pier plunging into the rocky gorge below
	_sec_box(sec, Vector3(side * 21.6, stub_y - 9.0, stub_z), Vector3(4.2, 18.0, 5.2), Vector3.ZERO, COL_STONE_DARK, MAT_STONE, EM_NONE)
	_sec_box(sec, Vector3(side * 33.0, stub_y - 8.5, stub_z + 1.8), Vector3(4.8, 19.0, 5.6), Vector3.ZERO, COL_STONE_DARK, MAT_STONE, EM_NONE)
	# Intact outer arch span + sheared inner cantilevered stub (ends strictly at |x| = 16.4!)
	_sec_pointed_arch(sec, Vector3(side * 27.2, stub_y - 3.8, stub_z + 0.9), Vector3(side * 1.0, 0.0, 0.16).normalized(), 9.2, 6.2, 4.4, COL_STONE_MID)
	_sec_box(sec, Vector3(side * 25.0, stub_y + 1.0, stub_z + 0.4), Vector3(14.0, 1.5, 4.8), Vector3(0.0, side * -0.06, 0.0), COL_STONE_PALE, MAT_STONE, EM_NONE)
	# Fractured broken bridge tip tilted downward over the edge (strictly |x| >= 16.2)
	_sec_box(sec, Vector3(side * 18.2, stub_y + 0.1, stub_z - 0.1), Vector3(3.4, 1.2, 4.2), Vector3(0.04, 0.0, side * 0.24), COL_STONE_PALE, MAT_STONE, EM_NONE)
	# Dangling wind-swaying rusted iron chains from the sheared bridge deck
	_sec_chain(sec, Vector3(side * 17.4, stub_y - 0.4, stub_z - 1.3), 6.2, 0.14, 7)
	_sec_chain(sec, Vector3(side * 18.6, stub_y - 0.2, stub_z + 1.4), 4.8, 0.12, 6)

	# Tattered wind-whipped heraldic banner hanging from the bastion turret
	_sec_banner(sec, Vector3(bx - side * 4.8, by + 10.6, bz + 0.5), 1.65, 5.8, side, COL_BANNER if side < 0.0 else COL_BANNER_GOLD)

	# Glowing Watch-Brazier perched on the foreground cliff bastion spur
	var braz_pos := Vector3(side * 18.8, by + 4.4, bz - 5.2)
	_sec_brazier(sec, atmos_sec, braz_pos, 1.15)

	# Twisted foreground briar vine coiling up the bastion masonry
	var vine_pts: Array[Vector3] = [
		Vector3(side * 21.0, 0.2, bz + 5.0),
		Vector3(side * 19.6, 4.6, bz + 1.8),
		Vector3(side * 20.4, 9.8, bz - 2.6),
		Vector3(side * 23.0, 15.8, bz - 5.0),
		Vector3(side * 25.8, 22.0, bz - 4.4),
	]
	_sec_thorn_branch(sec, vine_pts, 0.62, 0.16, 6, 9, rng, false)

	# Foreground lush swaying highland grasses right on the rocky road-side embankment (|x| >= 15.8, z >= 23.9)
	for i in 240:
		var gx := side * rng.randf_range(15.8, 30.0)
		var gz := rng.randf_range(23.9, 44.5)
		# Ground tightly onto the sculpted embankment ledge height
		var dist_road := absf(gx) - 15.8
		var gy := clampf(0.15 + dist_road * 0.14 + sin(gz * 0.35 + gx * 0.25) * 0.32, 0.0, 2.8)
		var sc := rng.randf_range(1.15, 2.25)
		grass_list.append({
			"pos": Vector3(gx, gy, gz),
			"rot_y": rng.randf() * TAU,
			"scale": Vector3(sc, sc * rng.randf_range(0.95, 1.45), sc),
			"species": rng.randf(),
			"phase": rng.randf(),
			"flex": rng.randf_range(0.70, 1.35),
			"tint": rng.randf(),
		})


# ---------------------------------------------------------------------------
# 2A. NW Empty Corner: Monumental Crags, The Thorn-Strangled Keep &
#     Collapsing West Great Viaduct (strictly x <= -22.8, z <= -23.5)
# ---------------------------------------------------------------------------

static func _build_nw_fortress_and_bridge(
	sec: Dictionary,
	atmos_sec: Dictionary,
	grass_list: Array[Dictionary],
	rng: RandomNumberGenerator
) -> void:
	# Monumental NW chasm crags & stepped cliff shelves (strictly x <= -22.5, z <= -23.5)
	_sec_crag_ledge(sec, Vector3(-33.5, -3.5, -33.5), Vector3(13.0, 7.6, 12.5), rng, COL_CRAG_MID)
	_sec_crag_spire(sec, Vector3(-56.0, -24.0, -56.0), 21.0, 68.0, 8, rng, COL_CRAG_DARK, Vector3(0.08, 0.0, 0.05))
	_sec_crag_spire(sec, Vector3(-74.0, -24.0, -50.0), 19.5, 74.0, 8, rng, COL_CRAG_MID, Vector3(0.07, 0.0, 0.04))
	_sec_crag_spire(sec, Vector3(-47.0, -24.0, -68.0), 17.5, 56.0, 8, rng, COL_CRAG_WARM, Vector3(0.05, 0.0, 0.08))
	_sec_crag_spire(sec, Vector3(-70.0, -24.0, -72.0), 22.0, 78.0, 8, rng, COL_CRAG_DARK, Vector3(0.05, 0.0, 0.07))
	_sec_crag_spire(sec, Vector3(-62.0, -24.0, -45.0), 16.0, 44.0, 7, rng, COL_CRAG_DARK, Vector3(0.06, 0.0, 0.03))

	# ABANDONED FORTRESS: The Thorn-Strangled Keep perched on the NW crag saddle
	var kx := -50.0
	var kz := -48.0
	var ky := 16.0
	# Cyclopean battered fortress plinth plunging all the way down to y = -26 inside the crag!
	_sec_box(sec, Vector3(kx, -4.0, kz), Vector3(21.0, 42.0, 19.0), Vector3(0.0, 0.22, 0.0), COL_STONE_DARK, MAT_STONE, EM_NONE)
	# Main Gothic Keep Hall with lancet windows & shattered pitched slate roof
	_sec_box(sec, Vector3(kx, ky + 9.5, kz), Vector3(14.5, 19.0, 13.0), Vector3(0.0, 0.22, 0.0), COL_STONE_MID, MAT_STONE, EM_LANCET)
	_sec_gable_roof(sec, Vector3(kx, ky + 19.0, kz), 15.6, 13.8, 7.8, 0.22, COL_SLATE)
	# Twin soaring Gothic corner spires (one fractured at the crown!)
	_sec_prism(sec, Vector3(kx - 7.8, ky + 16.0, kz - 4.8), 4.0, 3.2, 34.0, 8, Vector3(0.02, 0.0, 0.03), COL_STONE_MID, MAT_STONE, EM_LANCET)
	_sec_prism(sec, Vector3(kx - 8.2, ky + 37.8, kz - 5.1), 4.2, 0.35, 11.4, 8, Vector3(0.02, 0.0, 0.03), COL_SLATE, MAT_SLATE, EM_NONE)
	# Broken eastern watch-spire facing the hero view (rooted solidly into the cliff massif!)
	_sec_prism(sec, Vector3(kx + 8.0, ky + 0.0, kz + 5.2), 3.9, 3.0, 53.5, 8, Vector3(-0.02, 0.0, -0.025), COL_STONE_PALE, MAT_STONE, EM_LANCET)
	# Ruined flying buttresses marching down the cliff flank
	for b in 3:
		var bt := float(b) * 5.2
		_sec_strut(sec, Vector3(kx + 6.5, ky + 14.0 - bt * 0.3, kz - 5.0 + bt), Vector3(kx + 13.5, ky + 4.5 - bt * 0.3, kz - 3.5 + bt), 1.45, COL_STONE_DARK, MAT_STONE, EM_NONE)
		_sec_box(sec, Vector3(kx + 13.5, ky - 2.0, kz - 3.5 + bt), Vector3(2.4, 15.0, 2.4), Vector3.ZERO, COL_STONE_DARK, MAT_STONE, EM_NONE)

	# Watch-braziers & tattered banners on the keep
	_sec_brazier(sec, atmos_sec, Vector3(kx + 8.6, ky + 27.0, kz + 5.4), 1.45)
	_sec_brazier(sec, atmos_sec, Vector3(-28.0, 17.5, -56.5), 1.25)
	_sec_banner(sec, Vector3(kx + 7.2, ky + 16.5, kz + 1.0), 2.1, 8.2, -1.0, COL_BANNER)

	# MONUMENTAL COLLAPSING BRIDGE: The West Great Viaduct
	# Sweeps across the NW chasm from (-26.5, 20.5, -59.0) to (-54.0, 17.0, -30.5)
	# Every point stays strictly inside x <= -23.5, z <= -24.5!
	var b_start := Vector3(-26.5, 20.5, -59.0)
	var b_end := Vector3(-56.0, 16.5, -30.5)
	_build_collapsing_viaduct(sec, b_start, b_end, 4, 0.48, 0.22, rng)

	# Colossal thorny briar tendrils strangling the NW Keep & wrapping the collapsed bridge pier!
	var nw_thorn: Array[Vector3] = [
		Vector3(-42.0, 2.0, -40.0),
		Vector3(-44.5, 11.5, -43.0),
		Vector3(-42.2, 20.5, -47.5),
		Vector3(-46.0, 29.0, -44.0),
		Vector3(-49.5, 37.5, -48.5),
		Vector3(-54.5, 46.5, -52.0),
	]
	_sec_thorn_branch(sec, nw_thorn, 1.35, 0.24, 7, 14, rng, true)

	# Swaying highland grass on the NW rocky chasm rim (strictly x <= -23.2, z <= -23.5)
	for i in 160:
		var gx := rng.randf_range(-37.0, -23.2)
		var gz := rng.randf_range(-38.0, -23.5)
		var gy := clampf(0.15 + (-gx - 23.2) * 0.08 + sin(gx * 0.3 + gz * 0.25) * 0.35, -0.15, 2.2)
		var sc := rng.randf_range(0.9, 1.85)
		grass_list.append({
			"pos": Vector3(gx, gy, gz),
			"rot_y": rng.randf() * TAU,
			"scale": Vector3(sc, sc * rng.randf_range(0.85, 1.35), sc),
			"species": rng.randf(),
			"phase": rng.randf(),
			"flex": rng.randf_range(0.7, 1.35),
			"tint": rng.randf(),
		})


# ---------------------------------------------------------------------------
# 2B. NE Empty Corner: Monumental Crags, The Hollow Belfry Citadel &
#     Collapsing East Fortified Viaduct (strictly x >= +22.8, z <= -23.5)
# ---------------------------------------------------------------------------

static func _build_ne_fortress_and_bridge(
	sec: Dictionary,
	atmos_sec: Dictionary,
	grass_list: Array[Dictionary],
	rng: RandomNumberGenerator
) -> void:
	# Monumental NE chasm crags & cliff shelves (strictly x >= +22.5, z <= -23.5)
	_sec_crag_ledge(sec, Vector3(33.5, -3.2, -33.5), Vector3(13.0, 7.6, 12.5), rng, COL_CRAG_MID)
	_sec_crag_spire(sec, Vector3(56.0, -24.0, -56.0), 21.0, 72.0, 8, rng, COL_CRAG_DARK, Vector3(-0.08, 0.0, 0.05))
	_sec_crag_spire(sec, Vector3(74.0, -24.0, -50.0), 19.5, 70.0, 8, rng, COL_CRAG_MID, Vector3(-0.07, 0.0, 0.04))
	_sec_crag_spire(sec, Vector3(47.0, -24.0, -68.0), 17.5, 60.0, 8, rng, COL_CRAG_WARM, Vector3(-0.05, 0.0, 0.08))
	_sec_crag_spire(sec, Vector3(72.0, -24.0, -72.0), 22.0, 80.0, 8, rng, COL_CRAG_DARK, Vector3(-0.05, 0.0, 0.07))
	_sec_crag_spire(sec, Vector3(62.0, -24.0, -45.0), 16.0, 46.0, 7, rng, COL_CRAG_DARK, Vector3(-0.06, 0.0, 0.03))

	# ABANDONED FORTRESS: The Hollow Belfry Citadel clinging to the NE crags
	var cx := 51.0
	var cz := -47.0
	var cy := 18.0
	_sec_box(sec, Vector3(cx, -3.0, cz), Vector3(21.0, 44.0, 19.0), Vector3(0.0, -0.25, 0.0), COL_STONE_DARK, MAT_STONE, EM_NONE)
	# Tiered ruined nave & cloister wing
	_sec_box(sec, Vector3(cx, cy + 8.5, cz), Vector3(15.5, 17.0, 12.8), Vector3(0.0, -0.25, 0.0), COL_STONE_MID, MAT_STONE, EM_LANCET)
	_sec_gable_roof(sec, Vector3(cx, cy + 17.0, cz), 16.4, 13.6, 7.2, -0.25, COL_SLATE)
	# Soaring Cleft Central Bell-Tower (split open near the belfry crown!)
	_sec_box(sec, Vector3(cx - 2.0, cy + 21.0, cz - 3.5), Vector3(7.8, 36.0, 7.8), Vector3(0.02, -0.25, -0.02), COL_STONE_PALE, MAT_STONE, EM_LANCET)
	# Twin cleft spire prongs framing the ruined belfry opening
	_sec_prism(sec, Vector3(cx - 4.4, cy + 43.0, cz - 4.2), 2.2, 0.32, 12.5, 6, Vector3(0.03, 0.0, 0.08), COL_SLATE, MAT_SLATE, EM_NONE)
	_sec_prism(sec, Vector3(cx + 0.4, cy + 41.0, cz - 2.6), 2.1, 0.45, 9.8, 6, Vector3(-0.04, 0.0, -0.09), COL_SLATE, MAT_SLATE, EM_NONE)
	# Flanking octagonal barbican watch-turret overlooking the chasm (rooted solidly into the crag!)
	_sec_prism(sec, Vector3(cx - 10.5, cy - 2.0, cz + 5.8), 3.8, 2.8, 50.0, 8, Vector3(0.0, 0.0, 0.02), COL_STONE_MID, MAT_STONE, EM_LANCET)
	_sec_prism(sec, Vector3(cx - 10.2, cy + 25.8, cz + 5.8), 3.6, 0.4, 7.2, 8, Vector3(0.0, 0.0, 0.02), COL_SLATE, MAT_SLATE, EM_NONE)

	# Watch-braziers & tattered banners
	_sec_brazier(sec, atmos_sec, Vector3(cx - 10.0, cy + 23.8, cz + 8.8), 1.45)
	_sec_brazier(sec, atmos_sec, Vector3(28.5, 19.0, -56.0), 1.25)
	_sec_banner(sec, Vector3(cx - 8.2, cy + 16.0, cz + 2.2), 2.2, 8.6, 1.0, COL_BANNER_GOLD)

	# MONUMENTAL COLLAPSING BRIDGE: The East Fortified Viaduct
	# Sweeps across the NE chasm from (+26.5, 22.0, -58.5) to (+58.0, 15.5, -29.5)
	# Strictly inside x >= +23.5, z <= -24.5!
	var eb_start := Vector3(26.5, 22.0, -58.5)
	var eb_end := Vector3(58.0, 15.5, -29.5)
	_build_collapsing_viaduct(sec, eb_start, eb_end, 4, 0.54, 0.22, rng)

	# Giant briar root coiling up from the NE chasm through the broken viaduct & belfry!
	var ne_thorn: Array[Vector3] = [
		Vector3(41.0, 1.0, -38.0),
		Vector3(44.0, 11.0, -42.5),
		Vector3(46.5, 21.0, -41.0),
		Vector3(48.0, 31.5, -45.5),
		Vector3(49.2, 41.5, -49.0),
		Vector3(52.5, 49.0, -51.5),
	]
	_sec_thorn_branch(sec, ne_thorn, 1.4, 0.26, 7, 14, rng, true)

	# Swaying highland grass on the NE rocky chasm rim (strictly x >= +23.2, z <= -23.5)
	for i in 160:
		var gx := rng.randf_range(23.2, 37.5)
		var gz := rng.randf_range(-38.0, -23.5)
		var gy := clampf(0.15 + (gx - 23.2) * 0.08 + sin(gx * 0.28 - gz * 0.32) * 0.35, -0.15, 2.3)
		var sc := rng.randf_range(0.9, 1.85)
		grass_list.append({
			"pos": Vector3(gx, gy, gz),
			"rot_y": rng.randf() * TAU,
			"scale": Vector3(sc, sc * rng.randf_range(0.85, 1.35), sc),
			"species": rng.randf(),
			"phase": rng.randf(),
			"flex": rng.randf_range(0.7, 1.35),
			"tint": rng.randf(),
		})


# ---------------------------------------------------------------------------
# 3. Far-North Monumental Sovereign Crags, Ruined Sovereign Citadel,
#    Shattered High Causeway & THE BROKEN CROWN OF TWISTED THORNS
#    Strictly z <= -70.0 (and all vertices well within 180m camera far from (0, 1.65, 36))
# ---------------------------------------------------------------------------

static func _build_north_sovereign_and_crown(
	sec: Dictionary,
	atmos_sec: Dictionary,
	grass_list: Array[Dictionary],
	rng: RandomNumberGenerator
) -> void:
	# --- A. Monumental Twin Flanking Storm-Lit Mountain Crags & Central Sovereign Saddle ---
	# Central Sovereign Pedestal Massif directly supporting the Ruined Citadel & Broken Crown (strictly z <= -69.5)
	_sec_crag_spire(sec, Vector3(0.0, -24.0, -104.0), 24.0, 56.0, 9, rng, COL_CRAG_DARK, Vector3(0.0, 0.0, 0.04))
	_sec_crag_spire(sec, Vector3(-24.0, -24.0, -101.0), 21.0, 62.0, 8, rng, COL_CRAG_MID, Vector3(0.07, 0.0, 0.04))
	_sec_crag_spire(sec, Vector3(24.0, -24.0, -101.0), 21.5, 64.0, 8, rng, COL_CRAG_MID, Vector3(-0.07, 0.0, 0.04))
	# Connecting mountain ridge shoulders so the northern range forms a unified cathedral wall!
	_sec_crag_spire(sec, Vector3(-37.0, -24.0, -105.0), 21.0, 52.0, 8, rng, COL_CRAG_DARK, Vector3(0.05, 0.0, 0.03))
	_sec_crag_spire(sec, Vector3(38.0, -24.0, -105.0), 21.0, 54.0, 8, rng, COL_CRAG_DARK, Vector3(-0.05, 0.0, 0.03))

	# Colossal Cathedral-Scale Flanking Mountain Peaks framing the Eclipsed Sun cleft!
	_sec_crag_spire(sec, Vector3(-52.0, -24.0, -104.0), 24.0, 84.0, 8, rng, COL_CRAG_DARK, Vector3(0.09, 0.0, 0.05))
	_sec_crag_spire(sec, Vector3(54.0, -24.0, -104.0), 24.5, 86.0, 8, rng, COL_CRAG_DARK, Vector3(-0.09, 0.0, 0.05))
	_sec_crag_spire(sec, Vector3(-78.0, -24.0, -99.0), 22.5, 76.0, 8, rng, COL_CRAG_WARM, Vector3(0.07, 0.0, 0.06))
	_sec_crag_spire(sec, Vector3(80.0, -24.0, -99.0), 22.5, 78.0, 8, rng, COL_CRAG_WARM, Vector3(-0.07, 0.0, 0.06))
	# Lower rocky northern chasm lip (z = -74..-85) grounding grass & causeway piers
	_sec_crag_ledge(sec, Vector3(-26.0, -3.0, -78.5), Vector3(24.0, 7.2, 10.0), rng, COL_CRAG_MID)
	_sec_crag_ledge(sec, Vector3(26.0, -3.0, -78.5), Vector3(24.0, 7.2, 10.0), rng, COL_CRAG_MID)

	# --- B. Shattered Northern High Causeway Bridge (z = -76.5, spans x = -44..+44) ---
	# Center span violently cleaved open in a dramatic V-gap so sightline shoots straight up to
	# the Ruined Sovereign Citadel, the Broken Crown, and the Copper Dusk Eclipsed Sun!
	_build_collapsing_viaduct(sec, Vector3(-44.0, 21.0, -76.5), Vector3(44.0, 21.0, -76.5), 6, 0.50, 0.24, rng)

	# --- C. Abandoned Sovereign Throne-Fortress built into the central crag saddle (z = -84..-100) ---
	# Stepped cyclopean retaining terraces plunging solidly to y = -24
	_sec_box(sec, Vector3(0.0, 0.0, -89.0), Vector3(46.0, 48.0, 12.0), Vector3.ZERO, COL_STONE_DARK, MAT_STONE, EM_NONE)
	_sec_box(sec, Vector3(0.0, 23.0, -93.0), Vector3(34.0, 14.0, 11.0), Vector3.ZERO, COL_STONE_MID, MAT_STONE, EM_LANCET)
	# Twin fractured Sovereign Cathedral Spires flanking the central cleft (x = ±19.0, rising to y = 55!)
	for side: float in [-1.0, 1.0]:
		var sx := side * 19.0
		var sz := -92.0
		_sec_box(sec, Vector3(sx, 33.0, sz), Vector3(8.6, 30.0, 8.6), Vector3(0.0, side * 0.08, side * -0.025), COL_STONE_PALE, MAT_STONE, EM_LANCET)
		# Pointed Gothic spire cap (west spire intact & jagged, east spire half-sheared!)
		var spire_h := 16.5 if side < 0.0 else 11.0
		var spire_top_r := 0.35 if side < 0.0 else 1.8
		_sec_prism(sec, Vector3(sx - side * 0.4, 48.0 + spire_h * 0.5, sz), 4.6, spire_top_r, spire_h, 8, Vector3(0.0, 0.0, side * -0.03), COL_SLATE, MAT_SLATE, EM_NONE)
		# Flying buttress legs bracing each spire against the mountain saddle
		_sec_strut(sec, Vector3(sx + side * 4.0, 38.0, sz + 2.0), Vector3(sx + side * 11.5, 22.0, sz + 5.0), 1.8, COL_STONE_DARK, MAT_STONE, EM_NONE)
		_sec_strut(sec, Vector3(sx + side * 4.0, 29.0, sz + 2.0), Vector3(sx + side * 12.5, 13.0, sz + 6.0), 1.9, COL_STONE_DARK, MAT_STONE, EM_NONE)
		# Twin summit watch-braziers blazing at the foot of the Broken Crown
		_sec_brazier(sec, atmos_sec, Vector3(side * 12.4, 31.4, -87.5), 1.75)
		# Giant tattered royal banners hanging down the fortress walls
		_sec_banner(sec, Vector3(sx - side * 3.8, 36.0, sz + 4.6), 2.4, 11.0, side, COL_BANNER)

	# Lowered Shattered Gothic Rose-Arch Cleft (y = 26..38) cleanly cradling the Eclipsed Sun above!
	_sec_pointed_arch(sec, Vector3(0.0, 26.5, -91.5), Vector3.RIGHT, 17.5, 11.5, 3.8, COL_STONE_PALE)

	# --- D. THE BROKEN CROWN OF TWISTED THORNS (Monumental Hero Centerpiece!) ---
	# Encircling the Copper Dusk Eclipsed Sun at (0, 52, -112), tilted slightly toward the player
	# so the braided diadem and jagged broken crest read with breathtaking 3D silhouette!
	_build_broken_crown_of_thorns(sec, atmos_sec, rng)

	# Swaying highland grasses along the northern chasm rim (strictly z <= -70.5)
	for i in 160:
		var gx := rng.randf_range(-42.0, 42.0)
		var gz := rng.randf_range(-79.5, -70.5)
		var gy := clampf(0.10 + (-gz - 70.5) * 0.14 + sin(gx * 0.22) * 0.4, -0.2, 2.4)
		var sc := rng.randf_range(0.95, 1.95)
		grass_list.append({
			"pos": Vector3(gx, gy, gz),
			"rot_y": rng.randf() * TAU,
			"scale": Vector3(sc, sc * rng.randf_range(0.9, 1.4), sc),
			"species": rng.randf(),
			"phase": rng.randf(),
			"flex": rng.randf_range(0.75, 1.4),
			"tint": rng.randf(),
		})


static func _build_broken_crown_of_thorns(
	sec: Dictionary,
	atmos_sec: Dictionary,
	rng: RandomNumberGenerator
) -> void:
	# Crown sits on the Sovereign Peak directly in front of the Copper Dusk Eclipsed Sun!
	# Center = (0, 48, -100), outer radius ~26..30m, tilted ~16 deg forward toward camera.
	# Intentionally BROKEN OPEN across the upper-right crest (angles ~42 deg to ~84 deg in crown plane)
	# so splintered jagged thorn-tines thrust dramatically across the blazing eclipsed sun!
	var c := CROWN_CENTER
	var crown_basis := Basis(Vector3.RIGHT, -0.24) * Basis(Vector3.FORWARD, -0.09)
	var gap_start := deg_to_rad(44.0)
	var gap_end := deg_to_rad(86.0)

	# 8 braided helical primary briar trunks forming the monumental fractured crown hoop
	var num_strands := 8
	for s in num_strands:
		var fs := float(s) / float(num_strands)
		var r_base := 24.5 + (s % 3) * 2.1 + rng.randf_range(-0.8, 0.8)
		var z_off := (fs - 0.5) * 5.8
		var twist_freq := 4.0 + float(s % 3)
		var twist_phase := fs * TAU * 1.3

		# Build two arcs around the shattered break: left-to-bottom-to-right arc!
		# Arc traverses from gap_end all the way around (318 degrees) to gap_start + TAU!
		var arc_span := TAU - (gap_end - gap_start)
		var segs := 28
		var pts: Array[Vector3] = []
		for i in range(segs + 1):
			var u := float(i) / float(segs)
			# Slight ragged staggered fracture ends per strand!
			var u_trim := clampf(u * 1.04 - 0.02 + (fs - 0.5) * 0.04, 0.0, 1.0)
			var ang := gap_end + u_trim * arc_span
			var braid_r := r_base + sin(ang * twist_freq + twist_phase) * 2.4
			var braid_z := z_off + cos(ang * twist_freq + twist_phase) * 2.3
			# Crown flares outward slightly near the fractured upper tips
			var end_flare := pow(1.0 - sin(u * PI), 2.4) * 4.2
			var local_p := Vector3(
				cos(ang) * (braid_r + end_flare * 0.65),
				sin(ang) * (braid_r + end_flare * 0.85),
				braid_z
			)
			var world_p := c + crown_basis * local_p
			# Keep strictly behind z <= -90.0 so entire crown lives inside north_sovereign
			world_p.z = minf(world_p.z, -90.5)
			pts.append(world_p)

		var r_thick := 1.45 if s < 4 else 0.95
		_sec_thorn_branch(sec, pts, r_thick, r_thick * 0.52, 7, 10, rng, true)

	# 7 Colossal Crown Spire-Tines thrusting radially skyward from the upper hoop like a shattered royal diadem!
	var tine_angles := [
		deg_to_rad(18.0),
		deg_to_rad(36.0), # jagged right-side fracture tine pointing into the eclipsed sun!
		deg_to_rad(94.0), # jagged left-side fracture tine looming over the eclipse!
		deg_to_rad(116.0),
		deg_to_rad(140.0),
		deg_to_rad(164.0),
		deg_to_rad(-8.0),
	]
	for ti in tine_angles.size():
		var ang: float = tine_angles[ti]
		var r0 := 24.5
		var tine_len := 14.5 + (ti % 3) * 3.8
		var dir_local := Vector3(cos(ang), sin(ang), 0.0).normalized()
		var tang_local := Vector3(-sin(ang), cos(ang), 0.18).normalized()
		var t_pts: Array[Vector3] = []
		for k in 6:
			var u := float(k) / 5.0
			var curve := sin(u * PI * 0.85) * (3.2 if ti % 2 == 0 else -2.8)
			var lp := dir_local * (r0 + u * tine_len) + tang_local * curve + Vector3(0.0, u * 3.2, -u * 1.4)
			var wp := c + crown_basis * lp
			wp.z = minf(wp.z, -91.0)
			t_pts.append(wp)
		_sec_thorn_branch(sec, t_pts, 1.55, 0.14, 7, 5, rng, true)

	# 4 Massive Twisted Anchor Roots plunging from the lower Crown hoop down into the Sovereign Crag & Citadel
	for r_idx in 4:
		var side := -1.0 if r_idx < 2 else 1.0
		var inner := (r_idx % 2 == 0)
		var root_pts: Array[Vector3] = [
			c + Vector3(side * (16.0 if inner else 25.0), -18.0, 2.0),
			c + Vector3(side * (20.0 if inner else 30.0), -25.0, 4.5),
			c + Vector3(side * (24.0 if inner else 35.0), -33.0, 6.5),
			c + Vector3(side * (26.0 if inner else 40.0), -42.0, 8.0),
		]
		for k in root_pts.size():
			root_pts[k].z = minf(root_pts[k].z, -86.0)
		_sec_thorn_branch(sec, root_pts, 2.1, 0.85, 7, 6, rng, false)

	# Subtle warm atmospheric glow halo nestled inside the fractured crest of the Crown
	_sec_billboard_quad(atmos_sec, c + Vector3(11.0, 22.0, -3.5), Vector2(22.0, 22.0), Vector3(0.0, -0.18, 1.0), Color(1.00, 0.56, 0.20, 0.88))


# ---------------------------------------------------------------------------
# 4. 360-Degree Perimeter Enclosure (Far West, Far East & Far South Pass)
#    West strictly x <= -62.5, East strictly x >= +62.5, South strictly z >= +46.5
# ---------------------------------------------------------------------------

static func _build_outer_flank_range(
	sec: Dictionary,
	atmos_sec: Dictionary,
	side: float,
	rng: RandomNumberGenerator
) -> void:
	# Sweeping jagged storm-lit mountain wall closing the West & East horizons (|x| >= 62.5)
	var peaks := [
		Vector4(86.0, -20.0, -52.0, 68.0),
		Vector4(94.0, -22.0, -24.0, 74.0),
		Vector4(88.0, -20.0, 4.0, 64.0),
		Vector4(96.0, -22.0, 30.0, 66.0),
		Vector4(86.0, -20.0, 56.0, 54.0),
	]
	for p: Vector4 in peaks:
		var r_base := 16.5 + rng.randf_range(0.0, 3.5)
		var tilt := Vector3(side * -0.07, 0.0, rng.randf_range(-0.05, 0.05))
		_sec_crag_spire(sec, Vector3(side * p.x, p.y, p.z), r_base, p.w, 7, rng, COL_CRAG_DARK if rng.randf() < 0.55 else COL_CRAG_MID, tilt)

	# Perched Abandoned Outer Watch-Fortress & Anchored Severed Bridge Spur facing the West/East districts
	var fx := side * 74.0
	var fz := -4.0 if side < 0.0 else 5.0
	var fy := 12.0
	# Deep cyclopean foundation anchored down to y = -26 inside the mountain flank!
	_sec_box(sec, Vector3(fx, -7.0, fz), Vector3(16.0, 38.0, 20.0), Vector3.ZERO, COL_STONE_DARK, MAT_STONE, EM_NONE)
	_sec_box(sec, Vector3(fx, fy + 9.0, fz), Vector3(11.0, 14.0, 14.0), Vector3.ZERO, COL_STONE_MID, MAT_STONE, EM_LANCET)
	_sec_prism(sec, Vector3(fx - side * 2.5, fy + 21.0, fz - 4.0), 3.4, 2.7, 22.0, 8, Vector3.ZERO, COL_STONE_PALE, MAT_STONE, EM_LANCET)
	_sec_prism(sec, Vector3(fx - side * 2.5, fy + 35.2, fz - 4.0), 3.6, 0.35, 7.2, 8, Vector3.ZERO, COL_SLATE, MAT_SLATE, EM_NONE)
	# Ruined perimeter curtain wall running along the mountain ridge (anchored down to y = -22)
	_sec_box(sec, Vector3(side * 71.5, -2.5, fz + 14.0), Vector3(5.2, 42.0, 18.0), Vector3(0.0, side * 0.12, 0.0), COL_STONE_DARK, MAT_STONE, EM_NONE)
	# Anchored broken viaduct pier & cantilevered arch stub jutting out from the fortress (stops strictly at |x| = 63.5!)
	_sec_box(sec, Vector3(side * 70.5, -3.5, fz - 12.0), Vector3(5.6, 40.0, 5.4), Vector3.ZERO, COL_STONE_DARK, MAT_STONE, EM_NONE)
	_sec_box(sec, Vector3(side * 67.2, fy + 4.5, fz - 12.0), Vector3(7.4, 1.6, 4.6), Vector3(0.0, 0.0, side * 0.12), COL_STONE_PALE, MAT_STONE, EM_NONE)
	_sec_strut(sec, Vector3(side * 70.0, fy - 1.5, fz - 12.0), Vector3(side * 65.0, fy + 4.0, fz - 12.0), 1.5, COL_STONE_MID, MAT_STONE, EM_NONE)
	_sec_chain(sec, Vector3(side * 64.2, fy + 3.8, fz - 13.4), 5.6, 0.14, 6)
	_sec_brazier(sec, atmos_sec, Vector3(fx - side * 4.2, fy + 16.5, fz + 4.5), 1.35)


static func _build_south_pass_range(
	sec: Dictionary,
	atmos_sec: Dictionary,
	rng: RandomNumberGenerator
) -> void:
	# Closes the 360-degree mountain kingdom behind player arrival at (0, 1.65, 36) (strictly z >= 46.8)
	var s_peaks := [
		Vector4(-56.0, -18.0, 74.0, 56.0),
		Vector4(-26.0, -18.0, 78.0, 48.0),
		Vector4(0.0, -20.0, 86.0, 52.0),
		Vector4(28.0, -18.0, 76.0, 50.0),
		Vector4(58.0, -18.0, 72.0, 58.0),
	]
	for p: Vector4 in s_peaks:
		_sec_crag_spire(sec, Vector3(p.x, p.y, p.z), 17.0, p.w, 7, rng, COL_CRAG_DARK, Vector3(0.0, 0.0, -0.07))

	# Ruined Southern Arrival Gatehouse Archway framing the pass behind the player (z = 51..58)
	for side: float in [-1.0, 1.0]:
		_sec_box(sec, Vector3(side * 12.0, 8.5, 53.5), Vector3(7.2, 22.0, 7.6), Vector3.ZERO, COL_STONE_MID, MAT_STONE, EM_LANCET)
		_sec_prism(sec, Vector3(side * 12.0, 23.0, 53.5), 3.6, 0.5, 8.2, 8, Vector3.ZERO, COL_SLATE, MAT_SLATE, EM_NONE)
	_sec_pointed_arch(sec, Vector3(0.0, 9.5, 53.5), Vector3.RIGHT, 17.0, 12.0, 4.8, COL_STONE_PALE)
	_sec_brazier(sec, atmos_sec, Vector3(-8.0, 14.5, 50.0), 1.25)
	_sec_brazier(sec, atmos_sec, Vector3(8.0, 14.5, 50.0), 1.25)


# ---------------------------------------------------------------------------
# 5. High Sky-Vaulting Broken Stone Arches & Gnarled Briar Boughs
#    Strictly y >= 25.0 everywhere!
# ---------------------------------------------------------------------------

static func _build_overhead_thorn_arches(sec: Dictionary, rng: RandomNumberGenerator) -> void:
	# Gracefully arching gnarled giant thorn-boughs rooted into the NW/NE fortress spires (strictly y >= 26.0)
	# Curving organically inward like shattered dark Gothic cathedral ribs framing the upper vista!
	var west_bough: Array[Vector3] = [
		Vector3(-44.0, 27.5, -45.0),
		Vector3(-41.0, 34.5, -42.5),
		Vector3(-36.5, 40.5, -39.0),
		Vector3(-30.5, 44.5, -35.5),
		Vector3(-23.5, 46.0, -32.0),
		Vector3(-17.0, 44.2, -29.5),
		Vector3(-12.5, 40.5, -28.0),
	]
	_sec_thorn_branch(sec, west_bough, 1.45, 0.16, 7, 10, rng, true)

	var east_bough: Array[Vector3] = [
		Vector3(45.0, 28.5, -44.0),
		Vector3(42.0, 35.5, -41.5),
		Vector3(37.0, 41.5, -38.0),
		Vector3(30.5, 45.5, -34.5),
		Vector3(23.5, 47.0, -31.0),
		Vector3(17.0, 45.2, -28.5),
		Vector3(12.5, 41.8, -27.0),
	]
	_sec_thorn_branch(sec, east_bough, 1.45, 0.16, 7, 10, rng, true)

	# Sweeping foreground high thorn-boughs curling out from the SW/SE gatehouse turrets (y = 26..37)
	var sw_high: Array[Vector3] = [
		Vector3(-27.0, 26.5, 31.0),
		Vector3(-25.5, 31.2, 29.0),
		Vector3(-21.5, 34.8, 27.0),
		Vector3(-16.5, 36.2, 25.5),
		Vector3(-12.0, 34.8, 24.5),
	]
	_sec_thorn_branch(sec, sw_high, 0.95, 0.14, 6, 7, rng, false)

	var se_high: Array[Vector3] = [
		Vector3(28.0, 27.0, 32.0),
		Vector3(26.0, 32.0, 30.0),
		Vector3(22.0, 35.5, 28.0),
		Vector3(16.8, 37.0, 26.5),
		Vector3(12.2, 35.5, 25.5),
	]
	_sec_thorn_branch(sec, se_high, 0.95, 0.14, 6, 7, rng, false)


# ---------------------------------------------------------------------------
# 6. Copper Dusk Eclipsed Sun & Layered Storm-Lit Mountain Cloud Veils
# ---------------------------------------------------------------------------

static func _build_eclipse_and_clouds(sec: Dictionary, rng: RandomNumberGenerator) -> void:
	# Primary Monumental Copper Dusk Eclipsed Sun Quad directly framed inside the Broken Crown!
	# Position (0, 52, -112), size 54x54 -> farthest corner is 167m from (0, 1.65, 36) < 180m far!
	var face_hero := (Vector3(0.0, 1.65, 36.0) - SUN_POS).normalized()
	_sec_billboard_quad(sec, SUN_POS, Vector2(54.0, 54.0), face_hero, Color(1.0, 1.0, 1.0, 0.15))

	# Layered storm-lit thunderhead cloud veils drifting behind & around the northern & flank peaks
	# Color encoding (a >= 0.5): r = opacity, g = copper rim brightness, b = seed
	var clouds := [
		# Dramatic storm-lit cloud banks framing the eclipsed sun & Sovereign Peaks
		[Vector3(-42.0, 62.0, -114.0), Vector2(64.0, 26.0), Vector3(0.22, -0.10, 0.97), Color(0.84, 1.15, 0.11, 0.85)],
		[Vector3(44.0, 64.0, -114.0), Vector2(66.0, 26.0), Vector3(-0.22, -0.10, 0.97), Color(0.84, 1.15, 0.27, 0.85)],
		[Vector3(0.0, 74.0, -110.0), Vector2(78.0, 22.0), Vector3(0.0, -0.18, 0.98), Color(0.76, 1.25, 0.43, 0.85)],
		[Vector3(-24.0, 42.0, -108.0), Vector2(52.0, 18.0), Vector3(0.14, -0.08, 0.98), Color(0.68, 1.10, 0.59, 0.85)],
		[Vector3(26.0, 40.0, -108.0), Vector2(52.0, 18.0), Vector3(-0.14, -0.08, 0.98), Color(0.68, 1.10, 0.71, 0.85)],
		# Mid-altitude storm veils curling past the NW & NE fortress spires
		[Vector3(-68.0, 52.0, -82.0), Vector2(58.0, 22.0), Vector3(0.52, -0.08, 0.85), Color(0.74, 0.95, 0.19, 0.85)],
		[Vector3(70.0, 54.0, -80.0), Vector2(58.0, 22.0), Vector3(-0.52, -0.08, 0.85), Color(0.74, 0.95, 0.34, 0.85)],
		# High storm canopy banners over West & East ranges
		[Vector3(-86.0, 62.0, -18.0), Vector2(72.0, 24.0), Vector3(0.92, -0.14, 0.35), Color(0.70, 0.82, 0.63, 0.85)],
		[Vector3(86.0, 64.0, -14.0), Vector2(72.0, 24.0), Vector3(-0.92, -0.14, 0.35), Color(0.70, 0.82, 0.81, 0.85)],
		[Vector3(-74.0, 58.0, 42.0), Vector2(64.0, 22.0), Vector3(0.84, -0.12, -0.52), Color(0.66, 0.72, 0.48, 0.85)],
		[Vector3(74.0, 58.0, 42.0), Vector2(64.0, 22.0), Vector3(-0.84, -0.12, -0.52), Color(0.66, 0.72, 0.92, 0.85)],
		# High dusk zenith clouds overhead (y = 74..82)
		[Vector3(-28.0, 76.0, -56.0), Vector2(68.0, 24.0), Vector3(0.18, -0.62, 0.76), Color(0.58, 0.95, 0.14, 0.85)],
		[Vector3(30.0, 76.0, -52.0), Vector2(68.0, 24.0), Vector3(-0.18, -0.62, 0.76), Color(0.58, 0.95, 0.77, 0.85)],
	]
	for cl in clouds:
		var pos: Vector3 = cl[0]
		var sz: Vector2 = cl[1]
		var nrm: Vector3 = (cl[2] as Vector3).normalized()
		var col: Color = cl[3]
		col.b = rng.randf()
		_sec_billboard_quad(sec, pos, sz, nrm, col)


# ---------------------------------------------------------------------------
# 7. Crepuscular Copper-Dusk Godrays & Deep Chasm Valley Mist Ribbons
# ---------------------------------------------------------------------------

static func _build_crepuscular_rays_and_mist(sec: Dictionary, rng: RandomNumberGenerator) -> void:
	# 7 Monumental Crepuscular Copper-Dusk Sun Shafts streaming out through the Broken Crown!
	var ray_origin := Vector3(0.0, 57.0, -106.0)
	var ray_specs := [
		[Vector3(-0.46, -0.44, 0.77), 3.6, 15.5, 96.0, Color(0.98, 0.44, 0.16, 0.18)],
		[Vector3(-0.22, -0.36, 0.91), 4.2, 16.8, 104.0, Color(1.00, 0.52, 0.20, 0.22)],
		[Vector3(0.02, -0.32, 0.95), 4.8, 18.0, 108.0, Color(1.00, 0.56, 0.22, 0.25)],
		[Vector3(0.24, -0.36, 0.90), 4.2, 16.5, 102.0, Color(1.00, 0.50, 0.19, 0.22)],
		[Vector3(0.48, -0.42, 0.77), 3.6, 15.0, 94.0, Color(0.96, 0.42, 0.15, 0.18)],
		# Shafts cutting through the NW & NE mountain saddles
		[Vector3(-0.34, -0.52, 0.78), 3.2, 12.5, 82.0, Color(0.94, 0.40, 0.14, 0.20)],
		[Vector3(0.36, -0.50, 0.79), 3.2, 12.5, 82.0, Color(0.94, 0.40, 0.14, 0.20)],
	]
	for idx in ray_specs.size():
		var sp: Array = ray_specs[idx]
		var orig := ray_origin + Vector3(float(idx - 3) * 3.8, -absf(float(idx - 3)) * 1.4, 0.0)
		_sec_beam_cone(sec, orig, (sp[0] as Vector3).normalized(), sp[1], sp[2], sp[3], 12, sp[4])

	# Deep Chasm Valley Mist Ribbons curling below the collapsing NW, NE & North bridges
	var mist_specs := [
		[Vector3(-42.0, -4.5, -45.0), Vector2(46.0, 18.0), Vector3(0.45, 0.10, 0.88)],
		[Vector3(-34.0, 3.0, -54.0), Vector2(38.0, 15.0), Vector3(0.35, 0.08, 0.93)],
		[Vector3(44.0, -4.0, -44.0), Vector2(46.0, 18.0), Vector3(-0.45, 0.10, 0.88)],
		[Vector3(35.0, 3.5, -54.0), Vector2(38.0, 15.0), Vector3(-0.35, 0.08, 0.93)],
		[Vector3(0.0, 2.0, -82.0), Vector2(68.0, 22.0), Vector3(0.0, 0.08, 0.99)],
		[Vector3(-32.0, 8.0, -84.0), Vector2(48.0, 18.0), Vector3(0.18, 0.06, 0.98)],
		[Vector3(34.0, 8.5, -84.0), Vector2(48.0, 18.0), Vector3(-0.18, 0.06, 0.98)],
		[Vector3(-32.0, -2.0, 34.0), Vector2(32.0, 12.0), Vector3(0.65, 0.08, -0.75)],
		[Vector3(32.0, -2.0, 34.0), Vector2(32.0, 12.0), Vector3(-0.65, 0.08, -0.75)],
		[Vector3(-76.0, 4.0, -10.0), Vector2(54.0, 20.0), Vector3(0.95, 0.06, 0.30)],
		[Vector3(76.0, 4.0, -8.0), Vector2(54.0, 20.0), Vector3(-0.95, 0.06, 0.30)],
	]
	for ms in mist_specs:
		var mcol := Color(0.56, 0.28, 0.18, 0.56 + rng.randf_range(-0.04, 0.04))
		_sec_billboard_quad(sec, ms[0], ms[1], (ms[2] as Vector3).normalized(), mcol)


# ---------------------------------------------------------------------------
# 8. MultiMesh Builders: Swaying Highland Grasses & Camera-Wrapping Windblown Leaves
# ---------------------------------------------------------------------------

static func _commit_grass_cluster(
	parent: Node3D,
	node_name: String,
	spots: Array[Dictionary],
	grass_mat: Material,
	_rng: RandomNumberGenerator
) -> void:
	if spots.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = _grass_tuft_mesh
	mm.instance_count = spots.size()

	var min_v := Vector3(INF, INF, INF)
	var max_v := Vector3(-INF, -INF, -INF)
	for i in spots.size():
		var sp: Dictionary = spots[i]
		var pos: Vector3 = sp.pos
		var sc: Vector3 = sp.scale
		var b := Basis(Vector3.UP, float(sp.rot_y)).scaled(sc)
		mm.set_instance_transform(i, Transform3D(b, pos))
		mm.set_instance_custom_data(i, Color(float(sp.species), float(sp.phase), float(sp.flex), float(sp.tint)))
		var pad := Vector3(sc.x * 0.75, 0.0, sc.z * 0.75)
		min_v = min_v.min(pos - pad)
		max_v = max_v.max(pos + pad + Vector3(0.0, sc.y * 1.5, 0.0))

	var mmi := MultiMeshInstance3D.new()
	mmi.name = node_name
	mmi.multimesh = mm
	mmi.material_override = grass_mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.custom_aabb = AABB(min_v, (max_v - min_v).max(Vector3(0.5, 0.5, 0.5)))
	parent.add_child(mmi)


static func _build_windblown_leaves(parent: Node3D, leaves_mat: Material, rng: RandomNumberGenerator) -> void:
	var count := 680
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = _unit_quad
	mm.instance_count = count

	for i in count:
		mm.set_instance_transform(i, Transform3D.IDENTITY)
		mm.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), rng.randf()))

	var mmi := MultiMeshInstance3D.new()
	mmi.name = "windblown_briar_leaves"
	mmi.multimesh = mm
	mmi.material_override = leaves_mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.custom_aabb = AABB(Vector3(-135.0, -18.0, -135.0), Vector3(270.0, 115.0, 240.0))
	parent.add_child(mmi)


# ---------------------------------------------------------------------------
# Reusable Architectural & Organic Sculptors
# ---------------------------------------------------------------------------

static func _build_collapsing_viaduct(
	sec: Dictionary,
	p0: Vector3,
	p1: Vector3,
	bays: int,
	gap_u: float,
	gap_width: float,
	rng: RandomNumberGenerator
) -> void:
	# Multi-bay pointed-arch Gothic stone bridge with tall chasm piers, battlements,
	# a violently collapsed mid-span gap, hanging tilted deck slab, rusted iron chains &
	# gnarled briar tendrils bridging the break!
	var diff := p1 - p0
	var total_len := diff.length()
	if total_len < 6.0 or bays < 2:
		return
	var dir := diff / total_len
	var flat_dir := Vector3(dir.x, 0.0, dir.z).normalized()
	var right := flat_dir.cross(Vector3.UP).normalized()
	var yaw := atan2(flat_dir.x, flat_dir.z)

	var gap_lo := gap_u - gap_width * 0.5
	var gap_hi := gap_u + gap_width * 0.5
	var bay_len := total_len / float(bays)

	# Tall buttressed stone piers plunging deep into the chasm
	for i in range(bays + 1):
		var u := float(i) / float(bays)
		var pier_top := p0.lerp(p1, u)
		var in_gap := u > gap_lo + 0.04 and u < gap_hi - 0.04
		var top_y := pier_top.y - (rng.randf_range(5.5, 8.5) if in_gap else 0.2)
		var bot_y := -22.0
		var ph := maxf(4.0, top_y - bot_y)
		var p_center := Vector3(pier_top.x, bot_y + ph * 0.5, pier_top.z)
		_sec_box(sec, p_center, Vector3(4.6, ph, 3.6), Vector3(0.0, yaw, 0.0), COL_STONE_DARK, MAT_STONE, EM_NONE)
		# Tapered buttress spurs on pier faces
		_sec_prism(sec, p_center + right * 2.4, 1.5, 0.8, ph * 0.92, 4, Vector3(0.0, yaw, 0.0), COL_STONE_MID, MAT_STONE, EM_NONE)
		_sec_prism(sec, p_center - right * 2.4, 1.5, 0.8, ph * 0.92, 4, Vector3(0.0, yaw, 0.0), COL_STONE_MID, MAT_STONE, EM_NONE)

	# Roadway bays, pointed Gothic arches & ruined parapets outside the collapsed breach
	for b in bays:
		var u0 := float(b) / float(bays)
		var u1 := float(b + 1) / float(bays)
		var um := (u0 + u1) * 0.5
		var bay_c := p0.lerp(p1, um)
		var slope_pitch := -asin(clampf(dir.y, -0.5, 0.5))

		if um >= gap_lo and um <= gap_hi:
			# COLLAPSED SPAN: sheared cantilevered stubs + dramatically tilted falling deck slab!
			var left_stub := p0.lerp(p1, u0 + 0.16 / float(bays))
			var right_stub := p0.lerp(p1, u1 - 0.16 / float(bays))
			_sec_box(sec, left_stub + Vector3(0.0, 0.2, 0.0), Vector3(4.8, 1.4, bay_len * 0.30), Vector3(slope_pitch + 0.18, yaw, 0.06), COL_STONE_PALE, MAT_STONE, EM_NONE)
			_sec_box(sec, right_stub + Vector3(0.0, 0.1, 0.0), Vector3(4.8, 1.4, bay_len * 0.28), Vector3(slope_pitch - 0.22, yaw, -0.07), COL_STONE_PALE, MAT_STONE, EM_NONE)

			# Tilted fractured roadway slab caught mid-collapse over the abyss!
			var fallen_c := bay_c + Vector3(0.0, -3.4, 0.0)
			_sec_box(sec, fallen_c, Vector3(4.5, 1.25, bay_len * 0.44), Vector3(slope_pitch + 0.36, yaw + 0.09, -0.22), COL_STONE_MID, MAT_STONE, EM_NONE)

			# Dangling wind-swaying iron chains hanging from the broken viaduct ends
			_sec_chain(sec, left_stub + right * 1.9 + Vector3(0.0, -0.4, 0.0), 7.5, 0.15, 7)
			_sec_chain(sec, right_stub - right * 1.9 + Vector3(0.0, -0.4, 0.0), 6.4, 0.15, 7)

			# Thick knotted briar vine spanning & clutching the collapsed bridge gap!
			var bridge_vine: Array[Vector3] = [
				left_stub + Vector3(0.0, -0.8, 0.0),
				left_stub.lerp(fallen_c, 0.55) + right * 1.4 + Vector3(0.0, -0.6, 0.0),
				fallen_c + Vector3(0.0, 0.8, 0.0),
				fallen_c.lerp(right_stub, 0.55) - right * 1.3 + Vector3(0.0, -0.4, 0.0),
				right_stub + Vector3(0.0, -0.6, 0.0),
			]
			_sec_thorn_branch(sec, bridge_vine, 0.72, 0.45, 6, 8, rng, true)
		else:
			# Intact Gothic arch rib + weathered roadway deck + ragged battlements
			_sec_pointed_arch(sec, bay_c + Vector3(0.0, -4.4, 0.0), flat_dir, bay_len * 0.88, 5.2, 4.4, COL_STONE_MID)
			_sec_box(sec, bay_c + Vector3(0.0, 0.7, 0.0), Vector3(5.0, 1.4, bay_len * 1.03), Vector3(slope_pitch, yaw, 0.0), COL_STONE_PALE, MAT_STONE, EM_NONE)
			# Broken stone parapet walls on both bridge edges
			for ps: float in [-1.0, 1.0]:
				var para_p := bay_c + right * (ps * 2.15) + Vector3(0.0, 2.05, 0.0)
				_sec_box(sec, para_p, Vector3(0.65, 1.45, bay_len * 0.84), Vector3(slope_pitch, yaw, 0.0), COL_STONE_DARK, MAT_STONE, EM_NONE)


static func _sec_pointed_arch(
	sec: Dictionary,
	center: Vector3,
	span_dir: Vector3,
	span: float,
	height: float,
	depth: float,
	col: Color
) -> void:
	# Builds a crisp Gothic pointed-arch rib pair (two curved stone voussoir arcs meeting at an apex).
	var d := span_dir.normalized()
	var side_n := d.cross(Vector3.UP).normalized()
	var steps := 5
	for side: float in [-1.0, 1.0]:
		var prev := center + d * (side * span * 0.5)
		for i in range(1, steps + 1):
			var u := float(i) / float(steps)
			var ang := u * PI * 0.5
			var x_off := side * span * 0.5 * pow(cos(ang), 0.88)
			var y_off := height * sin(ang)
			var pt := center + d * x_off + Vector3(0.0, y_off, 0.0)
			var seg_mid := (prev + pt) * 0.5
			var seg_v := pt - prev
			var seg_l := seg_v.length()
			if seg_l > 0.05:
				var seg_d := seg_v / seg_l
				var seg_up := side_n.cross(seg_d).normalized()
				var b := Basis(side_n, seg_up, seg_d)
				_sec_box(sec, seg_mid, Vector3(depth, 1.35, seg_l + 0.35), b.get_euler(), col, MAT_STONE, EM_NONE)
			prev = pt


static func _sec_crag_spire(
	sec: Dictionary,
	base: Vector3,
	radius: float,
	height: float,
	sides: int,
	rng: RandomNumberGenerator,
	col: Color,
	tilt: Vector3
) -> void:
	# Multi-tiered jagged basalt mountain crag with faceted strata ledges & razor-sharp ridge crest!
	var tiers := 4
	var tier_r := [radius, radius * 0.78, radius * 0.48, radius * 0.22, 0.55]
	var tier_y := [0.0, height * 0.28, height * 0.58, height * 0.84, height]
	var rot_basis := Basis.from_euler(tilt)

	var verts: PackedVector3Array = sec.verts
	var norms: PackedVector3Array = sec.norms
	var uvs: PackedVector2Array = sec.uvs
	var uv2s: PackedVector2Array = sec.uv2s
	var cols: PackedColorArray = sec.cols
	var idxs: PackedInt32Array = sec.idxs
	var uv2 := Vector2(MAT_CRAG, EM_NONE)

	# Precompute perturbed rings so mountain crags have organic angular ridges & clefts
	var rings: Array[Array] = []
	var ang_offsets: Array[float] = []
	var rad_jags: Array[float] = []
	for s in sides:
		ang_offsets.append(rng.randf_range(-0.18, 0.18))
		rad_jags.append(rng.randf_range(0.76, 1.24))

	for t in range(tiers + 1):
		var ring: Array[Vector3] = []
		var r_cur: float = tier_r[t]
		var y_cur: float = tier_y[t]
		var twist := float(t) * 0.14
		for s in sides:
			var a := float(s) * TAU / float(sides) + ang_offsets[s] + twist
			var r_jag := r_cur * (rad_jags[s] * rng.randf_range(0.90, 1.12))
			var local_p := Vector3(cos(a) * r_jag, y_cur + rng.randf_range(-height * 0.025, height * 0.025), sin(a) * r_jag)
			ring.append(base + rot_basis * local_p)
		rings.append(ring)

	# Emit flat-faceted storm-carved basalt quads between consecutive rings (outward CW winding & outward normals!)
	for t in tiers:
		var r0: Array = rings[t]
		var r1: Array = rings[t + 1]
		var v0 := float(t) / float(tiers)
		var v1 := float(t + 1) / float(tiers)
		for s in sides:
			var sn := (s + 1) % sides
			var p00: Vector3 = r0[s]
			var p10: Vector3 = r0[sn]
			var p11: Vector3 = r1[sn]
			var p01: Vector3 = r1[s]
			var fn := (p01 - p00).cross(p10 - p00).normalized()
			if fn.length_squared() < 0.01:
				fn = Vector3.UP
			var u0 := float(s) / float(sides)
			var u1 := float(s + 1) / float(sides)
			var bi := verts.size()
			verts.append_array([p00, p10, p11, p01])
			norms.append_array([fn, fn, fn, fn])
			uvs.append_array([Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1), Vector2(u0, v1)])
			for _k in 4:
				uv2s.append(uv2)
				cols.append(col)
			idxs.append_array([bi, bi + 1, bi + 2, bi, bi + 2, bi + 3])

	# Jagged crown peak cap (outward CW winding & outward normals!)
	var apex := base + rot_basis * Vector3(rng.randf_range(-0.8, 0.8), height + 1.8, rng.randf_range(-0.8, 0.8))
	var top_ring: Array = rings[tiers]
	for s in sides:
		var sn := (s + 1) % sides
		var p0: Vector3 = top_ring[s]
		var p1: Vector3 = top_ring[sn]
		var fn := (apex - p0).cross(p1 - p0).normalized()
		if fn.length_squared() < 0.01:
			fn = Vector3.UP
		var bi := verts.size()
		verts.append_array([p0, p1, apex])
		norms.append_array([fn, fn, fn])
		uvs.append_array([Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(0.5, 1.0)])
		for _k in 3:
			uv2s.append(uv2)
			cols.append(col)
		idxs.append_array([bi, bi + 1, bi + 2])


static func _sec_crag_ledge(
	sec: Dictionary,
	center: Vector3,
	size: Vector3,
	rng: RandomNumberGenerator,
	col: Color
) -> void:
	# Stepped rocky highland shelf supporting grasses & foreground ruins
	_sec_box(sec, center, size, Vector3(0.0, rng.randf_range(-0.08, 0.08), 0.0), col, MAT_CRAG, EM_NONE)
	_sec_box(sec, center + Vector3(0.0, -size.y * 0.72, 0.0), size * Vector3(1.18, 1.1, 1.14), Vector3(0.0, rng.randf_range(-0.12, 0.12), 0.0), COL_CRAG_DARK, MAT_CRAG, EM_NONE)


static func _sec_gable_roof(
	sec: Dictionary,
	base_center: Vector3,
	width: float,
	depth: float,
	height: float,
	yaw: float,
	col: Color
) -> void:
	# Steep Gothic pitched slate roof prism (two outward-facing sloped roof faces + triangular gable ends)
	var b := Basis(Vector3.UP, yaw)
	var hw := width * 0.5
	var hd := depth * 0.5
	var fl := base_center + b * Vector3(-hw, 0.0, hd)
	var fr := base_center + b * Vector3(hw, 0.0, hd)
	var bl := base_center + b * Vector3(-hw, 0.0, -hd)
	var br := base_center + b * Vector3(hw, 0.0, -hd)
	var rf := base_center + b * Vector3(0.0, height, hd)
	var rb := base_center + b * Vector3(0.0, height, -hd)

	_sec_quad(sec, bl, fl, rf, rb, col, MAT_SLATE, EM_NONE)
	_sec_quad(sec, fr, br, rb, rf, col, MAT_SLATE, EM_NONE)
	_sec_tri(sec, fl, fr, rf, COL_STONE_MID, MAT_STONE, EM_NONE)
	_sec_tri(sec, br, bl, rb, COL_STONE_MID, MAT_STONE, EM_NONE)


static func _sec_thorn_branch(
	sec: Dictionary,
	points: Array[Vector3],
	r_start: float,
	r_end: float,
	sides: int,
	thorn_count: int,
	rng: RandomNumberGenerator,
	glow_tips: bool
) -> void:
	# Sweeps a twisted, gnarled 3D multi-sided briar branch along `points` and sprouts
	# curved colossal thorns along its length!
	if points.size() < 2:
		return

	var verts: PackedVector3Array = sec.verts
	var norms: PackedVector3Array = sec.norms
	var uvs: PackedVector2Array = sec.uvs
	var uv2s: PackedVector2Array = sec.uv2s
	var cols: PackedColorArray = sec.cols
	var idxs: PackedInt32Array = sec.idxs

	var rings: Array[Array] = []
	var ring_normals: Array[Array] = []
	var n_pts := points.size()

	for i in n_pts:
		var u := float(i) / float(n_pts - 1)
		var p := points[i]
		var tang: Vector3
		if i == 0:
			tang = (points[1] - points[0]).normalized()
		elif i == n_pts - 1:
			tang = (points[i] - points[i - 1]).normalized()
		else:
			tang = (points[i + 1] - points[i - 1]).normalized()
		if tang.length_squared() < 0.001:
			tang = Vector3.UP
		var ref := Vector3.RIGHT if absf(tang.dot(Vector3.UP)) > 0.92 else Vector3.UP
		var right := ref.cross(tang).normalized()
		var up := tang.cross(right).normalized()

		var rad := lerpf(r_start, r_end, u)
		var twist := u * 3.8
		var ring: Array[Vector3] = []
		var rns: Array[Vector3] = []
		for s in sides:
			var a := float(s) * TAU / float(sides) + twist
			# Organic fluted bark cross-section
			var flute := 1.0 + 0.16 * sin(a * 3.0)
			var nrm := (right * cos(a) + up * sin(a)).normalized()
			ring.append(p + nrm * (rad * flute))
			rns.append(nrm)
		rings.append(ring)
		ring_normals.append(rns)

	for i in range(n_pts - 1):
		var u0 := float(i) / float(n_pts - 1)
		var u1 := float(i + 1) / float(n_pts - 1)
		var is_tip := glow_tips and (u1 > 0.72 or u0 < 0.12)
		var uv2 := Vector2(MAT_THORN, EM_CROWN_VEIN if is_tip else EM_NONE)
		var col0 := COL_THORN_DARK.lerp(COL_THORN_TIP, u0)
		var col1 := COL_THORN_DARK.lerp(COL_THORN_TIP, u1)
		col0.a = 0.85 if is_tip else 0.0
		col1.a = 1.0 if is_tip else 0.0

		var r0: Array = rings[i]
		var r1: Array = rings[i + 1]
		var n0: Array = ring_normals[i]
		var n1: Array = ring_normals[i + 1]

		for s in sides:
			var sn := (s + 1) % sides
			var bi := verts.size()
			verts.append_array([r0[s], r0[sn], r1[sn], r1[s]])
			norms.append_array([n0[s], n0[sn], n1[sn], n1[s]])
			uvs.append_array([
				Vector2(float(s) / float(sides), u0),
				Vector2(float(s + 1) / float(sides), u0),
				Vector2(float(s + 1) / float(sides), u1),
				Vector2(float(s) / float(sides), u1),
			])
			for _k in 4:
				uv2s.append(uv2)
			cols.append_array([col0, col0, col1, col1])
			idxs.append_array([bi, bi + 2, bi + 1, bi, bi + 3, bi + 2])

	# Sprout dramatic curved 3D serrated thorns along the branch!
	for t_idx in thorn_count:
		var u := (float(t_idx) + 0.5) / float(max(1, thorn_count))
		var f_idx := u * float(n_pts - 1)
		var i0 := clampi(int(floor(f_idx)), 0, n_pts - 2)
		var frac := f_idx - float(i0)
		var base_p := points[i0].lerp(points[i0 + 1], frac)
		var tang := (points[i0 + 1] - points[i0]).normalized()
		if tang.length_squared() < 0.001:
			tang = Vector3.UP
		var ref := Vector3.RIGHT if absf(tang.dot(Vector3.UP)) > 0.92 else Vector3.UP
		var right := ref.cross(tang).normalized()
		var up := tang.cross(right).normalized()

		var ang := float(t_idx) * 2.39996 + rng.randf_range(-0.3, 0.3)
		var out_dir := (right * cos(ang) + up * sin(ang) + tang * 0.42).normalized()
		var local_r := lerpf(r_start, r_end, u)
		var thorn_len := local_r * rng.randf_range(2.6, 4.4)
		var thorn_rad := local_r * rng.randf_range(0.42, 0.65)
		var mid_p := base_p + out_dir * (thorn_len * 0.52)
		var tip_p := base_p + (out_dir + tang * 0.38).normalized() * thorn_len
		var em_m := EM_CROWN_VEIN if glow_tips else EM_NONE
		var tcol := Color(COL_THORN_TIP.r, COL_THORN_TIP.g, COL_THORN_TIP.b, 0.9 if glow_tips else 0.0)
		_sec_tapered_seg(sec, base_p, mid_p, thorn_rad, thorn_rad * 0.48, 5, tcol, MAT_THORN, em_m)
		_sec_tapered_seg(sec, mid_p, tip_p, thorn_rad * 0.48, 0.04, 5, tcol, MAT_THORN, em_m)


static func _sec_tapered_seg(
	sec: Dictionary,
	p0: Vector3,
	p1: Vector3,
	r0: float,
	r1: float,
	segs: int,
	col: Color,
	mat_id: float,
	em_id: float
) -> void:
	var diff := p1 - p0
	var length := diff.length()
	if length < 0.01:
		return
	var up := diff / length
	var ref := Vector3.FORWARD if absf(up.dot(Vector3.UP)) > 0.92 else Vector3.UP
	var right := ref.cross(up).normalized()
	var fwd := up.cross(right).normalized()
	var b := Basis(right, up, fwd)
	_sec_prism(sec, (p0 + p1) * 0.5, r0, r1, length, segs, b.get_euler(), col, mat_id, em_id)


static func _sec_chain(
	sec: Dictionary,
	top_anchor: Vector3,
	length: float,
	radius: float,
	links: int
) -> void:
	# Dangling forged iron chain with COLOR.a ramping 0 -> 1 down the chain for wind sway!
	var step_h := length / float(max(1, links))
	for i in links:
		var u := (float(i) + 0.5) / float(links)
		var pos := top_anchor - Vector3(0.0, u * length, 0.0)
		var c := Color(COL_IRON.r, COL_IRON.g, COL_IRON.b, clampf(u * u, 0.04, 1.0))
		var rot := Vector3(0.0, float(i % 2) * PI * 0.5, 0.0)
		_sec_box(sec, pos, Vector3(radius * 2.2, step_h * 1.15, radius * 1.1), rot, c, MAT_IRON, EM_NONE)


static func _sec_banner(
	sec: Dictionary,
	top_center: Vector3,
	width: float,
	height: float,
	side: float,
	col: Color
) -> void:
	# Multi-strip two-sided wind-whipped heraldic banner (COLOR.a ramps 0 at crossbar -> 1 at tattered tip)
	var rows := 6
	var sh := height / float(rows)
	var hw := width * 0.5
	# Iron crossbar
	_sec_box(sec, top_center, Vector3(0.18, 0.18, width + 0.5), Vector3.ZERO, COL_IRON, MAT_IRON, EM_NONE)
	for r in rows:
		var u0 := float(r) / float(rows)
		var u1 := float(r + 1) / float(rows)
		var w0 := hw * (1.0 - u0 * 0.25)
		var w1 := hw * (1.0 - u1 * 0.42)
		var y0 := top_center.y - u0 * height
		var y1 := top_center.y - u1 * height
		var x_off := -side * 0.12
		var c0 := Color(col.r, col.g, col.b, clampf(u0 * u0, 0.0, 1.0))
		var c1 := Color(col.r, col.g, col.b, clampf(u1 * u1, 0.0, 1.0))

		var a := Vector3(top_center.x + x_off, y0, top_center.z - w0)
		var b := Vector3(top_center.x + x_off, y0, top_center.z + w0)
		var c := Vector3(top_center.x + x_off, y1, top_center.z + w1)
		var d := Vector3(top_center.x + x_off, y1, top_center.z - w1)
		_sec_quad_grad(sec, a, b, c, d, c0, c1, MAT_BANNER, EM_NONE)
		_sec_quad_grad(sec, b, a, d, c, c0, c1, MAT_BANNER, EM_NONE)


static func _sec_brazier(
	sec: Dictionary,
	atmos_sec: Dictionary,
	pos: Vector3,
	scale_f: float
) -> void:
	# Forged iron pedestal bowl + glowing coal/flame core + atmospheric radial glow halo
	_sec_prism(sec, pos + Vector3(0.0, 0.65 * scale_f, 0.0), 0.42 * scale_f, 0.72 * scale_f, 1.3 * scale_f, 6, Vector3.ZERO, COL_IRON, MAT_IRON, EM_NONE)
	_sec_prism(sec, pos + Vector3(0.0, 1.42 * scale_f, 0.0), 0.85 * scale_f, 0.62 * scale_f, 0.55 * scale_f, 6, Vector3.ZERO, COL_IRON, MAT_IRON, EM_NONE)
	_sec_prism(sec, pos + Vector3(0.0, 1.72 * scale_f, 0.0), 0.56 * scale_f, 0.18 * scale_f, 0.78 * scale_f, 6, Vector3.ZERO, COL_BRAZIER, MAT_IRON, EM_BRAZIER)
	var face := (Vector3(0.0, 1.65, 36.0) - pos).normalized()
	_sec_billboard_quad(atmos_sec, pos + Vector3(0.0, 1.9 * scale_f, 0.0), Vector2(5.4, 5.4) * scale_f, face, Color(1.00, 0.50, 0.16, 0.90))


# ---------------------------------------------------------------------------
# Cached MultiMesh Primitives (Unit Quad + Rich 5-Blade Highland Grass Tuft)
# ---------------------------------------------------------------------------

static func _ensure_cached_meshes() -> void:
	if _unit_quad != null and _grass_tuft_mesh != null:
		return

	_unit_quad = QuadMesh.new()
	_unit_quad.size = Vector2(1.0, 1.0)

	# Build a lush 5-blade crossed highland grass & briar sedge tuft mesh (3 vertical segments per blade
	# so the vertex shader curves each blade smoothly in the mountain wind!)
	var sec := _new_sec()
	var blade_specs := [
		[0.0, 0.0, 0.0, 0.24, 1.15, 0.14],
		[0.14, 0.08, 1.18, 0.22, 1.02, 0.18],
		[-0.15, 0.09, 2.34, 0.21, 0.96, 0.16],
		[0.08, -0.14, 3.68, 0.20, 0.88, 0.20],
		[-0.11, -0.12, 4.92, 0.23, 1.08, 0.15],
	]
	for sp: Array in blade_specs:
		_add_grass_blade(sec, Vector3(sp[0], 0.0, sp[1]), float(sp[2]), float(sp[3]), float(sp[4]), float(sp[5]))
	_grass_tuft_mesh = _build_mesh_from_sec(sec)


static func _add_grass_blade(
	sec: Dictionary,
	offset: Vector3,
	yaw: float,
	width: float,
	height: float,
	arch: float
) -> void:
	var verts: PackedVector3Array = sec.verts
	var norms: PackedVector3Array = sec.norms
	var uvs: PackedVector2Array = sec.uvs
	var uv2s: PackedVector2Array = sec.uv2s
	var cols: PackedColorArray = sec.cols
	var idxs: PackedInt32Array = sec.idxs

	var b := Basis(Vector3.UP, yaw)
	var nrm := (b * Vector3.BACK).normalized()
	var segs := 3
	var bi := verts.size()
	for i in range(segs + 1):
		var v := float(i) / float(segs)
		var hw := width * 0.5 * (1.0 - v * 0.72)
		var y := v * height
		var z_arch := v * v * arch
		var p_l := offset + b * Vector3(-hw, y, z_arch)
		var p_r := offset + b * Vector3(hw, y, z_arch)
		var shade := lerpf(0.68, 1.05, v)
		var col := Color(shade, shade, shade, 1.0)
		verts.append(p_l)
		verts.append(p_r)
		norms.append(nrm)
		norms.append(nrm)
		uvs.append(Vector2(0.0, v))
		uvs.append(Vector2(1.0, v))
		uv2s.append(Vector2.ZERO)
		uv2s.append(Vector2.ZERO)
		cols.append(col)
		cols.append(col)

	for i in segs:
		var a := bi + i * 2
		idxs.append_array([a, a + 1, a + 3, a, a + 3, a + 2])


# ---------------------------------------------------------------------------
# Low-Level Batched ArrayMesh Sector Builders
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


static func _sec_tri(
	sec: Dictionary,
	p0: Vector3,
	p1: Vector3,
	p2: Vector3,
	col: Color,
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
	verts.append_array([p0, p1, p2])
	norms.append_array([n, n, n])
	uvs.append_array([Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(0.5, 1.0)])
	for _k in 3:
		uv2s.append(uv2)
		cols.append(col)
	idxs.append_array([bi, bi + 2, bi + 1])


static func _sec_quad(
	sec: Dictionary,
	p0: Vector3,
	p1: Vector3,
	p2: Vector3,
	p3: Vector3,
	col: Color,
	mat_id: float,
	em_id: float
) -> void:
	_sec_quad_grad(sec, p0, p1, p2, p3, col, col, mat_id, em_id)


static func _sec_quad_grad(
	sec: Dictionary,
	p0: Vector3,
	p1: Vector3,
	p2: Vector3,
	p3: Vector3,
	col_top: Color,
	col_bot: Color,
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
	uvs.append_array([Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0)])
	for _k in 4:
		uv2s.append(uv2)
	cols.append_array([col_top, col_top, col_bot, col_bot])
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


static func _sec_strut(
	sec: Dictionary,
	p0: Vector3,
	p1: Vector3,
	thickness: float,
	col: Color,
	mat_id: float,
	em_id: float
) -> void:
	var diff := p1 - p0
	var length := diff.length()
	if length < 0.001:
		return
	var mid := (p0 + p1) * 0.5
	var up := diff / length
	var ref := Vector3.FORWARD if absf(up.dot(Vector3.UP)) > 0.94 else Vector3.UP
	var right := ref.cross(up).normalized()
	var fwd := up.cross(right).normalized()
	var basis := Basis(right, up, fwd)
	_sec_box(sec, mid, Vector3(thickness, length, thickness), basis.get_euler(), col, mat_id, em_id)


static func _sec_beam_cone(
	sec: Dictionary,
	origin: Vector3,
	dir: Vector3,
	r0: float,
	r1: float,
	length: float,
	segs: int,
	col: Color
) -> void:
	var d := dir.normalized()
	var ref := Vector3.RIGHT if absf(d.dot(Vector3.UP)) > 0.92 else Vector3.UP
	var right := ref.cross(d).normalized()
	var up := d.cross(right).normalized()

	var verts: PackedVector3Array = sec.verts
	var norms: PackedVector3Array = sec.norms
	var uvs: PackedVector2Array = sec.uvs
	var uv2s: PackedVector2Array = sec.uv2s
	var cols: PackedColorArray = sec.cols
	var idxs: PackedInt32Array = sec.idxs
	var bi := verts.size()

	for i in range(segs + 1):
		var u := float(i) / float(segs)
		var a := u * TAU
		var radial := right * cos(a) + up * sin(a)
		verts.append(origin + radial * r0)
		norms.append(radial)
		uvs.append(Vector2(u, 0.0))
		uv2s.append(Vector2.ZERO)
		cols.append(col)

		verts.append(origin + d * length + radial * r1)
		norms.append(radial)
		uvs.append(Vector2(u, 1.0))
		uv2s.append(Vector2.ZERO)
		cols.append(col)

	for i in segs:
		var a := bi + i * 2
		idxs.append_array([a, a + 1, a + 2, a + 2, a + 1, a + 3])


static func _smoothstep(e0: float, e1: float, x: float) -> float:
	if is_equal_approx(e0, e1):
		return 1.0 if x >= e1 else 0.0
	var t := clampf((x - e0) / (e1 - e0), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)
