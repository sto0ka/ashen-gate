extends RefCounted

## Chapter XIII (ch13_iron) — The Iron Pilgrimage: Kinetic Frozen Wilderness Vista.
##
## Builds a non-colliding, zero-light, zero-environment-edit frozen gothic world rushing
## past the static cathedral train (x in [-6, 6], z in [-64, 34], floor y = 0). Because the
## train travels toward -Z, all kinetic layers move monotonically toward +Z driven by an
## integrated travel distance (`st.get("iron_speed", 1.0)` in [0..1] for deceleration):
##
##   1. Continuous broad-gauge gleaming steel rails & central pilgrimage guide rail (static Z,
##      shader-scrolled by integrated travel; strictly y <= -1.12).
##   2. 10 wrapping 32m Gothic iron-and-granite viaduct bays (320m span, z in [-175, +145]):
##      sleepers, snow-dusted ballast deck, riveted side girders, pointed vaulted canyon piers
##      plunging to y = -34, hanging glacial icicle curtains, and flanking wrought-iron parapets
##      with warm amber signal lanterns (strictly outside |x| <= 7.2 above y = -1.08).
##   3. 10 wrapping 32m Gothic telegraph & signal line bays (|x| = 9.0..11.4, staggered 16m
##      rhythm) with lancet cross-arms, insulators, pulsing crimson/amber beacons & sagging
##      frost-rimmed catenary wires that subtly whip with speed.
##   4. 5 seamless C-infinity periodic 64m glacial gorge & snowfield terrain tiles (320m wrap)
##      featuring a deep cracked turquoise frozen river beneath the viaduct and wind-carved
##      sastrugi snow cliffs on both flanks.
##   5. 5 matching mid-field landmark tiles grounded to exact terrain elevation (|x| >= 13):
##      colossal Frozen Giants (Kneeling Colossus, Striding Iron Titan, Fallen Crowned Head &
##      Gauntlet, Twin Hooded Sentinels, Icebound Horn-Bearer), ruined Gothic abbeys & leaning
##      belfries with lancet slivers, frozen obelisks, and ~250 snow-laden boreal pines.
##   6. 4 wrapping 80m far-parallax jagged Alpine mountain ranges (|x| = 86..140, scrolling at
##      0.18x speed) plus static northern Glacial Pass & southern horizon massifs well within
##      the 180m camera far plane.
##   7. 7 undulating Boreal Aurora curtains shimmering over the twilight sky (strictly outside
##      the train clearance box |x| <= 6.5, y > -1 for z in [-66, 36]).
##   8. GPU-animated kinetic blizzard snow streaks, low spindrift wisps & molten under-rail
##      wheel sparks (strictly masked outside the train interior; streaks relax into softly
##      falling snow and sparks die away cleanly as iron_speed decelerates to 0).
##
## Public API:
##   static func build(game, root: Node3D, st: Dictionary) -> void
##   static func step(game, st: Dictionary, delta: float) -> void

const VISTA_SHADER := preload("res://shaders/iron_vista.gdshader")
const TERRAIN_SHADER := preload("res://shaders/iron_terrain.gdshader")
const AURORA_SHADER := preload("res://shaders/iron_aurora.gdshader")
const SNOW_SHADER := preload("res://shaders/iron_snow.gdshader")

const META := &"iron_vista"

# Train spatial envelope: x in [-6, 6], z in [-64, 34], floor y = 0.
# Strict clearance: nothing enters |x| <= 6.5 at y > -1.0 for the train length.
const TRAIN_CENTER_Z := -15.0
const CRUISE_SPEED := 36.0 # meters/sec at iron_speed = 1.0

# Wrapping conveyor dimensions
const BAY_LEN := 32.0
const BAY_COUNT := 10
const VIADUCT_PERIOD := BAY_LEN * BAY_COUNT # 320.0m, spans [-175, +145]

const TERRAIN_TILE_LEN := 64.0
const TERRAIN_TILE_COUNT := 5
const TERRAIN_PERIOD := TERRAIN_TILE_LEN * TERRAIN_TILE_COUNT # 320.0m

const MTN_TILE_LEN := 80.0
const MTN_TILE_COUNT := 4
const MTN_PERIOD := MTN_TILE_LEN * MTN_TILE_COUNT # 320.0m
const MTN_PARALLAX := 0.18

# Material archetypes for iron_vista.gdshader (UV2.x / INSTANCE_CUSTOM.x)
const MAT_STONE := 0.00
const MAT_IRON := 0.17
const MAT_RAIL := 0.33
const MAT_ICE := 0.50
const MAT_PINE := 0.67
const MAT_MOUNTAIN := 0.83
const MAT_WIRE := 1.00

# Emissive modes for iron_vista.gdshader (UV2.y / INSTANCE_CUSTOM.y)
const EM_NONE := 0.00
const EM_LANTERN := 0.25
const EM_BEACON := 0.50
const EM_RELIC := 0.75
const EM_LANCET := 0.95

# Cached reusable procedural meshes
static var _rails_mesh: ArrayMesh
static var _viaduct_bay_mesh: ArrayMesh
static var _telegraph_bay_mesh: ArrayMesh
static var _horizon_pass_mesh: ArrayMesh
static var _aurora_mesh: ArrayMesh
static var _unit_quad: QuadMesh


# ---------------------------------------------------------------------------
# Public API
# ---------------------------------------------------------------------------

static func build(game, root: Node3D, st: Dictionary) -> void:
	if not is_instance_valid(root):
		return
	_ensure_cached_meshes()

	var container := Node3D.new()
	container.name = "iron_vista"
	root.add_child(container)

	var vista_mat := ShaderMaterial.new()
	vista_mat.shader = VISTA_SHADER
	vista_mat.set_shader_parameter("u_use_instance_custom", false)

	var terrain_mat := ShaderMaterial.new()
	terrain_mat.shader = TERRAIN_SHADER

	var aurora_mat := ShaderMaterial.new()
	aurora_mat.shader = AURORA_SHADER

	var snow_mat := ShaderMaterial.new()
	snow_mat.shader = SNOW_SHADER

	# 1. Continuous steel rails (static in Z, shader scrolls +Z by u_travel)
	_attach_mesh(container, "iron_rails", _rails_mesh, vista_mat)

	# 2. Wrapping Gothic viaduct bays (10 x 32m = 320m)
	var viaduct_nodes: Array[Node3D] = []
	for i in BAY_COUNT:
		var mi := _attach_mesh(container, "viaduct_bay_%02d" % i, _viaduct_bay_mesh, vista_mat)
		viaduct_nodes.append(mi)

	# 3. Wrapping Gothic telegraph masts & sagging frost wires (10 x 32m = 320m)
	var telegraph_nodes: Array[Node3D] = []
	for i in BAY_COUNT:
		var mi := _attach_mesh(container, "telegraph_bay_%02d" % i, _telegraph_bay_mesh, vista_mat)
		telegraph_nodes.append(mi)

	# 4. Seamless wrapping frozen gorge terrain tiles + grounded mid-field landmarks (5 x 64m = 320m)
	var terrain_nodes: Array[Node3D] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 130913
	for i in TERRAIN_TILE_COUNT:
		var holder := Node3D.new()
		holder.name = "wilderness_tile_%02d" % i
		container.add_child(holder)

		var z_base := float(i) * TERRAIN_TILE_LEN
		var t_mesh := _build_terrain_tile_mesh(z_base, TERRAIN_TILE_LEN)
		_attach_mesh(holder, "terrain", t_mesh, terrain_mat)

		var l_mesh := _build_landmark_tile_mesh(i, z_base, TERRAIN_TILE_LEN, rng)
		if l_mesh != null:
			_attach_mesh(holder, "landmarks", l_mesh, vista_mat)

		terrain_nodes.append(holder)

	# 5. Far parallax jagged Alpine mountain ranges (4 x 80m = 320m, scrolling at 0.18x)
	var mtn_nodes: Array[Node3D] = []
	for i in MTN_TILE_COUNT:
		var m_mesh := _build_mountain_tile_mesh(float(i) * MTN_TILE_LEN, MTN_TILE_LEN)
		var mi := _attach_mesh(container, "mountain_range_%02d" % i, m_mesh, vista_mat)
		mtn_nodes.append(mi)

	# 6. Distant static northern Glacial Pass & southern horizon massif (inside camera.far = 180m)
	_attach_mesh(container, "horizon_massifs", _horizon_pass_mesh, vista_mat)

	# 7. Billowing Boreal Aurora curtains over twilight sky
	_attach_mesh(container, "aurora_curtains", _aurora_mesh, aurora_mat)

	# 8. Kinetic blizzard snow streaks, low spindrift wisps & under-rail wheel sparks
	_build_snow_and_sparks(container, snow_mat, rng)

	var init_speed := _read_target_speed(st)
	var runtime := {
		"container": container,
		"vista_mat": vista_mat,
		"terrain_mat": terrain_mat,
		"aurora_mat": aurora_mat,
		"snow_mat": snow_mat,
		"viaduct_nodes": viaduct_nodes,
		"telegraph_nodes": telegraph_nodes,
		"terrain_nodes": terrain_nodes,
		"mtn_nodes": mtn_nodes,
		"time": 0.0,
		"travel": 0.0,
		"speed": init_speed,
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
	var target_speed := _read_target_speed(st)
	var cur_speed := float(runtime.get("speed", 1.0))

	# Smoothly track st.iron_speed while snapping cleanly to 0 on full stop.
	var next_speed := lerpf(cur_speed, target_speed, minf(1.0, dt * 8.0))
	if absf(next_speed - target_speed) < 0.002:
		next_speed = target_speed
	next_speed = clampf(next_speed, 0.0, 1.0)

	runtime.speed = next_speed
	runtime.time = float(runtime.time) + dt
	runtime.travel = float(runtime.travel) + dt * next_speed * CRUISE_SPEED

	_apply_runtime(runtime)


static func _read_target_speed(st: Dictionary) -> float:
	if st == null:
		return 1.0
	return clampf(float(st.get("iron_speed", 1.0)), 0.0, 1.0)


static func _apply_runtime(runtime: Dictionary) -> void:
	var t := float(runtime.time)
	var travel := float(runtime.travel)
	var spd := float(runtime.speed)

	for mat_key: String in ["vista_mat", "terrain_mat", "aurora_mat", "snow_mat"]:
		var mat: ShaderMaterial = runtime[mat_key]
		mat.set_shader_parameter("u_time", t)
		mat.set_shader_parameter("u_travel", travel)
		mat.set_shader_parameter("u_speed", spd)

	# Wrap viaduct bays (+Z motion)
	var v_nodes: Array = runtime.viaduct_nodes
	var v_start := TRAIN_CENTER_Z - VIADUCT_PERIOD * 0.5
	for i in v_nodes.size():
		var n: Node3D = v_nodes[i]
		if is_instance_valid(n):
			n.position.z = v_start + fposmod(float(i) * BAY_LEN + travel, VIADUCT_PERIOD)

	# Wrap telegraph bays (+Z motion)
	var tg_nodes: Array = runtime.telegraph_nodes
	for i in tg_nodes.size():
		var n: Node3D = tg_nodes[i]
		if is_instance_valid(n):
			n.position.z = v_start + fposmod(float(i) * BAY_LEN + travel, VIADUCT_PERIOD)

	# Wrap wilderness terrain & landmark tiles (+Z motion)
	var t_nodes: Array = runtime.terrain_nodes
	var t_start := TRAIN_CENTER_Z - TERRAIN_PERIOD * 0.5
	for i in t_nodes.size():
		var n: Node3D = t_nodes[i]
		if is_instance_valid(n):
			n.position.z = t_start + fposmod(float(i) * TERRAIN_TILE_LEN + travel, TERRAIN_PERIOD)

	# Wrap far Alpine mountain ranges (+Z motion at slow parallax)
	var m_nodes: Array = runtime.mtn_nodes
	var m_start := TRAIN_CENTER_Z - MTN_PERIOD * 0.5
	var m_travel := travel * MTN_PARALLAX
	for i in m_nodes.size():
		var n: Node3D = m_nodes[i]
		if is_instance_valid(n):
			n.position.z = m_start + fposmod(float(i) * MTN_TILE_LEN + m_travel, MTN_PERIOD)


static func _resolve_runtime(game) -> Dictionary:
	if game != null:
		if game is Node3D and is_instance_valid(game) and game.has_meta(META):
			return game.get_meta(META)
		if game is Object:
			var lr = game.get("level_root")
			if lr is Node3D and is_instance_valid(lr) and lr.has_meta(META):
				return lr.get_meta(META)
	return {}


# ---------------------------------------------------------------------------
# Cached Static Mesh Initialization
# ---------------------------------------------------------------------------

static func _ensure_cached_meshes() -> void:
	if _rails_mesh == null:
		_rails_mesh = _build_rails_mesh()
	if _viaduct_bay_mesh == null:
		_viaduct_bay_mesh = _build_viaduct_bay_mesh()
	if _telegraph_bay_mesh == null:
		_telegraph_bay_mesh = _build_telegraph_bay_mesh()
	if _horizon_pass_mesh == null:
		_horizon_pass_mesh = _build_horizon_pass_mesh()
	if _aurora_mesh == null:
		_aurora_mesh = _build_aurora_mesh()
	if _unit_quad == null:
		var q := QuadMesh.new()
		q.size = Vector2(2.0, 2.0)
		_unit_quad = q


# ---------------------------------------------------------------------------
# 1. Continuous Broad-Gauge Steel Rails (strictly y <= -1.12)
# ---------------------------------------------------------------------------

static func _build_rails_mesh() -> ArrayMesh:
	var sec := _new_sec()
	var z_min := -178.0
	var z_max := 148.0
	var length := z_max - z_min
	var z_mid := (z_min + z_max) * 0.5

	var steel_head := Color(0.84, 0.90, 0.98, 0.5)
	var steel_web := Color(0.56, 0.62, 0.72, 0.4)
	var iron_dark := Color(0.36, 0.40, 0.48, 0.5)

	# Dual broad-gauge cathedral train rails at x = +-2.65 and +-4.85
	for rx: float in [-4.85, -2.65, 2.65, 4.85]:
		# Rail head (top strictly at y = -1.12)
		_sec_box(sec, Vector3(rx, -1.16, z_mid), Vector3(0.20, 0.08, length), Vector3.ZERO, steel_head, MAT_RAIL, EM_NONE)
		# Rail web + flanged foot resting on sleepers at y = -1.32
		_sec_box(sec, Vector3(rx, -1.24, z_mid), Vector3(0.11, 0.10, length), Vector3.ZERO, steel_web, MAT_RAIL, EM_NONE)
		_sec_box(sec, Vector3(rx, -1.30, z_mid), Vector3(0.28, 0.05, length), Vector3.ZERO, iron_dark, MAT_IRON, EM_NONE)

	# Central iron pilgrimage cog / guide rail along x = 0 (top at y = -1.22)
	_sec_box(sec, Vector3(0.0, -1.26, z_mid), Vector3(0.26, 0.08, length), Vector3.ZERO, steel_web, MAT_RAIL, EM_NONE)
	_sec_box(sec, Vector3(0.0, -1.33, z_mid), Vector3(0.46, 0.06, length), Vector3.ZERO, iron_dark, MAT_IRON, EM_NONE)

	return _commit_sec(sec)


# ---------------------------------------------------------------------------
# 2. Modular 32m Gothic Iron & Granite Viaduct Bay
#    Local Z spans [0.0, 32.0]. Strictly y <= -1.08 inside |x| <= 6.9!
# ---------------------------------------------------------------------------

static func _build_viaduct_bay_mesh() -> ArrayMesh:
	var sec := _new_sec()
	var stone := Color(0.68, 0.73, 0.82, 0.45)
	var stone_dark := Color(0.46, 0.52, 0.64, 0.55)
	var iron := Color(0.48, 0.54, 0.64, 0.50)
	var timber := Color(0.44, 0.38, 0.36, 0.35)
	var ice_col := Color(0.76, 0.94, 1.00, 0.65)
	var lantern_col := Color(1.00, 0.90, 0.68, 0.50)

	# Heavy timber & iron cross-sleepers every 1.6m (top at y = -1.32, strictly below y = -1.0)
	var sleeper_count := 20
	for i in sleeper_count:
		var sz := (float(i) + 0.5) * (BAY_LEN / float(sleeper_count))
		_sec_box(sec, Vector3(0.0, -1.38, sz), Vector3(12.2, 0.12, 0.36), Vector3.ZERO, timber, MAT_PINE, EM_NONE)
		# Bolted rail chair plates
		for rx: float in [-4.85, -2.65, 2.65, 4.85]:
			_sec_box(sec, Vector3(rx, -1.32, sz), Vector3(0.42, 0.04, 0.44), Vector3.ZERO, iron, MAT_IRON, EM_NONE)

	# Main viaduct masonry ballast deck (top at y = -1.44, spans x in [-7.5, +7.5])
	_sec_box(sec, Vector3(0.0, -2.04, BAY_LEN * 0.5), Vector3(15.0, 1.20, BAY_LEN + 0.06), Vector3.ZERO, stone, MAT_STONE, EM_NONE)
	# Under-deck coffered stone soffit spine
	_sec_box(sec, Vector3(0.0, -3.05, BAY_LEN * 0.5), Vector3(13.2, 0.90, BAY_LEN + 0.06), Vector3.ZERO, stone_dark, MAT_STONE, EM_NONE)

	# Flanking riveted iron side girders, gothic corbels & parapet railings (strictly |x| >= 7.25)
	for side: float in [-1.0, 1.0]:
		# Deep riveted iron edge fascia girder (|x| = 7.4..7.9, y = -3.6..-1.10)
		_sec_box(sec, Vector3(side * 7.65, -2.35, BAY_LEN * 0.5), Vector3(0.55, 2.50, BAY_LEN + 0.06), Vector3.ZERO, iron, MAT_IRON, EM_NONE)
		# Top flange & low stone curb strictly outside |x| <= 7.25
		_sec_box(sec, Vector3(side * 7.65, -1.05, BAY_LEN * 0.5), Vector3(0.75, 0.30, BAY_LEN + 0.06), Vector3.ZERO, stone, MAT_STONE, EM_NONE)
		# Horizontal wrought-iron parapet rail bars at |x| = 7.75, y = -0.35 and +0.32
		_sec_box(sec, Vector3(side * 7.75, -0.35, BAY_LEN * 0.5), Vector3(0.14, 0.12, BAY_LEN + 0.06), Vector3.ZERO, iron, MAT_IRON, EM_NONE)
		_sec_box(sec, Vector3(side * 7.75, 0.34, BAY_LEN * 0.5), Vector3(0.18, 0.14, BAY_LEN + 0.06), Vector3.ZERO, iron, MAT_IRON, EM_NONE)

		# Parapet stanchion posts every 4m + cantilevered corbel brackets underneath
		for p_idx in 8:
			var pz := float(p_idx) * 4.0 + 2.0
			_sec_box(sec, Vector3(side * 7.75, -0.25, pz), Vector3(0.24, 1.40, 0.24), Vector3.ZERO, iron, MAT_IRON, EM_NONE)
			# Pointed gothic finial spearhead on alternate posts
			if p_idx % 2 == 0:
				_sec_cyl(sec, Vector3(side * 7.75, 0.72, pz), 0.14, 0.02, 0.65, 4, Vector3.ZERO, iron, MAT_IRON, EM_NONE)
			# Angled iron corbel strut below deck
			_sec_beam(sec, Vector3(side * 6.4, -4.6, pz), Vector3(side * 7.85, -2.2, pz), 0.36, 0.32, iron, MAT_IRON, EM_NONE)

		# Monumental Gothic Viaduct Pier Buttress & Warm Amber Signal Brazier at bay seam (z = 16.0)
		var pier_z := 16.0
		_sec_box(sec, Vector3(side * 7.85, 0.15, pier_z), Vector3(0.95, 2.30, 1.50), Vector3.ZERO, stone, MAT_STONE, EM_NONE)
		_sec_box(sec, Vector3(side * 7.85, 1.42, pier_z), Vector3(1.12, 0.26, 1.66), Vector3.ZERO, iron, MAT_IRON, EM_NONE)
		# Iron lantern cradle + glowing amber viaduct beacon at y = 2.05 (streaks past train windows!)
		_sec_cyl(sec, Vector3(side * 7.85, 1.72, pier_z), 0.24, 0.32, 0.42, 6, Vector3.ZERO, iron, MAT_IRON, EM_NONE)
		_sec_box(sec, Vector3(side * 7.85, 2.18, pier_z), Vector3(0.56, 0.72, 0.56), Vector3.ZERO, lantern_col, MAT_IRON, EM_LANTERN)
		_sec_cyl(sec, Vector3(side * 7.85, 2.84, pier_z), 0.48, 0.04, 0.72, 4, Vector3.ZERO, iron, MAT_IRON, EM_NONE)

	# Monumental Gothic Stone Viaduct Pier plunging into the frozen gorge (z = 16.0, y = -3.2..-34.0)
	_sec_box(sec, Vector3(0.0, -18.8, 16.0), Vector3(13.8, 31.2, 4.2), Vector3.ZERO, stone, MAT_STONE, EM_NONE)
	# Tapered icebreaker cutwaters on both ends of the pier
	for side: float in [-1.0, 1.0]:
		_sec_cyl(sec, Vector3(side * 7.4, -19.2, 16.0), 2.35, 1.45, 30.4, 5, Vector3.ZERO, stone_dark, MAT_STONE, EM_NONE)
		# Gothic pier buttress ribs
		_sec_box(sec, Vector3(side * 5.6, -18.5, 13.7), Vector3(1.4, 30.0, 1.0), Vector3.ZERO, stone_dark, MAT_STONE, EM_NONE)
		_sec_box(sec, Vector3(side * 5.6, -18.5, 18.3), Vector3(1.4, 30.0, 1.0), Vector3.ZERO, stone_dark, MAT_STONE, EM_NONE)

	# Two sweeping pointed Gothic stone arches springing from z=16 toward z=0 and z=32 (y = -3.2..-17.5)
	for arch_dir: float in [-1.0, 1.0]:
		var segs := 7
		for s in segs:
			var t0 := float(s) / float(segs)
			var t1 := float(s + 1) / float(segs)
			var z0 := 16.0 + arch_dir * (2.0 + t0 * 14.0)
			var z1 := 16.0 + arch_dir * (2.0 + t1 * 14.0)
			# Pointed Gothic arch curve: steepest at pier springing, apex meeting at z=0 / z=32
			var y0 := -16.8 + pow(t0, 0.62) * 13.4
			var y1 := -16.8 + pow(t1, 0.62) * 13.4
			_sec_beam(sec, Vector3(-5.8, y0, z0), Vector3(-5.8, y1, z1), 1.45, 1.9, stone_dark, MAT_STONE, EM_NONE)
			_sec_beam(sec, Vector3(5.8, y0, z0), Vector3(5.8, y1, z1), 1.45, 1.9, stone_dark, MAT_STONE, EM_NONE)
			_sec_beam(sec, Vector3(0.0, y0 + 0.5, z0), Vector3(0.0, y1 + 0.5, z1), 1.25, 10.2, stone, MAT_STONE, EM_NONE)

	# Diagonal iron truss X-bracing under deck edges
	for side: float in [-1.0, 1.0]:
		_sec_beam(sec, Vector3(side * 6.8, -11.5, 13.8), Vector3(side * 6.8, -3.4, 2.5), 0.34, 0.34, iron, MAT_IRON, EM_NONE)
		_sec_beam(sec, Vector3(side * 6.8, -11.5, 18.2), Vector3(side * 6.8, -3.4, 29.5), 0.34, 0.34, iron, MAT_IRON, EM_NONE)

	# Hanging glacial icicle curtains beneath the viaduct eaves (strictly y <= -3.3)
	for side: float in [-1.0, 1.0]:
		for k in 10:
			var iz := 1.4 + float(k) * 3.1
			var ih := 2.4 + fmod(float(k) * 1.73 + (side + 1.0) * 1.3, 4.4)
			_sec_cyl(sec, Vector3(side * 7.55, -3.4 - ih * 0.5, iz), 0.03, 0.24, ih, 5, Vector3.ZERO, ice_col, MAT_ICE, EM_NONE)

	return _commit_sec(sec)


# ---------------------------------------------------------------------------
# 3. Modular 32m Gothic Telegraph & Signal Line Bay
#    Local Z spans [0.0, 32.0]. Strictly |x| >= 9.0!
# ---------------------------------------------------------------------------

static func _build_telegraph_bay_mesh() -> ArrayMesh:
	var sec := _new_sec()
	var iron := Color(0.46, 0.52, 0.62, 0.50)
	var stone := Color(0.58, 0.64, 0.74, 0.45)
	var ice_col := Color(0.76, 0.94, 1.00, 0.60)
	var wire_col := Color(0.74, 0.84, 0.96, 1.0)
	var beacon_col := Color(1.00, 0.42, 0.22, 0.5)
	var lantern_col := Color(1.00, 0.86, 0.58, 0.4)

	# Staggered Gothic poles: West at z = 0, 16; East at z = 8, 24 (gives thrilling alternating rhythm!)
	var configs := [
		{"side": -1.0, "z_offsets": [0.0, 16.0]},
		{"side": 1.0, "z_offsets": [8.0, 24.0]},
	]

	for cfg in configs:
		var side: float = cfg.side
		var px := side * 10.4
		var z_list: Array = cfg.z_offsets

		for idx in z_list.size():
			var pz: float = z_list[idx]
			# Deep iron-pier foundation plunging down to gorge side (y = -24..+11.2)
			_sec_box(sec, Vector3(px, -13.5, pz), Vector3(1.15, 22.0, 1.15), Vector3.ZERO, stone, MAT_STONE, EM_NONE)
			# Tapered Gothic iron lattice mast
			_sec_cyl(sec, Vector3(px, 4.4, pz), 0.36, 0.16, 13.8, 6, Vector3.ZERO, iron, MAT_IRON, EM_NONE)
			# Pointed cathedral spire finial atop the pole
			_sec_cyl(sec, Vector3(px, 12.1, pz), 0.22, 0.02, 1.75, 4, Vector3.ZERO, iron, MAT_IRON, EM_NONE)

			# Upper & lower ornate cross-arms (span |x| = 9.05..11.75)
			for ay: float in [8.2, 9.9]:
				_sec_box(sec, Vector3(px, ay, pz), Vector3(2.6, 0.18, 0.18), Vector3.ZERO, iron, MAT_IRON, EM_NONE)
				# Diagonal scroll braces
				_sec_beam(sec, Vector3(px, ay - 0.95, pz), Vector3(px - side * 1.05, ay, pz), 0.10, 0.10, iron, MAT_IRON, EM_NONE)
				_sec_beam(sec, Vector3(px, ay - 0.95, pz), Vector3(px + side * 1.05, ay, pz), 0.10, 0.10, iron, MAT_IRON, EM_NONE)
				# Ceramic/glass frost insulators
				for ix: float in [-1.1, -0.45, 0.45, 1.1]:
					_sec_cyl(sec, Vector3(px + ix, ay + 0.20, pz), 0.09, 0.06, 0.26, 5, Vector3.ZERO, ice_col, MAT_ICE, EM_NONE)

			# Hanging icicles under cross-arms
			_sec_cyl(sec, Vector3(px - side * 0.85, 7.55, pz), 0.02, 0.09, 1.15, 4, Vector3.ZERO, ice_col, MAT_ICE, EM_NONE)
			_sec_cyl(sec, Vector3(px + side * 0.75, 9.35, pz), 0.02, 0.08, 0.95, 4, Vector3.ZERO, ice_col, MAT_ICE, EM_NONE)

			# Signal semaphore arm & pulsing railway beacon on every second pole!
			if idx == 0:
				var sig_x := px - side * 0.95
				_sec_box(sec, Vector3(sig_x, 6.2, pz), Vector3(1.5, 0.24, 0.09), Vector3(0.0, 0.0, side * 0.26), iron, MAT_IRON, EM_NONE)
				_sec_box(sec, Vector3(px - side * 0.55, 6.45, pz), Vector3(0.42, 0.46, 0.42), Vector3.ZERO, beacon_col, MAT_IRON, EM_BEACON)
			else:
				# Warm amber distance lamp on alternating poles
				_sec_box(sec, Vector3(px - side * 0.62, 5.4, pz), Vector3(0.34, 0.44, 0.34), Vector3.ZERO, lantern_col, MAT_IRON, EM_LANTERN)

		# Continuous sagging catenary frost wires spanning z in [0, 32] (two 16m spans per bay, matching wrap!)
		var wire_anchors := [
			Vector2(px - side * 1.10, 10.12),
			Vector2(px + side * 1.10, 10.12),
			Vector2(px - side * 1.10, 8.42),
			Vector2(px + side * 0.45, 8.42),
		]
		if side < 0.0:
			for s_z: float in [0.0, 16.0]:
				for wa: Vector2 in wire_anchors:
					_sec_catenary_wire(sec, Vector3(wa.x, wa.y, s_z), Vector3(wa.x, wa.y, s_z + 16.0), 1.35, 8, wire_col)
		else:
			for wa: Vector2 in wire_anchors:
				_sec_catenary_wire_sub(sec, Vector3(wa.x, wa.y, -8.0), Vector3(wa.x, wa.y, 8.0), 1.35, 8, 0.5, 1.0, wire_col)
				_sec_catenary_wire(sec, Vector3(wa.x, wa.y, 8.0), Vector3(wa.x, wa.y, 24.0), 1.35, 8, wire_col)
				_sec_catenary_wire_sub(sec, Vector3(wa.x, wa.y, 24.0), Vector3(wa.x, wa.y, 40.0), 1.35, 8, 0.0, 0.5, wire_col)

	return _commit_sec(sec)


# ---------------------------------------------------------------------------
# 4. Seamless Periodic Glacial Gorge & Snowfield Terrain (320m Z period)
# ---------------------------------------------------------------------------

static func _terrain_height(x: float, z_world: float) -> float:
	var ax := absf(x)
	# Base glacial gorge profile: deep frozen river at y = -28.5 under viaduct (|x| <= 12),
	# sweeping up into terraced snow cliffs & rolling snowfields on both flanks.
	var gorge_wall := _smoothstep(11.5, 32.0, ax)
	var upper_shelf := _smoothstep(34.0, 96.0, ax)

	# Strictly periodic frequencies in Z (integer multiples of TAU / TERRAIN_PERIOD = 320m)
	var kz := TAU / TERRAIN_PERIOD
	var w1 := sin(z_world * kz * 2.0 + x * 0.045)
	var w2 := cos(z_world * kz * 5.0 - x * 0.072 + (1.2 if x > 0.0 else -0.7))
	var w3 := sin(z_world * kz * 9.0 + x * 0.11)
	var w4 := cos(z_world * kz * 14.0 - x * 0.16)

	var river_y := -28.4 + sin(z_world * kz * 4.0 + x * 0.2) * 0.25
	var bank_y := -10.5 + w1 * 5.2 + w2 * 3.1 + w3 * 1.45 + w4 * 0.65
	var ridge_y := 6.5 + upper_shelf * 15.0 + w1 * 7.8 + w2 * 4.2 + w3 * 2.1

	var h := lerpf(river_y, bank_y, gorge_wall)
	h = lerpf(h, ridge_y, upper_shelf * 0.82)

	# Hard safety clamp: keep anything within |x| <= 11.0 strictly deep in the chasm!
	if ax <= 11.5:
		h = minf(h, -21.0)
	return h


static func _build_terrain_tile_mesh(z_base: float, tile_len: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	# Non-uniform X profile for crisp resolution along gorge cliffs & wide reach to x = +-106
	var xs: Array[float] = [
		-106.0, -90.0, -75.0, -61.0, -49.0, -39.0, -31.0, -24.5, -19.0, -14.5, -11.0, -6.0, 0.0,
		6.0, 11.0, 14.5, 19.0, 24.5, 31.0, 39.0, 49.0, 61.0, 75.0, 90.0, 106.0
	]
	var z_steps := 16
	var dz := tile_len / float(z_steps)

	var grid_pos: Array = []
	var grid_nrm: Array = []
	var grid_uv: Array = []
	for iz in range(z_steps + 1):
		var z_loc := float(iz) * dz
		var z_per := fposmod(z_base + z_loc, TERRAIN_PERIOD)
		var row_p: Array[Vector3] = []
		var row_n: Array[Vector3] = []
		var row_u: Array[Vector2] = []
		for ix in xs.size():
			var x := xs[ix]
			var y := _terrain_height(x, z_per)
			row_p.append(Vector3(x, y, z_loc))
			# Analytical periodic normal via central differences so tile boundaries are C1 seamless!
			var eps := 1.2
			var hx0 := _terrain_height(x - eps, z_per)
			var hx1 := _terrain_height(x + eps, z_per)
			var hz0 := _terrain_height(x, fposmod(z_per - eps, TERRAIN_PERIOD))
			var hz1 := _terrain_height(x, fposmod(z_per + eps, TERRAIN_PERIOD))
			var nrm := Vector3(hx0 - hx1, 2.0 * eps, hz0 - hz1).normalized()
			row_n.append(nrm)
			row_u.append(Vector2(x, z_per))
		grid_pos.append(row_p)
		grid_nrm.append(row_n)
		grid_uv.append(row_u)

	# Emit upward-facing triangles (CW when viewed from +Y -> outward normal +Y)
	for iz in z_steps:
		for ix in range(xs.size() - 1):
			var p00: Vector3 = grid_pos[iz][ix]
			var p10: Vector3 = grid_pos[iz][ix + 1]
			var p01: Vector3 = grid_pos[iz + 1][ix]
			var p11: Vector3 = grid_pos[iz + 1][ix + 1]

			var n00: Vector3 = grid_nrm[iz][ix]
			var n10: Vector3 = grid_nrm[iz][ix + 1]
			var n01: Vector3 = grid_nrm[iz + 1][ix]
			var n11: Vector3 = grid_nrm[iz + 1][ix + 1]

			var u00: Vector2 = grid_uv[iz][ix]
			var u10: Vector2 = grid_uv[iz][ix + 1]
			var u01: Vector2 = grid_uv[iz + 1][ix]
			var u11: Vector2 = grid_uv[iz + 1][ix + 1]

			# Looking from +Y: p01(BL) -> p00(TL) -> p10(TR) -> p11(BR) is CW!
			_st_terrain_tri(st, p01, p00, p10, n01, n00, n10, u01, u00, u10)
			_st_terrain_tri(st, p01, p10, p11, n01, n10, n11, u01, u10, u11)

	return st.commit()


static func _st_terrain_tri(
	st: SurfaceTool,
	a: Vector3, b: Vector3, c: Vector3,
	na: Vector3, nb: Vector3, nc: Vector3,
	ua: Vector2, ub: Vector2, uc: Vector2
) -> void:
	st.set_normal(na)
	st.set_uv(ua)
	st.add_vertex(a)
	st.set_normal(nb)
	st.set_uv(ub)
	st.add_vertex(b)
	st.set_normal(nc)
	st.set_uv(uc)
	st.add_vertex(c)


# ---------------------------------------------------------------------------
# 5. Mid-Field Frozen Giants, Gothic Ruins, Obelisks & Boreal Pines
#    Strictly grounded at _terrain_height(x, z_per) and strictly |x| >= 13.5!
# ---------------------------------------------------------------------------

static func _build_landmark_tile_mesh(tile_idx: int, z_base: float, tile_len: float, rng: RandomNumberGenerator) -> ArrayMesh:
	var sec := _new_sec()

	match tile_idx:
		0:
			# West: The Kneeling Frozen Colossus (34m hooded giant clutching broken iron crozier)
			var gx := -36.0
			var gz := 28.0
			var gy := _terrain_height(gx, fposmod(z_base + gz, TERRAIN_PERIOD)) - 1.5
			_build_giant_kneeling(sec, Vector3(gx, gy, gz), 0.38)
			# East: Leaning Gothic Pilgrimage Watchtower with glowing amber lantern
			var rx := 27.0
			var rz := 44.0
			var ry := _terrain_height(rx, fposmod(z_base + rz, TERRAIN_PERIOD)) - 1.8
			_build_ruin_watchtower(sec, Vector3(rx, ry, rz), -0.18, 22.0)
			# Near West glacial obelisk
			var ox := -18.5
			var oz := 52.0
			var oy := _terrain_height(ox, fposmod(z_base + oz, TERRAIN_PERIOD)) - 1.2
			_build_pilgrimage_obelisk(sec, Vector3(ox, oy, oz), 10.5, true)
		1:
			# East: The Striding Iron Titan (38m armored colossus locked in glacial stride)
			var gx := 40.0
			var gz := 30.0
			var gy := _terrain_height(gx, fposmod(z_base + gz, TERRAIN_PERIOD)) - 2.0
			_build_giant_striding(sec, Vector3(gx, gy, gz), -0.45)
			# West: Shattered Gothic Abbey Cloister Arcade with candlelit lancet wall
			var rx := -26.0
			var rz := 18.0
			var ry := _terrain_height(rx, fposmod(z_base + rz, TERRAIN_PERIOD)) - 1.8
			_build_ruin_cloister(sec, Vector3(rx, ry, rz), 0.14)
		2:
			# West: Fallen Giant's Crowned Head & Skyward Iron Gauntlet emerging from snowdrift
			var gx := -30.0
			var gz := 34.0
			var gy := _terrain_height(gx, fposmod(z_base + gz, TERRAIN_PERIOD)) - 1.8
			_build_giant_fallen_head_and_hand(sec, Vector3(gx, gy, gz), 0.52)
			# East: Ruined Frozen Bell-Abbey Gable with hollow rose window & hanging iron bell
			var rx := 31.0
			var rz := 22.0
			var ry := _terrain_height(rx, fposmod(z_base + rz, TERRAIN_PERIOD)) - 1.8
			_build_ruin_bell_abbey(sec, Vector3(rx, ry, rz), -0.35)
		3:
			# Twin Hooded Frozen Sentinels flanking both sides of the gorge!
			var wz := 32.0
			var wy := _terrain_height(-33.0, fposmod(z_base + wz, TERRAIN_PERIOD)) - 1.6
			_build_giant_sentinel(sec, Vector3(-33.0, wy, wz), 0.55)
			var ez := 38.0
			var ey := _terrain_height(33.0, fposmod(z_base + ez, TERRAIN_PERIOD)) - 1.6
			_build_giant_sentinel(sec, Vector3(33.0, ey, ez), -0.55)
			# Near East ruined stone waystation archway
			var ax := 21.0
			var az := 12.0
			var ay := _terrain_height(ax, fposmod(z_base + az, TERRAIN_PERIOD)) - 1.4
			_build_pilgrimage_obelisk(sec, Vector3(ax, ay, az), 12.0, false)
		4:
			# West: The Icebound Horn-Bearer Giant lifting shattered war-horn toward the aurora
			var gx := -42.0
			var gz := 28.0
			var gy := _terrain_height(gx, fposmod(z_base + gz, TERRAIN_PERIOD)) - 2.0
			_build_giant_horn_bearer(sec, Vector3(gx, gy, gz), 0.34)
			# East: Half-Buried Glacial Cathedral Apse & Flying Buttresses
			var rx := 36.0
			var rz := 40.0
			var ry := _terrain_height(rx, fposmod(z_base + rz, TERRAIN_PERIOD)) - 2.0
			_build_ruin_cathedral_apse(sec, Vector3(rx, ry, rz), -0.28)

	# Populate snow-laden boreal pines & crystalline glacier spires along both canyon rims
	_populate_tile_pines_and_ice(sec, z_base, tile_len, rng)

	if not bool(sec.has_geo):
		return null
	return _commit_sec(sec)


static func _build_giant_kneeling(sec: Dictionary, base: Vector3, yaw: float) -> void:
	var b := Basis(Vector3.UP, yaw)
	var stone := Color(0.58, 0.65, 0.76, 0.45)
	var iron := Color(0.42, 0.48, 0.58, 0.55)
	var ice := Color(0.72, 0.94, 1.00, 0.65)
	var relic := Color(0.75, 0.96, 1.00, 0.15) # glacial cyan visor glow

	# Massive kneeling stone-and-ice skirt / legs buried in snow
	_sec_box_b(sec, base + b * Vector3(0.0, 5.5, 0.0), Vector3(11.5, 11.0, 10.5), b, stone, MAT_STONE, EM_NONE)
	# Sweeping ribbed torso leaning forward in eternal vigil
	var torso_b := b * Basis(Vector3.RIGHT, 0.16)
	_sec_box_b(sec, base + b * Vector3(0.0, 14.5, 1.2), Vector3(9.6, 11.2, 6.8), torso_b, stone, MAT_STONE, EM_NONE)
	# Heavy iron pauldron plates & rib-cage bands
	for sx: float in [-1.0, 1.0]:
		_sec_box_b(sec, base + b * Vector3(sx * 5.8, 18.2, 1.6), Vector3(4.2, 3.8, 5.2), b * Basis(Vector3.FORWARD, -sx * 0.24), iron, MAT_IRON, EM_NONE)
		_sec_cyl_b(sec, base + b * Vector3(sx * 6.5, 21.0, 1.4), 0.75, 0.12, 4.4, 5, b * Basis(Vector3.FORWARD, -sx * 0.35), ice, MAT_ICE, EM_NONE)

	# Deep pointed cowl / gothic hood & recessed glowing visor slit
	_sec_cyl_b(sec, base + b * Vector3(0.0, 23.6, 2.2), 4.1, 1.2, 7.6, 6, b * Basis(Vector3.RIGHT, 0.14), stone, MAT_STONE, EM_NONE)
	_sec_box_b(sec, base + b * Vector3(0.0, 22.8, 4.9), Vector3(2.4, 0.55, 0.7), b, relic, MAT_ICE, EM_RELIC)
	# Glacial crown spikes
	for i in 5:
		var ang := -0.7 + float(i) * 0.35
		_sec_cyl_b(sec, base + b * Vector3(sin(ang) * 2.5, 26.8, 2.2 + cos(ang) * 1.4), 0.42, 0.06, 3.8, 4, b * Basis(Vector3.FORWARD, -ang * 0.4), iron, MAT_IRON, EM_NONE)

	# Colossal broken iron pilgrim crozier planted into the glacier
	var staff_base := base + b * Vector3(4.8, 0.0, 5.4)
	var staff_top := base + b * Vector3(5.6, 32.0, 6.4)
	_sec_beam(sec, staff_base, staff_top, 1.05, 1.05, iron, MAT_IRON, EM_NONE)
	# Crozier gothic ring & shattered cross-finial
	_sec_beam(sec, staff_top, staff_top + b * Vector3(-2.8, 2.4, 0.4), 0.75, 0.75, iron, MAT_IRON, EM_NONE)
	_sec_beam(sec, staff_top + b * Vector3(-2.8, 2.4, 0.4), staff_top + b * Vector3(-3.6, -1.2, 0.8), 0.65, 0.65, iron, MAT_IRON, EM_NONE)
	# Arms clasping the staff
	_sec_beam(sec, base + b * Vector3(-5.2, 17.0, 1.8), base + b * Vector3(4.6, 13.5, 5.8), 2.3, 2.3, stone, MAT_STONE, EM_NONE)
	_sec_beam(sec, base + b * Vector3(5.4, 17.2, 1.8), base + b * Vector3(5.2, 16.5, 5.8), 2.3, 2.3, stone, MAT_STONE, EM_NONE)

	# Jagged glacial ice mantle shards bursting from the colossus's back
	for k in 5:
		var sx := -4.2 + float(k) * 2.1
		var sh := 7.5 + float((k * 3) % 4) * 2.2
		_sec_cyl_b(sec, base + b * Vector3(sx, 14.0 + sh * 0.4, -3.2), 1.35, 0.14, sh, 5, b * Basis(Vector3.RIGHT, -0.45), ice, MAT_ICE, EM_NONE)


static func _build_giant_striding(sec: Dictionary, base: Vector3, yaw: float) -> void:
	var b := Basis(Vector3.UP, yaw)
	var stone := Color(0.54, 0.60, 0.72, 0.50)
	var iron := Color(0.46, 0.52, 0.62, 0.55)
	var ice := Color(0.74, 0.94, 1.00, 0.65)
	var ember_eye := Color(1.00, 0.72, 0.36, 0.92) # faint dying ember relic glow

	# Striding armored legs
	_sec_beam(sec, base + b * Vector3(-3.2, 0.0, 3.8), base + b * Vector3(-2.6, 15.0, 0.4), 3.2, 3.4, iron, MAT_IRON, EM_NONE)
	_sec_beam(sec, base + b * Vector3(3.4, 0.0, -4.6), base + b * Vector3(2.6, 15.0, -0.4), 3.2, 3.4, iron, MAT_IRON, EM_NONE)
	# Sweeping stone-and-ice battle cloak trailing behind
	_sec_box_b(sec, base + b * Vector3(0.0, 14.5, -4.2), Vector3(9.4, 16.5, 2.2), b * Basis(Vector3.RIGHT, 0.28), stone, MAT_STONE, EM_NONE)
	# Massive armored gothic breastplate torso
	_sec_box_b(sec, base + b * Vector3(0.0, 21.5, 0.2), Vector3(9.8, 12.0, 6.4), b, iron, MAT_IRON, EM_NONE)
	# Towering pointed iron helm & visor ember slit
	_sec_cyl_b(sec, base + b * Vector3(0.0, 30.8, 0.8), 3.4, 0.55, 8.2, 6, b, iron, MAT_IRON, EM_NONE)
	_sec_box_b(sec, base + b * Vector3(0.0, 29.6, 3.3), Vector3(2.2, 0.52, 0.7), b, ember_eye, MAT_ICE, EM_RELIC)
	# Raised frozen greatsword / standard-pole thrust into the sky
	_sec_beam(sec, base + b * Vector3(-5.8, 25.0, 0.8), base + b * Vector3(-8.4, 34.0, 2.8), 2.1, 2.1, iron, MAT_IRON, EM_NONE)
	_sec_beam(sec, base + b * Vector3(-8.4, 24.0, 2.8), base + b * Vector3(-8.4, 42.0, 2.8), 0.72, 1.15, ice, MAT_ICE, EM_NONE)
	_sec_box_b(sec, base + b * Vector3(-8.4, 31.8, 2.8), Vector3(4.8, 0.75, 0.85), b, iron, MAT_IRON, EM_NONE)
	# Trailing arm & glacier ice ridges encasing the knees
	_sec_beam(sec, base + b * Vector3(5.6, 25.0, 0.2), base + b * Vector3(7.4, 15.2, -3.5), 2.1, 2.1, stone, MAT_STONE, EM_NONE)
	for k in 4:
		var ix := -4.8 + float(k) * 3.2
		_sec_cyl_b(sec, base + b * Vector3(ix, 5.2, 3.6 - float(k % 2) * 5.0), 2.1, 0.2, 10.5, 5, b * Basis(Vector3.FORWARD, (float(k) - 1.5) * 0.22), ice, MAT_ICE, EM_NONE)


static func _build_giant_fallen_head_and_hand(sec: Dictionary, base: Vector3, yaw: float) -> void:
	var b := Basis(Vector3.UP, yaw)
	var stone := Color(0.60, 0.66, 0.78, 0.50)
	var iron := Color(0.45, 0.50, 0.60, 0.55)
	var ice := Color(0.72, 0.94, 1.00, 0.65)
	var relic := Color(0.68, 0.95, 1.00, 0.20)

	# Half-submerged colossal stone brow & bearded visage tilted toward the train
	var hb := b * Basis(Vector3.FORWARD, -0.26) * Basis(Vector3.RIGHT, 0.22)
	_sec_box_b(sec, base + b * Vector3(0.0, 6.2, 0.0), Vector3(9.4, 12.2, 8.6), hb, stone, MAT_STONE, EM_NONE)
	# Jagged iron cathedral crown circling the brow
	for i in 7:
		var ang := -1.1 + float(i) * 0.36
		var p := base + b * Vector3(sin(ang) * 4.6, 12.2 + cos(ang) * 1.1, cos(ang) * 3.8)
		_sec_cyl_b(sec, p, 0.68, 0.08, 4.6, 4, hb, iron, MAT_IRON, EM_NONE)
	# Hollow frost-lit eye sockets
	for sx: float in [-2.1, 2.1]:
		_sec_box_b(sec, base + b * Vector3(sx, 8.2, 4.2), Vector3(1.5, 0.85, 0.8), hb, relic, MAT_ICE, EM_RELIC)

	# Colossal open iron gauntlet bursting upward out of the glacier 11m away
	var hand_p := base + b * Vector3(7.5, 0.0, 9.5)
	_sec_cyl_b(sec, hand_p + Vector3(0.0, 6.0, 0.0), 2.8, 2.4, 12.0, 6, b, iron, MAT_IRON, EM_NONE)
	_sec_box_b(sec, hand_p + b * Vector3(0.0, 13.5, 0.0), Vector3(5.6, 5.2, 2.4), b, iron, MAT_IRON, EM_NONE)
	# 4 articulated iron fingers & thumb clawing toward the aurora
	for f in 4:
		var fx := -2.0 + float(f) * 1.35
		var fh := 6.2 + (1.4 if (f == 1 or f == 2) else 0.0)
		var f_base := hand_p + b * Vector3(fx, 15.8, 0.0)
		var f_mid := f_base + b * Vector3(fx * 0.12, fh * 0.55, 0.7)
		var f_tip := f_mid + b * Vector3(fx * 0.14, fh * 0.45, 1.4)
		_sec_beam(sec, f_base, f_mid, 1.05, 1.05, iron, MAT_IRON, EM_NONE)
		_sec_beam(sec, f_mid, f_tip, 0.82, 0.82, ice, MAT_ICE, EM_NONE)
	_sec_beam(sec, hand_p + b * Vector3(-2.6, 13.2, 0.6), hand_p + b * Vector3(-5.0, 17.5, 2.4), 1.05, 1.05, iron, MAT_IRON, EM_NONE)


static func _build_giant_sentinel(sec: Dictionary, base: Vector3, yaw: float) -> void:
	var b := Basis(Vector3.UP, yaw)
	var stone := Color(0.56, 0.62, 0.74, 0.45)
	var iron := Color(0.42, 0.48, 0.58, 0.55)
	var ice := Color(0.74, 0.95, 1.00, 0.65)
	var lantern := Color(1.00, 0.86, 0.54, 0.60)

	# Tall robed sentinel plinth & cloak (28m tall)
	_sec_cyl_b(sec, base + Vector3(0.0, 10.5, 0.0), 5.4, 3.6, 21.0, 6, b, stone, MAT_STONE, EM_NONE)
	_sec_box_b(sec, base + b * Vector3(0.0, 19.5, 0.0), Vector3(8.4, 4.2, 4.8), b, iron, MAT_IRON, EM_NONE)
	# Deep gothic cowl & spire crown
	_sec_cyl_b(sec, base + Vector3(0.0, 24.8, 0.0), 3.3, 0.4, 7.6, 6, b, stone, MAT_STONE, EM_NONE)
	# Extended iron censer-brazier held out over the canyon!
	var arm_tip := base + b * Vector3(0.0, 18.2, 6.2)
	_sec_beam(sec, base + b * Vector3(-3.4, 19.2, 0.6), arm_tip, 1.4, 1.4, stone, MAT_STONE, EM_NONE)
	_sec_beam(sec, base + b * Vector3(3.4, 19.2, 0.6), arm_tip, 1.4, 1.4, stone, MAT_STONE, EM_NONE)
	_sec_cyl_b(sec, arm_tip + Vector3(0.0, -1.6, 0.0), 0.14, 0.14, 3.2, 4, b, iron, MAT_IRON, EM_NONE)
	_sec_box_b(sec, arm_tip + Vector3(0.0, -3.5, 0.0), Vector3(1.5, 1.9, 1.5), b, lantern, MAT_IRON, EM_LANTERN)
	_sec_cyl_b(sec, arm_tip + Vector3(0.0, -5.2, 0.0), 0.1, 1.1, 1.9, 5, b, ice, MAT_ICE, EM_NONE)


static func _build_giant_horn_bearer(sec: Dictionary, base: Vector3, yaw: float) -> void:
	var b := Basis(Vector3.UP, yaw)
	var stone := Color(0.56, 0.62, 0.76, 0.50)
	var iron := Color(0.46, 0.52, 0.62, 0.55)
	var ice := Color(0.72, 0.94, 1.00, 0.65)
	var relic := Color(0.62, 0.96, 1.00, 0.20)

	# Half-buried torso & shoulders leaning skyward
	_sec_cyl_b(sec, base + Vector3(0.0, 9.5, 0.0), 6.8, 4.8, 19.0, 6, b, stone, MAT_STONE, EM_NONE)
	_sec_box_b(sec, base + b * Vector3(0.0, 20.0, 0.0), Vector3(10.6, 7.6, 6.0), b, iron, MAT_IRON, EM_NONE)
	# Tilted helmed head
	_sec_cyl_b(sec, base + b * Vector3(0.0, 26.8, -0.4), 3.1, 1.2, 6.2, 6, b * Basis(Vector3.RIGHT, -0.25), stone, MAT_STONE, EM_NONE)
	_sec_box_b(sec, base + b * Vector3(0.0, 26.5, 2.2), Vector3(2.0, 0.55, 0.7), b, relic, MAT_ICE, EM_RELIC)
	# Great curved iron pilgrimage war-horn raised toward the aurora!
	var h0 := base + b * Vector3(0.0, 24.8, 3.0)
	var h1 := base + b * Vector3(2.4, 28.5, 6.5)
	var h2 := base + b * Vector3(4.2, 34.8, 8.8)
	_sec_beam(sec, h0, h1, 1.15, 1.15, iron, MAT_IRON, EM_NONE)
	_sec_beam(sec, h1, h2, 1.95, 1.95, iron, MAT_IRON, EM_NONE)
	_sec_cyl_b(sec, h2 + b * Vector3(0.8, 2.4, 0.8), 1.4, 3.4, 4.2, 7, b * Basis(Vector3.RIGHT, 0.35), iron, MAT_IRON, EM_NONE)
	# Arms hoisting the great horn
	_sec_beam(sec, base + b * Vector3(-4.8, 21.5, 0.4), h1, 1.8, 1.8, stone, MAT_STONE, EM_NONE)
	_sec_beam(sec, base + b * Vector3(4.8, 21.5, 0.4), h1, 1.8, 1.8, stone, MAT_STONE, EM_NONE)
	# Glacier crystal spears around base
	for k in 4:
		var ang := float(k) * 1.55 + 0.3
		_sec_cyl_b(sec, base + Vector3(cos(ang) * 6.5, 5.5, sin(ang) * 6.5), 1.6, 0.12, 11.5, 5, Basis(Vector3.FORWARD, cos(ang) * 0.28), ice, MAT_ICE, EM_NONE)


static func _build_ruin_watchtower(sec: Dictionary, base: Vector3, yaw: float, height: float) -> void:
	var b := Basis(Vector3.UP, yaw) * Basis(Vector3.FORWARD, 0.08) # subtle ancient lean
	var stone := Color(0.62, 0.68, 0.78, 0.45)
	var iron := Color(0.46, 0.50, 0.60, 0.55)
	var ice := Color(0.75, 0.94, 1.00, 0.65)
	var lantern := Color(1.00, 0.86, 0.56, 0.50)

	_sec_box_b(sec, base + b * Vector3(0.0, height * 0.5, 0.0), Vector3(6.2, height, 6.2), b, stone, MAT_STONE, EM_LANCET)
	# Corner buttress quoins
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_sec_box_b(sec, base + b * Vector3(sx * 3.1, height * 0.46, sz * 3.1), Vector3(1.1, height * 0.92, 1.1), b, stone, MAT_STONE, EM_NONE)
	# Broken gothic belfry cornice & glowing amber beacon fire
	_sec_box_b(sec, base + b * Vector3(0.0, height + 0.4, 0.0), Vector3(7.2, 0.9, 7.2), b, iron, MAT_IRON, EM_NONE)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_sec_box_b(sec, base + b * Vector3(sx * 2.5, height + 2.6, sz * 2.5), Vector3(0.85, 4.0, 0.85), b, stone, MAT_STONE, EM_NONE)
	_sec_box_b(sec, base + b * Vector3(0.0, height + 2.2, 0.0), Vector3(2.2, 2.6, 2.2), b, lantern, MAT_IRON, EM_LANTERN)
	# Half-shattered spire roof
	_sec_cyl_b(sec, base + b * Vector3(0.0, height + 7.2, 0.0), 3.6, 0.14, 7.6, 4, b, iron, MAT_IRON, EM_NONE)
	_sec_cyl_b(sec, base + b * Vector3(2.2, height - 2.0, 2.6), 0.1, 0.65, 5.2, 5, b, ice, MAT_ICE, EM_NONE)


static func _build_ruin_cloister(sec: Dictionary, base: Vector3, yaw: float) -> void:
	var b := Basis(Vector3.UP, yaw)
	var stone := Color(0.62, 0.68, 0.78, 0.50)
	var iron := Color(0.46, 0.52, 0.62, 0.50)
	var lantern := Color(1.00, 0.86, 0.54, 0.45)

	# 4 ruined Gothic pointed arches along a snow-buried nave wall
	for i in 4:
		var pz := -10.5 + float(i) * 7.0
		var ph := 13.5 - float(i % 2) * 2.4
		_sec_box_b(sec, base + b * Vector3(0.0, ph * 0.5, pz), Vector3(2.4, ph, 1.8), b, stone, MAT_STONE, EM_NONE)
		if i < 3:
			var mid_z := pz + 3.5
			_sec_beam(sec, base + b * Vector3(0.0, 8.2, pz + 0.6), base + b * Vector3(0.0, 12.6, mid_z), 1.4, 1.6, stone, MAT_STONE, EM_NONE)
			_sec_beam(sec, base + b * Vector3(0.0, 8.2, pz + 6.4), base + b * Vector3(0.0, 12.6, mid_z), 1.4, 1.6, stone, MAT_STONE, EM_NONE)
	# Rear ruined gable wall with warm lancet window slivers
	_sec_box_b(sec, base + b * Vector3(-6.2, 9.0, 0.0), Vector3(2.2, 18.0, 16.0), b, stone, MAT_STONE, EM_LANCET)
	# Hanging iron sanctuary lamp inside the central broken arch
	_sec_box_b(sec, base + b * Vector3(0.0, 9.2, 0.0), Vector3(0.85, 1.1, 0.85), b, lantern, MAT_IRON, EM_LANTERN)
	_sec_cyl_b(sec, base + b * Vector3(0.0, 11.2, 0.0), 0.08, 0.08, 3.0, 4, b, iron, MAT_IRON, EM_NONE)


static func _build_ruin_bell_abbey(sec: Dictionary, base: Vector3, yaw: float) -> void:
	var b := Basis(Vector3.UP, yaw)
	var stone := Color(0.60, 0.66, 0.78, 0.50)
	var iron := Color(0.44, 0.48, 0.58, 0.55)
	var ice := Color(0.75, 0.94, 1.00, 0.65)
	var relic := Color(1.00, 0.74, 0.34, 0.85)

	# Twin flanking abbey wall piers framing a hollow frozen belfry gable
	for sz: float in [-5.2, 5.2]:
		_sec_box_b(sec, base + b * Vector3(0.0, 10.5, sz), Vector3(3.2, 21.0, 3.6), b, stone, MAT_STONE, EM_LANCET)
		_sec_cyl_b(sec, base + b * Vector3(0.0, 23.6, sz), 1.8, 0.14, 5.8, 4, b, iron, MAT_IRON, EM_NONE)
	# Pointed stone gable arch uniting the twin piers
	_sec_beam(sec, base + b * Vector3(0.0, 16.5, -4.4), base + b * Vector3(0.0, 24.8, 0.0), 2.4, 2.8, stone, MAT_STONE, EM_NONE)
	_sec_beam(sec, base + b * Vector3(0.0, 16.5, 4.4), base + b * Vector3(0.0, 24.8, 0.0), 2.4, 2.8, stone, MAT_STONE, EM_NONE)
	# Giant frozen iron pilgrimage bell hanging motionless in the arch
	_sec_cyl_b(sec, base + b * Vector3(0.0, 17.5, 0.0), 2.4, 1.1, 3.6, 8, b, iron, MAT_IRON, EM_NONE)
	_sec_cyl_b(sec, base + b * Vector3(0.0, 14.6, 0.0), 0.12, 0.55, 3.4, 5, b, ice, MAT_ICE, EM_NONE)
	# Glowing ember altar core below the bell
	_sec_box_b(sec, base + b * Vector3(0.0, 5.4, 0.0), Vector3(1.6, 2.2, 1.6), b, relic, MAT_ICE, EM_RELIC)


static func _build_ruin_cathedral_apse(sec: Dictionary, base: Vector3, yaw: float) -> void:
	var b := Basis(Vector3.UP, yaw)
	var stone := Color(0.60, 0.66, 0.78, 0.45)
	var iron := Color(0.45, 0.50, 0.60, 0.55)
	var ice := Color(0.75, 0.94, 1.00, 0.65)

	# Semi-octagonal ruined cathedral apse with glowing lancet windows
	_sec_cyl_b(sec, base + Vector3(0.0, 12.5, 0.0), 7.8, 7.2, 25.0, 7, b, stone, MAT_STONE, EM_LANCET)
	# Broken crown spire leaning at the summit
	_sec_cyl_b(sec, base + Vector3(0.0, 29.5, 0.0), 4.6, 0.25, 11.5, 6, b * Basis(Vector3.FORWARD, 0.14), iron, MAT_IRON, EM_NONE)
	# 4 radial Gothic flying buttresses & pinnacles
	for k in 4:
		var ang := -1.2 + float(k) * 0.8
		var dir := Vector3(cos(ang), 0.0, sin(ang))
		var outer := base + b * (dir * 12.5)
		_sec_box_b(sec, outer + Vector3(0.0, 8.5, 0.0), Vector3(2.2, 17.0, 2.2), b, stone, MAT_STONE, EM_NONE)
		_sec_cyl_b(sec, outer + Vector3(0.0, 19.2, 0.0), 1.1, 0.1, 4.8, 4, b, iron, MAT_IRON, EM_NONE)
		_sec_beam(sec, outer + Vector3(0.0, 14.5, 0.0), base + b * (dir * 7.2) + Vector3(0.0, 20.5, 0.0), 1.4, 1.4, stone, MAT_STONE, EM_NONE)
	# Massive glacier ice ribs encasing the ruin's base
	_sec_cyl_b(sec, base + b * Vector3(-6.5, 6.0, 5.2), 2.4, 0.18, 12.8, 5, b * Basis(Vector3.FORWARD, 0.3), ice, MAT_ICE, EM_NONE)


static func _build_pilgrimage_obelisk(sec: Dictionary, base: Vector3, height: float, cyan_glow: bool) -> void:
	var stone := Color(0.58, 0.64, 0.76, 0.50)
	var iron := Color(0.44, 0.48, 0.58, 0.55)
	var glow := Color(0.68, 0.96, 1.00, 0.12) if cyan_glow else Color(1.00, 0.84, 0.48, 0.90)

	_sec_box(sec, base + Vector3(0.0, 1.4, 0.0), Vector3(3.4, 2.8, 3.4), Vector3.ZERO, stone, MAT_STONE, EM_NONE)
	_sec_cyl(sec, base + Vector3(0.0, 2.8 + height * 0.5, 0.0), 1.45, 0.45, height, 4, Vector3(0.0, PI * 0.25, 0.0), stone, MAT_STONE, EM_NONE)
	_sec_cyl(sec, base + Vector3(0.0, 3.0 + height + 1.1, 0.0), 0.52, 0.04, 2.4, 4, Vector3(0.0, PI * 0.25, 0.0), iron, MAT_IRON, EM_NONE)
	_sec_box(sec, base + Vector3(0.0, 2.8 + height * 0.72, 0.0), Vector3(1.15, 2.1, 1.15), Vector3.ZERO, glow, MAT_ICE, EM_RELIC)


static func _populate_tile_pines_and_ice(sec: Dictionary, z_base: float, tile_len: float, rng: RandomNumberGenerator) -> void:
	var pine_col := Color(0.68, 0.78, 0.86, 0.45)
	var trunk_col := Color(0.36, 0.34, 0.38, 0.50)
	var ice_col := Color(0.74, 0.94, 1.00, 0.65)

	# ~48 snow-laden boreal pines per 64m tile (~240 across the 320m loop) on both flanks
	for i in 48:
		var side := -1.0 if (i % 2 == 0) else 1.0
		var ax := rng.randf_range(14.5, 84.0)
		var x := side * ax
		var z_loc := rng.randf_range(2.0, tile_len - 2.0)
		var z_per := fposmod(z_base + z_loc, TERRAIN_PERIOD)
		var y := _terrain_height(x, z_per) - 0.6
		var scale := rng.randf_range(0.75, 1.65) * (0.85 + _smoothstep(18.0, 62.0, ax) * 0.55)
		var lean := Vector3(rng.randf_range(-0.08, 0.08), rng.randf_range(0.0, TAU), rng.randf_range(-0.10, 0.04))

		var trunk_h := 2.6 * scale
		_sec_cyl(sec, Vector3(x, y + trunk_h * 0.5, z_loc), 0.32 * scale, 0.18 * scale, trunk_h, 5, lean, trunk_col, MAT_IRON, EM_NONE)
		# 3 stacked snow-heavy conical fir tiers
		_sec_cyl(sec, Vector3(x, y + 3.2 * scale, z_loc), 2.35 * scale, 0.28 * scale, 4.4 * scale, 6, lean, pine_col, MAT_PINE, EM_NONE)
		_sec_cyl(sec, Vector3(x, y + 5.8 * scale, z_loc), 1.85 * scale, 0.22 * scale, 3.8 * scale, 6, lean, pine_col, MAT_PINE, EM_NONE)
		_sec_cyl(sec, Vector3(x, y + 8.1 * scale, z_loc), 1.25 * scale, 0.05 * scale, 3.4 * scale, 5, lean, pine_col, MAT_PINE, EM_NONE)

	# 10 jagged crystalline glacier ice spires per tile along the canyon ledges
	for j in 10:
		var side := -1.0 if (j % 2 == 0) else 1.0
		var x := side * rng.randf_range(15.5, 58.0)
		var z_loc := rng.randf_range(3.0, tile_len - 3.0)
		var z_per := fposmod(z_base + z_loc, TERRAIN_PERIOD)
		var y := _terrain_height(x, z_per) - 1.2
		var h := rng.randf_range(5.5, 13.5)
		var r := rng.randf_range(0.95, 2.15)
		var rot := Vector3(rng.randf_range(-0.22, 0.22), rng.randf_range(0.0, TAU), -side * rng.randf_range(0.12, 0.34))
		_sec_cyl(sec, Vector3(x, y + h * 0.48, z_loc), r, 0.08, h, 5, rot, ice_col, MAT_ICE, EM_NONE)


# ---------------------------------------------------------------------------
# 6. Far Parallax Jagged Alpine Mountain Ranges (0.18x speed, |x| = 86..140)
#    + Static Northern Glacial Pass & Southern Horizon Massifs
# ---------------------------------------------------------------------------

static func _mtn_ridge_height(side: float, z_per: float) -> float:
	var kz := TAU / MTN_PERIOD
	var ph := 0.8 if side > 0.0 else 2.5
	var p1 := absf(sin(z_per * kz * 2.0 + ph))
	var p2 := absf(sin(z_per * kz * 5.0 - ph * 1.4))
	var p3 := absf(cos(z_per * kz * 9.0 + ph * 0.7))
	return 24.0 + pow(p1, 1.35) * 26.0 + pow(p2, 1.5) * 16.0 + p3 * 6.5


static func _build_mountain_tile_mesh(z_base: float, tile_len: float) -> ArrayMesh:
	var sec := _new_sec()
	var mtn_col := Color(0.76, 0.82, 0.94, 0.50)
	var uv2 := Vector2(MAT_MOUNTAIN, EM_NONE)
	var st: SurfaceTool = sec.st
	sec.has_geo = true

	var z_segs := 14
	var dz := tile_len / float(z_segs)

	for side: float in [-1.0, 1.0]:
		# 4 cross-section bands: inner foot (|x|=86, y=-24), inner shoulder (|x|=104), jagged summit (|x|=122), back slope (|x|=142, y=-20)
		var rows: Array = []
		for iz in range(z_segs + 1):
			var z_loc := float(iz) * dz
			var z_per := fposmod(z_base + z_loc, MTN_PERIOD)
			var peak_y := _mtn_ridge_height(side, z_per)
			var kz := TAU / MTN_PERIOD
			var zig := sin(z_per * kz * 6.0 + side * 1.4) * 5.5
			var shoulder_y := peak_y * 0.54 + cos(z_per * kz * 8.0) * 4.0

			var p0 := Vector3(side * 86.0, -24.0, z_loc)
			var p1 := Vector3(side * (102.0 + zig * 0.5), shoulder_y, z_loc)
			var p2 := Vector3(side * (121.0 + zig), peak_y, z_loc)
			var p3 := Vector3(side * 142.0, -18.0, z_loc)
			rows.append([p0, p1, p2, p3])

		for iz in z_segs:
			for k in 3:
				var a0: Vector3 = rows[iz][k]
				var b0: Vector3 = rows[iz][k + 1]
				var a1: Vector3 = rows[iz + 1][k]
				var b1: Vector3 = rows[iz + 1][k + 1]
				# Ensure slope faces inward toward x = 0 (train)
				if side > 0.0:
					# East ridge faces -X: CW looking from -X is (a0, b0, b1, a1)
					_st_quad_out(st, a0, b0, b1, a1, mtn_col, uv2)
				else:
					# West ridge faces +X: CW looking from +X is (a1, b1, b0, a0)
					_st_quad_out(st, a1, b1, b0, a0, mtn_col, uv2)

	return _commit_sec(sec)


static func _build_horizon_pass_mesh() -> ArrayMesh:
	var sec := _new_sec()
	var mtn_col := Color(0.68, 0.74, 0.88, 0.50)
	var uv2 := Vector2(MAT_MOUNTAIN, EM_NONE)
	var st: SurfaceTool = sec.st
	sec.has_geo = true

	# Sculpted jagged Northern Glacial Pass ridge (west & east wings parted around x = 0)
	_emit_jagged_horizon_ridge(st, -134.0, -14.0, -138.0, 1.0, mtn_col, uv2)
	_emit_jagged_horizon_ridge(st, 14.0, 134.0, -138.0, 1.0, mtn_col, uv2)
	# Sculpted jagged Southern Horizon ridge behind caboose
	_emit_jagged_horizon_ridge(st, -124.0, -15.0, 102.0, -1.0, mtn_col, uv2)
	_emit_jagged_horizon_ridge(st, 15.0, 124.0, 102.0, -1.0, mtn_col, uv2)

	return _commit_sec(sec)


static func _emit_jagged_horizon_ridge(
	st: SurfaceTool,
	x_min: float,
	x_max: float,
	z_center: float,
	face_dir_z: float,
	col: Color,
	uv2: Vector2
) -> void:
	var segs := 18
	var rows: Array = []
	for i in range(segs + 1):
		var u := float(i) / float(segs)
		var x := lerpf(x_min, x_max, u)
		var ax := absf(x)
		# Taper down near the glacial pass mouth (|x| ~ 14..24) and sweep dramatically up to craggy summits
		var pass_ramp := _smoothstep(13.0, 44.0, ax)
		var ridge_h := (
			12.0 + pass_ramp * 30.0
			+ absf(sin(x * 0.055 + z_center * 0.03)) * 20.0 * pass_ramp
			+ absf(cos(x * 0.13 - z_center * 0.02)) * 9.5
			+ sin(x * 0.27) * 3.8
		)
		var zig_z := sin(x * 0.09 + face_dir_z * 1.1) * 7.5 + cos(x * 0.19) * 3.2
		var shoulder_y := ridge_h * 0.48 + sin(x * 0.16) * 4.2
		var foot_z := z_center + face_dir_z * (22.0 + zig_z * 0.5)
		var sh_z := z_center + face_dir_z * (10.0 + zig_z * 0.8)
		var peak_z := z_center + zig_z
		var back_z := z_center - face_dir_z * 14.0

		rows.append([
			Vector3(x, -26.0, foot_z),
			Vector3(x, shoulder_y, sh_z),
			Vector3(x, ridge_h, peak_z),
			Vector3(x, -22.0, back_z),
		])

	for i in segs:
		for k in 3:
			var a0: Vector3 = rows[i][k]
			var b0: Vector3 = rows[i][k + 1]
			var a1: Vector3 = rows[i + 1][k]
			var b1: Vector3 = rows[i + 1][k + 1]
			if face_dir_z > 0.0:
				# Faces +Z (toward train): CW looking from +Z is (a0, b0, b1, a1)
				_st_quad_out(st, a0, b0, b1, a1, col, uv2)
			else:
				# Faces -Z (toward train): CW looking from -Z is (a1, b1, b0, a0)
				_st_quad_out(st, a1, b1, b0, a0, col, uv2)


# ---------------------------------------------------------------------------
# 7. Billowing Boreal Aurora Curtains (strictly outside |x| <= 6.5 for z in [-68, 38])
# ---------------------------------------------------------------------------

static func _build_aurora_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	# 3 sweeping Northern Aurora ribbons arching boldly across the forward sky (z <= -76)
	_emit_aurora_ribbon(st,
		[Vector3(-124, 34, -84), Vector3(-62, 46, -108), Vector3(0, 52, -118), Vector3(62, 44, -106), Vector3(124, 32, -82)],
		36.0, Color(0.88, 0.10, 0.12, 1.0))
	_emit_aurora_ribbon(st,
		[Vector3(-118, 26, -98), Vector3(-48, 38, -124), Vector3(12, 44, -132), Vector3(74, 36, -118), Vector3(122, 26, -94)],
		32.0, Color(0.72, 0.45, 0.47, 0.85))
	_emit_aurora_ribbon(st,
		[Vector3(-96, 48, -76), Vector3(-32, 58, -86), Vector3(26, 56, -88), Vector3(96, 44, -76)],
		28.0, Color(0.64, 0.78, 0.81, 0.75))

	# 2 West flanking aurora ribbons (strictly x <= -34)
	_emit_aurora_ribbon(st,
		[Vector3(-92, 32, -102), Vector3(-76, 44, -48), Vector3(-68, 42, 6), Vector3(-84, 30, 68)],
		34.0, Color(0.76, 0.25, 0.31, 0.90))
	_emit_aurora_ribbon(st,
		[Vector3(-56, 46, -88), Vector3(-42, 54, -28), Vector3(-46, 50, 32), Vector3(-66, 38, 82)],
		28.0, Color(0.56, 0.68, 0.63, 0.80))

	# 2 East flanking aurora ribbons (strictly x >= +34)
	_emit_aurora_ribbon(st,
		[Vector3(92, 34, -100), Vector3(74, 46, -44), Vector3(68, 42, 10), Vector3(86, 30, 70)],
		34.0, Color(0.78, 0.35, 0.55, 0.90))
	_emit_aurora_ribbon(st,
		[Vector3(58, 48, -86), Vector3(42, 56, -24), Vector3(48, 50, 34), Vector3(68, 38, 82)],
		28.0, Color(0.58, 0.82, 0.89, 0.80))

	return st.commit()


static func _emit_aurora_ribbon(st: SurfaceTool, ctrl: Array, height: float, col: Color) -> void:
	var segs := 32
	var pts: Array[Vector3] = []
	for i in range(segs + 1):
		var u := float(i) / float(segs)
		pts.append(_eval_polyline_smooth(ctrl, u))

	for i in segs:
		var u0 := float(i) / float(segs)
		var u1 := float(i + 1) / float(segs)
		var p0 := pts[i]
		var p1 := pts[i + 1]
		var t0 := (pts[mini(i + 1, segs)] - pts[maxi(i - 1, 0)]).normalized()
		var t1 := (pts[mini(i + 2, segs)] - pts[i]).normalized()
		var n0 := Vector3.UP.cross(t0).normalized()
		var n1 := Vector3.UP.cross(t1).normalized()

		# Subtle outward curtain flare near the upper edge
		var b0 := p0
		var b1 := p1
		var top0 := p0 + Vector3(0.0, height, 0.0) + n0 * 4.5
		var top1 := p1 + Vector3(0.0, height, 0.0) + n1 * 4.5

		_st_aurora_tri(st, b0, top0, top1, n0, n0, n1, Vector2(u0, 0.0), Vector2(u0, 1.0), Vector2(u1, 1.0), col)
		_st_aurora_tri(st, b0, top1, b1, n0, n1, n1, Vector2(u0, 0.0), Vector2(u1, 1.0), Vector2(u1, 0.0), col)


static func _st_aurora_tri(
	st: SurfaceTool,
	a: Vector3, b: Vector3, c: Vector3,
	na: Vector3, nb: Vector3, nc: Vector3,
	ua: Vector2, ub: Vector2, uc: Vector2,
	col: Color
) -> void:
	st.set_color(col)
	st.set_normal(na)
	st.set_uv(ua)
	st.add_vertex(a)
	st.set_color(col)
	st.set_normal(nb)
	st.set_uv(ub)
	st.add_vertex(b)
	st.set_color(col)
	st.set_normal(nc)
	st.set_uv(uc)
	st.add_vertex(c)


static func _eval_polyline_smooth(ctrl: Array, u: float) -> Vector3:
	var n := ctrl.size()
	if n == 0:
		return Vector3.ZERO
	if n == 1:
		return ctrl[0]
	var f := clampf(u, 0.0, 1.0) * float(n - 1)
	var idx := mini(int(floor(f)), n - 2)
	var lt := f - float(idx)
	var p0: Vector3 = ctrl[maxi(idx - 1, 0)]
	var p1: Vector3 = ctrl[idx]
	var p2: Vector3 = ctrl[idx + 1]
	var p3: Vector3 = ctrl[mini(idx + 2, n - 1)]
	var t2 := lt * lt
	var t3 := t2 * lt
	return 0.5 * (
		(2.0 * p1)
		+ (-p0 + p2) * lt
		+ (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2
		+ (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3
	)


# ---------------------------------------------------------------------------
# 8. Kinetic Blizzard Snow Streaks, Spindrift & Under-Rail Sparks (MultiMesh)
# ---------------------------------------------------------------------------

static func _build_snow_and_sparks(parent: Node3D, snow_mat: ShaderMaterial, rng: RandomNumberGenerator) -> void:
	var count := 1500
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_custom_data = true
	batch.mesh = _unit_quad
	batch.instance_count = count

	var identity := Transform3D.IDENTITY
	for i in count:
		batch.set_instance_transform(i, identity)
		var kind := 0.35
		if i >= 1290:
			kind = 0.94 # 210 molten wheel-rail sparks under rails
		elif i >= 1080:
			kind = 0.79 # 210 low viaduct spindrift wisps
		else:
			kind = rng.randf_range(0.05, 0.68) # 1080 kinetic blizzard snow streaks
		batch.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), kind))

	var mmi := MultiMeshInstance3D.new()
	mmi.name = "blizzard_snow_and_sparks"
	mmi.multimesh = batch
	mmi.material_override = snow_mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Wide custom AABB so GPU-wrapped particles never frustum-cull from any car
	mmi.custom_aabb = AABB(Vector3(-120.0, -35.0, -180.0), Vector3(240.0, 120.0, 340.0))
	parent.add_child(mmi)


# ---------------------------------------------------------------------------
# Low-Level SurfaceTool Primitives (Strictly Outward CW Winding for Godot 4)
# ---------------------------------------------------------------------------

static func _new_sec() -> Dictionary:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return {"st": st, "has_geo": false}


static func _commit_sec(sec: Dictionary) -> ArrayMesh:
	var st: SurfaceTool = sec.st
	st.generate_normals()
	return st.commit()


static func _attach_mesh(parent: Node3D, node_name: String, mesh: Mesh, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static func _sec_catenary_wire(
	sec: Dictionary,
	p_a: Vector3,
	p_b: Vector3,
	sag: float,
	segs: int,
	col: Color
) -> void:
	_sec_catenary_wire_sub(sec, p_a, p_b, sag, segs, 0.0, 1.0, col)


static func _sec_catenary_wire_sub(
	sec: Dictionary,
	p_a: Vector3,
	p_b: Vector3,
	sag: float,
	segs: int,
	u_start: float,
	u_end: float,
	col: Color
) -> void:
	var prev := _catenary_pt(p_a, p_b, sag, u_start)
	for i in range(1, segs + 1):
		var u := lerpf(u_start, u_end, float(i) / float(segs))
		var cur := _catenary_pt(p_a, p_b, sag, u)
		var sway_w := sin(u * PI)
		var c := Color(col.r, col.g, col.b, sway_w)
		_sec_beam(sec, prev, cur, 0.065, 0.065, c, MAT_WIRE, EM_NONE)
		prev = cur


static func _catenary_pt(p_a: Vector3, p_b: Vector3, sag: float, u: float) -> Vector3:
	return p_a.lerp(p_b, u) - Vector3(0.0, sag * sin(u * PI), 0.0)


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
	_sec_box_b(sec, mid, Vector3(length + thick_y * 0.2, thick_y, depth_z), basis, col, mat_type, em_mode)


static func _sec_box(
	sec: Dictionary,
	center: Vector3,
	size: Vector3,
	rot_euler: Vector3,
	col: Color,
	mat_type: float,
	em_mode: float
) -> void:
	_sec_box_b(sec, center, size, Basis.from_euler(rot_euler), col, mat_type, em_mode)


static func _sec_box_b(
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
	# Strictly CW when viewed from outside -> outward normals for Godot 4 SurfaceTool!
	_st_quad_out(st, v001, v011, v111, v101, col, uv2) # +Z
	_st_quad_out(st, v100, v110, v010, v000, col, uv2) # -Z
	_st_quad_out(st, v101, v111, v110, v100, col, uv2) # +X
	_st_quad_out(st, v000, v010, v011, v001, col, uv2) # -X
	_st_quad_out(st, v011, v010, v110, v111, col, uv2) # +Y
	_st_quad_out(st, v000, v001, v101, v100, col, uv2) # -Y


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
	_sec_cyl_b(sec, center, r_bot, r_top, height, segs, Basis.from_euler(rot_euler), col, mat_type, em_mode)


static func _sec_cyl_b(
	sec: Dictionary,
	center: Vector3,
	r_bot: float,
	r_top: float,
	height: float,
	segs: int,
	b: Basis,
	col: Color,
	mat_type: float,
	em_mode: float
) -> void:
	sec.has_geo = true
	var st: SurfaceTool = sec.st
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
		# Outward CW side quad: as angle increases from +X toward +Z, moving left-to-right from outside is a1 -> a0!
		_st_tri_out(st, b1, t1, t0, col, uv2)
		_st_tri_out(st, b1, t0, b0, col, uv2)
		if r_top > 0.001:
			_st_tri_out(st, top_c, t0, t1, col, uv2)
		if r_bot > 0.001:
			_st_tri_out(st, bot_c, b1, b0, col, uv2)


static func _st_quad_out(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color, uv2: Vector2) -> void:
	_st_tri_out(st, a, b, c, col, uv2)
	_st_tri_out(st, a, c, d, col, uv2)


static func _st_tri_out(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, col: Color, uv2: Vector2) -> void:
	st.set_smooth_group(-1)
	for p: Vector3 in [a, b, c]:
		st.set_color(col)
		st.set_uv2(uv2)
		st.add_vertex(p)


static func _smoothstep(edge0: float, edge1: float, x: float) -> float:
	var t := clampf((x - edge0) / maxf(edge1 - edge0, 0.00001), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)
