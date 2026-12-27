extends RefCounted

## Chapter XI, The Drowned Cathedral: Jaw-dropping underwater sunken Gothic city vista.
##
## Features:
##   - Monumental Great Drowned Cathedral anchoring the northern vista (z = -70..-108) with
##     triple pointed portals, 15m illuminated golden stained-glass Rose Window, twin 78m
##     openwork belfry spires, 88m crossing fleche, and 6 pairs of arched flying buttresses.
##   - Dense near-field drowned Gothic city quarters right outside the glass:
##       * South tunnel sides (abs(x) > 6, z > 20): sunken canal streets, leaning gabled
##         townhouses, golden lancet windows, ruined bridge piers & glowing street lamps.
##       * NW & NE corner pockets (abs(x) > 19, abs(z) > 19): drowned monastery cloisters,
##         sunken bell-towers, ruined chapels, terraced roofs & glowing golden lanterns.
##       * Outer 360-degree metropolis (abs(x) > 62, z < -66, z > 60) within 180m far plane.
##       * Overhead (y > 22): monumental broken Gothic vaulted arches, sagging anchor chains
##         & sunlit dappled ocean surface canopy.
##   - Enormous (~34m) intricately articulated abyssal whale-like Leviathan (sculpted cranium,
##     baleen throat, articulated jaw, glowing abyssal eyes, 8 spine segments with dorsal keel
##     plates, wide scalloped flapping pectoral wings & crescent tail fluke) gliding visibly
##     right across the close glass tunnel overhead and down both tunnel-side canyons.
##   - Batched GPU-animated sea flora (giant kelp ribbons, sea fan corals, glowing anemones),
##     14 shimmering swimming fish shoals (~340 fish), volumetric descending underwater light
##     shafts, and dry-interior-excluded marine snow, micro-bubbles & golden cathedral motes.
##   - Ending reaction on st.get("cathedral_done", false): ascending golden awakening wave
##     relights the sunken city, shifts shafts to sunlit aquamarine-gold, and awakens the
##     Leviathan's bioluminescent markings.
##
## Contract:
##   - Strictly non-colliding scenery: zero colliders, zero Light3D, zero WorldEnvironment edits.
##   - Zero gameplay or save-state writes.
##   - Keeps central north nave (x +-17, z -65..-17), east/west wings (abs(x) 17..61, z +-17),
##     hub (x,z +-14..19), and south glass tunnel / diving bell (x +-6, z 14..59) strictly clear
##     below y = 22.
##   - Public API:
##       static func build(game, root: Node3D, st: Dictionary) -> void
##       static func step(game, st: Dictionary, delta: float) -> void

const VISTA_SHADER := preload("res://shaders/cathedral_vista.gdshader")
const WHALE_SHADER := preload("res://shaders/cathedral_whale.gdshader")
const FLORA_SHADER := preload("res://shaders/cathedral_flora.gdshader")
const FISH_SHADER := preload("res://shaders/cathedral_fish.gdshader")
const SHAFTS_SHADER := preload("res://shaders/cathedral_shafts.gdshader")
const MOTES_SHADER := preload("res://shaders/cathedral_motes.gdshader")
const META := "cathedral_vista"

# Material archetypes encoded in UV2.x / INSTANCE_CUSTOM.x for cathedral_vista.gdshader
const MAT_STONE := 0.00
const MAT_SLATE := 0.25
const MAT_BRONZE := 0.50
const MAT_SILT := 0.75
const MAT_CHAIN := 1.00

# Emissive modes encoded in UV2.y / INSTANCE_CUSTOM.y for cathedral_vista.gdshader
const EM_NONE := 0.00
const EM_WINDOWS := 0.25
const EM_ROSE := 0.50
const EM_LANTERN := 0.75
const EM_BIO := 0.95

# Hero anchors
const CATHEDRAL_Z := -87.2
const OVERHEAD_MIN_Y := 23.2

# Whale spline waypoints (closed Catmull-Rom circuit).
# Carefully routed so at t = 0..14s the Leviathan crosses directly in front of the descending
# diving bell (0,15,45) and overhead above the glass tunnel (z = 25, y = 27.5), then glides
# right outside the east glass tunnel (x = +17, y = 12, z = 36), climbs over the east wing,
# passes through NE cloisters, crosses the north nave in silhouette against the Great Rose
# Window, sweeps through NW cloisters, climbs over west wing, and glides past west tunnel glass!
const WHALE_WAYPOINTS: Array[Vector3] = [
	Vector3(-28.0, 28.0, 28.0),  # 0: entering SW hero overhead approach
	Vector3(-10.0, 27.5, 25.0),  # 1: entering north hero sightline from diving bell
	Vector3(11.0, 27.2, 25.5),   # 2: gliding right across glass tunnel overhead
	Vector3(30.0, 24.5, 31.0),   # 3: banking gracefully into SE abyssal canal
	Vector3(28.0, 13.5, 48.0),   # 4: sweeping wide around SE corner
	Vector3(17.5, 12.2, 36.5),   # 5: close eye-level pass right outside East tunnel glass!
	Vector3(28.0, 30.0, 23.0),   # 6: climbing cleanly overhead before East wing
	Vector3(38.0, 34.0, 0.0),    # 7: gliding high above East wing glass
	Vector3(38.0, 22.8, -38.0),  # 8: sweeping through NE drowned cloister canyon
	Vector3(29.0, 30.5, -60.0),  # 9: ascending toward the Great Drowned Cathedral
	Vector3(0.0, 34.5, -56.0),   # 10: majestic silhouette across North Nave & Rose Window!
	Vector3(-29.0, 30.5, -56.0), # 11: curving into NW cathedral canyon
	Vector3(-38.0, 22.8, -38.0), # 12: sweeping through NW drowned cloister canyon
	Vector3(-38.0, 34.0, 0.0),   # 13: gliding high above West wing glass
	Vector3(-28.0, 30.0, 23.0),  # 14: descending cleanly into SW canal past West wing
	Vector3(-17.5, 12.2, 36.5),  # 15: close eye-level pass right outside West tunnel glass!
	Vector3(-28.0, 14.5, 48.0),  # 16: sweeping wide around SW corner to climb back to P0
]
const WHALE_LOOP_SECONDS := 78.0


# --- Static Procedural Asset Cache ------------------------------------------

static var _unit_quad: QuadMesh
static var _flora_mesh: ArrayMesh
static var _fish_mesh: ArrayMesh
static var _whale_spline: Dictionary = {}


# --- Public API -------------------------------------------------------------

static func build(game, root: Node3D, st: Dictionary) -> void:
	if not is_instance_valid(root):
		return
	_ensure_cached_assets()

	var container := Node3D.new()
	container.name = "cathedral_vista"
	root.add_child(container)

	var rng := RandomNumberGenerator.new()
	rng.seed = 110742

	var arch_mat := ShaderMaterial.new()
	arch_mat.shader = VISTA_SHADER
	arch_mat.set_shader_parameter("u_use_instance_custom", false)

	var whale_body_mat := ShaderMaterial.new()
	whale_body_mat.shader = WHALE_SHADER
	whale_body_mat.set_shader_parameter("u_use_spine", true)

	var whale_part_mat := ShaderMaterial.new()
	whale_part_mat.shader = WHALE_SHADER
	whale_part_mat.set_shader_parameter("u_use_spine", false)

	var flora_mat := ShaderMaterial.new()
	flora_mat.shader = FLORA_SHADER

	var fish_mat := ShaderMaterial.new()
	fish_mat.shader = FISH_SHADER

	var shafts_mat := ShaderMaterial.new()
	shafts_mat.shader = SHAFTS_SHADER

	var motes_mat := ShaderMaterial.new()
	motes_mat.shader = MOTES_SHADER

	# 9 spatially disjoint static sectors so EVERY sector AABB stays strictly outside playable interior!
	var sectors := {
		"sw_corner": _new_sector(),
		"se_corner": _new_sector(),
		"nw_corner": _new_sector(),
		"ne_corner": _new_sector(),
		"north_outer": _new_sector(),
		"south_outer": _new_sector(),
		"west_outer": _new_sector(),
		"east_outer": _new_sector(),
		"overhead": _new_sector(),
	}

	# 1. Per-sector drowned seabed shelves, sunken canal embankments & abyssal trenches.
	_build_seabed_sectors(sectors, rng)

	# 2. THE GREAT DROWNED CATHEDRAL — North Hero Centerpiece (z = -70..-108, y = -26..+88).
	_build_great_cathedral(sectors.north_outer)

	# 3. Near empty corner quarters (close-up drowned Gothic houses, spires, arches & golden lamps):
	#    - SW & SE south tunnel sides (abs(x) > 6, z > 20)
	#    - NW & NE monastery cloister pockets (abs(x) > 19, abs(z) > 19)
	_build_south_tunnel_quarters(sectors.sw_corner, sectors.se_corner, rng)
	_build_north_corner_quarters(sectors.nw_corner, sectors.ne_corner, rng)

	# 4. Outer 360-degree sunken Gothic metropolis (north amphitheater, east/west canyons, south harbor).
	_build_outer_city_rings(sectors.north_outer, sectors.west_outer, sectors.east_outer, sectors.south_outer, rng)

	# 5. Overhead broken Gothic vaulted arches, flying spans & swaying anchor chains (strictly y >= 23.2).
	_build_overhead_arches(sectors.overhead, rng)

	# Commit batched sector architecture (9 draw calls for the entire sunken Gothic city!).
	for sname: String in sectors.keys():
		_commit_sector(container, sname, sectors[sname], arch_mat)

	# 6. Batched GPU-animated sea flora (giant kelp forests, sea fans & glowing abyssal anemones).
	_build_sea_flora(container, flora_mat, rng)

	# 7. Batched GPU-animated swimming fish shoals (~340 fish across 14 distinct shoals).
	_build_fish_shoals(container, fish_mat, rng)

	# 8. Volumetric descending underwater light shafts & sunlit dappled ocean surface canopy.
	_build_light_shafts_and_canopy(container, shafts_mat)

	# 9. Batched dry-interior-excluded marine snow, rising micro-bubbles & golden cathedral motes.
	_build_underwater_motes(container, motes_mat, rng)

	# 10. Enormous seamlessly articulated abyssal whale-like Leviathan!
	var whale_rig := _build_whale_rig(container, whale_body_mat, whale_part_mat)

	var init_done := bool(st.get("cathedral_done", false)) if st != null else false
	var init_val := 1.0 if init_done else 0.0

	var runtime := {
		"container": container,
		"arch_mat": arch_mat,
		"whale_body_mat": whale_body_mat,
		"whale_part_mat": whale_part_mat,
		"flora_mat": flora_mat,
		"fish_mat": fish_mat,
		"shafts_mat": shafts_mat,
		"motes_mat": motes_mat,
		"whale_rig": whale_rig,
		"time": 0.0,
		"done": init_val,
		"done_wave": init_val,
		"prev_done": init_done,
	}

	root.set_meta(META, runtime)
	if game != null and game is Object:
		var lr = game.get("level_root")
		if lr is Node3D and is_instance_valid(lr) and lr != root:
			lr.set_meta(META, runtime)

	_apply_runtime(runtime)


static func step(game, st: Dictionary, delta: float) -> void:
	var runtime := _resolve_runtime(game)
	if runtime.is_empty():
		return
	var container: Node3D = runtime.get("container")
	if not is_instance_valid(container):
		return

	var dt := clampf(delta, 0.0, 0.1)
	var done_now := bool(st.get("cathedral_done", false)) if st != null else false
	var prev_done := bool(runtime.get("prev_done", false))
	if done_now and not prev_done:
		runtime.done_wave = 0.0
	runtime.prev_done = done_now

	var target_done := 1.0 if done_now else 0.0
	var rate := 0.58 if target_done > float(runtime.done) else 0.95
	runtime.done = move_toward(float(runtime.done), target_done, dt * rate)
	if target_done > 0.5:
		runtime.done_wave = minf(1.0, float(runtime.done_wave) + dt * 0.36)
	else:
		runtime.done_wave = move_toward(float(runtime.done_wave), 0.0, dt * 0.75)

	runtime.time = float(runtime.time) + dt
	_apply_runtime(runtime)


static func _apply_runtime(runtime: Dictionary) -> void:
	var t: float = float(runtime.time)
	var done_eased: float = _smoothstep(0.0, 1.0, float(runtime.done))
	var wave_eased: float = _smoothstep(0.0, 1.0, float(runtime.done_wave))

	var arch_mat: ShaderMaterial = runtime.arch_mat
	arch_mat.set_shader_parameter("u_time", t)
	arch_mat.set_shader_parameter("u_done", done_eased)
	arch_mat.set_shader_parameter("u_done_wave", wave_eased)

	for wkey: String in ["whale_body_mat", "whale_part_mat"]:
		var wmat: ShaderMaterial = runtime[wkey]
		wmat.set_shader_parameter("u_time", t)
		wmat.set_shader_parameter("u_done", done_eased)
		wmat.set_shader_parameter("u_swim_phase", (t + float(runtime.get("whale_swim", 0.0))) * 1.35)

	for key: String in ["flora_mat", "fish_mat", "shafts_mat", "motes_mat"]:
		var mat: ShaderMaterial = runtime[key]
		mat.set_shader_parameter("u_time", t)
		mat.set_shader_parameter("u_done", done_eased)

	_animate_whale(runtime.whale_rig, runtime.whale_body_mat, t + float(runtime.get("whale_time", 0.0)), t + float(runtime.get("whale_swim", 0.0)), done_eased)


# --- Asset Caching & Spatial Safety Helpers ---------------------------------

static func _ensure_cached_assets() -> void:
	if _unit_quad == null:
		_unit_quad = QuadMesh.new()
		_unit_quad.size = Vector2(1.0, 1.0)
	if _flora_mesh == null:
		_flora_mesh = _build_flora_ribbon_mesh()
	if _fish_mesh == null:
		_fish_mesh = _build_fish_mesh()
	if _whale_spline.is_empty():
		_whale_spline = _precompute_whale_spline()


static func _new_sector() -> Dictionary:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return {"st": st, "has_geo": false}


static func _commit_sector(parent: Node3D, sname: String, sec: Dictionary, arch_mat: Material) -> void:
	if not bool(sec.has_geo):
		return
	var st: SurfaceTool = sec.st
	st.generate_normals()
	var mesh := st.commit()
	var mi := MeshInstance3D.new()
	mi.name = "sector_%s_arch" % sname
	mi.mesh = mesh
	mi.material_override = arch_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


static func _is_point_forbidden(p: Vector3, pad: float = 0.0) -> bool:
	if p.y >= 22.4 - pad:
		return false
	var ax := absf(p.x)
	var az := absf(p.z)
	# South glass tunnel + diving bell corridor (x +-6, z 14..59)
	if ax <= 6.4 + pad and p.z >= 14.0 - pad and p.z <= 59.5 + pad:
		return true
	# Central Hub margin (x,z +-19)
	if ax <= 19.2 + pad and az <= 19.5 + pad:
		return true
	# Central North Nave (x +-17, z -65..-17)
	if ax <= 17.5 + pad and p.z >= -66.0 - pad and p.z <= -17.0 + pad:
		return true
	# East & West Wings (abs(x) 17..61, z +-17)
	if ax <= 62.0 + pad and az <= 17.5 + pad:
		return true
	return false


static func _whale_clearance_ok(pos: Vector3, obj_radius: float, min_y: float = -30.0, max_y: float = 60.0) -> bool:
	var pts: PackedVector3Array = _whale_spline.points
	var min_clear := obj_radius + 6.4
	var min_clear_sq := min_clear * min_clear
	for i in range(0, pts.size(), 2):
		var wp: Vector3 = pts[i]
		if wp.y + 5.5 < min_y or wp.y - 5.5 > max_y:
			continue
		var dx := wp.x - pos.x
		var dz := wp.z - pos.z
		if dx * dx + dz * dz < min_clear_sq:
			return false
	return true


# --- 1. Per-Sector Drowned Seabed Terraces & Canal Embankments --------------

static func _build_seabed_sectors(sectors: Dictionary, rng: RandomNumberGenerator) -> void:
	var silt_dark := Color(0.75, 0.85, 0.90, 0.25)
	var silt_mid := Color(0.86, 0.94, 0.96, 0.35)
	var stone_wall := Color(0.82, 0.90, 0.92, 0.30)

	# SW & SE close tunnel-side sunken canal floors & stepped stone quay embankments.
	for side: int in [-1, 1]:
		var sgn := float(side)
		var sec: Dictionary = sectors.sw_corner if side < 0 else sectors.se_corner
		# Main canal seabed floor strictly inside abs(x) in [7.4, 60.6], z in [20.8, 58.8]
		_sec_box(sec, Vector3(sgn * 34.0, -16.5, 39.8), Vector3(53.0, 2.6, 38.0), Vector3.ZERO, silt_dark, MAT_SILT, EM_NONE)
		# Stepped sunken cobblestone street terrace rising toward outer houses
		_sec_box(sec, Vector3(sgn * 43.0, -12.8, 39.8), Vector3(34.0, 4.8, 36.8), Vector3.ZERO, silt_mid, MAT_SILT, EM_NONE)
		# Low drowned canal quay wall & ruined parapet right beside the south glass tunnel (below whale swimway!)
		_sec_box(sec, Vector3(sgn * 9.8, -9.2, 39.0), Vector3(4.6, 12.2, 34.0), Vector3.ZERO, stone_wall, MAT_STONE, EM_NONE)
		_sec_box(sec, Vector3(sgn * 8.0, -2.6, 39.0), Vector3(0.95, 1.3, 33.4), Vector3.ZERO, stone_wall, MAT_STONE, EM_NONE)
		# Weathered stone canal steps & bollards along the tunnel quay.
		for zi in range(23, 55, 6):
			var zf := float(zi)
			_sec_box(sec, Vector3(sgn * 8.1, -1.6, zf), Vector3(1.05, 1.2, 1.05), Vector3.ZERO, stone_wall, MAT_STONE, EM_NONE)
			# Sunken wrought-iron street lantern post standing right outside the glass tunnel!
			if zi <= 47:
				_sec_street_lamp(sec, Vector3(sgn * 9.6, -3.1, zf + 1.8), 6.2 + rng.randf_range(-0.4, 0.7), -sgn)

	# NW & NE near corner sunken cloister floors & terraced stone courtyards.
	for side: int in [-1, 1]:
		var sgn := float(side)
		var sec: Dictionary = sectors.nw_corner if side < 0 else sectors.ne_corner
		# Strictly inside abs(x) in [20.4, 60.6], z in [-64.6, -20.6]
		_sec_box(sec, Vector3(sgn * 40.5, -17.0, -42.6), Vector3(40.0, 2.8, 44.0), Vector3.ZERO, silt_dark, MAT_SILT, EM_NONE)
		_sec_box(sec, Vector3(sgn * 47.0, -13.2, -44.0), Vector3(26.0, 4.8, 40.0), Vector3.ZERO, silt_mid, MAT_SILT, EM_NONE)
		# Ruined cloister balustrade ledges facing the hub & north nave
		_sec_box(sec, Vector3(sgn * 22.8, -9.5, -42.5), Vector3(4.2, 12.6, 40.0), Vector3.ZERO, stone_wall, MAT_STONE, EM_NONE)
		for zi in range(-58, -22, 9):
			_sec_street_lamp(sec, Vector3(sgn * 22.4, -3.2, float(zi)), 6.6, -sgn)

	# Outer 4 compass seabed shelves (strictly outside x +-62, z -66..60).
	_sec_box(sectors.north_outer, Vector3(0.0, -21.0, -104.0), Vector3(236.0, 3.0, 72.0), Vector3.ZERO, silt_dark, MAT_SILT, EM_NONE)
	_sec_box(sectors.north_outer, Vector3(0.0, -16.5, -118.0), Vector3(220.0, 6.0, 44.0), Vector3.ZERO, silt_mid, MAT_SILT, EM_NONE)
	_sec_box(sectors.south_outer, Vector3(0.0, -19.5, 86.0), Vector3(216.0, 3.0, 48.0), Vector3.ZERO, silt_dark, MAT_SILT, EM_NONE)
	_sec_box(sectors.west_outer, Vector3(-92.0, -19.5, -3.0), Vector3(56.0, 3.0, 125.0), Vector3.ZERO, silt_dark, MAT_SILT, EM_NONE)
	_sec_box(sectors.east_outer, Vector3(92.0, -19.5, -3.0), Vector3(56.0, 3.0, 125.0), Vector3.ZERO, silt_dark, MAT_SILT, EM_NONE)


# --- 2. The Great Drowned Cathedral (North Hero Centerpiece) ----------------

static func _build_great_cathedral(sec: Dictionary) -> void:
	# Centered at (0, 0, -87.2), front facade at z = -74.0 (strictly z < -66 including all steps).
	# Total height y = -22..+88 (twin spires +78m, central crossing fleche +88m).
	var cz := CATHEDRAL_Z
	var fz := -74.0
	var stone := Color(0.90, 0.96, 0.98, 0.15)
	var stone_dark := Color(0.72, 0.80, 0.84, 0.20)
	var slate := Color(0.84, 0.92, 0.98, 0.18)
	var bronze := Color(0.95, 0.92, 0.84, 0.22)
	var gold_lit := Color(1.0, 0.98, 0.90, 0.10)

	# 1. Cyclopean stepped abyssal plinth & sunken grand forecourt staircase.
	_sec_box(sec, Vector3(0.0, -10.0, cz), Vector3(56.0, 24.0, 40.0), Vector3.ZERO, stone_dark, MAT_STONE, EM_NONE)
	_sec_box(sec, Vector3(0.0, 0.8, fz + 2.2), Vector3(36.0, 3.2, 4.4), Vector3.ZERO, stone, MAT_STONE, EM_NONE)
	for step_i in 5:
		var sy := -1.8 - float(step_i) * 1.15
		var sz := fz + 3.2 + float(step_i) * 0.72
		_sec_box(sec, Vector3(0.0, sy, sz), Vector3(24.0 + float(step_i) * 2.2, 1.1, 1.4), Vector3.ZERO, stone, MAT_STONE, EM_NONE)
	# Twin forecourt guardian lantern piers framing the grand steps.
	for sx: float in [-13.5, 13.5]:
		_sec_box(sec, Vector3(sx, 2.5, fz + 2.6), Vector3(2.4, 9.0, 2.4), Vector3.ZERO, stone, MAT_STONE, EM_NONE)
		_sec_cyl(sec, Vector3(sx, 8.2, fz + 2.6), 1.0, 0.12, 2.6, 6, Vector3.ZERO, bronze, MAT_BRONZE, EM_NONE)
		_sec_box(sec, Vector3(sx, 7.2, fz + 2.6), Vector3(1.1, 1.4, 1.1), Vector3.ZERO, gold_lit, MAT_BRONZE, EM_LANTERN)

	# 2. West-front Cathedral Facade Wall & Triple Recessed Pointed Portals.
	_sec_box(sec, Vector3(0.0, 22.0, fz - 2.4), Vector3(38.0, 42.0, 5.2), Vector3.ZERO, stone, MAT_STONE, EM_NONE)
	# True pointed-arch stained-glass recesses behind the triple Gothic portals (zero rectangular overhang!).
	_sec_pointed_arch_fill(sec, Vector3(-4.2, 3.0, fz + 0.25), Vector3(4.2, 3.0, fz + 0.25), 15.4, gold_lit, MAT_BRONZE, EM_ROSE)
	# Delicate central portal stone mullions & transom bars
	for mx: float in [-1.8, 0.0, 1.8]:
		_sec_box(sec, Vector3(mx, 9.4, fz + 0.45), Vector3(0.32, 12.6, 0.35), Vector3.ZERO, stone_dark, MAT_STONE, EM_NONE)
	_sec_box(sec, Vector3(0.0, 11.4, fz + 0.45), Vector3(6.8, 0.38, 0.35), Vector3.ZERO, stone_dark, MAT_STONE, EM_NONE)
	for sx: float in [-11.5, 11.5]:
		_sec_pointed_arch_fill(sec, Vector3(sx - 2.4, 3.0, fz + 0.25), Vector3(sx + 2.4, 3.0, fz + 0.25), 10.6, gold_lit, MAT_STONE, EM_ROSE)
		_sec_box(sec, Vector3(sx, 7.6, fz + 0.42), Vector3(0.28, 9.2, 0.32), Vector3.ZERO, stone_dark, MAT_STONE, EM_NONE)
		# Pointed portal gable frame
		_sec_pointed_arch(sec, Vector3(sx - 2.8, 3.0, fz + 0.6), Vector3(sx + 2.8, 3.0, fz + 0.6), 11.5, 0.85, 1.2, stone)
	# Grand central portal pointed archivolt & steep triangular gablet.
	_sec_pointed_arch(sec, Vector3(-4.6, 3.0, fz + 0.9), Vector3(4.6, 3.0, fz + 0.9), 16.5, 1.15, 1.8, stone)
	_sec_pointed_arch(sec, Vector3(-5.6, 3.0, fz + 1.3), Vector3(5.6, 3.0, fz + 1.3), 18.2, 0.95, 1.4, stone_dark)
	_sec_cyl(sec, Vector3(0.0, 21.6, fz + 1.3), 0.35, 0.05, 3.6, 6, Vector3.ZERO, bronze, MAT_BRONZE, EM_NONE)

	# Facade Gallery of Kings arcade strip (y = 20..24) with warm illuminated niches.
	_sec_box(sec, Vector3(0.0, 21.8, fz + 0.4), Vector3(34.0, 1.2, 1.6), Vector3.ZERO, stone, MAT_STONE, EM_NONE)
	for ki in range(-6, 7):
		var kx := float(ki) * 2.5
		_sec_box(sec, Vector3(kx, 23.6, fz + 0.5), Vector3(0.55, 3.2, 0.75), Vector3.ZERO, stone, MAT_STONE, EM_NONE)
		if abs(ki) <= 5:
			_sec_box(sec, Vector3(kx + 1.25, 23.4, fz + 0.15), Vector3(1.1, 2.2, 0.4), Vector3.ZERO, gold_lit, MAT_STONE, EM_LANTERN)

	# 3. COLOSSAL 15m ILLUMINATED ROSE WINDOW (center at (0, 32, fz + 0.25)).
	var rose_c := Vector3(0.0, 32.0, fz + 0.35)
	# Blazing stained-glass disc (16-sided cylinder lying on Z axis).
	_sec_cyl(sec, rose_c - Vector3(0.0, 0.0, 0.35), 7.6, 7.6, 0.7, 20, Vector3(PI * 0.5, 0.0, 0.0), gold_lit, MAT_BRONZE, EM_ROSE)
	# Outer moulded Gothic stone ring, inner tracery ring, and 12 radiating stone mullions!
	var r_segs := 16
	for i in r_segs:
		var a0 := TAU * float(i) / float(r_segs)
		var a1 := TAU * float(i + 1) / float(r_segs)
		var p0 := rose_c + Vector3(cos(a0) * 7.85, sin(a0) * 7.85, 0.25)
		var p1 := rose_c + Vector3(cos(a1) * 7.85, sin(a1) * 7.85, 0.25)
		_sec_strut(sec, p0, p1, 0.62, stone)
		var m0 := rose_c + Vector3(cos(a0) * 4.2, sin(a0) * 4.2, 0.22)
		var m1 := rose_c + Vector3(cos(a1) * 4.2, sin(a1) * 4.2, 0.22)
		_sec_strut(sec, m0, m1, 0.28, bronze)
	for i in 12:
		var ang := TAU * float(i) / 12.0
		var inner_p := rose_c + Vector3(cos(ang) * 1.1, sin(ang) * 1.1, 0.22)
		var outer_p := rose_c + Vector3(cos(ang) * 7.6, sin(ang) * 7.6, 0.22)
		_sec_strut(sec, inner_p, outer_p, 0.22, stone_dark)
	_sec_cyl(sec, rose_c + Vector3(0.0, 0.0, 0.32), 1.3, 1.3, 0.45, 12, Vector3(PI * 0.5, 0.0, 0.0), bronze, MAT_BRONZE, EM_NONE)
	# Crowning pointed gable above the Rose Window.
	_sec_pointed_arch(sec, Vector3(-8.4, 31.0, fz + 0.9), Vector3(8.4, 31.0, fz + 0.9), 15.5, 0.95, 1.4, stone)
	_sec_cyl(sec, Vector3(0.0, 48.5, fz + 0.9), 0.32, 0.05, 5.2, 6, Vector3.ZERO, bronze, MAT_BRONZE, EM_NONE)

	# 4. TWIN MONUMENTAL OPENWORK BELFRY TOWERS & NEEDLE SPIRES (x = +-15.8, y = -12..+78).
	for side: int in [-1, 1]:
		var tx := float(side) * 15.8
		var tz := fz - 2.2
		# Main tiered stone shaft
		_sec_box(sec, Vector3(tx, 20.0, tz), Vector3(10.6, 46.0, 10.6), Vector3.ZERO, stone, MAT_STONE, EM_WINDOWS)
		# Corner buttress pilasters rising full height
		for bx: float in [-5.3, 5.3]:
			for bz: float in [-5.3, 5.3]:
				_sec_box(sec, Vector3(tx + bx, 24.0, tz + bz), Vector3(1.8, 52.0, 1.8), Vector3.ZERO, stone_dark, MAT_STONE, EM_NONE)
				# Corner Gothic pinnacle spires at y = 50..59
				_sec_cyl(sec, Vector3(tx + bx, 54.5, tz + bz), 0.95, 0.08, 9.2, 6, Vector3.ZERO, stone, MAT_STONE, EM_NONE)
		# Open belfry lantern stage (y = 43..54) with glowing golden sanctuary core!
		_sec_box(sec, Vector3(tx, 48.2, tz), Vector3(5.6, 8.8, 5.6), Vector3.ZERO, gold_lit, MAT_BRONZE, EM_LANTERN)
		for bx: float in [-3.8, 3.8]:
			for bz: float in [-3.8, 3.8]:
				_sec_box(sec, Vector3(tx + bx, 48.5, tz + bz), Vector3(1.5, 11.5, 1.5), Vector3.ZERO, stone, MAT_STONE, EM_NONE)
		_sec_box(sec, Vector3(tx, 54.5, tz), Vector3(9.4, 1.6, 9.4), Vector3.ZERO, stone, MAT_STONE, EM_NONE)
		# Pierced octagonal lantern drum & towering tapered Gothic spire to y = 78!
		_sec_cyl(sec, Vector3(tx, 58.2, tz), 3.9, 3.5, 6.4, 8, Vector3.ZERO, slate, MAT_SLATE, EM_WINDOWS)
		_sec_cyl(sec, Vector3(tx, 69.5, tz), 3.6, 0.22, 17.5, 8, Vector3.ZERO, slate, MAT_SLATE, EM_NONE)
		# Tarnished bronze finial & cross at y = 78..82
		_sec_cyl(sec, Vector3(tx, 79.8, tz), 0.24, 0.06, 4.4, 6, Vector3.ZERO, bronze, MAT_BRONZE, EM_NONE)
		_sec_box(sec, Vector3(tx, 80.5, tz), Vector3(2.2, 0.28, 0.28), Vector3.ZERO, bronze, MAT_BRONZE, EM_NONE)

	# 5. HIGH VAULTED NAVE, CLERESTORY LANCETS, STEEP SLATE ROOF & 6 PAIRS OF FLYING BUTTRESSES.
	_sec_box(sec, Vector3(0.0, 20.5, cz - 7.5), Vector3(22.0, 38.0, 31.0), Vector3.ZERO, stone, MAT_STONE, EM_WINDOWS)
	_sec_gable_roof(sec, Vector3(0.0, 39.5, cz - 7.5), 23.6, 13.5, 32.5, 0.0, slate, stone)
	# Ridge cresting along the nave roof
	for ri in range(0, 7):
		var rz := -78.2 - float(ri) * 4.5
		_sec_cyl(sec, Vector3(0.0, 54.0, rz), 0.22, 0.04, 2.4, 4, Vector3.ZERO, bronze, MAT_BRONZE, EM_NONE)

	# 6 pairs of true arched Gothic flying buttresses leaping from outer pinnacle piers!
	for bi in 6:
		var bz := -77.7 - float(bi) * 5.2
		for side: int in [-1, 1]:
			var sgn := float(side)
			var pier_x := sgn * 24.5
			var nave_x := sgn * 11.2
			# Outer stepped buttress pier + towering pinnacle
			_sec_box(sec, Vector3(pier_x, 12.0, bz), Vector3(3.2, 34.0, 2.8), Vector3.ZERO, stone_dark, MAT_STONE, EM_NONE)
			_sec_cyl(sec, Vector3(pier_x, 33.8, bz), 1.45, 0.12, 10.5, 6, Vector3.ZERO, stone, MAT_STONE, EM_NONE)
			# Double-tier flying buttress arches
			_sec_flying_buttress(sec, Vector3(pier_x, 22.0, bz), Vector3(nave_x, 30.0, bz), 3.6, 1.15, stone)
			_sec_flying_buttress(sec, Vector3(pier_x, 13.5, bz), Vector3(nave_x, 21.5, bz), 3.2, 1.15, stone_dark)

	# 6. CENTRAL CROSSING LANTERN TOWER & 88m GREAT FLECHE SPIRE (at (0, 0, -91.2)).
	var fx := 0.0
	var fcz := -91.2
	_sec_cyl(sec, Vector3(fx, 56.0, fcz), 5.4, 4.8, 10.5, 8, Vector3.ZERO, stone, MAT_STONE, EM_ROSE)
	_sec_cyl(sec, Vector3(fx, 63.5, fcz), 4.6, 4.0, 6.2, 8, Vector3.ZERO, bronze, MAT_BRONZE, EM_LANTERN)
	_sec_cyl(sec, Vector3(fx, 76.0, fcz), 4.1, 0.18, 20.5, 8, Vector3.ZERO, slate, MAT_SLATE, EM_NONE)
	_sec_cyl(sec, Vector3(fx, 88.2, fcz), 0.25, 0.06, 5.2, 6, Vector3.ZERO, bronze, MAT_BRONZE, EM_NONE)
	_sec_box(sec, Vector3(fx, 89.2, fcz), Vector3(3.0, 0.34, 0.34), Vector3.ZERO, bronze, MAT_BRONZE, EM_NONE)

	# Apse choir semi-dome & radiating chapels behind the nave (z = -107.7..-115.2).
	_sec_cyl(sec, Vector3(0.0, 16.0, -107.7), 11.5, 11.2, 34.0, 10, Vector3.ZERO, stone, MAT_STONE, EM_WINDOWS)
	_sec_cyl(sec, Vector3(0.0, 38.5, -107.7), 11.6, 0.5, 12.0, 10, Vector3.ZERO, slate, MAT_SLATE, EM_NONE)


# --- 3. Near Empty Corner Quarters (SW/SE Tunnel Sides & NW/NE Cloisters) ---

static func _build_south_tunnel_quarters(sw: Dictionary, se: Dictionary, rng: RandomNumberGenerator) -> void:
	# Populates SW & SE near spaces along south tunnel sides (abs(x) > 6, z > 20)!
	# Carefully respects the Whale Swimway (abs(x) ~ 17.5, y ~ 12.2, z ~ 28..46) so the Leviathan
	# glides cleanly through a dramatic drowned Gothic street canyon right outside the glass!
	var stone := Color(0.86, 0.94, 0.96, 0.35)
	var bronze := Color(0.92, 0.90, 0.82, 0.40)

	# A. Hero Landmark Houses flanking the Diving Bell & South Glass Tunnel:
	# West Belfry Watchhouse (strictly outside whale swimway at x = -27, z = 25)
	_sec_gothic_house(sw, Vector3(-27.0, -14.0, 25.5), 10.5, 34.0, 10.0, 0.14, true, true, rng)
	# East Leaning Apothecary & Clocktower House (x = +27.5, z = 26)
	_sec_gothic_house(se, Vector3(27.5, -14.0, 26.5), 10.8, 36.0, 10.2, -0.16, true, true, rng)

	# Close foreground drowned bridge piers & ruined Gothic gate stubs right beside the tunnel (y <= 5.5,
	# staying well below the whale's y = 12.2 close pass!).
	for side: int in [-1, 1]:
		var sgn := float(side)
		var sec: Dictionary = sw if side < 0 else se
		for zp: float in [24.5, 34.5, 44.5]:
			_sec_box(sec, Vector3(sgn * 10.2, -3.5, zp), Vector3(3.6, 13.0, 3.2), Vector3(0.0, sgn * 0.08, sgn * 0.03), stone, MAT_STONE, EM_NONE)
			# Broken arch stub jutting slightly outward
			_sec_box(sec, Vector3(sgn * 11.4, 3.6, zp), Vector3(2.8, 1.6, 2.2), Vector3(0.0, 0.0, -sgn * 0.28), stone, MAT_STONE, EM_NONE)
			# Sunken bronze mooring ring & amber quay lantern
			_sec_box(sec, Vector3(sgn * 8.6, 2.8, zp), Vector3(0.85, 1.05, 0.85), Vector3.ZERO, Color(1.0, 0.96, 0.86, 0.2), MAT_BRONZE, EM_LANTERN)

	# Close framing drowned townhouses behind the diving bell turn (z = 52..57, abs(x) = 10.5..18)
	# Check whale clearance! Whale turns at z = 48, x = +-28 so x = +-11.5, z = 54.5 is super clear!
	_sec_gothic_house(sw, Vector3(-11.5, -14.0, 54.5), 7.2, 26.0, 7.6, 0.08, true, false, rng)
	_sec_gothic_house(se, Vector3(11.8, -14.0, 54.5), 7.4, 28.0, 7.6, -0.10, true, false, rng)

	# B. Dense stepped rows of drowned Gothic townhouses filling SW & SE pockets (abs(x) = 24..56, z = 22..56).
	var specs: Array = [
		# [abs_x, z, w, h, d, spire]
		[35.5, 25.5, 8.8, 31.0, 8.6, false],
		[46.0, 26.5, 9.6, 38.0, 9.4, true],
		[55.0, 29.0, 8.4, 29.0, 9.0, false],
		[28.5, 36.5, 8.4, 28.0, 8.2, false],
		[39.5, 36.0, 9.4, 35.0, 9.2, true],
		[51.0, 38.5, 10.2, 42.0, 9.8, true],
		[39.0, 48.5, 9.2, 33.0, 8.8, false],
		[50.5, 50.0, 9.8, 40.0, 9.4, true],
		[22.0, 54.0, 8.0, 27.0, 7.8, false],
	]
	for side: int in [-1, 1]:
		var sgn := float(side)
		var sec: Dictionary = sw if side < 0 else se
		for sp in specs:
			var bx: float = sgn * (float(sp[0]) + rng.randf_range(-1.2, 1.2))
			var bz: float = float(sp[1]) + rng.randf_range(-1.1, 1.1)
			var bw: float = float(sp[2])
			var bh: float = float(sp[3]) + rng.randf_range(-3.0, 4.5)
			var bd: float = float(sp[4])
			# Clamp strictly inside SW/SE sector bounds!
			var max_half := maxf(bw, bd) * 0.62
			if absf(bx) - max_half < 7.5 or absf(bx) + max_half > 60.5:
				continue
			if bz - max_half < 20.8 or bz + max_half > 58.6:
				continue
			var base_pos := Vector3(bx, -14.5, bz)
			if not _whale_clearance_ok(base_pos, max_half + 1.0, -14.5, bh - 12.0):
				continue
			var yaw := rng.randf_range(-0.22, 0.22) + (0.0 if side < 0 else PI)
			_sec_gothic_house(sec, base_pos, bw, bh, bd, yaw, bool(sp[5]), rng.randf() < 0.45, rng)

		# Draped anchor chains linking neighboring gabled roofs inside each corner sector.
		_sec_catenary_chain(sec, Vector3(sgn * 27.5, 18.0, 25.5), Vector3(sgn * 45.5, 22.0, 26.5), 3.4, 8, bronze)
		_sec_catenary_chain(sec, Vector3(sgn * 39.5, 19.0, 36.0), Vector3(sgn * 51.0, 24.0, 38.5), 2.8, 8, bronze)


static func _build_north_corner_quarters(nw: Dictionary, ne: Dictionary, rng: RandomNumberGenerator) -> void:
	# Populates NW & NE near empty corner spaces (abs(x) > 19, abs(z) > 19 -> abs(x) in [20.5, 60], z in [-64.5, -20.5]).
	# Visible right through the Hub, North Nave side glass, and East/West Wing north glass!
	var stone := Color(0.86, 0.94, 0.96, 0.30)
	var bronze := Color(0.92, 0.90, 0.82, 0.35)

	# Hero close-up Drowned Cloister Chapels & Bell-Towers framing the Hub & North Nave!
	for side: int in [-1, 1]:
		var sgn := float(side)
		var sec: Dictionary = nw if side < 0 else ne

		# Close sunken cloister arcade wall along abs(x) = 24.5 (z = -24..-52)
		# Check whale clearance: whale passes through abs(x) = 38, z = -34 -> abs(x) = 24.5 is clear!
		for ai in 4:
			var az0 := -25.0 - float(ai) * 7.5
			var az1 := az0 - 6.8
			_sec_box(sec, Vector3(sgn * 24.2, -1.5, az0), Vector3(2.4, 24.0, 2.4), Vector3.ZERO, stone, MAT_STONE, EM_NONE)
			_sec_pointed_arch(sec, Vector3(sgn * 24.2, 8.0, az0), Vector3(sgn * 24.2, 8.0, az1), 5.6, 0.9, 1.4, stone)

		# Close-up Drowned Monastery Belfry (abs(x) = 26.5, z = -26.5) — right outside Hub NW/NE glass!
		_sec_gothic_house(sec, Vector3(sgn * 26.2, -15.0, -26.5), 9.0, 36.0, 9.0, sgn * 0.12, true, true, rng)

		# Sunken Guildhall & Stepped Gothic Row deep in the NW/NE corner pockets.
		var corner_specs: Array = [
			[26.5, -49.0, 9.2, 34.0, 9.0, true],
			[25.5, -58.5, 8.4, 29.0, 8.2, false],
			[49.5, -26.5, 10.4, 39.0, 9.8, true],
			[53.0, -39.0, 10.6, 44.0, 10.2, true],
			[50.5, -53.5, 10.2, 41.0, 9.6, true],
			[38.5, -56.5, 9.6, 36.0, 9.2, false],
			[38.0, -24.5, 8.6, 26.0, 8.0, false],
		]
		for sp in corner_specs:
			var bx: float = sgn * (float(sp[0]) + rng.randf_range(-0.9, 0.9))
			var bz: float = float(sp[1]) + rng.randf_range(-0.9, 0.9)
			var bw: float = float(sp[2])
			var bh: float = float(sp[3]) + rng.randf_range(-2.5, 4.0)
			var bd: float = float(sp[4])
			var max_half := maxf(bw, bd) * 0.62
			if absf(bx) - max_half < 20.2 or absf(bx) + max_half > 60.5:
				continue
			if bz - max_half < -64.8 or bz + max_half > -20.4:
				continue
			var base_pos := Vector3(bx, -15.0, bz)
			if not _whale_clearance_ok(base_pos, max_half + 1.0, -15.0, bh - 12.0):
				continue
			var yaw := rng.randf_range(-0.24, 0.24)
			_sec_gothic_house(sec, base_pos, bw, bh, bd, yaw, bool(sp[5]), rng.randf() < 0.5, rng)

		# Draped anchor chains linking cloister towers
		_sec_catenary_chain(sec, Vector3(sgn * 26.2, 20.0, -26.5), Vector3(sgn * 49.5, 22.0, -26.5), 3.6, 8, bronze)
		_sec_catenary_chain(sec, Vector3(sgn * 53.0, 26.0, -39.0), Vector3(sgn * 50.5, 24.0, -53.5), 2.8, 8, bronze)


# --- 4. Outer 360-Degree Sunken Metropolis Skyline --------------------------

static func _build_outer_city_rings(
	north: Dictionary,
	west: Dictionary,
	east: Dictionary,
	south: Dictionary,
	rng: RandomNumberGenerator
) -> void:
	# A. North Cathedral Amphitheater (strictly z < -68, x in [-112, 112], safely inside camera far 180m).
	var north_houses: Array = [
		[-38.0, -78.0, 11.5, 44.0, 11.0, true],
		[38.0, -78.0, 11.5, 46.0, 11.0, true],
		[-54.0, -82.0, 12.0, 52.0, 11.5, true],
		[54.0, -82.0, 12.0, 50.0, 11.5, true],
		[-72.0, -86.0, 13.0, 56.0, 12.0, true],
		[72.0, -86.0, 13.0, 58.0, 12.0, true],
		[-90.0, -90.0, 14.0, 48.0, 12.5, false],
		[90.0, -90.0, 14.0, 51.0, 12.5, false],
		[-44.0, -98.0, 12.5, 58.0, 12.0, true],
		[44.0, -98.0, 12.5, 60.0, 12.0, true],
		[-66.0, -104.0, 13.5, 64.0, 13.0, true],
		[66.0, -104.0, 13.5, 62.0, 13.0, true],
		[-88.0, -108.0, 14.0, 54.0, 13.0, true],
		[88.0, -108.0, 14.0, 56.0, 13.0, true],
		[-28.0, -116.0, 13.0, 62.0, 12.0, true],
		[28.0, -116.0, 13.0, 64.0, 12.0, true],
		[-54.0, -120.0, 14.0, 68.0, 13.0, true],
		[54.0, -120.0, 14.0, 66.0, 13.0, true],
		[0.0, -126.0, 16.0, 70.0, 14.0, true],
	]
	for sp in north_houses:
		var pos := Vector3(float(sp[0]), -20.0, float(sp[1]))
		var yaw := rng.randf_range(-0.18, 0.18)
		_sec_gothic_house(north, pos, float(sp[2]), float(sp[3]), float(sp[4]), yaw, bool(sp[5]), rng.randf() < 0.55, rng)

	# Sunken North Viaduct Arches sweeping out from the Great Cathedral flanks!
	var stone := Color(0.84, 0.92, 0.95, 0.25)
	for side: int in [-1, 1]:
		var sgn := float(side)
		for vi in 4:
			var x0 := sgn * (27.0 + float(vi) * 14.0)
			var x1 := sgn * (27.0 + float(vi + 1) * 14.0)
			var vz := -84.0 - float(vi) * 3.5
			_sec_box(north, Vector3(x1, -2.0, vz), Vector3(3.4, 34.0, 3.8), Vector3.ZERO, stone, MAT_STONE, EM_NONE)
			_sec_pointed_arch(north, Vector3(x0, 10.0, vz), Vector3(x1, 10.0, vz), 9.5, 1.3, 2.2, stone)

	# B. West & East Outer Gothic Canyons (visible right outside West & East Wing glass, abs(x) = 66..112).
	for side: int in [-1, 1]:
		var sgn := float(side)
		var sec: Dictionary = west if side < 0 else east
		# Front canyon row right outside Wing end-glass (abs(x) = 72..78)
		for zi in range(-54, 56, 15):
			var zf := float(zi) + rng.randf_range(-2.2, 2.2)
			var bx := sgn * rng.randf_range(71.5, 78.5)
			var bw := rng.randf_range(9.5, 12.2)
			var bh := rng.randf_range(34.0, 52.0)
			var bd := rng.randf_range(9.5, 12.0)
			_sec_gothic_house(sec, Vector3(bx, -18.5, zf), bw, bh, bd, sgn * PI * 0.5 + rng.randf_range(-0.15, 0.15), rng.randf() < 0.6, rng.randf() < 0.5, rng)
		# Back tall canyon skyline ridge (abs(x) = 92..106)
		for zi in range(-58, 60, 19):
			var zf := float(zi) + rng.randf_range(-2.5, 2.5)
			var bx := sgn * rng.randf_range(92.0, 104.0)
			var bw := rng.randf_range(11.5, 15.0)
			var bh := rng.randf_range(46.0, 68.0)
			var bd := rng.randf_range(11.5, 14.5)
			_sec_gothic_house(sec, Vector3(bx, -19.0, zf), bw, bh, bd, sgn * PI * 0.5 + rng.randf_range(-0.14, 0.14), true, rng.randf() < 0.45, rng)
		# Sunken canal bridge arches directly facing the West/East wing end windows (z = -12..+12)
		_sec_box(sec, Vector3(sgn * 67.5, -6.0, -10.0), Vector3(3.2, 26.0, 3.2), Vector3.ZERO, stone, MAT_STONE, EM_NONE)
		_sec_box(sec, Vector3(sgn * 67.5, -6.0, 10.0), Vector3(3.2, 26.0, 3.2), Vector3.ZERO, stone, MAT_STONE, EM_NONE)
		_sec_pointed_arch(sec, Vector3(sgn * 67.5, 4.5, -10.0), Vector3(sgn * 67.5, 4.5, 10.0), 14.5, 1.35, 2.2, stone)
		_sec_street_lamp(sec, Vector3(sgn * 66.2, 6.8, -10.0), 5.0, -sgn)
		_sec_street_lamp(sec, Vector3(sgn * 66.2, 6.8, 10.0), 5.0, -sgn)

	# C. South Harbor Outer Backdrop (strictly z > 62, framing backward look from bell & tunnel).
	for xi in range(-78, 82, 17):
		if abs(xi) < 10:
			continue
		var xf := float(xi) + rng.randf_range(-2.0, 2.0)
		var bz := rng.randf_range(70.0, 88.0)
		var bw := rng.randf_range(9.5, 13.0)
		var bh := rng.randf_range(34.0, 54.0)
		var bd := rng.randf_range(9.5, 12.5)
		_sec_gothic_house(south, Vector3(xf, -18.5, bz), bw, bh, bd, PI + rng.randf_range(-0.2, 0.2), rng.randf() < 0.55, rng.randf() < 0.45, rng)
	# Twin drowned harbor lighthouses framing the southern entrance channel (x = +-14, z = 72)
	for sx: float in [-14.0, 14.0]:
		_sec_cyl(south, Vector3(sx, 6.0, 72.0), 4.2, 2.9, 48.0, 10, Vector3.ZERO, stone, MAT_STONE, EM_WINDOWS)
		_sec_cyl(south, Vector3(sx, 32.0, 72.0), 2.5, 2.5, 4.8, 10, Vector3.ZERO, Color(1.0, 0.96, 0.86, 0.2), MAT_BRONZE, EM_LANTERN)
		_sec_cyl(south, Vector3(sx, 38.5, 72.0), 3.1, 0.2, 8.8, 10, Vector3.ZERO, Color(0.84, 0.92, 0.98, 0.2), MAT_SLATE, EM_NONE)


# --- 5. Overhead Gothic Arches, Vault Ribs & Anchor Chains (y >= 23.2) ------

static func _build_overhead_arches(overhead: Dictionary, rng: RandomNumberGenerator) -> void:
	# Every single vertex here stays strictly y >= 23.2 (above the y = 22 clearance plane),
	# framing the diving bell, glass tunnel, hub, and north nave approach to the Cathedral!
	var stone := Color(0.86, 0.94, 0.96, 0.25)
	var stone_dark := Color(0.72, 0.82, 0.86, 0.30)
	var bronze := Color(0.94, 0.90, 0.82, 0.35)
	var gold_lit := Color(1.0, 0.96, 0.86, 0.20)

	# 1. Overhead Broken Gothic Vault Rib Span behind the whale crossing (z = 39.5, y = 24.5..39).
	# Whale crosses overhead at z = 25 (y = 27.5), so z = 39.5 frames the diving bell cleanly!
	_sec_pointed_arch(overhead, Vector3(-25.0, 24.5, 39.5), Vector3(25.0, 24.5, 39.5), 14.5, 1.35, 2.2, stone)
	_sec_pointed_arch(overhead, Vector3(-25.0, 25.0, 41.8), Vector3(25.0, 25.0, 41.8), 13.8, 0.85, 1.4, stone_dark)
	# Suspended golden abyssal lantern hanging at the arch keystone (y = 35.5)
	_sec_cyl(overhead, Vector3(0.0, 36.8, 39.5), 0.12, 0.12, 3.6, 5, Vector3.ZERO, bronze, MAT_BRONZE, EM_NONE)
	_sec_box(overhead, Vector3(0.0, 34.4, 39.5), Vector3(1.15, 1.65, 1.15), Vector3.ZERO, gold_lit, MAT_BRONZE, EM_LANTERN)

	# 2. Monumental Twin Overhead Cathedral-Approach Vault Ribs crossing above the North Nave
	#    at z = -19.0 and z = -43.0 (whale crosses north nave at z = -56, y = 34.5 -> clear!).
	for vz: float in [-19.0, -43.0]:
		_sec_pointed_arch(overhead, Vector3(-26.0, 24.8, vz), Vector3(26.0, 24.8, vz), 16.5, 1.55, 2.6, stone)
		# Delicate openwork spandrel struts & pinnacle finials on the shoulders
		for sx: float in [-18.5, 18.5]:
			_sec_cyl(overhead, Vector3(sx, 36.2, vz), 0.95, 0.12, 7.6, 6, Vector3.ZERO, stone, MAT_STONE, EM_NONE)
		_sec_cyl(overhead, Vector3(0.0, 38.8, vz), 0.12, 0.12, 3.8, 5, Vector3.ZERO, bronze, MAT_BRONZE, EM_NONE)
		_sec_box(overhead, Vector3(0.0, 36.2, vz), Vector3(1.3, 1.85, 1.3), Vector3.ZERO, gold_lit, MAT_BRONZE, EM_LANTERN)

	# 3. High broken Gothic aqueduct span soaring diagonally across the far north-east & north-west sky (y = 39..52).
	_sec_pointed_arch(overhead, Vector3(-48.0, 39.5, -28.0), Vector3(-20.0, 39.5, -52.0), 11.0, 1.1, 1.8, stone_dark)
	_sec_pointed_arch(overhead, Vector3(20.0, 39.5, -52.0), Vector3(48.0, 39.5, -28.0), 11.0, 1.1, 1.8, stone_dark)

	# 4. Swaying high overhead anchor chains & lantern lines (strictly y >= 33.5 so whale at y = 27.5 glides below!).
	var chain_spans: Array = [
		[Vector3(-34.0, 41.0, 34.0), Vector3(34.0, 42.5, 35.0), 3.6],
		[Vector3(-32.0, 44.5, 16.0), Vector3(32.0, 43.0, 18.0), 3.8],
		[Vector3(-38.0, 46.0, -10.0), Vector3(38.0, 46.5, -12.0), 4.2],
		[Vector3(-42.0, 45.0, -34.0), Vector3(42.0, 45.0, -34.0), 4.0],
	]
	for sp in chain_spans:
		var a: Vector3 = sp[0]
		var b: Vector3 = sp[1]
		var sag: float = float(sp[2])
		_sec_catenary_chain(overhead, a, b, sag, 10, bronze)
		# Small hanging golden beacon at chain midpoint
		var mid := (a + b) * 0.5 - Vector3(0.0, sag + 0.65, 0.0)
		if mid.y >= OVERHEAD_MIN_Y + 2.0:
			_sec_box(overhead, mid, Vector3(0.75, 1.05, 0.75), Vector3(0.0, rng.randf() * TAU, 0.0), gold_lit, MAT_BRONZE, EM_LANTERN)


# --- 6. Batched GPU-Animated Sea Flora (Kelp, Sea Fans, Glowing Anemones) ---

static func _build_sea_flora(parent: Node3D, flora_mat: Material, rng: RandomNumberGenerator) -> void:
	var frames: Array[Transform3D] = []
	var colors: Array[Color] = []
	var customs: Array[Color] = []

	# Helper to push a flora clump (crossed pair of cards so kelp/fans look lush from every angle!).
	var add_flora := func(pos: Vector3, height: float, width: float, ftype: float, sway_amp: float, tint: float, base_col: Color) -> void:
		if _is_point_forbidden(pos, 0.8) or _is_point_forbidden(pos + Vector3(0.0, height, 0.0), 0.8):
			return
		if not _whale_clearance_ok(pos, width * 0.5 + 0.6, pos.y, pos.y + height):
			return
		var yaw := rng.randf() * TAU
		var phase := rng.randf()
		var planes := 2 if ftype < 0.72 else 3
		for pi in planes:
			var a := yaw + float(pi) * (PI / float(planes))
			var b := Basis(Vector3.UP, a).scaled(Vector3(width, height, width))
			frames.append(Transform3D(b, pos))
			colors.append(base_col)
			customs.append(Color(ftype, phase, sway_amp, tint))

	# A. Lush Close-Up Tunnel-Side Giant Kelp Forests, Sea Fans & Glowing Anemones!
	# Positioned along the sunken canal quay & seabed ledges right outside the glass tunnel (abs(x) = 8..13.5, z = 22..52).
	for side: int in [-1, 1]:
		var sgn := float(side)
		for i in 36:
			var zf := rng.randf_range(21.5, 54.0)
			var xf := sgn * rng.randf_range(7.8, 13.8)
			var base_y := rng.randf_range(-13.0, -3.2)
			var h := rng.randf_range(6.5, 13.5)
			var w := rng.randf_range(1.3, 2.5)
			# Keep kelp tops clear of the whale's y = 12.2 corridor when near x = 14
			if absf(xf) > 12.0:
				h = minf(h, 8.0)
			add_flora.call(Vector3(xf, base_y, zf), h, w, 0.0, rng.randf_range(0.55, 1.25), rng.randf(), Color(0.85, 1.0, 0.92))
		# Gorgonian sea fans & glowing anemones clinging to the tunnel-side quay ledges (y = -3.2..+2.8)!
		for i in 24:
			var zf := rng.randf_range(22.0, 50.0)
			var xf := sgn * rng.randf_range(8.0, 11.4)
			var base_y := rng.randf_range(-3.0, 2.2)
			var is_anem := rng.randf() < 0.55
			var ftype := 1.0 if is_anem else 0.5
			var h := rng.randf_range(1.2, 2.6) if is_anem else rng.randf_range(1.8, 3.6)
			var w := h * rng.randf_range(0.85, 1.25)
			add_flora.call(Vector3(xf, base_y, zf), h, w, ftype, rng.randf_range(0.25, 0.65), rng.randf(), Color(1.0, 0.96, 0.92))

	# B. Giant Kelp Groves & Coral Gardens in NW, NE, SW, SE deep corner pockets!
	var pockets: Array = [
		[-56.0, -22.0, -61.0, -22.0], # NW
		[22.0, 56.0, -61.0, -22.0],   # NE
		[-56.0, -23.0, 23.0, 56.0],   # SW
		[23.0, 56.0, 23.0, 56.0],     # SE
	]
	for pk in pockets:
		for i in 32:
			var xf := rng.randf_range(float(pk[0]), float(pk[1]))
			var zf := rng.randf_range(float(pk[2]), float(pk[3]))
			var kind_r := rng.randf()
			var ftype := 0.0 if kind_r < 0.62 else (0.5 if kind_r < 0.84 else 1.0)
			var base_y := rng.randf_range(-15.0, -9.0) if ftype < 0.3 else rng.randf_range(-10.0, -2.5)
			var h := rng.randf_range(11.0, 24.0) if ftype < 0.3 else rng.randf_range(2.2, 4.6)
			var w := rng.randf_range(1.8, 3.4) if ftype < 0.3 else h * 1.05
			add_flora.call(Vector3(xf, base_y, zf), h, w, ftype, rng.randf_range(0.55, 1.35), rng.randf(), Color(0.90, 0.98, 0.94))

	# C. Tall Swaying Kelp Forest Framing the Great Drowned Cathedral Forecourt & East/West Wing Views!
	for i in 48:
		var xf := rng.randf_range(-56.0, 56.0)
		var zf := rng.randf_range(-88.0, -68.5)
		if absf(xf) < 16.0 and zf < -72.0:
			continue
		var h := rng.randf_range(14.0, 28.0)
		add_flora.call(Vector3(xf, -19.5, zf), h, rng.randf_range(2.0, 3.8), 0.0, rng.randf_range(0.65, 1.4), rng.randf(), Color(0.84, 0.96, 0.92))

	for side: int in [-1, 1]:
		var sgn := float(side)
		for i in 22:
			var xf := sgn * rng.randf_range(64.5, 76.0)
			var zf := rng.randf_range(-28.0, 28.0)
			var h := rng.randf_range(14.0, 26.0)
			add_flora.call(Vector3(xf, -18.5, zf), h, rng.randf_range(2.0, 3.6), 0.0, rng.randf_range(0.6, 1.3), rng.randf(), Color(0.84, 0.96, 0.92))

	if not frames.is_empty():
		_spawn_multimesh(parent, "sea_flora_batch", _flora_mesh, flora_mat, frames, colors, customs, false, Vector3(2.4, 2.4, 2.4))


# --- 7. Batched GPU-Animated Swimming Fish Shoals ---------------------------

static func _build_fish_shoals(parent: Node3D, fish_mat: Material, rng: RandomNumberGenerator) -> void:
	var frames: Array[Transform3D] = []
	var colors: Array[Color] = []
	var customs: Array[Color] = []

	# 14 distinct schooling orbits carefully placed right outside glass tunnel, in NW/NE corners,
	# overhead above the tunnel/hub/nave, outside East/West wings, and circling the Great Cathedral!
	# [center: Vector3, rx: float, rz: float, count: int, speed: float, size_scale: float]
	var shoals: Array = [
		# Immediate South Tunnel West & East Close Shoals (visible meters outside the glass!)
		[Vector3(-11.2, 4.8, 30.0), 3.4, 7.2, 34, 0.52, 0.62],
		[Vector3(11.2, 5.4, 32.0), 3.4, 7.6, 34, -0.48, 0.60],
		[Vector3(-13.0, 14.5, 41.0), 4.2, 6.0, 24, 0.42, 0.72],
		[Vector3(13.0, 15.2, 39.0), 4.2, 6.2, 24, -0.44, 0.70],
		# Overhead Hero Shoals weaving above the glass tunnel & hub (strictly y >= 24.5!)
		[Vector3(0.0, 26.5, 32.0), 12.0, 6.5, 28, 0.34, 0.85],
		[Vector3(0.0, 29.0, 0.0), 15.0, 12.0, 28, -0.30, 0.88],
		[Vector3(0.0, 28.5, -36.0), 14.0, 10.0, 26, 0.32, 0.90],
		# NW & NE Near Corner Cloister Shoals (visible from Hub, Nave, Wings!)
		[Vector3(-32.0, 8.5, -32.0), 8.0, 8.0, 26, 0.40, 0.78],
		[Vector3(32.0, 9.2, -32.0), 8.0, 8.0, 26, -0.38, 0.78],
		[Vector3(-42.0, 16.0, -48.0), 9.0, 7.5, 20, 0.35, 0.86],
		[Vector3(42.0, 16.5, -48.0), 9.0, 7.5, 20, -0.36, 0.86],
		# Great Drowned Cathedral Forecourt & Spires Shoals!
		[Vector3(0.0, 22.0, -76.0), 16.0, 5.8, 30, 0.28, 1.05],
		# East & West Wing Outer Window Shoals!
		[Vector3(-72.0, 10.0, 0.0), 5.5, 11.0, 20, 0.42, 0.85],
		[Vector3(72.0, 10.0, 0.0), 5.5, 11.0, 20, -0.42, 0.85],
	]

	for sh in shoals:
		var c: Vector3 = sh[0]
		var rx: float = float(sh[1])
		var rz: float = float(sh[2])
		var count: int = int(sh[3])
		var spd: float = float(sh[4])
		var sz_base: float = float(sh[5])

		for i in count:
			# Spread fish organically in a cohesive ribbon school around the orbit.
			var phase := (float(i) / float(count)) * TAU + rng.randf_range(-0.22, 0.22)
			var r_jit := rng.randf_range(0.76, 1.12)
			var y_off := rng.randf_range(-1.6, 1.6)
			# Ensure overhead shoals never dip below y = 23.5
			if c.y >= 24.0:
				y_off = maxf(y_off, 24.2 - c.y)
			var ax := maxf(2.0, rx * r_jit)
			var az := maxf(2.0, rz * r_jit)
			var center := c + Vector3(0.0, y_off, 0.0)
			# Safety guard: ensure no sample point of this fish's ellipse enters a forbidden interior box!
			var safe := true
			for k in 8:
				var a := TAU * float(k) / 8.0
				var sample_p := center + Vector3(cos(a) * ax, -0.9, sin(a) * az)
				if _is_point_forbidden(sample_p, 0.5):
					safe = false
					break
			if not safe:
				continue

			var basis := Basis(Vector3(ax, 0.0, 0.0), Vector3(0.0, 1.0, 0.0), Vector3(0.0, 0.0, az))
			frames.append(Transform3D(basis, center))
			colors.append(Color(rng.randf_range(0.84, 1.0), rng.randf_range(0.92, 1.0), rng.randf_range(0.94, 1.0)))
			customs.append(Color(phase, spd * rng.randf_range(0.92, 1.08), sz_base * rng.randf_range(0.78, 1.25), rng.randf()))

	if not frames.is_empty():
		_spawn_multimesh(parent, "fish_shoals_batch", _fish_mesh, fish_mat, frames, colors, customs, false, Vector3(3.0, 2.5, 3.0))


# --- 8. Volumetric Underwater Sun-Shafts & Ocean Surface Canopy -------------

static func _build_light_shafts_and_canopy(parent: Node3D, shafts_mat: Material) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	# 22 dramatic diagonal volumetric shafts plunging from the ocean surface (y = 75) down into
	# the sunken city canyons, framing the south tunnel, NW/NE cloisters, wings, and Cathedral!
	var teal_shaft := Color(0.24, 0.82, 0.86, 0.20)
	var aqua_shaft := Color(0.32, 0.88, 0.84, 0.20)
	var gold_shaft := Color(0.86, 0.86, 0.52, 0.20)

	var shaft_specs: Array = [
		# [top_pos: Vector3, bottom_pos: Vector3, r_top: float, r_bot: float, col: Color]
		# Framing the Diving Bell & South Glass Tunnel (hero sightline!)
		[Vector3(-19.0, 74.0, 34.0), Vector3(-12.0, -10.0, 28.0), 2.8, 7.6, teal_shaft],
		[Vector3(17.0, 74.0, 36.0), Vector3(13.0, -10.0, 30.0), 2.8, 7.6, aqua_shaft],
		[Vector3(-28.0, 74.0, 48.0), Vector3(-20.0, -10.0, 42.0), 3.2, 8.8, teal_shaft],
		[Vector3(26.0, 74.0, 50.0), Vector3(20.0, -10.0, 43.0), 3.2, 8.8, teal_shaft],
		# Overhead Cathedral-Axis Sunbeams plunging down to y = 23.5 (illuminating the whale!)
		[Vector3(-4.0, 75.0, 29.0), Vector3(2.0, 23.5, 22.0), 3.6, 10.5, aqua_shaft],
		[Vector3(-5.0, 75.0, 4.0), Vector3(2.0, 23.5, -4.0), 4.2, 11.5, teal_shaft],
		[Vector3(-4.0, 75.0, -34.0), Vector3(3.0, 23.5, -44.0), 4.5, 12.0, gold_shaft],
		# NW & NE Near Corner Cloisters
		[Vector3(-34.0, 74.0, -28.0), Vector3(-27.0, -12.0, -34.0), 3.4, 9.2, teal_shaft],
		[Vector3(34.0, 74.0, -28.0), Vector3(27.0, -12.0, -34.0), 3.4, 9.2, aqua_shaft],
		[Vector3(-48.0, 74.0, -48.0), Vector3(-40.0, -12.0, -54.0), 3.8, 10.2, teal_shaft],
		[Vector3(48.0, 74.0, -48.0), Vector3(40.0, -12.0, -54.0), 3.8, 10.2, teal_shaft],
		# Hero Great Drowned Cathedral Illumination Shafts (framing the Rose Window & Twin Spires!)
		[Vector3(-6.0, 78.0, -64.0), Vector3(0.0, 2.0, -72.0), 5.0, 15.5, gold_shaft],
		[Vector3(-24.0, 78.0, -68.0), Vector3(-16.0, -10.0, -76.0), 4.0, 12.5, aqua_shaft],
		[Vector3(24.0, 78.0, -68.0), Vector3(16.0, -10.0, -76.0), 4.0, 12.5, aqua_shaft],
		[Vector3(-46.0, 78.0, -84.0), Vector3(-38.0, -14.0, -92.0), 4.6, 13.5, teal_shaft],
		[Vector3(46.0, 78.0, -84.0), Vector3(38.0, -14.0, -92.0), 4.6, 13.5, teal_shaft],
		# East & West Outer Wing Canyon Shafts
		[Vector3(-76.0, 74.0, -10.0), Vector3(-69.0, -14.0, -16.0), 4.0, 11.2, teal_shaft],
		[Vector3(-76.0, 74.0, 18.0), Vector3(-69.0, -14.0, 12.0), 3.8, 10.8, aqua_shaft],
		[Vector3(76.0, 74.0, -10.0), Vector3(69.0, -14.0, -16.0), 4.0, 11.2, teal_shaft],
		[Vector3(76.0, 74.0, 18.0), Vector3(69.0, -14.0, 12.0), 3.8, 10.8, aqua_shaft],
		# South Harbor Entrance Shafts
		[Vector3(-20.0, 74.0, 72.0), Vector3(-14.0, -12.0, 66.0), 3.8, 10.5, teal_shaft],
		[Vector3(20.0, 74.0, 72.0), Vector3(14.0, -12.0, 66.0), 3.8, 10.5, aqua_shaft],
	]

	for sh in shaft_specs:
		_st_shaft_cone(st, sh[0], sh[1], float(sh[2]), float(sh[3]), 14, sh[4])

	# Overhead sunlit dappled ocean surface canopy disc at y = 76.0 (COLOR.a = 0.85 -> surface canopy mode!).
	var canopy_col := Color(0.38, 0.86, 0.88, 0.85)
	var canopy_center := Vector3(0.0, 76.0, -16.0)
	var c_segs := 24
	var c_rad := 128.0
	for i in c_segs:
		var a0 := TAU * float(i) / float(c_segs)
		var a1 := TAU * float(i + 1) / float(c_segs)
		var p0 := canopy_center + Vector3(cos(a0) * c_rad, 0.0, sin(a0) * c_rad)
		var p1 := canopy_center + Vector3(cos(a1) * c_rad, 0.0, sin(a1) * c_rad)
		_st_tri_uv_col(st, canopy_center, p1, p0, Vector2(0.5, 0.5), Vector2(0.5 + cos(a1) * 0.5, 0.5 + sin(a1) * 0.5), Vector2(0.5 + cos(a0) * 0.5, 0.5 + sin(a0) * 0.5), canopy_col)

	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "underwater_light_shafts"
	mi.mesh = st.commit()
	mi.material_override = shafts_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


# --- 9. Batched Underwater Motes, Micro-Bubbles & Golden Cathedral Motes ----

static func _build_underwater_motes(parent: Node3D, motes_mat: Material, rng: RandomNumberGenerator) -> void:
	var count := 440
	var frames: Array[Transform3D] = []
	var colors: Array[Color] = []
	var customs: Array[Color] = []
	frames.resize(count)
	customs.resize(count)
	for i in count:
		frames[i] = Transform3D.IDENTITY
		customs[i] = Color(rng.randf(), rng.randf(), rng.randf(), rng.randf())
	var mm := _spawn_multimesh(parent, "underwater_motes", _unit_quad, motes_mat, frames, colors, customs, false)
	# Wide custom AABB covering the whole playable + near vista volume so GPU camera-wrapping never culls.
	mm.custom_aabb = AABB(Vector3(-125.0, -30.0, -135.0), Vector3(250.0, 120.0, 240.0))


# --- 10. Enormous Intricately Articulated Whale-Like Leviathan --------------

static func _precompute_whale_spline() -> Dictionary:
	# Sample closed Catmull-Rom spline densely (360 samples) and build cumulative arc-length table
	# so all 14 articulated whale segments follow the exact 3D curve at true arc-length offsets!
	var n := WHALE_WAYPOINTS.size()
	var samples_per_seg := 22
	var total_samples := n * samples_per_seg
	var pts := PackedVector3Array()
	var lens := PackedFloat32Array()
	pts.resize(total_samples)
	lens.resize(total_samples + 1)

	var accum := 0.0
	lens[0] = 0.0
	for i in total_samples:
		var u := float(i) / float(samples_per_seg)
		var seg := int(floorf(u)) % n
		var f: float = u - floorf(u)
		var p0: Vector3 = WHALE_WAYPOINTS[(seg - 1 + n) % n]
		var p1: Vector3 = WHALE_WAYPOINTS[seg]
		var p2: Vector3 = WHALE_WAYPOINTS[(seg + 1) % n]
		var p3: Vector3 = WHALE_WAYPOINTS[(seg + 2) % n]
		pts[i] = _catmull_rom(p0, p1, p2, p3, f)
		if i > 0:
			accum += pts[i].distance_to(pts[i - 1])
			lens[i] = accum
	accum += pts[0].distance_to(pts[total_samples - 1])
	lens[total_samples] = accum
	return {"points": pts, "lengths": lens, "total_length": accum}


static func _sample_whale_spline(arc_s: float) -> Dictionary:
	var pts: PackedVector3Array = _whale_spline.points
	var lens: PackedFloat32Array = _whale_spline.lengths
	var total: float = float(_whale_spline.total_length)
	var s := fposmod(arc_s, total)
	var n := pts.size()

	# Binary search cumulative arc-length table.
	var lo := 0
	var hi := n
	while lo + 1 < hi:
		var mid := (lo + hi) >> 1
		if lens[mid] <= s:
			lo = mid
		else:
			hi = mid

	var s0 := lens[lo]
	var s1 := lens[lo + 1]
	var frac := (s - s0) / maxf(s1 - s0, 0.0001)
	var p0 := pts[lo]
	var p1 := pts[(lo + 1) % n]
	var pos := p0.lerp(p1, frac)

	var p_prev := pts[(lo - 1 + n) % n]
	var p_next := pts[(lo + 2) % n]
	var tan0 := (p1 - p_prev).normalized()
	var tan1 := (p_next - p0).normalized()
	var fwd := tan0.lerp(tan1, frac).normalized()
	return {"pos": pos, "fwd": fwd}


static func _build_whale_rig(parent: Node3D, whale_body_mat: Material, whale_part_mat: Material) -> Dictionary:
	var rig := Node3D.new()
	rig.name = "abyssal_leviathan_whale"
	parent.add_child(rig)

	# 1. Single continuous 31m GPU-skinned organic whale body (cranium -> torso -> dorsal fin -> caudal peduncle)
	#    deformed seamlessly along 12 spine stations in cathedral_whale.gdshader (ZERO segment gaps!).
	var body_mi := _attach_mesh(rig, "whale_body_mesh", _build_whale_continuous_body_mesh(), whale_body_mat)
	body_mi.custom_aabb = AABB(Vector3(-85.0, -10.0, -90.0), Vector3(170.0, 75.0, 170.0))

	# 2. Articulated anchor sockets tracking key spine stations (head/jaw, pectoral shoulders, tail fluke).
	var head_sock := Node3D.new()
	head_sock.name = "whale_head_socket"
	rig.add_child(head_sock)

	var jaw := Node3D.new()
	jaw.name = "whale_lower_jaw"
	jaw.position = Vector3(0.0, -0.58, -0.30)
	head_sock.add_child(jaw)
	_attach_mesh(jaw, "jaw_mesh", _build_whale_jaw_mesh(), whale_part_mat)

	var shoulder_sock := Node3D.new()
	shoulder_sock.name = "whale_shoulder_socket"
	rig.add_child(shoulder_sock)

	var flip_l := Node3D.new()
	flip_l.name = "whale_flipper_l"
	flip_l.position = Vector3(-2.15, -0.78, 0.35)
	shoulder_sock.add_child(flip_l)
	_attach_mesh(flip_l, "flipper_l_mesh", _build_whale_flipper_mesh(-1.0), whale_part_mat)

	var flip_r := Node3D.new()
	flip_r.name = "whale_flipper_r"
	flip_r.position = Vector3(2.15, -0.78, 0.35)
	shoulder_sock.add_child(flip_r)
	_attach_mesh(flip_r, "flipper_r_mesh", _build_whale_flipper_mesh(1.0), whale_part_mat)

	var tail_sock := Node3D.new()
	tail_sock.name = "whale_tail_socket"
	rig.add_child(tail_sock)

	var fluke := Node3D.new()
	fluke.name = "whale_fluke"
	# Seated in the end of the body, with a wrist over the joint: a beating tail
	# would otherwise open a gap behind the last ring.
	fluke.position = Vector3(0.0, 0.0, 0.35)
	tail_sock.add_child(fluke)
	_attach_mesh(tail_sock, "wrist_mesh", _build_whale_wrist_mesh(), whale_part_mat)
	_attach_mesh(fluke, "fluke_mesh", _build_whale_fluke_mesh(), whale_part_mat)

	var spine_pos := PackedVector4Array()
	var spine_up := PackedVector4Array()
	spine_pos.resize(12)
	spine_up.resize(12)

	return {
		"rig": rig,
		"body_mi": body_mi,
		"head_sock": head_sock,
		"jaw": jaw,
		"shoulder_sock": shoulder_sock,
		"flip_l": flip_l,
		"flip_r": flip_r,
		"tail_sock": tail_sock,
		"fluke": fluke,
		"spine_pos": spine_pos,
		"spine_up": spine_up,
	}


static func _animate_whale(whale_rig: Dictionary, whale_body_mat: ShaderMaterial, along: float, t: float, done_eased: float) -> void:
	if whale_rig.is_empty():
		return
	# Start right approaching the hero overhead glass tunnel pass at t = 0!
	var snout_s := _snout(along, done_eased)

	var swim_freq := 1.38
	var swim_phase := t * swim_freq

	# Compute smooth banking roll from heading curvature at snout.
	var h_sample := _sample_whale_spline(snout_s)
	var h_fwd: Vector3 = h_sample.fwd
	var h_ahead := _sample_whale_spline(snout_s + 5.5)
	var h_ahead_fwd: Vector3 = h_ahead.fwd
	var turn_vec: Vector3 = h_ahead_fwd - h_fwd
	var bank_roll := clampf(turn_vec.dot(h_fwd.cross(Vector3.UP).normalized()) * 1.15, -0.32, 0.32)

	# Sample 12 continuous spine stations spanning 31.0m from snout (+6.2) to caudal wrist (-24.8)!
	var spine_pos: PackedVector4Array = whale_rig.spine_pos
	var spine_up: PackedVector4Array = whale_rig.spine_up
	var step_s := 31.0 / 11.0
	var station_fwd: Array[Vector3] = []
	var station_pos: Array[Vector3] = []
	var station_roll: Array[float] = []
	station_fwd.resize(12)
	station_pos.resize(12)
	station_roll.resize(12)

	for i in 12:
		var lag_s := snout_s - float(i) * step_s
		var sc := _sample_whale_spline(lag_s)
		var pos: Vector3 = sc.pos
		var fwd: Vector3 = sc.fwd
		var frac := float(i) / 11.0

		var wave_lag := swim_phase - float(i) * 0.56
		var vert_amp := 0.16 + frac * frac * 1.48
		var lat_amp := 0.06 + frac * 0.28
		var right_v := fwd.cross(Vector3.UP)
		if right_v.length_squared() < 0.001:
			right_v = Vector3.RIGHT
		else:
			right_v = right_v.normalized()
		var up_v := right_v.cross(fwd).normalized()

		pos += up_v * (sin(wave_lag) * vert_amp) + right_v * (cos(wave_lag * 0.5) * lat_amp)
		var roll_i := bank_roll * (1.0 - frac * 0.45)
		var b_i := _whale_basis(fwd, roll_i)

		station_pos[i] = pos
		station_fwd[i] = fwd
		station_roll[i] = roll_i
		spine_pos[i] = Vector4(pos.x, pos.y, pos.z, 1.0)
		spine_up[i] = Vector4(b_i.y.x, b_i.y.y, b_i.y.z, 0.0)

	whale_body_mat.set_shader_parameter("u_spine_pos", spine_pos)
	whale_body_mat.set_shader_parameter("u_spine_up", spine_up)

	# Sync articulated sockets onto exact spine stations:
	# - Head/Jaw socket sits at z = +0.5 -> station 2.02 (lerp 2 -> 1)
	var head_pos := station_pos[2].lerp(station_pos[1], 0.08)
	var head_fwd := (station_pos[1] - station_pos[3]).normalized()
	var head_sock: Node3D = whale_rig.head_sock
	head_sock.transform = Transform3D(_whale_basis(head_fwd, station_roll[2]), head_pos)
	var jaw: Node3D = whale_rig.jaw
	jaw.rotation.x = 0.042 + 0.036 * sin(t * 0.52)

	# - Pectoral shoulder socket sits at z = -2.25 -> station 3.0
	var sh_fwd := (station_pos[2] - station_pos[4]).normalized()
	var shoulder_sock: Node3D = whale_rig.shoulder_sock
	shoulder_sock.transform = Transform3D(_whale_basis(sh_fwd, station_roll[3]), station_pos[3])

	var flap := sin(swim_phase * 0.65 - 0.5) * 0.28
	var feather := cos(swim_phase * 0.65 - 0.5) * 0.14
	var flip_l: Node3D = whale_rig.flip_l
	var flip_r: Node3D = whale_rig.flip_r
	flip_l.rotation = Vector3(feather, 0.18, -0.18 + flap)
	flip_r.rotation = Vector3(feather, -0.18, 0.18 - flap)

	# - Crescent tail fluke socket sits at z = -24.8 -> station 11.0
	var tail_fwd := (station_pos[10] - station_pos[11]).normalized()
	var tail_sock: Node3D = whale_rig.tail_sock
	tail_sock.transform = Transform3D(_whale_basis(tail_fwd, station_roll[11]), station_pos[11])
	var fluke: Node3D = whale_rig.fluke
	fluke.rotation.x = cos(swim_phase - 11.0 * 0.56) * 0.36


static func _snout(along: float, done_eased: float) -> float:
	var total: float = float(_whale_spline.total_length)
	return total * 0.045 + (along * (1.0 + done_eased * 0.14) / WHALE_LOOP_SECONDS) * total


## For cathedral_whale.gd: how long the round is, how far along it the snout
## is, where that is in the world, and which part of the round passes nearest.
static func whale_path() -> float:
	return float(_whale_spline.total_length)


static func whale_arc(runtime: Dictionary) -> float:
	return fposmod(_snout(float(runtime.time) + float(runtime.get("whale_time", 0.0)), _smoothstep(0.0, 1.0, float(runtime.done))), whale_path())


static func whale_position(runtime: Dictionary) -> Vector3:
	return _sample_whale_spline(whale_arc(runtime)).pos


static func nearest_arc(from: Vector3) -> float:
	var pts: PackedVector3Array = _whale_spline.points
	var best := INF
	var arc := 0.0
	for i in pts.size():
		var away := Vector2(pts[i].x - from.x, pts[i].z - from.z).length()
		if away < best:
			best = away
			arc = _whale_spline.lengths[i]
	return arc


static func _whale_basis(fwd: Vector3, roll: float) -> Basis:
	# Local whale meshes face +Z (rostrum forward, tail -Z), +Y up, +X right.
	var z_axis := fwd.normalized()
	var x_axis := Vector3.UP.cross(z_axis)
	if x_axis.length_squared() < 0.0001:
		x_axis = Vector3.RIGHT
	else:
		x_axis = x_axis.normalized()
	var y_axis := z_axis.cross(x_axis).normalized()
	var b := Basis(x_axis, y_axis, z_axis)
	return b * Basis(Vector3.BACK, roll)


# --- Sculpted Procedural Whale Mesh Builders --------------------------------

static func _build_whale_continuous_body_mesh() -> ArrayMesh:
	# Single seamless 31-meter sculpted organic Leviathan body (z = +6.2 snout tip -> -24.8 caudal wrist).
	# 26 longitudinal anatomical stations x 18 radial vertices, smooth normals, arched mysticete rostrum,
	# recessed eyes & brow ridges, dorsal barnacle keel, falcate dorsal fin & ventral pelvic fins!
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)

	# [z, rx, ry_top, ry_bot, y_off]
	var rings: Array = [
		[6.2,   0.14, 0.16, 0.08, -0.02],  # snout tip
		[5.4,   0.62, 0.56, 0.24,  0.08],
		[4.3,   1.18, 1.08, 0.48,  0.18],
		[3.0,   1.72, 1.64, 0.92,  0.22],
		[1.6,   2.16, 2.12, 1.52,  0.16],  # eye & brow station
		[0.2,   2.40, 2.34, 1.98,  0.06],  # cranium / jaw hinge
		[-1.3,  2.54, 2.46, 2.22,  0.00],  # neck swell
		[-2.8,  2.62, 2.52, 2.34, -0.02],  # broad pectoral chest
		[-4.5,  2.52, 2.42, 2.24, -0.02],
		[-6.4,  2.32, 2.24, 2.04,  0.00],
		[-8.4,  2.06, 2.00, 1.80,  0.02],  # dorsal fin base
		[-10.4, 1.78, 1.74, 1.56,  0.02],
		[-12.4, 1.52, 1.50, 1.34,  0.00],
		[-14.4, 1.28, 1.30, 1.14,  0.00],
		[-16.4, 1.06, 1.14, 0.96,  0.00],  # pelvic fin zone
		[-18.4, 0.86, 0.98, 0.82,  0.00],
		[-20.4, 0.68, 0.84, 0.70,  0.00],  # muscular caudal peduncle
		[-22.4, 0.52, 0.70, 0.58,  0.00],
		[-24.0, 0.40, 0.56, 0.46,  0.00],
		[-24.8, 0.34, 0.46, 0.38,  0.00],  # fluke wrist
	]
	var rad_segs := 18
	var ring_pts: Array = []
	var ring_cols: Array = []
	for rg in rings:
		var z: float = float(rg[0])
		var rx: float = float(rg[1])
		var ryt: float = float(rg[2])
		var ryb: float = float(rg[3])
		var yoff: float = float(rg[4])
		var pts: Array[Vector3] = []
		var cols: Array[Color] = []
		for j in rad_segs:
			var a := TAU * float(j) / float(rad_segs)
			var ca := cos(a)
			var sa := sin(a)
			var ry := ryt if sa >= 0.0 else ryb
			# Supraorbital brow swell near eye station z = 1.6
			var brow := 0.24 * exp(-pow((z - 1.5) * 0.75, 2.0)) * smoothstep_f(0.55, 0.95, absf(ca)) * maxf(0.0, sa)
			# Subtle organic dorsal keel ridge running from brow to caudal peduncle
			var keel := 0.22 * smoothstep_f(0.80, 1.0, sa) * smoothstep_f(5.5, 1.0, z) * smoothstep_f(-24.2, -20.0, z)
			var p := Vector3(ca * (rx + brow), yoff + sa * ry + keel, z)
			var ventral := clampf(-sa * 0.88 + 0.14, 0.0, 1.0)
			var bio := 0.48 if (absf(sa + 0.04) < 0.26 and z < 3.6 and z > -21.0) else 0.0
			var barnacle := clampf(smoothstep_f(0.68, 1.0, sa) * 0.80 + (0.65 if z > 3.6 else 0.0), 0.0, 1.0)
			pts.append(p)
			cols.append(Color(ventral, bio, barnacle, 0.0))
		ring_pts.append(pts)
		ring_cols.append(cols)

	_st_loft_rings(st, ring_pts, ring_cols, true, true)

	# Haunting recessed abyssal amber eyes & protective sculpted brow ridges (z = 1.6)!
	for sx: float in [-1.0, 1.0]:
		_st_sculpted_ellipsoid(st, Vector3(sx * 2.12, 0.44, 1.62), Vector3(0.20, 0.17, 0.30), 8, 6, Color(0.0, 1.0, 0.0, 0.0))
		_st_sculpted_ellipsoid(st, Vector3(sx * 2.16, 0.74, 1.58), Vector3(0.32, 0.18, 0.68), 8, 6, Color(0.0, 0.0, 0.95, 0.0))

	# Ancient dorsal barnacle-crested ridge bosses along brow & mid-back.
	for bi in 6:
		var bz := 1.2 - float(bi) * 2.6
		var by := 2.38 - float(bi) * 0.10
		if bi >= 4:
			bz -= 4.2
			by = 1.52 - float(bi - 4) * 0.22
		_st_sculpted_ellipsoid(st, Vector3(0.0, by, bz), Vector3(0.28, 0.36, 0.68), 6, 5, Color(0.0, 0.22, 0.95, 0.0))

	# Sweeping falcate dorsal fin seamlessly rooted on mid-back (z = -8.4..-11.6)!
	_st_dorsal_fin_at(st, Vector3(0.0, 1.85, -9.2), 3.1, 3.6)

	# Paired ventral pelvic stabilizing fins seamlessly rooted on rear torso (z = -16.4)!
	for sx: float in [-1.0, 1.0]:
		_st_small_fin(st, Vector3(sx * 0.98, -0.72, -16.4), sx, 2.4, 1.6)

	st.generate_normals()
	return st.commit()


static func _build_whale_jaw_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	var rings: Array = [
		[-0.9, 2.02, 0.42, 1.32, 0.0],
		[0.6,  1.86, 0.40, 1.20, 0.05],
		[2.1,  1.50, 0.34, 0.92, 0.12],
		[3.5,  1.04, 0.26, 0.60, 0.16],
		[4.7,  0.52, 0.16, 0.30, 0.18],
		[5.4,  0.14, 0.08, 0.12, 0.18],
	]
	var rad_segs := 14
	var ring_pts: Array = []
	var ring_cols: Array = []
	for rg in rings:
		var z: float = float(rg[0])
		var rx: float = float(rg[1])
		var ryt: float = float(rg[2])
		var ryb: float = float(rg[3])
		var yoff: float = float(rg[4])
		var pts: Array[Vector3] = []
		var cols: Array[Color] = []
		for j in rad_segs:
			var a := TAU * float(j) / float(rad_segs)
			var ca := cos(a)
			var sa := sin(a)
			var ry := ryt if sa >= 0.0 else ryb
			pts.append(Vector3(ca * rx, yoff + sa * ry, z))
			var ventral := clampf(-sa * 0.8 + 0.55, 0.0, 1.0)
			var barn := 0.85 if z > 3.6 else 0.25
			cols.append(Color(ventral, 0.0, barn, 0.0))
		ring_pts.append(pts)
		ring_cols.append(cols)
	_st_loft_rings(st, ring_pts, ring_cols, true, true)
	st.generate_normals()
	return st.commit()


static func _st_dorsal_fin_at(st: SurfaceTool, root_pos: Vector3, height: float, chord: float) -> void:
	var stations: Array = [
		[0.0,  0.0, chord,       0.38],
		[0.35, -0.5, chord * 0.72, 0.26],
		[0.72, -1.3, chord * 0.44, 0.15],
		[1.0,  -2.1, chord * 0.16, 0.06],
	]
	var prof_n := 8
	var ring_pts: Array = []
	var ring_cols: Array = []
	for sp in stations:
		var h_frac: float = float(sp[0])
		var sz: float = float(sp[1])
		var ch: float = float(sp[2])
		var th: float = float(sp[3])
		var y := root_pos.y + h_frac * height
		var pts: Array[Vector3] = []
		var cols: Array[Color] = []
		for j in prof_n:
			var a := TAU * float(j) / float(prof_n)
			pts.append(Vector3(root_pos.x + sin(a) * th, y, root_pos.z + sz + cos(a) * ch * 0.5))
			cols.append(Color(0.0, 0.35 * h_frac, 0.75 * maxf(0.0, cos(a)), h_frac))
		ring_pts.append(pts)
		ring_cols.append(cols)
	_st_loft_rings(st, ring_pts, ring_cols, false, true)


static func _build_whale_flipper_mesh(side_sgn: float) -> ArrayMesh:
	# Sweeping 7.2m humpback-inspired hydrofoil pectoral wing with knuckle tubercles & thin trailing edge!
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)

	# [span_x, sweep_z, chord, thick, droop_y]
	var stations: Array = [
		[0.0,  0.4, 2.6, 0.52,  0.00],
		[1.4, -0.3, 2.3, 0.42, -0.18],
		[2.9, -1.2, 1.9, 0.32, -0.36],
		[4.4, -2.3, 1.5, 0.24, -0.48],
		[5.8, -3.5, 1.0, 0.16, -0.52],
		[7.1, -4.7, 0.35, 0.08, -0.45],
	]
	var prof_n := 10
	var ring_pts: Array = []
	var ring_cols: Array = []
	for si in stations.size():
		var sp: Array = stations[si]
		var frac := float(si) / float(stations.size() - 1)
		var sx: float = side_sgn * float(sp[0])
		var sz: float = float(sp[1])
		var chord: float = float(sp[2])
		var thick: float = float(sp[3])
		var dy: float = float(sp[4])
		# Humpback leading-edge scalloped tubercles!
		var tubercle := 0.24 * (0.5 + 0.5 * sin(frac * PI * 7.0)) * (1.0 - frac * 0.5)
		var pts: Array[Vector3] = []
		var cols: Array[Color] = []
		for j in prof_n:
			var a := TAU * float(j) / float(prof_n)
			var ca := cos(a) # +1 = leading edge (+Z), -1 = trailing edge (-Z)
			var sa := sin(a) # +1 = dorsal top, -1 = ventral bottom
			var z_loc := sz + ca * chord * 0.5 + (tubercle if ca > 0.4 else 0.0)
			var y_loc := dy + sa * thick * (1.0 - maxf(0.0, -ca) * 0.55)
			pts.append(Vector3(sx, y_loc, z_loc))
			var ventral := 0.78 if sa < 0.0 else 0.05
			var bio := 0.55 if (frac > 0.35 and ca > 0.35) else 0.0
			var barn := 0.92 if ca > 0.55 else 0.10
			var flex := clampf(frac * 0.85 + maxf(0.0, -ca) * 0.45, 0.0, 1.0)
			cols.append(Color(ventral, bio, barn, flex))
		ring_pts.append(pts)
		ring_cols.append(cols)

	_st_loft_rings(st, ring_pts, ring_cols, true, true)
	st.generate_normals()
	return st.commit()


static func _build_whale_wrist_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	var ring_pts: Array = []
	var ring_cols: Array = []
	# [z, half width, half height]
	for rg: Array in [[1.5, .30, .42], [.8, .39, .52], [.0, .40, .50], [-.7, .38, .42], [-1.3, .26, .28], [-1.7, .06, .08]]:
		var pts: Array[Vector3] = []
		var cols: Array[Color] = []
		for j in 14:
			var a := TAU * float(j) / 14.0
			pts.append(Vector3(cos(a) * float(rg[1]), sin(a) * float(rg[2]), float(rg[0])))
			cols.append(Color(.65 if sin(a) < 0.0 else 0.0, 0.0, 0.0, 0.0))
		ring_pts.append(pts)
		ring_cols.append(cols)
	_st_loft_rings(st, ring_pts, ring_cols, true, true)
	st.generate_normals()
	return st.commit()


static func _build_whale_fluke_mesh() -> ArrayMesh:
	# Enormous 9.6m twin-lobed crescent marine tail fluke with central median notch!
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)

	for side_sgn: float in [-1.0, 1.0]:
		var stations: Array = [
			[0.0,  0.0, 1.55, 0.38],
			[1.1, -0.5, 2.25, 0.28],
			[2.4, -1.3, 2.10, 0.20],
			[3.7, -2.3, 1.55, 0.13],
			[4.8, -3.5, 0.55, 0.06],
		]
		var prof_n := 8
		var ring_pts: Array = []
		var ring_cols: Array = []
		for si in stations.size():
			var sp: Array = stations[si]
			var frac := float(si) / float(stations.size() - 1)
			var sx: float = side_sgn * float(sp[0])
			var sz: float = float(sp[1])
			var chord: float = float(sp[2])
			var thick: float = float(sp[3])
			var pts: Array[Vector3] = []
			var cols: Array[Color] = []
			for j in prof_n:
				var a := TAU * float(j) / float(prof_n)
				var ca := cos(a)
				var sa := sin(a)
				var z_loc := sz + ca * chord * 0.5 - 0.55
				var y_loc := sa * thick
				pts.append(Vector3(sx, y_loc, z_loc))
				var ventral := 0.65 if sa < 0.0 else 0.0
				var bio := 0.60 if frac > 0.55 else 0.0
				var barn := 0.65 if ca > 0.5 and si > 0 else 0.0
				var flex := clampf(0.35 + frac * 0.65, 0.0, 1.0)
				cols.append(Color(ventral, bio, barn, flex))
			ring_pts.append(pts)
			ring_cols.append(cols)
		_st_loft_rings(st, ring_pts, ring_cols, true, true)

	st.generate_normals()
	return st.commit()


static func _st_small_fin(st: SurfaceTool, root_pos: Vector3, sgn: float, span: float, chord: float) -> void:
	var stations: Array = [
		[0.0,  0.0, chord,       0.18],
		[0.5, -0.5, chord * 0.68, 0.12],
		[1.0, -1.2, chord * 0.20, 0.05],
	]
	var prof_n := 6
	var ring_pts: Array = []
	var ring_cols: Array = []
	for sp in stations:
		var frac: float = float(sp[0])
		var sz: float = float(sp[1])
		var ch: float = float(sp[2])
		var th: float = float(sp[3])
		var pts: Array[Vector3] = []
		var cols: Array[Color] = []
		for j in prof_n:
			var a := TAU * float(j) / float(prof_n)
			pts.append(root_pos + Vector3(sgn * frac * span, sin(a) * th - frac * 0.35, sz + cos(a) * ch * 0.5))
			cols.append(Color(0.5, 0.25 * frac, 0.3, 0.35 + frac * 0.65))
		ring_pts.append(pts)
		ring_cols.append(cols)
	_st_loft_rings(st, ring_pts, ring_cols, false, true)


static func _st_loft_rings(st: SurfaceTool, ring_pts: Array, ring_cols: Array, cap_start: bool, cap_end: bool) -> void:
	var n_rings := ring_pts.size()
	if n_rings < 2:
		return
	var segs: int = (ring_pts[0] as Array).size()
	for ri in n_rings - 1:
		var r0: Array = ring_pts[ri]
		var r1: Array = ring_pts[ri + 1]
		var c0: Array = ring_cols[ri]
		var c1: Array = ring_cols[ri + 1]
		for j in segs:
			var jn := (j + 1) % segs
			var p00: Vector3 = r0[j]
			var p01: Vector3 = r0[jn]
			var p10: Vector3 = r1[j]
			var p11: Vector3 = r1[jn]
			var col00: Color = c0[j]
			var col01: Color = c0[jn]
			var col10: Color = c1[j]
			var col11: Color = c1[jn]
			_st_tri_col(st, p00, p10, p11, col00, col10, col11)
			_st_tri_col(st, p00, p11, p01, col00, col11, col01)

	if cap_start:
		var r0: Array = ring_pts[0]
		var c0: Array = ring_cols[0]
		var center := Vector3.ZERO
		for p: Vector3 in r0:
			center += p
		center /= float(segs)
		for j in segs:
			var jn := (j + 1) % segs
			_st_tri_col(st, center, r0[j], r0[jn], c0[j], c0[j], c0[jn])

	if cap_end:
		var rn: Array = ring_pts[n_rings - 1]
		var cn: Array = ring_cols[n_rings - 1]
		var center := Vector3.ZERO
		for p: Vector3 in rn:
			center += p
		center /= float(segs)
		for j in segs:
			var jn := (j + 1) % segs
			_st_tri_col(st, center, rn[jn], rn[j], cn[j], cn[jn], cn[j])


static func _st_sculpted_ellipsoid(st: SurfaceTool, center: Vector3, radii: Vector3, segs_u: int, segs_v: int, col: Color) -> void:
	for iv in segs_v:
		var v0 := -PI * 0.5 + PI * float(iv) / float(segs_v)
		var v1 := -PI * 0.5 + PI * float(iv + 1) / float(segs_v)
		var cv0 := cos(v0)
		var sv0 := sin(v0)
		var cv1 := cos(v1)
		var sv1 := sin(v1)
		for iu in segs_u:
			var u0 := TAU * float(iu) / float(segs_u)
			var u1 := TAU * float(iu + 1) / float(segs_u)
			var p00 := center + Vector3(cos(u0) * cv0 * radii.x, sv0 * radii.y, sin(u0) * cv0 * radii.z)
			var p10 := center + Vector3(cos(u1) * cv0 * radii.x, sv0 * radii.y, sin(u1) * cv0 * radii.z)
			var p11 := center + Vector3(cos(u1) * cv1 * radii.x, sv1 * radii.y, sin(u1) * cv1 * radii.z)
			var p01 := center + Vector3(cos(u0) * cv1 * radii.x, sv1 * radii.y, sin(u0) * cv1 * radii.z)
			_st_tri_col(st, p00, p10, p11, col, col, col)
			_st_tri_col(st, p00, p11, p01, col, col, col)


# --- Sculpted Procedural Flora & Fish Meshes --------------------------------

static func _build_flora_ribbon_mesh() -> ArrayMesh:
	# Multi-segment vertical ribbon card (width 1.0, height 1.0, 9 vertical subdivisions)
	# so GPU vertex-shader underwater current sway bends kelp & coral fans smoothly!
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := 9
	var white := Color(1, 1, 1, 1)
	for i in rows:
		var v0 := float(i) / float(rows)
		var v1 := float(i + 1) / float(rows)
		var p00 := Vector3(-0.5, v0, 0.0)
		var p10 := Vector3(0.5, v0, 0.0)
		var p11 := Vector3(0.5, v1, 0.0)
		var p01 := Vector3(-0.5, v1, 0.0)
		_st_tri_uv_col(st, p00, p10, p11, Vector2(0.0, v0), Vector2(1.0, v0), Vector2(1.0, v1), white)
		_st_tri_uv_col(st, p00, p11, p01, Vector2(0.0, v0), Vector2(1.0, v1), Vector2(0.0, v1), white)
	st.generate_normals()
	return st.commit()


static func _build_fish_mesh() -> ArrayMesh:
	# Streamlined low-poly pelagic fish (nose at +Z = +0.5, forked tail at -Z = -0.5, dorsal fin on top).
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var white := Color(1, 1, 1, 1)

	var nose := Vector3(0.0, 0.0, 0.50)
	var mid_top := Vector3(0.0, 0.20, 0.08)
	var mid_bot := Vector3(0.0, -0.17, 0.06)
	var mid_l := Vector3(-0.11, 0.0, 0.10)
	var mid_r := Vector3(0.11, 0.0, 0.10)
	var wrist := Vector3(0.0, 0.0, -0.26)
	var tail_top := Vector3(0.0, 0.22, -0.52)
	var tail_mid := Vector3(0.0, 0.0, -0.40)
	var tail_bot := Vector3(0.0, -0.20, -0.52)
	var dorsal_tip := Vector3(0.0, 0.34, -0.10)

	# Front fusiform diamond hull
	_st_tri_col(st, nose, mid_r, mid_top, white, white, white)
	_st_tri_col(st, nose, mid_top, mid_l, white, white, white)
	_st_tri_col(st, nose, mid_bot, mid_r, white, white, white)
	_st_tri_col(st, nose, mid_l, mid_bot, white, white, white)
	# Rear tapering body
	_st_tri_col(st, mid_top, mid_r, wrist, white, white, white)
	_st_tri_col(st, mid_l, mid_top, wrist, white, white, white)
	_st_tri_col(st, mid_r, mid_bot, wrist, white, white, white)
	_st_tri_col(st, mid_bot, mid_l, wrist, white, white, white)
	# Forked tail fluke
	_st_tri_col(st, wrist, tail_mid, tail_top, white, white, white)
	_st_tri_col(st, wrist, tail_bot, tail_mid, white, white, white)
	# Swept dorsal fin
	_st_tri_col(st, mid_top, wrist, dorsal_tip, white, white, white)

	st.generate_normals()
	return st.commit()


# --- Gothic Procedural Architecture Builders --------------------------------

static func _sec_gothic_house(
	sec: Dictionary,
	base_pos: Vector3,
	w: float,
	h: float,
	d: float,
	yaw: float,
	has_spire: bool,
	has_turret: bool,
	rng: RandomNumberGenerator
) -> void:
	# Complete drowned Gothic townhouse: battered stone foundation, main ashlar body with glowing
	# golden lancet windows, corbelled overhanging upper story, steep pitched slate gable roof,
	# Gothic chimney/dormer, optional corner belfry turret & hanging golden lantern!
	var tilt_x := rng.randf_range(-0.045, 0.045)
	var tilt_z := rng.randf_range(-0.045, 0.045)
	var rot := Vector3(tilt_x, yaw, tilt_z)
	var b := Basis.from_euler(rot)

	var stone := Color(rng.randf_range(0.76, 0.96), rng.randf_range(0.86, 0.98), rng.randf_range(0.88, 1.0), rng.randf())
	var stone_dark := Color(stone.r * 0.78, stone.g * 0.80, stone.b * 0.84, stone.a)
	var slate := Color(rng.randf_range(0.74, 0.92), rng.randf_range(0.86, 0.98), rng.randf_range(0.92, 1.0), stone.a)
	var bronze := Color(0.94, 0.90, 0.82, stone.a)
	var gold_lit := Color(1.0, 0.96, 0.86, stone.a)

	# 1. Battered foundation plinth
	var plinth_h := h * 0.24
	_sec_box(sec, base_pos + b * Vector3(0.0, plinth_h * 0.5, 0.0), Vector3(w * 1.08, plinth_h, d * 1.08), rot, stone_dark, MAT_STONE, EM_NONE)

	# 2. Main stone townhouse body with procedural pointed-arch golden windows!
	var mid_h := h * 0.44
	var mid_y := plinth_h + mid_h * 0.5
	_sec_box(sec, base_pos + b * Vector3(0.0, mid_y, 0.0), Vector3(w, mid_h, d), rot, stone, MAT_STONE, EM_WINDOWS)

	# 3. Corbelled overhanging Gothic upper story (distinctive medieval silhouette!)
	var top_h := h * 0.32
	var top_y := plinth_h + mid_h + top_h * 0.5
	_sec_box(sec, base_pos + b * Vector3(0.0, top_y, 0.0), Vector3(w * 1.09, top_h, d * 1.09), rot, stone, MAT_STONE, EM_WINDOWS)
	# Cornice string-course band
	_sec_box(sec, base_pos + b * Vector3(0.0, plinth_h + mid_h, 0.0), Vector3(w * 1.14, 0.65, d * 1.14), rot, stone_dark, MAT_STONE, EM_NONE)

	# 4. Steep Gothic pitched slate roof + front/back triangular crow-stepped gables!
	var roof_h := maxf(5.5, w * rng.randf_range(0.68, 0.96))
	var eave_y := plinth_h + mid_h + top_h
	_sec_gable_roof(sec, base_pos + b * Vector3(0.0, eave_y, 0.0), w * 1.14, roof_h, d * 1.14, yaw, slate, stone)

	# Finial cresting on both gable peaks
	for gz: float in [-d * 0.54, d * 0.54]:
		_sec_cyl(sec, base_pos + b * Vector3(0.0, eave_y + roof_h + 1.1, gz), 0.16, 0.03, 2.4, 5, rot, bronze, MAT_BRONZE, EM_NONE)

	# Gothic side chimney or tall lancet spirelet
	if has_spire:
		var sp_h := rng.randf_range(8.5, 16.5)
		var sp_r := minf(w, d) * 0.22
		_sec_cyl(sec, base_pos + b * Vector3(0.0, eave_y + roof_h * 0.5 + sp_h * 0.22, 0.0), sp_r * 0.9, sp_r * 0.8, sp_h * 0.44, 6, rot, stone, MAT_STONE, EM_WINDOWS)
		_sec_cyl(sec, base_pos + b * Vector3(0.0, eave_y + roof_h * 0.5 + sp_h * 0.72, 0.0), sp_r * 0.95, 0.08, sp_h * 0.65, 6, rot, slate, MAT_SLATE, EM_NONE)
		_sec_cyl(sec, base_pos + b * Vector3(0.0, eave_y + roof_h * 0.5 + sp_h * 1.10, 0.0), 0.12, 0.03, 2.8, 5, rot, bronze, MAT_BRONZE, EM_NONE)

	# Optional cantilevered Gothic corner bartizan turret with glowing lantern oculus!
	if has_turret:
		var tx := w * 0.52 * (1.0 if rng.randf() > 0.5 else -1.0)
		var tz := d * 0.46
		var tur_y := plinth_h + mid_h * 0.85
		var tur_h := top_h + 4.5
		_sec_cyl(sec, base_pos + b * Vector3(tx, tur_y + tur_h * 0.5, tz), 1.45, 1.55, tur_h, 8, rot, stone, MAT_STONE, EM_WINDOWS)
		_sec_cyl(sec, base_pos + b * Vector3(tx, tur_y + tur_h + 2.8, tz), 1.75, 0.08, 5.8, 8, rot, slate, MAT_SLATE, EM_NONE)
		_sec_box(sec, base_pos + b * Vector3(tx, tur_y + tur_h - 1.2, tz + 1.2), Vector3(0.75, 1.15, 0.45), rot, gold_lit, MAT_BRONZE, EM_LANTERN)


static func _sec_gable_roof(
	sec: Dictionary,
	eave_center: Vector3,
	w: float,
	h: float,
	d: float,
	yaw: float,
	roof_col: Color,
	gable_col: Color
) -> void:
	sec.has_geo = true
	var st: SurfaceTool = sec.st
	var b := Basis(Vector3.UP, yaw)
	var hw := w * 0.5
	var hd := d * 0.5
	var uv_slate := Vector2(MAT_SLATE, EM_NONE)
	var uv_stone := Vector2(MAT_STONE, EM_NONE)

	var fl := eave_center + b * Vector3(-hw, 0.0, hd)
	var fr := eave_center + b * Vector3(hw, 0.0, hd)
	var bl := eave_center + b * Vector3(-hw, 0.0, -hd)
	var br := eave_center + b * Vector3(hw, 0.0, -hd)
	var rf := eave_center + b * Vector3(0.0, h, hd)
	var rb := eave_center + b * Vector3(0.0, h, -hd)

	# Left & right steep pitched slate slopes
	_st_quad_mat(st, bl, fl, rf, rb, roof_col, uv_slate)
	_st_quad_mat(st, fr, br, rb, rf, roof_col, uv_slate)
	# Front & back triangular Gothic stone gables
	_st_tri_mat(st, fl, fr, rf, gable_col, uv_stone)
	_st_tri_mat(st, br, bl, rb, gable_col, uv_stone)


static func _sec_pointed_arch(
	sec: Dictionary,
	p_left: Vector3,
	p_right: Vector3,
	arch_h: float,
	thick: float,
	depth: float,
	col: Color
) -> void:
	# Multi-segment true pointed Gothic arch spanning from p_left to p_right, rising by arch_h!
	var span := p_right - p_left
	var half_span := span.length() * 0.5
	if half_span < 0.2:
		return
	var dir_x := span.normalized()
	var mid := (p_left + p_right) * 0.5
	var steps := 9
	for side: int in [-1, 1]:
		var sgn := float(side)
		var prev := mid + dir_x * (sgn * half_span)
		for i in range(1, steps + 1):
			var f := float(i) / float(steps)
			# Pointed ogival Gothic curve (steeper near peak than semicircular!).
			var x_off := sgn * half_span * (1.0 - pow(f, 0.82))
			var y_off := arch_h * sin(f * PI * 0.5)
			var cur := mid + dir_x * x_off + Vector3(0.0, y_off, 0.0)
			_sec_beam(sec, prev, cur, thick, depth, col, MAT_STONE, EM_NONE)
			prev = cur


static func _sec_pointed_arch_fill(
	sec: Dictionary,
	p_left: Vector3,
	p_right: Vector3,
	arch_h: float,
	col: Color,
	mat_type: float,
	em_mode: float
) -> void:
	# Pointed-arch planar Gothic stained-glass fill matching _sec_pointed_arch exactly!
	sec.has_geo = true
	var st: SurfaceTool = sec.st
	var span := p_right - p_left
	var half_span := span.length() * 0.5
	if half_span < 0.1:
		return
	var dir_x := span.normalized()
	var mid := (p_left + p_right) * 0.5
	var uv2 := Vector2(mat_type, em_mode)
	var steps := 9
	var prev_l := mid - dir_x * half_span
	var prev_r := mid + dir_x * half_span
	for i in range(1, steps + 1):
		var f := float(i) / float(steps)
		var x_off := half_span * (1.0 - pow(f, 0.82))
		var y_off := arch_h * sin(f * PI * 0.5)
		var cur_l := mid - dir_x * x_off + Vector3(0.0, y_off, 0.0)
		var cur_r := mid + dir_x * x_off + Vector3(0.0, y_off, 0.0)
		# Godot CW front-face winding facing +Z (and double-sided for rear cathedral views).
		_st_quad_mat(st, prev_l, cur_l, cur_r, prev_r, col, uv2)
		prev_l = cur_l
		prev_r = cur_r


static func _sec_flying_buttress(
	sec: Dictionary,
	p_outer: Vector3,
	p_inner: Vector3,
	arch_lift: float,
	thick: float,
	col: Color
) -> void:
	var steps := 5
	var prev := p_outer
	for i in range(1, steps + 1):
		var f := float(i) / float(steps)
		var cur := p_outer.lerp(p_inner, f) + Vector3(0.0, sin(f * PI) * arch_lift, 0.0)
		_sec_beam(sec, prev, cur, thick, thick * 1.15, col, MAT_STONE, EM_NONE)
		prev = cur


static func _sec_street_lamp(sec: Dictionary, base_pos: Vector3, height: float, arm_dir_x: float) -> void:
	var bronze := Color(0.88, 0.86, 0.78, 0.25)
	var gold_lit := Color(1.0, 0.96, 0.84, 0.20)
	_sec_cyl(sec, base_pos + Vector3(0.0, height * 0.5, 0.0), 0.28, 0.14, height, 6, Vector3.ZERO, bronze, MAT_BRONZE, EM_NONE)
	var top := base_pos + Vector3(0.0, height, 0.0)
	var tip := top + Vector3(arm_dir_x * 1.35, 0.35, 0.0)
	_sec_strut(sec, top, tip, 0.11, bronze)
	_sec_box(sec, tip - Vector3(0.0, 0.65, 0.0), Vector3(0.58, 0.85, 0.58), Vector3.ZERO, gold_lit, MAT_BRONZE, EM_LANTERN)
	_sec_cyl(sec, tip - Vector3(0.0, 0.12, 0.0), 0.48, 0.06, 0.45, 6, Vector3.ZERO, bronze, MAT_BRONZE, EM_NONE)


static func _sec_catenary_chain(
	sec: Dictionary,
	p_a: Vector3,
	p_b: Vector3,
	sag: float,
	segs: int,
	col: Color
) -> void:
	var prev := p_a
	for i in range(1, segs + 1):
		var f := float(i) / float(segs)
		var sway_w := sin(f * PI)
		var cur := p_a.lerp(p_b, f) - Vector3(0.0, sag * sway_w, 0.0)
		var c := Color(col.r, col.g, col.b, sway_w)
		_sec_beam(sec, prev, cur, 0.18, 0.18, c, MAT_CHAIN, EM_NONE)
		prev = cur


static func _sec_strut(sec: Dictionary, a: Vector3, b: Vector3, radius: float, col: Color) -> void:
	_sec_beam(sec, a, b, radius * 2.0, radius * 2.0, col, MAT_STONE, EM_NONE)


static func _sec_beam(
	sec: Dictionary,
	a: Vector3,
	b: Vector3,
	thick_y: float,
	depth_z: float,
	col: Color,
	mat_type: float,
	em_mode: float
) -> void:
	var diff := b - a
	var length := diff.length()
	if length < 0.01:
		return
	var dir := diff / length
	var ref_up := Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.96 else Vector3.RIGHT
	var side := dir.cross(ref_up).normalized()
	var up := side.cross(dir).normalized()
	var basis := Basis(dir, up, side)
	var mid := (a + b) * 0.5
	_sec_box_basis(sec, mid, Vector3(length + thick_y * 0.25, thick_y, depth_z), basis, col, mat_type, em_mode)


# --- Low-Level SurfaceTool Primitives ---------------------------------------

static func _sec_box(
	sec: Dictionary,
	center: Vector3,
	size: Vector3,
	rot_euler: Vector3,
	col: Color,
	mat_type: float,
	em_mode: float
) -> void:
	_sec_box_basis(sec, center, size, Basis.from_euler(rot_euler), col, mat_type, em_mode)


static func _sec_box_basis(
	sec: Dictionary,
	center: Vector3,
	size: Vector3,
	b: Basis,
	col: Color,
	mat_type: float,
	em_mode: float
) -> void:
	sec.has_geo = true
	var st: SurfaceTool = sec.st
	var h := size * 0.5
	var uv2 := Vector2(mat_type, em_mode)
	var v000 := center + b * Vector3(-h.x, -h.y, -h.z)
	var v100 := center + b * Vector3(h.x, -h.y, -h.z)
	var v110 := center + b * Vector3(h.x, h.y, -h.z)
	var v010 := center + b * Vector3(-h.x, h.y, -h.z)
	var v001 := center + b * Vector3(-h.x, -h.y, h.z)
	var v101 := center + b * Vector3(h.x, -h.y, h.z)
	var v111 := center + b * Vector3(h.x, h.y, h.z)
	var v011 := center + b * Vector3(-h.x, h.y, h.z)
	_st_quad_mat(st, v001, v101, v111, v011, col, uv2)
	_st_quad_mat(st, v100, v000, v010, v110, col, uv2)
	_st_quad_mat(st, v101, v100, v110, v111, col, uv2)
	_st_quad_mat(st, v000, v001, v011, v010, col, uv2)
	_st_quad_mat(st, v011, v111, v110, v010, col, uv2)
	_st_quad_mat(st, v000, v100, v101, v001, col, uv2)


static func _sec_cyl(
	sec: Dictionary,
	center: Vector3,
	r_bot: float,
	r_top: float,
	height: float,
	segs: int,
	rot_euler: Vector3,
	col: Color,
	mat_type: float,
	em_mode: float
) -> void:
	sec.has_geo = true
	var st: SurfaceTool = sec.st
	var b := Basis.from_euler(rot_euler)
	var hh := height * 0.5
	var uv2 := Vector2(mat_type, em_mode)
	var top_c := center + b * Vector3(0.0, hh, 0.0)
	var bot_c := center + b * Vector3(0.0, -hh, 0.0)
	for i in segs:
		var a0 := TAU * float(i) / float(segs)
		var a1 := TAU * float(i + 1) / float(segs)
		var b0 := center + b * Vector3(cos(a0) * r_bot, -hh, sin(a0) * r_bot)
		var b1 := center + b * Vector3(cos(a1) * r_bot, -hh, sin(a1) * r_bot)
		var t0 := center + b * Vector3(cos(a0) * r_top, hh, sin(a0) * r_top)
		var t1 := center + b * Vector3(cos(a1) * r_top, hh, sin(a1) * r_top)
		_st_tri_mat(st, b0, t0, t1, col, uv2)
		_st_tri_mat(st, b0, t1, b1, col, uv2)
		if r_top > 0.001:
			_st_tri_mat(st, top_c, t1, t0, col, uv2)
		if r_bot > 0.001:
			_st_tri_mat(st, bot_c, b0, b1, col, uv2)


static func _st_shaft_cone(
	st: SurfaceTool,
	top_pos: Vector3,
	bot_pos: Vector3,
	r_top: float,
	r_bot: float,
	segs: int,
	col: Color
) -> void:
	var axis := (bot_pos - top_pos)
	if axis.length_squared() < 0.01:
		return
	var dir := axis.normalized()
	var ref_v := Vector3.RIGHT if absf(dir.dot(Vector3.RIGHT)) < 0.9 else Vector3.FORWARD
	var u_ax := dir.cross(ref_v).normalized()
	var v_ax := dir.cross(u_ax).normalized()

	for i in segs:
		var u0 := float(i) / float(segs)
		var u1 := float(i + 1) / float(segs)
		var a0 := TAU * u0
		var a1 := TAU * u1
		var d0 := u_ax * cos(a0) + v_ax * sin(a0)
		var d1 := u_ax * cos(a1) + v_ax * sin(a1)
		var t0 := top_pos + d0 * r_top
		var t1 := top_pos + d1 * r_top
		var b0 := bot_pos + d0 * r_bot
		var b1 := bot_pos + d1 * r_bot
		_st_tri_uv_col(st, t0, b0, b1, Vector2(u0, 0.0), Vector2(u0, 1.0), Vector2(u1, 1.0), col)
		_st_tri_uv_col(st, t0, b1, t1, Vector2(u0, 0.0), Vector2(u1, 1.0), Vector2(u1, 0.0), col)


static func _st_quad_mat(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color, uv2: Vector2) -> void:
	_st_tri_mat(st, a, b, c, col, uv2)
	_st_tri_mat(st, a, c, d, col, uv2)


static func _st_tri_mat(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, col: Color, uv2: Vector2) -> void:
	for p: Vector3 in [a, b, c]:
		st.set_color(col)
		st.set_uv2(uv2)
		st.add_vertex(p)


static func _st_tri_col(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, ca: Color, cb: Color, cc: Color) -> void:
	st.set_color(ca)
	st.add_vertex(a)
	st.set_color(cb)
	st.add_vertex(b)
	st.set_color(cc)
	st.add_vertex(c)


static func _st_tri_uv_col(
	st: SurfaceTool,
	a: Vector3,
	b: Vector3,
	c: Vector3,
	uva: Vector2,
	uvb: Vector2,
	uvc: Vector2,
	col: Color
) -> void:
	st.set_color(col)
	st.set_uv(uva)
	st.add_vertex(a)
	st.set_color(col)
	st.set_uv(uvb)
	st.add_vertex(b)
	st.set_color(col)
	st.set_uv(uvc)
	st.add_vertex(c)


static func _attach_mesh(parent: Node3D, node_name: String, mesh: Mesh, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


# --- MultiMesh & Math Utilities ---------------------------------------------

static func _spawn_multimesh(
	parent: Node3D,
	node_name: String,
	mesh: Mesh,
	mat: Material,
	frames: Array[Transform3D],
	colors: Array[Color],
	customs: Array[Color],
	cast_shadows: bool,
	aabb_pad: Vector3 = Vector3(0.35, 0.35, 0.35)
) -> MultiMeshInstance3D:
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = colors.size() == frames.size() and not colors.is_empty()
	batch.use_custom_data = customs.size() == frames.size() and not customs.is_empty()
	batch.mesh = mesh
	batch.instance_count = frames.size()
	var laabb := mesh.get_aabb()
	var corners: Array[Vector3] = [
		laabb.position,
		laabb.position + Vector3(laabb.size.x, 0.0, 0.0),
		laabb.position + Vector3(0.0, laabb.size.y, 0.0),
		laabb.position + Vector3(0.0, 0.0, laabb.size.z),
		laabb.position + Vector3(laabb.size.x, laabb.size.y, 0.0),
		laabb.position + Vector3(laabb.size.x, 0.0, laabb.size.z),
		laabb.position + Vector3(0.0, laabb.size.y, laabb.size.z),
		laabb.position + laabb.size,
	]
	var bounds := AABB()
	var has_bounds := false
	for i in frames.size():
		var xf := frames[i]
		batch.set_instance_transform(i, xf)
		if batch.use_colors:
			batch.set_instance_color(i, colors[i])
		if batch.use_custom_data:
			batch.set_instance_custom_data(i, customs[i])
		for c in corners:
			var wp := xf * c
			if not has_bounds:
				bounds = AABB(wp, Vector3.ZERO)
				has_bounds = true
			else:
				bounds = bounds.expand(wp)
	var visual := MultiMeshInstance3D.new()
	visual.name = node_name
	visual.material_override = mat
	visual.multimesh = batch
	if has_bounds:
		bounds.position -= aabb_pad
		bounds.size += aabb_pad * 2.0
		visual.custom_aabb = bounds
	if not cast_shadows:
		visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(visual)
	return visual


static func _catmull_rom(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, t: float) -> Vector3:
	var t2 := t * t
	var t3 := t2 * t
	return 0.5 * (
		(2.0 * p1)
		+ (-p0 + p2) * t
		+ (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2
		+ (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3
	)


static func _smoothstep(edge0: float, edge1: float, x: float) -> float:
	var t := clampf((x - edge0) / maxf(edge1 - edge0, 0.00001), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


static func smoothstep_f(edge0: float, edge1: float, x: float) -> float:
	return _smoothstep(edge0, edge1, x)


static func _resolve_runtime(game) -> Dictionary:
	if game != null:
		if game is Node3D and is_instance_valid(game) and game.has_meta(META):
			return game.get_meta(META)
		if game is Object:
			var lr = game.get("level_root")
			if lr is Node3D and is_instance_valid(lr) and lr.has_meta(META):
				return lr.get_meta(META)
	return {}
