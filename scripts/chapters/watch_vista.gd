extends RefCounted

## Chapter XV (ch15_watch) — The City That Watches: Kinetic Gaslit Surveillance City Vista.
##
## A monumental blue-hour dark-fantasy industrial surveillance city surrounding the playable
## cross-plaza under martial law. Strictly non-colliding, zero Light3D, zero WorldEnvironment
## edits, zero gameplay or save-state mutations.
##
## Spatial clearance contract (ground y = 0, strictly clear of solids to y = 14.0):
##   - Central approach street: x in [-12, +12], z in [-16, +38] -> clear to y >= 15.6, |x| >= 13.8
##   - East & West wings:       x in [-54, +54], z in [-16, +16] -> clear to y >= 15.6, |x| >= 56.0
##   - North finale square:     x in [-16, +16], z in [-54, -16] -> clear to y >= 15.6, |x| >= 18.0, z <= -56.5
##   - All distant skyline massifs stay safely inside camera.far = 180m from (0, 1.65, 32).
##
## Dynamic state & choice reactivity:
##   - st.watch_phase (0..1, 24s cycle): drives Panopticon clock hands, pendulum, eye saccades,
##     aerial tramcars, and the 0.75..1.00 Curfew Sweep intensification.
##   - st.verdict_done (bool): transitions the city into warm ceasefire — eye tilts skyward in
##     amber-gold, shuttered tenement windows relight, curfew alerts subside.
##   - ch14_flesh.core_choice:
##       "blind" -> Panopticon central eye is tightly shuttered behind interlocking iron-and-brass
##                  iris plates (central beam dark); 6 articulated manual searchlight towers blaze
##                  and sweep criss-crossing carbon-arc beams through the blue-hour fog.
##       "key" (default) -> Mechanical Panopticon eye opens wide with dilating iris blades and a
##                  gimbaled optical barrel that actively tracks street crowds with a colossal
##                  volumetric searchlight beam.
##
## Public API:
##   static func build(game, root: Node3D, st: Dictionary) -> void
##   static func step(game, st: Dictionary, delta: float) -> void

const CITY_SHADER := preload("res://shaders/watch_city.gdshader")
const BEAMS_SHADER := preload("res://shaders/watch_beams.gdshader")
const FABRIC_SHADER := preload("res://shaders/watch_fabric.gdshader")
const SMOKE_SHADER := preload("res://shaders/watch_smoke.gdshader")
const ASH_SHADER := preload("res://shaders/watch_ash.gdshader")

const META := &"watch_vista"

# Material bands for watch_city.gdshader (UV2.x)
const MAT_BRICK := 0.00
const MAT_SLATE := 0.18
const MAT_IRON := 0.36
const MAT_BRASS := 0.54
const MAT_COPPER := 0.72
const MAT_TIMBER := 0.88
const MAT_GLASS := 1.00

# Emissive modes for watch_city.gdshader (UV2.y)
const EM_NONE := 0.00
const EM_WINDOWS := 0.20
const EM_GASLAMP := 0.40
const EM_CLOCK_DIAL := 0.60
const EM_ARC_LENS := 0.80
const EM_BEACON := 0.96

# Hero spatial anchors (facing South toward player arrival at (0, 1.65, 32))
const CLOCK_CENTER := Vector3(0.0, 44.0, -70.6)
const EYE_PIVOT_POS := Vector3(0.0, 44.0, -71.2)
const PENDULUM_PIVOT := Vector3(0.0, 29.8, -69.5)

# Color palette (ACES-tuned blue-hour masonry, damp slate, iron, antique brass, verdigris)
const COL_BRICK_DARK := Color(0.24, 0.20, 0.20, 0.0)
const COL_BRICK_MID := Color(0.34, 0.27, 0.25, 0.0)
const COL_BRICK_STONE := Color(0.36, 0.35, 0.37, 0.0)
const COL_SLATE := Color(0.14, 0.18, 0.25, 0.0)
const COL_SLATE_BLUE := Color(0.18, 0.23, 0.32, 0.0)
const COL_IRON := Color(0.15, 0.18, 0.22, 0.0)
const COL_IRON_DARK := Color(0.10, 0.12, 0.16, 0.0)
const COL_BRASS := Color(0.76, 0.58, 0.30, 0.0)
const COL_BRASS_DARK := Color(0.50, 0.38, 0.22, 0.0)
const COL_COPPER := Color(0.22, 0.42, 0.39, 0.0)
const COL_TIMBER := Color(0.20, 0.16, 0.14, 0.0)
const COL_GAS := Color(1.00, 0.72, 0.36, 0.0)
const COL_ARC := Color(0.80, 0.94, 1.00, 0.0)
const COL_BEACON := Color(1.00, 0.32, 0.16, 0.0)

# Cached reusable procedural meshes
static var _unit_quad: QuadMesh
static var _tram_mesh: ArrayMesh
static var _airship_hull_mesh: ArrayMesh
static var _airship_prop_mesh: ArrayMesh
static var _airship_beam_mesh: ArrayMesh
static var _searchlight_drum_mesh: ArrayMesh
static var _manual_beam_mesh: ArrayMesh
static var _eye_barrel_mesh: ArrayMesh
static var _eye_beam_mesh: ArrayMesh
static var _iris_blade_mesh: ArrayMesh
static var _gear_ring_mesh: ArrayMesh
static var _hand_minute_mesh: ArrayMesh
static var _hand_hour_mesh: ArrayMesh
static var _pendulum_mesh: ArrayMesh
static var _semaphore_arm_mesh: ArrayMesh


# ---------------------------------------------------------------------------
# Public API
# ---------------------------------------------------------------------------

static func build(game, root: Node3D, st: Dictionary) -> void:
	if not is_instance_valid(root):
		return
	_ensure_cached_meshes()

	var container := Node3D.new()
	container.name = "watch_vista"
	root.add_child(container)

	var rng := RandomNumberGenerator.new()
	rng.seed = 150915

	var city_mat := ShaderMaterial.new()
	city_mat.shader = CITY_SHADER
	city_mat.set_shader_parameter("u_use_instance_custom", false)

	var beams_mat := ShaderMaterial.new()
	beams_mat.shader = BEAMS_SHADER

	var fabric_mat := ShaderMaterial.new()
	fabric_mat.shader = FABRIC_SHADER

	var smoke_mat := ShaderMaterial.new()
	smoke_mat.shader = SMOKE_SHADER

	var ash_mat := ShaderMaterial.new()
	ash_mat.shader = ASH_SHADER

	# Spatially disjoint static city sectors (every AABB stays strictly outside playable footprints or y >= 15.6)
	var sectors := {
		"sw_corner": _new_sec(),
		"se_corner": _new_sec(),
		"nw_corner": _new_sec(),
		"ne_corner": _new_sec(),
		"north_citadel": _new_sec(),
		"north_skyline": _new_sec(),
		"west_outer": _new_sec(),
		"east_outer": _new_sec(),
		"south_skyline": _new_sec(),
		"overhead_cables": _new_sec(),
	}

	var smoke_sec := _new_sec()
	var fabric_sec := _new_sec()
	var halo_sec := _new_sec()

	# 1. Close Corner Tenement Clusters, Chimneys, Gaslamps & Alley Fog Shafts
	_build_south_corner(sectors.sw_corner, smoke_sec, fabric_sec, halo_sec, -1.0, rng)
	_build_south_corner(sectors.se_corner, smoke_sec, fabric_sec, halo_sec, 1.0, rng)
	_build_north_corner(sectors.nw_corner, smoke_sec, fabric_sec, halo_sec, -1.0, rng)
	_build_north_corner(sectors.ne_corner, smoke_sec, fabric_sec, halo_sec, 1.0, rng)

	# 2. Monumental Panopticon Clock Citadel Architecture (z <= -58)
	_build_panopticon_citadel(sectors.north_citadel, smoke_sec, fabric_sec, halo_sec, rng)

	# 3. 360-Degree Terraced City Amphitheater & Distant Industrial Skyline (within far = 180)
	_build_north_skyline(sectors.north_skyline, smoke_sec, rng)
	_build_outer_wing_city(sectors.west_outer, smoke_sec, halo_sec, -1.0, rng)
	_build_outer_wing_city(sectors.east_outer, smoke_sec, halo_sec, 1.0, rng)
	_build_south_skyline(sectors.south_skyline, smoke_sec, halo_sec, rng)

	# 4. Overhead Tramway Cables, Telegraph Catenaries & High Tenement Washlines (strictly y >= 16.4)
	_build_overhead_cables_and_washlines(sectors.overhead_cables, fabric_sec, rng)

	# Commit batched static sectors
	for sname: String in sectors.keys():
		_commit_sec(container, sname, sectors[sname], city_mat)

	# Commit batched volumetric gaslamp fog halos & twilight canyon mist shafts
	var halos_mi := _commit_sec(container, "gaslamp_halos_and_shafts", halo_sec, beams_mat)
	if halos_mi != null:
		halos_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		halos_mi.custom_aabb = AABB(Vector3(-120.0, -4.0, -135.0), Vector3(240.0, 110.0, 225.0))

	# Commit batched billowing chimney smoke plumes
	var smoke_mi := _commit_sec(container, "chimney_smoke_plumes", smoke_sec, smoke_mat)
	if smoke_mi != null:
		smoke_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		smoke_mi.custom_aabb = AABB(Vector3(-125.0, 14.0, -140.0), Vector3(250.0, 95.0, 230.0))

	# Commit batched pale airborne wind-whipped banners & laundry sheets
	var fabric_mi := _commit_sec(container, "airborne_fabric", fabric_sec, fabric_mat)
	if fabric_mi != null:
		fabric_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fabric_mi.custom_aabb = AABB(Vector3(-75.0, 4.0, -95.0), Vector3(150.0, 80.0, 150.0))

	# 5. Kinetic Hero Rig: Panopticon Clock Hands, Pendulum, Exposed Gears, 12-Blade Iris, Gimbaled Eye & Beam
	var panopticon_rig := _build_panopticon_rig(container, city_mat, beams_mat)

	# 6. Kinetic Manual Searchlight Towers (4 corner iron watch-towers + 2 citadel shoulder turrets)
	var manual_towers := _build_manual_searchlight_towers(container, city_mat, beams_mat)

	# 7. Kinetic Suspended Gaslit Aerial Tramcars riding the overhead cables (y >= 18.5)
	var tram_rigs := _build_aerial_trams(container, city_mat, beams_mat)

	# 8. Kinetic Moving Armored Police Airships patrolling high above the city (y = 46..72)
	var airship_rigs := _build_police_airships(container, city_mat, beams_mat)

	# 9. GPU-Animated Camera-Wrapping Pale Airborne Ash, Paper Flakes & Warm Embers
	_build_airborne_ash(container, ash_mat, rng)

	var init_blind := _is_blind_choice(game, st)
	var init_verdict := _read_verdict(st)
	var init_phase := _read_phase(st)

	var runtime := {
		"container": container,
		"city_mat": city_mat,
		"beams_mat": beams_mat,
		"fabric_mat": fabric_mat,
		"smoke_mat": smoke_mat,
		"ash_mat": ash_mat,
		"panopticon": panopticon_rig,
		"manual_towers": manual_towers,
		"trams": tram_rigs,
		"airships": airship_rigs,
		"time": 0.0,
		"phase": init_phase,
		"curfew": _curfew_curve(init_phase, 1.0 if init_verdict else 0.0),
		"verdict": 1.0 if init_verdict else 0.0,
		"blind": 1.0 if init_blind else 0.0,
		"eye_yaw": 0.0,
		"eye_pitch": -0.34,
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
	runtime.time = float(runtime.time) + dt
	runtime.phase = _read_phase(st)

	var target_verdict := 1.0 if _read_verdict(st) else 0.0
	runtime.verdict = move_toward(float(runtime.verdict), target_verdict, dt * 0.42)

	var target_blind := 1.0 if _is_blind_choice(game, st) else 0.0
	runtime.blind = move_toward(float(runtime.blind), target_blind, dt * 1.6)

	var target_curfew := _curfew_curve(float(runtime.phase), float(runtime.verdict))
	runtime.curfew = move_toward(float(runtime.curfew), target_curfew, dt * 1.8)

	_apply_runtime(runtime)


# ---------------------------------------------------------------------------
# State Readers & Runtime Animation Driver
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


static func _read_phase(st: Dictionary) -> float:
	if st == null:
		return 0.0
	return fposmod(float(st.get("watch_phase", 0.0)), 1.0)


static func _read_verdict(st: Dictionary) -> bool:
	if st == null:
		return false
	return bool(st.get("verdict_done", false)) and st.get("verdict_choice", "") != "witness"


static func _is_blind_choice(game, st: Dictionary) -> bool:
	var choice := ""
	if game != null and game is Object:
		var states = game.get("level_states")
		if states is Dictionary:
			var flesh = states.get("ch14_flesh")
			if flesh is Dictionary:
				choice = str(flesh.get("core_choice", ""))
	if choice.is_empty() and st != null:
		choice = str(st.get("core_choice", ""))
	return choice == "blind"


static func _curfew_curve(phase: float, verdict: float) -> float:
	# Last quarter (0.75..1.00) is the Curfew Sweep with smooth wrap-safe shoulders.
	var rise := _smoothstep(0.72, 0.77, phase)
	var fall := 1.0 - _smoothstep(0.965, 1.0, phase)
	return clampf(rise * fall * (1.0 - verdict * 0.92), 0.0, 1.0)


static func _apply_runtime(rt: Dictionary) -> void:
	var t := float(rt.time)
	var phase := float(rt.phase)
	var curfew := float(rt.curfew)
	var verdict := _smoothstep(0.0, 1.0, float(rt.verdict))
	var blind := _smoothstep(0.0, 1.0, float(rt.blind))

	var city_mat: ShaderMaterial = rt.city_mat
	city_mat.set_shader_parameter("u_time", t)
	city_mat.set_shader_parameter("u_phase", phase)
	city_mat.set_shader_parameter("u_curfew", curfew)
	city_mat.set_shader_parameter("u_verdict", verdict)
	city_mat.set_shader_parameter("u_blind", blind)

	var beams_mat: ShaderMaterial = rt.beams_mat
	beams_mat.set_shader_parameter("u_time", t)
	beams_mat.set_shader_parameter("u_curfew", curfew)
	beams_mat.set_shader_parameter("u_verdict", verdict)
	beams_mat.set_shader_parameter("u_blind", blind)
	beams_mat.set_shader_parameter("u_eye_power", 1.0 - blind)
	beams_mat.set_shader_parameter("u_manual_power", clampf(blind * (0.95 + 0.25 * curfew), 0.0, 1.25))

	for mkey: String in ["fabric_mat", "smoke_mat", "ash_mat"]:
		var mat: ShaderMaterial = rt[mkey]
		mat.set_shader_parameter("u_time", t)
		mat.set_shader_parameter("u_curfew", curfew)
		mat.set_shader_parameter("u_verdict", verdict)

	_animate_panopticon(rt, t, phase, curfew, verdict, blind)
	_animate_manual_towers(rt.manual_towers, t, phase, curfew, verdict, blind)
	_animate_trams(rt.trams, t, phase, curfew)
	_animate_airships(rt.airships, t, curfew, verdict)


# ---------------------------------------------------------------------------
# Hero Kinetic Rig: Monumental Panopticon Clock & Articulated Searching Iris
# ---------------------------------------------------------------------------

static func _build_panopticon_rig(parent: Node3D, city_mat: Material, beams_mat: Material) -> Dictionary:
	var rig := Node3D.new()
	rig.name = "panopticon_clock_rig"
	rig.position = CLOCK_CENTER
	parent.add_child(rig)

	# Slowly rotating exposed clockwork gear ring behind the dial
	var gear_ring := _attach_mesh(rig, "clockwork_gear_ring", _gear_ring_mesh, city_mat)
	gear_ring.position = Vector3(0.0, 0.0, -1.6)

	# Minute/Sweep Hand & Hour Hand in front of dial face (z = +0.55..+0.95)
	var min_pivot := Node3D.new()
	min_pivot.name = "clock_minute_hand"
	min_pivot.position = Vector3(0.0, 0.0, 0.92)
	rig.add_child(min_pivot)
	_attach_mesh(min_pivot, "hand_mesh", _hand_minute_mesh, city_mat)

	var hour_pivot := Node3D.new()
	hour_pivot.name = "clock_hour_hand"
	hour_pivot.position = Vector3(0.0, 0.0, 0.62)
	rig.add_child(hour_pivot)
	_attach_mesh(hour_pivot, "hand_mesh", _hand_hour_mesh, city_mat)

	# Swinging Great Pendulum inside the open lower citadel arch
	var pend_pivot := Node3D.new()
	pend_pivot.name = "great_pendulum"
	pend_pivot.position = PENDULUM_PIVOT
	parent.add_child(pend_pivot)
	_attach_mesh(pend_pivot, "pendulum_mesh", _pendulum_mesh, city_mat)

	# 12 Articulated Overlapping Brass-and-Iron Iris Shutter Blades around the 7.2m oculus!
	var iris_holder := Node3D.new()
	iris_holder.name = "panopticon_iris_ring"
	iris_holder.position = Vector3(0.0, 0.0, 0.25)
	rig.add_child(iris_holder)

	var iris_blades: Array[Node3D] = []
	for i in 12:
		var ang := float(i) * TAU / 12.0
		var bp := Node3D.new()
		bp.name = "iris_blade_%02d" % i
		bp.position = Vector3(cos(ang) * 7.35, sin(ang) * 7.35, float(i % 2) * 0.14)
		bp.rotation.z = ang
		iris_holder.add_child(bp)
		var leaf := Node3D.new()
		leaf.name = "leaf"
		bp.add_child(leaf)
		_attach_mesh(leaf, "blade_mesh", _iris_blade_mesh, city_mat)
		iris_blades.append(leaf)

	# Gimbaled Mechanical Eye & Searchlight Barrel (yaw -> pitch -> barrel + volumetric beam)
	var eye_yaw := Node3D.new()
	eye_yaw.name = "panopticon_eye_yaw"
	eye_yaw.position = EYE_PIVOT_POS
	parent.add_child(eye_yaw)

	var eye_pitch := Node3D.new()
	eye_pitch.name = "panopticon_eye_pitch"
	eye_yaw.add_child(eye_pitch)

	var barrel := _attach_mesh(eye_pitch, "eye_optic_barrel", _eye_barrel_mesh, city_mat)
	var eye_beam := _attach_mesh(eye_pitch, "panopticon_searchlight_beam", _eye_beam_mesh, beams_mat)
	eye_beam.position = Vector3(0.0, 0.0, 4.1)
	eye_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	eye_beam.custom_aabb = AABB(Vector3(-28.0, -28.0, 0.0), Vector3(56.0, 56.0, 140.0))

	# Twin Articulated Curfew Semaphore Signal Arms on the Citadel belfry shoulders
	var sem_left := Node3D.new()
	sem_left.name = "semaphore_west"
	sem_left.position = Vector3(-27.8, 63.0, -72.0)
	parent.add_child(sem_left)
	_attach_mesh(sem_left, "arm", _semaphore_arm_mesh, city_mat)

	var sem_right := Node3D.new()
	sem_right.name = "semaphore_east"
	sem_right.position = Vector3(27.8, 63.0, -72.0)
	sem_right.scale.x = -1.0
	parent.add_child(sem_right)
	_attach_mesh(sem_right, "arm", _semaphore_arm_mesh, city_mat)

	return {
		"rig": rig,
		"gear": gear_ring,
		"minute": min_pivot,
		"hour": hour_pivot,
		"pendulum": pend_pivot,
		"iris_blades": iris_blades,
		"eye_yaw": eye_yaw,
		"eye_pitch": eye_pitch,
		"barrel": barrel,
		"eye_beam": eye_beam,
		"sem_left": sem_left,
		"sem_right": sem_right,
	}


static func _animate_panopticon(
	rt: Dictionary,
	t: float,
	phase: float,
	curfew: float,
	verdict: float,
	blind: float
) -> void:
	var p: Dictionary = rt.panopticon
	if not is_instance_valid(p.rig):
		return

	# 1. Clockwork gear & hands driven by st.watch_phase (with subtle crisp mechanical escapement tick)
	var tick_steps := 48.0
	var raw_step := phase * tick_steps
	var snapped: float = floor(raw_step) + _smoothstep(0.0, 0.24, fposmod(raw_step, 1.0))
	var tick_phase := snapped / tick_steps
	(p.minute as Node3D).rotation.z = -tick_phase * TAU
	(p.hour as Node3D).rotation.z = -(phase * 0.25 + 0.14) * TAU
	(p.gear as Node3D).rotation.z = t * 0.08 + phase * TAU * 0.5

	# 2. Great Pendulum swings with heavy cathedral-clock rhythm (faster urgency on curfew)
	var pend_amp := lerpf(0.24, 0.34, curfew) * lerpf(1.0, 0.65, verdict)
	var pend_freq := PI * 1.0 # 2-second full swing period (matches 24s / 12 ticks)
	(p.pendulum as Node3D).rotation.z = sin(t * pend_freq) * pend_amp

	# 3. Curfew Semaphore Arms drop to resting 55 deg normally, snap to alert horizontal on curfew!
	var sem_ang := lerpf(0.95, 0.04, curfew)
	sem_ang = lerpf(sem_ang, 1.25, verdict)
	(p.sem_left as Node3D).rotation.z = sem_ang
	(p.sem_right as Node3D).rotation.z = sem_ang

	# 4. Articulated Mechanical Eye Tracking (crowd hotspots -> curfew sweep -> verdict ceasefire)
	# Crowd zones around the playable city as seen from EYE_PIVOT_POS (0, 44, -71.2) looking toward +Z:
	var targets: Array[Vector3] = [
		Vector3(0.0, 1.5, 24.0),    # South approach avenue & arrival crowd
		Vector3(-34.0, 2.0, 2.0),   # West wing tenement street
		Vector3(0.0, 1.5, -28.0),   # North finale plaza
		Vector3(34.0, 2.0, -2.0),   # East wing market lane
		Vector3(-14.0, 2.0, 18.0),  # South-west crossroads
	]
	var slot_f := fposmod(phase * 5.0, 5.0)
	var idx_a := int(floor(slot_f)) % 5
	var idx_b := (idx_a + 1) % 5
	var local_u := fposmod(slot_f, 1.0)
	# Crisp saccade transit in first 28% of slot, then steady crowd-tracking dwell for 72%!
	var blend := _smoothstep(0.0, 0.28, local_u)
	var aim_pos := targets[idx_a].lerp(targets[idx_b], blend)
	# Micro-scan jitter while dwelling on crowd
	aim_pos.x += sin(t * 1.15) * 3.8
	aim_pos.z += cos(t * 0.85) * 2.5

	# During Curfew Sweep (0.75..1.00), execute an unmistakable sweeping interrogation scan!
	var sweep_u := clampf((phase - 0.75) / 0.25, 0.0, 1.0)
	var curfew_pos := Vector3(sin(sweep_u * TAU * 1.5) * 36.0, 1.0, lerpf(-32.0, 34.0, 0.5 + 0.5 * cos(sweep_u * TAU)))
	aim_pos = aim_pos.lerp(curfew_pos, curfew)

	# Compute yaw & pitch from EYE_PIVOT_POS toward aim_pos (local +Z points toward +Z South)
	var to_aim := aim_pos - EYE_PIVOT_POS
	var horiz_d := maxf(Vector2(to_aim.x, to_aim.z).length(), 1.0)
	var target_yaw := clampf(atan2(to_aim.x, to_aim.z), -0.64, 0.64)
	var target_pitch := clampf(-atan2(to_aim.y, horiz_d), -0.30, 0.72)

	# On verdict_done, tilt gracefully upward into a warm skyward ceasefire beacon!
	target_yaw = lerpf(target_yaw, sin(t * 0.22) * 0.16, verdict)
	target_pitch = lerpf(target_pitch, -0.34, verdict) # negative pitch tilts local +Z UPWARD in Godot!

	var eye_yaw: Node3D = p.eye_yaw
	var eye_pitch: Node3D = p.eye_pitch
	eye_yaw.rotation.y = target_yaw
	eye_pitch.rotation.x = target_pitch

	# Retract barrel slightly behind closed shutters when blind
	(p.barrel as Node3D).position.z = lerpf(0.25, -2.6, blind)
	(p.barrel as Node3D).visible = blind < 0.92
	var eye_beam: Node3D = p.eye_beam
	eye_beam.visible = blind < 0.94
	# Narrow & intensify beam slightly during curfew focus
	var beam_w := lerpf(1.0, 0.80, curfew) * lerpf(1.0, 1.24, verdict)
	eye_beam.scale = Vector3(beam_w, beam_w, 1.0)

	# 5. 12 Articulated Iris Shutter Blades:
	#    blind = 1.0 -> tightly locked shut over the oculus (blade_rot = 0.02 rad, pointing inward)
	#    blind = 0.0 -> wide open with live optical dilation when tracking crowds & narrowing on curfew!
	var dwell_dilate := sin(local_u * PI) * 0.09
	var open_rot := lerpf(0.96 - dwell_dilate, 0.72, curfew)
	open_rot = lerpf(open_rot, 1.06, verdict)
	var blade_rot := lerpf(open_rot, 0.02, blind)
	var blades: Array = p.iris_blades
	for i in blades.size():
		var leaf: Node3D = blades[i]
		leaf.rotation.z = blade_rot


# ---------------------------------------------------------------------------
# 6 Manual Searchlight Towers (Blazing Hero Feature in "blind" core_choice!)
# ---------------------------------------------------------------------------

static func _build_manual_searchlight_towers(
	parent: Node3D,
	city_mat: Material,
	beams_mat: Material
) -> Array[Dictionary]:
	var towers: Array[Dictionary] = []

	# 4 standalone iron watch-bastion searchlight towers + 2 Panopticon shoulder turrets
	# All strictly outside playable regions (NW, NE, SW, SE pockets & North Citadel)!
	var specs := [
		{"pos": Vector3(-25.5, 31.5, -26.5), "base_y": -10.0, "standalone": true,  "yaw0": 0.62,  "sweep": 0.55, "pitch0": 0.42, "spd": 0.68, "phase": 0.0},
		{"pos": Vector3(25.5, 33.5, -26.5),  "base_y": -10.0, "standalone": true,  "yaw0": -0.62, "sweep": 0.55, "pitch0": 0.44, "spd": 0.74, "phase": 1.7},
		{"pos": Vector3(-23.5, 25.5, 22.5),  "base_y": 14.0,  "standalone": true,  "yaw0": 2.35,  "sweep": 0.52, "pitch0": 0.34, "spd": 0.62, "phase": 3.1},
		{"pos": Vector3(23.5, 27.0, 22.5),   "base_y": 14.0,  "standalone": true,  "yaw0": -2.35, "sweep": 0.52, "pitch0": 0.36, "spd": 0.70, "phase": 4.4},
		{"pos": Vector3(-22.5, 58.8, -71.5), "base_y": 58.0,  "standalone": false, "yaw0": 0.28,  "sweep": 0.44, "pitch0": 0.66, "spd": 0.54, "phase": 0.9},
		{"pos": Vector3(22.5, 58.8, -71.5),  "base_y": 58.0,  "standalone": false, "yaw0": -0.28, "sweep": 0.44, "pitch0": 0.66, "spd": 0.59, "phase": 2.6},
	]

	for i in specs.size():
		var sp: Dictionary = specs[i]
		var top_pos: Vector3 = sp.pos
		var holder := Node3D.new()
		holder.name = "manual_searchlight_%02d" % i
		holder.position = top_pos
		parent.add_child(holder)

		# Build standalone iron lattice tower legs & crow's-nest deck in its own local mesh
		if bool(sp.standalone):
			var tsec := _new_sec()
			var h: float = top_pos.y - float(sp.base_y)
			var w_top := 2.2
			var w_bot := 4.0
			# 4 battered corner iron legs
			for sx in [-1.0, 1.0]:
				for sz in [-1.0, 1.0]:
					var p0 := Vector3(sx * w_bot * 0.5, -h, sz * w_bot * 0.5)
					var p1 := Vector3(sx * w_top * 0.5, -0.3, sz * w_top * 0.5)
					_sec_strut(tsec, p0, p1, 0.24, COL_IRON, MAT_IRON, EM_NONE)
			# Horizontal iron cross-brace tiers
			var tiers := maxi(2, int(h / 7.5))
			for ti in range(1, tiers):
				var frac := float(ti) / float(tiers)
				var ty := lerpf(-h, -0.5, frac)
				var hw := lerpf(w_bot, w_top, frac) * 0.5
				_sec_box(tsec, Vector3(0.0, ty, hw), Vector3(hw * 2.0, 0.22, 0.22), Vector3.ZERO, COL_IRON, MAT_IRON, EM_NONE)
				_sec_box(tsec, Vector3(0.0, ty, -hw), Vector3(hw * 2.0, 0.22, 0.22), Vector3.ZERO, COL_IRON, MAT_IRON, EM_NONE)
				_sec_box(tsec, Vector3(hw, ty, 0.0), Vector3(0.22, 0.22, hw * 2.0), Vector3.ZERO, COL_IRON, MAT_IRON, EM_NONE)
				_sec_box(tsec, Vector3(-hw, ty, 0.0), Vector3(0.22, 0.22, hw * 2.0), Vector3.ZERO, COL_IRON, MAT_IRON, EM_NONE)
			# Crow's-nest operator platform, railing & warm oil watch-lantern
			_sec_box(tsec, Vector3(0.0, -0.25, 0.0), Vector3(4.2, 0.5, 4.2), Vector3.ZERO, COL_IRON_DARK, MAT_IRON, EM_NONE)
			for side in [-1.0, 1.0]:
				_sec_box(tsec, Vector3(side * 2.0, 0.85, 0.0), Vector3(0.14, 0.14, 4.1), Vector3.ZERO, COL_BRASS_DARK, MAT_BRASS, EM_NONE)
				_sec_box(tsec, Vector3(0.0, 0.85, side * 2.0), Vector3(4.1, 0.14, 0.14), Vector3.ZERO, COL_BRASS_DARK, MAT_BRASS, EM_NONE)
			# Operator silhouette cabin hood + dim amber crow's-nest lantern + top beacon
			_sec_box(tsec, Vector3(-1.1, 1.1, -1.1), Vector3(1.1, 2.2, 1.1), Vector3.ZERO, COL_TIMBER, MAT_TIMBER, EM_NONE)
			_sec_box(tsec, Vector3(1.5, 1.35, 1.5), Vector3(0.32, 0.44, 0.32), Vector3.ZERO, COL_GAS, MAT_GLASS, EM_GASLAMP)
			_sec_box(tsec, Vector3(-1.5, 2.5, -1.5), Vector3(0.28, 0.28, 0.28), Vector3.ZERO, COL_BEACON, MAT_GLASS, EM_BEACON)
			_commit_sec(holder, "tower_frame", tsec, city_mat)

		# Pivoted Searchlight Drum (yaw -> pitch -> drum + beam)
		var yaw_n := Node3D.new()
		yaw_n.name = "yaw"
		yaw_n.position = Vector3(0.0, 1.45, 0.0)
		holder.add_child(yaw_n)

		var pitch_n := Node3D.new()
		pitch_n.name = "pitch"
		yaw_n.add_child(pitch_n)

		_attach_mesh(pitch_n, "drum", _searchlight_drum_mesh, city_mat)
		var beam := _attach_mesh(pitch_n, "beam", _manual_beam_mesh, beams_mat)
		beam.position = Vector3(0.0, 0.0, 1.25)
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		beam.custom_aabb = AABB(Vector3(-16.0, -16.0, 0.0), Vector3(32.0, 32.0, 96.0))

		towers.append({
			"yaw": yaw_n,
			"pitch": pitch_n,
			"beam": beam,
			"yaw0": float(sp.yaw0),
			"sweep": float(sp.sweep),
			"pitch0": float(sp.pitch0),
			"spd": float(sp.spd),
			"phase": float(sp.phase),
		})

	return towers


static func _animate_manual_towers(
	towers: Array,
	t: float,
	phase: float,
	curfew: float,
	verdict: float,
	blind: float
) -> void:
	for td in towers:
		var yaw_n: Node3D = td.yaw
		var pitch_n: Node3D = td.pitch
		var beam: Node3D = td.beam
		if not is_instance_valid(yaw_n):
			continue

		var active := blind > 0.05
		beam.visible = active
		if not active:
			# Parked dark in "key" mode
			yaw_n.rotation.y = float(td.yaw0)
			pitch_n.rotation.x = 0.55
			continue

		var spd := float(td.spd) * lerpf(1.0, 1.65, curfew) * lerpf(1.0, 0.35, verdict)
		var ph := float(td.phase)
		var sw := sin(t * spd + ph) * float(td.sweep) + sin(phase * TAU + ph) * 0.14 * curfew
		var pt := float(td.pitch0) + cos(t * (spd * 0.72) + ph * 1.3) * 0.15
		# On verdict_done, tilt manual beams gracefully skyward in solidarity!
		pt = lerpf(pt, -0.45, verdict)

		yaw_n.rotation.y = float(td.yaw0) + sw
		pitch_n.rotation.x = pt
		var bw := lerpf(1.0, 0.84, curfew) * lerpf(1.0, 1.18, verdict)
		beam.scale = Vector3(bw, bw, 1.0)


# ---------------------------------------------------------------------------
# 3 Kinetic Suspended Gaslit Aerial Tramcars (Strictly y >= 18.5!)
# ---------------------------------------------------------------------------

static func _build_aerial_trams(parent: Node3D, city_mat: Material, beams_mat: Material) -> Array[Dictionary]:
	var trams: Array[Dictionary] = []
	# Each tram glides back and forth along an overhead East-West cableway strictly above y = 18.5!
	var lines := [
		{"z": 10.0,  "y_end": 22.8, "sag": 2.4, "span": 46.0, "spd": 0.055, "off": 0.18, "dir": 1.0},
		{"z": -22.0, "y_end": 29.2, "sag": 2.8, "span": 48.0, "spd": 0.044, "off": 0.62, "dir": -1.0},
		{"z": -59.5, "y_end": 35.0, "sag": 3.0, "span": 58.0, "spd": 0.036, "off": 0.37, "dir": 1.0},
	]

	for i in lines.size():
		var ln: Dictionary = lines[i]
		var car := Node3D.new()
		car.name = "aerial_tram_%02d" % i
		parent.add_child(car)
		_attach_mesh(car, "carriage", _tram_mesh, city_mat)

		# Subtle warm gas-headlamp fog cones on front & back of the tramcar
		var hsec := _new_sec()
		_sec_beam_cone(hsec, Vector3(2.8, -1.65, 0.0), Vector3(1.0, -0.25, 0.0).normalized(), 0.25, 2.2, 11.0, 10, Color(1.0, 0.78, 0.42, 0.76))
		_sec_beam_cone(hsec, Vector3(-2.8, -1.65, 0.0), Vector3(-1.0, -0.25, 0.0).normalized(), 0.25, 2.2, 11.0, 10, Color(1.0, 0.78, 0.42, 0.76))
		var hmi := _commit_sec(car, "headlamps", hsec, beams_mat)
		if hmi != null:
			hmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

		trams.append({
			"node": car,
			"z": float(ln.z),
			"y_end": float(ln.y_end),
			"sag": float(ln.sag),
			"span": float(ln.span),
			"spd": float(ln.spd),
			"off": float(ln.off),
			"dir": float(ln.dir),
		})

	return trams


static func _animate_trams(trams: Array, t: float, _phase: float, curfew: float) -> void:
	for tr in trams:
		var car: Node3D = tr.node
		if not is_instance_valid(car):
			continue
		var u_raw := fposmod(t * float(tr.spd) + float(tr.off), 2.0)
		var u := u_raw if u_raw <= 1.0 else (2.0 - u_raw)
		var s := _smoothstep(0.0, 1.0, u)
		var half_span := float(tr.span)
		var x := lerpf(-half_span, half_span, s) * float(tr.dir)
		var xn := clampf(x / half_span, -1.0, 1.0)
		# Parabolic catenary cable sag matching the static overhead cable geometry!
		var y := float(tr.y_end) - float(tr.sag) * (1.0 - xn * xn)
		car.position = Vector3(x, y, float(tr.z))
		# Gentle wind-rock pendulum sway perpendicular to cable
		var sway := sin(t * 1.35 + float(tr.off) * 19.0) * (0.045 + 0.025 * curfew)
		car.rotation = Vector3(sway, 0.0, -xn * 0.06)


# ---------------------------------------------------------------------------
# 4 Moving Armored Police Airships (Patrol Dirigibles, y = 46..74)
# ---------------------------------------------------------------------------

static func _build_police_airships(parent: Node3D, city_mat: Material, beams_mat: Material) -> Array[Dictionary]:
	var ships: Array[Dictionary] = []
	var routes := [
		{"center": Vector3(0.0, 53.0, -40.0),   "rx": 52.0, "rz": 20.0, "spd": 0.115, "ph": 0.45, "scale": 1.15},
		{"center": Vector3(-30.0, 48.0, 6.0),   "rx": 34.0, "rz": 28.0, "spd": -0.095,"ph": 2.20, "scale": 0.96},
		{"center": Vector3(32.0, 58.0, -6.0),   "rx": 36.0, "rz": 28.0, "spd": 0.088, "ph": 4.10, "scale": 1.00},
		{"center": Vector3(0.0, 72.0, -60.0),   "rx": 46.0, "rz": 24.0, "spd": -0.072,"ph": 5.30, "scale": 1.22},
	]

	for i in routes.size():
		var r: Dictionary = routes[i]
		var ship := Node3D.new()
		ship.name = "police_airship_%02d" % i
		ship.scale = Vector3.ONE * float(r.scale)
		parent.add_child(ship)

		_attach_mesh(ship, "hull", _airship_hull_mesh, city_mat)

		# Twin spinning side brass propellers
		var prop_l := _attach_mesh(ship, "prop_l", _airship_prop_mesh, city_mat)
		prop_l.position = Vector3(-2.65, -2.15, -1.2)
		var prop_r := _attach_mesh(ship, "prop_r", _airship_prop_mesh, city_mat)
		prop_r.position = Vector3(2.65, -2.15, -1.2)

		# Downward sweeping volumetric belly searchlight turret
		var turret := Node3D.new()
		turret.name = "belly_searchlight"
		turret.position = Vector3(0.0, -3.5, 2.4)
		ship.add_child(turret)
		var beam := _attach_mesh(turret, "beam", _airship_beam_mesh, beams_mat)
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		beam.custom_aabb = AABB(Vector3(-12.0, -56.0, -12.0), Vector3(24.0, 58.0, 24.0))

		ships.append({
			"node": ship,
			"prop_l": prop_l,
			"prop_r": prop_r,
			"turret": turret,
			"center": r.center,
			"rx": float(r.rx),
			"rz": float(r.rz),
			"spd": float(r.spd),
			"ph": float(r.ph),
		})

	return ships


static func _animate_airships(ships: Array, t: float, curfew: float, verdict: float) -> void:
	for s in ships:
		var node: Node3D = s.node
		if not is_instance_valid(node):
			continue
		var spd := float(s.spd) * lerpf(1.0, 1.25, curfew) * lerpf(1.0, 0.65, verdict)
		var ang := t * spd + float(s.ph)
		var rx := float(s.rx)
		var rz := float(s.rz)
		var c: Vector3 = s.center

		var px := c.x + cos(ang) * rx
		var pz := c.z + sin(ang) * rz
		var bob := sin(t * 0.72 + float(s.ph)) * 1.15
		# Dip lower during curfew sweep, rise peacefully after verdict
		var py := c.y + bob - curfew * 3.4 + verdict * 5.2
		node.position = Vector3(px, py, pz)

		# Face tangent direction of elliptical flight path (+Z is ship nose!)
		var vx := -sin(ang) * rx * spd
		var vz := cos(ang) * rz * spd
		var heading := atan2(vx, vz)
		var bank := -signf(spd) * 0.08
		var pitch := sin(t * 0.55 + float(s.ph)) * 0.035
		node.rotation = Vector3(pitch, heading, bank)

		# Spin twin brass propellers
		(s.prop_l as Node3D).rotation.z = t * 14.0
		(s.prop_r as Node3D).rotation.z = -t * 14.0

		# Sweep belly searchlight cone across roofs below
		var turret: Node3D = s.turret
		var sw_x := sin(t * (0.95 + curfew * 0.65) + float(s.ph)) * (0.28 + 0.16 * curfew)
		var sw_z := cos(t * 0.78 + float(s.ph) * 1.4) * (0.22 + 0.12 * curfew)
		turret.rotation = Vector3(sw_x, 0.0, sw_z)


# ---------------------------------------------------------------------------
# Close Corner Tenement Districts (SW, SE, NW, NE pockets)
# ---------------------------------------------------------------------------

static func _build_south_corner(
	sec: Dictionary,
	smoke_sec: Dictionary,
	fabric_sec: Dictionary,
	halo_sec: Dictionary,
	side: float,
	rng: RandomNumberGenerator
) -> void:
	# Strictly |x| >= 14.2, z >= 18.2 (completely outside central street |x|<=12, wings z<=16!)
	# Front row of crooked steep gaslit tenements right beside arrival (0, 1.65, 32)
	_add_tenement(sec, smoke_sec, halo_sec, Vector3(side * 18.2, 0.0, 22.8), Vector3(7.6, 20.5, 8.6), 5.6, side < 0.0, true, rng)
	_add_tenement(sec, smoke_sec, halo_sec, Vector3(side * 18.6, 0.0, 31.8), Vector3(8.2, 18.0, 9.2), 5.2, side < 0.0, true, rng)
	_add_tenement(sec, smoke_sec, halo_sec, Vector3(side * 18.8, 0.0, 41.2), Vector3(8.6, 23.0, 9.4), 6.0, side < 0.0, false, rng)

	# Second stepped tier rising dramatically behind front tenements (layered steep skyline!)
	_add_tenement(sec, smoke_sec, halo_sec, Vector3(side * 29.0, 0.0, 24.0), Vector3(11.0, 27.5, 11.2), 7.2, side < 0.0, false, rng)
	_add_tenement(sec, smoke_sec, halo_sec, Vector3(side * 30.2, 0.0, 36.2), Vector3(11.6, 31.0, 12.0), 7.8, side < 0.0, false, rng)
	_add_tenement(sec, smoke_sec, halo_sec, Vector3(side * 43.0, 0.0, 26.5), Vector3(13.0, 34.0, 13.4), 8.2, side < 0.0, false, rng)
	_add_tenement(sec, smoke_sec, halo_sec, Vector3(side * 44.0, 0.0, 40.5), Vector3(13.4, 37.5, 13.0), 8.6, side < 0.0, false, rng)

	# Rooftop iron tram pylon anchored atop front tenement (carries the z = 10 & z = 24 cables)
	_add_roof_pylon(sec, Vector3(side * 16.5, 19.5, 19.2), 7.2)

	# Tall industrial chimneys rising behind the gables with billowing coal smoke!
	_add_chimney(sec, smoke_sec, Vector3(side * 25.5, 14.0, 30.0), 21.0, 1.15, rng.randf())
	_add_chimney(sec, smoke_sec, Vector3(side * 37.5, 18.0, 21.0), 25.0, 1.35, rng.randf())
	_add_chimney(sec, smoke_sec, Vector3(side * 47.0, 22.0, 34.0), 26.0, 1.45, rng.randf())

	# Projecting wrought-iron street-edge gaslamps (strictly |x| >= 13.9) with soft fog halos
	for lz: float in [20.5, 27.5, 34.8]:
		# Narrow enough that the mist stops short of the street's own wall.
		_add_gaslamp_bracket(sec, halo_sec, Vector3(side * 14.3, 6.4, lz), -side, 1.5)

	# Pale weathered vertical edict banners hanging from corner tenement gables (outside |x| >= 14.2)
	_add_banner(fabric_sec, Vector3(side * 14.5, 19.5, 22.8), 1.9, 8.8, PI * 0.5 * side, Color(0.86, 0.87, 0.89, rng.randf()))
	_add_banner(fabric_sec, Vector3(side * 14.7, 17.5, 31.8), 1.7, 7.6, PI * 0.5 * side, Color(0.82, 0.84, 0.86, rng.randf()))
	_add_banner(fabric_sec, Vector3(side * 23.6, 26.8, 22.0), 2.2, 10.5, 0.0, Color(0.88, 0.86, 0.82, rng.randf()))

	# Diagonal blue-hour atmospheric mist shaft filtering down the side alley (strictly |x| >= 18)
	_sec_beam_cone(halo_sec, Vector3(side * 24.5, 42.0, 27.5), Vector3(-side * 0.24, -0.94, 0.22).normalized(), 2.8, 9.5, 44.0, 12, Color(0.38, 0.58, 0.82, 0.94))


static func _build_north_corner(
	sec: Dictionary,
	smoke_sec: Dictionary,
	fabric_sec: Dictionary,
	halo_sec: Dictionary,
	side: float,
	rng: RandomNumberGenerator
) -> void:
	# Strictly |x| >= 18.2, z <= -18.2 (completely outside north finale |x|<=16 and wings z>=-16!)
	_add_tenement(sec, smoke_sec, halo_sec, Vector3(side * 23.2, 0.0, -23.5), Vector3(9.4, 24.5, 9.6), 6.2, side < 0.0, true, rng)
	_add_tenement(sec, smoke_sec, halo_sec, Vector3(side * 23.6, 0.0, -35.5), Vector3(9.8, 28.0, 10.8), 6.8, side < 0.0, true, rng)
	_add_tenement(sec, smoke_sec, halo_sec, Vector3(side * 24.0, 0.0, -47.5), Vector3(10.2, 31.0, 10.6), 7.2, side < 0.0, false, rng)

	# Second deep industrial tier
	_add_tenement(sec, smoke_sec, halo_sec, Vector3(side * 36.5, 0.0, -25.0), Vector3(12.2, 33.0, 12.2), 7.8, side < 0.0, false, rng)
	_add_tenement(sec, smoke_sec, halo_sec, Vector3(side * 46.5, 0.0, -44.0), Vector3(13.0, 38.0, 14.0), 8.5, side < 0.0, false, rng)

	# Distinctive industrial landmarks: NE Iron Gasometer vs NW Clockwork Foundry Dome!
	if side > 0.0:
		_add_gasometer(sec, Vector3(38.0, 0.0, -40.5), 7.8, 26.0)
	else:
		_add_copper_dome_hall(sec, Vector3(-38.0, 0.0, -40.5), 11.5, 24.0, 10.5)

	# Rooftop tram cable pylon at z = -22
	_add_roof_pylon(sec, Vector3(side * 20.0, 24.0, -22.0), 8.2)

	# Tall factory chimneys with billowing coal smoke plumes
	_add_chimney(sec, smoke_sec, Vector3(side * 31.5, 16.0, -31.0), 27.0, 1.35, rng.randf())
	_add_chimney(sec, smoke_sec, Vector3(side * 45.0, 20.0, -23.0), 30.0, 1.50, rng.randf())
	_add_chimney(sec, smoke_sec, Vector3(side * 33.0, 22.0, -50.5), 29.0, 1.45, rng.randf())

	# Gas streetlamps flanking the north finale approach (strictly |x| >= 18.1)
	for lz: float in [-21.5, -31.5, -42.5]:
		_add_gaslamp_bracket(sec, halo_sec, Vector3(side * 18.4, 7.2, lz), -side, 1.5)

	# Long pale tattered banners snapping from the watch-blocks
	_add_banner(fabric_sec, Vector3(side * 18.6, 25.5, -26.0), 2.1, 10.8, PI * 0.5 * side, Color(0.86, 0.87, 0.90, rng.randf()))
	_add_banner(fabric_sec, Vector3(side * 18.8, 28.0, -40.0), 2.2, 11.6, PI * 0.5 * side, Color(0.83, 0.85, 0.88, rng.randf()))

	# Blue-hour twilight fog shaft
	_sec_beam_cone(halo_sec, Vector3(side * 29.0, 48.0, -34.0), Vector3(-side * 0.22, -0.95, 0.18).normalized(), 3.4, 11.5, 50.0, 12, Color(0.36, 0.56, 0.80, 0.94))


# ---------------------------------------------------------------------------
# Hero Centerpiece Architecture: The Monumental Panopticon Clock Citadel (z <= -58)
# ---------------------------------------------------------------------------

static func _build_panopticon_citadel(
	sec: Dictionary,
	smoke_sec: Dictionary,
	fabric_sec: Dictionary,
	halo_sec: Dictionary,
	rng: RandomNumberGenerator
) -> void:
	# Strictly z <= -58.0 so the entire citadel sits cleanly beyond the North Finale (z >= -54)!

	# 1. Massive Battered Masonry & Riveted Iron Plinth Base (y = -18..27, z = -92..-75 so central Pendulum Arch is DEEP & OPEN!)
	_sec_box(sec, Vector3(0.0, 4.5, -83.5), Vector3(58.0, 45.0, 17.0), Vector3.ZERO, COL_BRICK_DARK, MAT_BRICK, EM_NONE)
	# Twin front pier buttresses framing the open central Pendulum Arch (x in [-7.5, +7.5], z in [-75, -63])
	for sx: float in [-1.0, 1.0]:
		_sec_box(sec, Vector3(sx * 12.5, 9.0, -68.5), Vector3(9.5, 36.0, 10.0), Vector3.ZERO, COL_BRICK_STONE, MAT_BRICK, EM_NONE)
		# Stepped iron buttress ribs climbing the piers
		_sec_box(sec, Vector3(sx * 8.6, 11.0, -63.4), Vector3(1.5, 32.0, 1.8), Vector3.ZERO, COL_IRON, MAT_IRON, EM_NONE)
		_sec_box(sec, Vector3(sx * 16.4, 11.0, -63.4), Vector3(1.5, 32.0, 1.8), Vector3.ZERO, COL_IRON, MAT_IRON, EM_NONE)
		# Recessed warm watch-slit windows in the base bastion (pass masonry color!)
		_sec_box(sec, Vector3(sx * 12.5, 15.0, -63.4), Vector3(4.8, 12.5, 0.35), Vector3.ZERO, COL_BRICK_STONE, MAT_BRICK, EM_WINDOWS)
		# Arch spandrel & iron cornice over open pendulum vault
		_sec_box(sec, Vector3(sx * 4.4, 26.8, -68.0), Vector3(9.2, 3.6, 8.2), Vector3(0.0, 0.0, sx * 0.22), COL_IRON_DARK, MAT_IRON, EM_NONE)
	# Warm backlit arched brass grille deep behind the swinging Great Pendulum (z = -74.6)
	_sec_box(sec, Vector3(0.0, 17.0, -74.8), Vector3(14.5, 21.0, 0.8), Vector3.ZERO, COL_IRON_DARK, MAT_IRON, EM_NONE)
	_sec_box(sec, Vector3(0.0, 17.5, -74.2), Vector3(6.2, 11.5, 0.28), Vector3.ZERO, COL_BRICK_DARK, MAT_BRICK, EM_WINDOWS)
	_sec_beam_cone(halo_sec, Vector3(0.0, 27.5, -70.5), Vector3(0.0, -0.96, 0.28).normalized(), 2.2, 7.2, 24.0, 12, Color(1.00, 0.72, 0.34, 0.78))
	# Lower stone cornice ledge beneath clock drum
	_sec_box(sec, Vector3(0.0, 27.6, -70.0), Vector3(42.0, 2.2, 14.0), Vector3.ZERO, COL_BRICK_STONE, MAT_BRICK, EM_NONE)
	_sec_box(sec, Vector3(0.0, 28.8, -63.4), Vector3(43.2, 0.9, 1.4), Vector3.ZERO, COL_BRASS_DARK, MAT_BRASS, EM_NONE)

	# 2. Central Monumental Clock Drum Housing (centered at (0, 44, -78), radius ~17.8m)
	_sec_cyl(sec, Vector3(0.0, 44.0, -79.0), 17.6, 17.6, 15.5, 24, Vector3(PI * 0.5, 0.0, 0.0), COL_IRON, MAT_IRON, EM_NONE)
	# Heavy Tarnished Brass Outer Clock Bezel Ring (facing South at z = -70.8)
	_sec_ring(sec, Vector3(0.0, 44.0, -70.8), 15.0, 17.2, 2.2, 32, COL_BRASS, MAT_BRASS, EM_NONE)
	# Inner Brass Oculus Collar framing the 7.2m Articulated Iris
	_sec_ring(sec, Vector3(0.0, 44.0, -70.4), 7.1, 8.2, 2.0, 28, COL_BRASS, MAT_BRASS, EM_NONE)
	# Backlit Frosted Glass Clock Dial Ring (r = 7.6..15.1, EM_CLOCK_DIAL!)
	_sec_ring(sec, Vector3(0.0, 44.0, -71.3), 7.6, 15.1, 0.55, 32, Color(0.95, 0.86, 0.68, 0.0), MAT_GLASS, EM_CLOCK_DIAL)

	# 12 Monumental Brass Hour Pilasters & Gas-Amber Perimeter Lanterns around the Clock Face!
	for h in 12:
		var ang := float(h) * TAU / 12.0
		var dir := Vector3(sin(ang), cos(ang), 0.0)
		var is_cardinal := (h % 3 == 0)
		var p_mark := CLOCK_CENTER + dir * 13.6 + Vector3(0.0, 0.0, 0.15)
		var m_len := 2.8 if is_cardinal else 1.8
		var m_w := 0.72 if is_cardinal else 0.42
		_sec_box(sec, p_mark, Vector3(m_w, m_len, 0.55), Vector3(0.0, 0.0, -ang), COL_BRASS, MAT_BRASS, EM_NONE)
		# Glowing gas-amber hour lantern on the outer bezel rim
		var p_lamp := CLOCK_CENTER + dir * 16.4 + Vector3(0.0, 0.0, 0.55)
		_sec_box(sec, p_lamp, Vector3(0.55, 0.55, 0.55), Vector3.ZERO, COL_GAS, MAT_GLASS, EM_GASLAMP)
		# Curfew quarter (9..12 o'clock: h = 9, 10, 11) gets crimson warning pips on bezel!
		if h >= 9:
			var p_warn := CLOCK_CENTER + dir * 15.6 + Vector3(0.0, 0.0, 0.65)
			_sec_box(sec, p_warn, Vector3(0.45, 0.45, 0.45), Vector3.ZERO, COL_BEACON, MAT_GLASS, EM_BEACON)

	# 3. Crowning Verdigris Copper Octagonal Dome & Open-Iron Panopticon Telemetry Spire (y = 60..104!)
	_sec_cyl(sec, Vector3(0.0, 62.5, -79.0), 13.2, 15.2, 5.5, 8, Vector3.ZERO, COL_IRON, MAT_IRON, EM_NONE)
	_sec_cyl(sec, Vector3(0.0, 71.0, -79.0), 5.6, 13.4, 12.0, 8, Vector3.ZERO, COL_COPPER, MAT_COPPER, EM_NONE)
	# Ornate brass dome ribs
	for ri in 8:
		var ra := float(ri) * TAU / 8.0
		_sec_strut(sec, Vector3(cos(ra) * 13.3, 65.2, -79.0 + sin(ra) * 13.3), Vector3(cos(ra) * 5.7, 77.2, -79.0 + sin(ra) * 5.7), 0.36, COL_BRASS_DARK, MAT_BRASS, EM_NONE)
	# Open lantern cupola + gaslit gallery ring + soaring surveillance needle spire to y = 104
	_sec_cyl(sec, Vector3(0.0, 80.5, -79.0), 4.2, 4.6, 7.2, 8, Vector3.ZERO, COL_IRON, MAT_IRON, EM_NONE)
	_sec_cyl(sec, Vector3(0.0, 80.5, -79.0), 3.4, 3.4, 5.2, 8, Vector3.ZERO, COL_GAS, MAT_GLASS, EM_GASLAMP)
	_sec_cyl(sec, Vector3(0.0, 87.5, -79.0), 0.55, 4.4, 7.6, 8, Vector3.ZERO, COL_COPPER, MAT_COPPER, EM_NONE)
	_sec_cyl(sec, Vector3(0.0, 97.5, -79.0), 0.16, 0.58, 13.5, 8, Vector3.ZERO, COL_BRASS, MAT_BRASS, EM_NONE)
	# Pulsing crimson summit warning beacon at y = 104.5
	_sec_box(sec, Vector3(0.0, 104.5, -79.0), Vector3(1.1, 1.3, 1.1), Vector3.ZERO, COL_BEACON, MAT_GLASS, EM_BEACON)

	# 4. Twin Flanking Buttressed Belfry Watch-Towers (x = ±22.5, z = -76, rising to y = 92!)
	for sx: float in [-1.0, 1.0]:
		var tx: float = sx * 22.5
		_sec_box(sec, Vector3(tx, 26.0, -76.5), Vector3(10.8, 66.0, 11.4), Vector3.ZERO, COL_BRICK_MID, MAT_BRICK, EM_NONE)
		# Dark iron corner pilasters & horizontal watch-bands
		for cx in [-1.0, 1.0]:
			for cz in [-1.0, 1.0]:
				_sec_box(sec, Vector3(tx + cx * 5.4, 27.0, -76.5 + cz * 5.7), Vector3(0.9, 64.0, 0.9), Vector3.ZERO, COL_IRON, MAT_IRON, EM_NONE)
		for by: float in [24.0, 38.0, 52.0, 58.2]:
			_sec_box(sec, Vector3(tx, by, -76.5), Vector3(12.2, 1.1, 12.6), Vector3.ZERO, COL_IRON_DARK, MAT_IRON, EM_NONE)
		# Tall gaslit lancet belfry windows facing South (brick masonry surround!)
		_sec_box(sec, Vector3(tx, 34.0, -70.7), Vector3(6.2, 18.5, 0.35), Vector3.ZERO, COL_BRICK_MID, MAT_BRICK, EM_WINDOWS)
		_sec_box(sec, Vector3(tx, 50.0, -70.7), Vector3(5.2, 9.8, 0.35), Vector3.ZERO, COL_BRICK_MID, MAT_BRICK, EM_WINDOWS)

		# Steep Mansard Slate & Verdigris Belfry Crown + Radio/Telegraph Spire
		_sec_cyl(sec, Vector3(tx, 65.5, -76.5), 3.6, 7.6, 13.0, 4, Vector3(0.0, PI * 0.25, 0.0), COL_SLATE_BLUE, MAT_SLATE, EM_NONE)
		_sec_box(sec, Vector3(tx, 74.5, -76.5), Vector3(3.4, 5.2, 3.4), Vector3.ZERO, COL_IRON, MAT_IRON, EM_NONE)
		_sec_box(sec, Vector3(tx, 74.5, -74.7), Vector3(1.8, 3.4, 0.35), Vector3.ZERO, COL_GAS, MAT_GLASS, EM_GASLAMP)
		_sec_cyl(sec, Vector3(tx, 84.0, -76.5), 0.18, 2.2, 14.5, 6, Vector3.ZERO, COL_BRASS_DARK, MAT_BRASS, EM_NONE)
		_sec_box(sec, Vector3(tx, 91.5, -76.5), Vector3(0.85, 0.95, 0.85), Vector3.ZERO, COL_BEACON, MAT_GLASS, EM_BEACON)

		# Heavy iron flying buttress arches bracing the Clock Drum to the Flanking Belfries
		_sec_strut(sec, Vector3(sx * 16.0, 54.0, -76.5), Vector3(sx * 21.5, 42.0, -76.5), 1.35, COL_IRON, MAT_IRON, EM_NONE)
		_sec_strut(sec, Vector3(sx * 15.8, 38.0, -76.5), Vector3(sx * 21.5, 29.0, -76.5), 1.25, COL_IRON, MAT_IRON, EM_NONE)

		# Flanking Industrial Boiler Chimneys rising behind the Citadel shoulders with coal smoke!
		_add_chimney(sec, smoke_sec, Vector3(sx * 33.5, 18.0, -84.0), 38.0, 1.85, rng.randf())
		_add_chimney(sec, smoke_sec, Vector3(sx * 41.0, 16.0, -74.0), 32.0, 1.55, rng.randf())

		# Colossal pale weathered linen surveillance banners hanging from the twin belfry towers!
		_add_banner(fabric_sec, Vector3(tx, 56.5, -70.2), 3.4, 15.5, 0.0, Color(0.86, 0.87, 0.90, rng.randf()))
		_add_banner(fabric_sec, Vector3(sx * 12.5, 26.5, -62.8), 2.8, 12.2, 0.0, Color(0.82, 0.84, 0.86, rng.randf()))

	# Warm gaslamp halos along the Citadel's lower arcade terrace (z = -62.5)
	for gx: float in [-18.0, -10.0, 10.0, 18.0]:
		_add_gaslamp_bracket(sec, halo_sec, Vector3(gx, 11.5, -62.8), 0.0)


# ---------------------------------------------------------------------------
# 360-Degree Terraced City Amphitheater & Distant Skyline (within far = 180)
# ---------------------------------------------------------------------------

static func _build_north_skyline(sec: Dictionary, smoke_sec: Dictionary, rng: RandomNumberGenerator) -> void:
	# Stepped northern industrial hillside tenements & silhouettes behind Panopticon (z = -96..-128)
	# Distance from (0, 1.65, 32) is 128..162m (safely inside camera.far = 180!).
	var blocks := [
		Vector4(-86.0, -104.0, 22.0, 48.0),
		Vector4(-62.0, -108.0, 24.0, 56.0),
		Vector4(-38.0, -118.0, 22.0, 62.0),
		Vector4(0.0,   -124.0, 28.0, 58.0),
		Vector4(38.0,  -118.0, 22.0, 64.0),
		Vector4(62.0,  -108.0, 24.0, 54.0),
		Vector4(86.0,  -104.0, 22.0, 46.0),
		Vector4(-98.0, -86.0,  20.0, 42.0),
		Vector4(98.0,  -86.0,  20.0, 44.0),
	]
	for b: Vector4 in blocks:
		var bw := b.z
		var bh := b.w
		var pos := Vector3(b.x, 0.0, b.y)
		_sec_box(sec, pos + Vector3(0.0, bh * 0.5 - 6.0, 0.0), Vector3(bw, bh + 12.0, bw * 0.78), Vector3.ZERO, COL_BRICK_DARK, MAT_BRICK, EM_NONE)
		_sec_box(sec, pos + Vector3(0.0, bh * 0.54, bw * 0.39 + 0.12), Vector3(bw * 0.82, bh * 0.72, 0.3), Vector3.ZERO, COL_BRICK_DARK, MAT_BRICK, EM_WINDOWS)
		# Steep Mansard crown
		_sec_cyl(sec, pos + Vector3(0.0, bh + 4.8, 0.0), bw * 0.24, bw * 0.68, 9.6, 4, Vector3(0.0, PI * 0.25, 0.0), COL_SLATE, MAT_SLATE, EM_NONE)
		if rng.randf() > 0.35:
			_add_chimney(sec, smoke_sec, pos + Vector3(rng.randf_range(-4.0, 4.0), bh * 0.65, -2.0), 26.0, 1.65, rng.randf())


static func _build_outer_wing_city(
	sec: Dictionary,
	smoke_sec: Dictionary,
	halo_sec: Dictionary,
	side: float,
	rng: RandomNumberGenerator
) -> void:
	# Strictly |x| >= 56.8 (safely outside East & West wings |x| <= 54!)
	# Close terraced wall of steep tenements facing into the wings
	var z_slots := [-66.0, -46.0, -26.0, -10.0, 4.0, 18.0, 34.0, 50.0]
	for zi in z_slots.size():
		var z := float(z_slots[zi])
		var h1 := 24.0 + fmod(float(zi) * 7.3 + (3.0 if side > 0.0 else 0.0), 15.0)
		var w1 := 11.5
		var d1 := 14.2
		_add_tenement(sec, smoke_sec, halo_sec, Vector3(side * 63.5, 0.0, z), Vector3(w1, h1, d1), 6.8, side < 0.0, absf(z) < 20.0, rng)

		# Higher second terraced row rising behind (|x| = 82..94, heights 38..56)
		var h2 := h1 + 14.0 + rng.randf_range(0.0, 9.0)
		_sec_box(sec, Vector3(side * 83.0, h2 * 0.5 - 6.0, z + 3.0), Vector3(17.0, h2 + 12.0, 16.5), Vector3.ZERO, COL_BRICK_DARK, MAT_BRICK, EM_NONE)
		_sec_box(sec, Vector3(side * 74.4, h2 * 0.56, z + 3.0), Vector3(0.35, h2 * 0.72, 13.5), Vector3.ZERO, COL_BRICK_DARK, MAT_BRICK, EM_WINDOWS)
		_sec_cyl(sec, Vector3(side * 83.0, h2 + 5.0, z + 3.0), 4.2, 11.2, 10.0, 4, Vector3(0.0, PI * 0.25, 0.0), COL_SLATE_BLUE, MAT_SLATE, EM_NONE)

		if zi % 2 == 0:
			_add_chimney(sec, smoke_sec, Vector3(side * 74.0, h1 * 0.65, z - 4.0), 24.0, 1.50, rng.randf())

	# Prominent Verdigris Copper Civic Dome & Riveted Iron Bridge Arch framing each outer wing!
	_add_copper_dome_hall(sec, Vector3(side * 76.0, 14.0, 0.0), 14.5, 22.0, 12.5)
	_add_gaslamp_bracket(sec, halo_sec, Vector3(side * 57.5, 7.6, -4.0), -side)
	_add_gaslamp_bracket(sec, halo_sec, Vector3(side * 57.5, 7.6, 8.0), -side)


static func _build_south_skyline(
	sec: Dictionary,
	smoke_sec: Dictionary,
	halo_sec: Dictionary,
	rng: RandomNumberGenerator
) -> void:
	# Strictly z >= 41.0 (completely outside south arrival street z <= 38!)
	# Monumental South Watch-Gatehouse Archway & Terraced Canyon enclosing the rear view
	for sx in [-1.0, 1.0]:
		_add_tenement(sec, smoke_sec, halo_sec, Vector3(sx * 16.0, 0.0, 49.5), Vector3(11.0, 26.0, 11.5), 6.6, sx < 0.0, false, rng)
		_add_tenement(sec, smoke_sec, halo_sec, Vector3(sx * 32.0, 0.0, 56.0), Vector3(13.5, 32.0, 13.0), 7.8, sx < 0.0, false, rng)
		_add_tenement(sec, smoke_sec, halo_sec, Vector3(sx * 50.0, 0.0, 62.0), Vector3(15.0, 36.0, 14.5), 8.2, sx < 0.0, false, rng)
		_add_chimney(sec, smoke_sec, Vector3(sx * 24.0, 18.0, 58.0), 25.0, 1.4, rng.randf())
	# Elevated Iron Watch-Bridge spanning high over the south gate at z = 48 (y = 18..25)
	_sec_box(sec, Vector3(0.0, 21.0, 48.5), Vector3(24.0, 5.4, 5.6), Vector3.ZERO, COL_IRON, MAT_IRON, EM_NONE)
	_sec_box(sec, Vector3(0.0, 21.2, 45.6), Vector3(18.0, 2.8, 0.3), Vector3.ZERO, COL_IRON, MAT_BRICK, EM_WINDOWS)
	_sec_box(sec, Vector3(0.0, 24.8, 48.5), Vector3(25.0, 1.6, 6.2), Vector3.ZERO, COL_SLATE_BLUE, MAT_SLATE, EM_NONE)
	# Distant southern backdrop blocks (z = 74)
	_sec_box(sec, Vector3(0.0, 22.0, 74.0), Vector3(46.0, 52.0, 16.0), Vector3.ZERO, COL_BRICK_DARK, MAT_BRICK, EM_NONE)
	_sec_box(sec, Vector3(0.0, 26.0, 65.8), Vector3(36.0, 34.0, 0.35), Vector3.ZERO, COL_BRICK_DARK, MAT_BRICK, EM_WINDOWS)
	_sec_cyl(sec, Vector3(0.0, 52.0, 74.0), 9.0, 18.0, 11.0, 4, Vector3(0.0, PI * 0.25, 0.0), COL_SLATE, MAT_SLATE, EM_NONE)


# ---------------------------------------------------------------------------
# Overhead Tram Cables, Telegraph Webs & High Tenement Washlines (y >= 16.4!)
# ---------------------------------------------------------------------------

static func _build_overhead_cables_and_washlines(
	sec: Dictionary,
	fabric_sec: Dictionary,
	rng: RandomNumberGenerator
) -> void:
	# 1. Three Heavy Double Aerial Tramway Cableways matching the 3 kinetic aerial tramcars!
	var tram_lines := [
		{"z": 10.0,  "y_end": 22.8, "sag": 2.4, "span": 56.0},
		{"z": -22.0, "y_end": 29.2, "sag": 2.8, "span": 56.0},
		{"z": -59.5, "y_end": 35.0, "sag": 3.0, "span": 64.0},
	]
	for tl: Dictionary in tram_lines:
		var z := float(tl.z)
		var ye := float(tl.y_end)
		var sg := float(tl.sag)
		var sp := float(tl.span)
		# Main load-bearing cable + upper traction cable
		_sec_catenary(sec, Vector3(-sp, ye, z), Vector3(sp, ye, z), sg, 0.11, 20, COL_IRON_DARK, MAT_TIMBER, EM_NONE, 0.25)
		_sec_catenary(sec, Vector3(-sp, ye + 0.95, z), Vector3(sp, ye + 0.95, z), sg * 0.85, 0.065, 18, COL_IRON, MAT_TIMBER, EM_NONE, 0.45)

	# 2. Criss-Crossing Telegraph & Streetlamp Suspension Wires between corner rooftops (strictly y >= 17.4!)
	var wire_spans := [
		[Vector3(-16.5, 22.5, 19.2), Vector3(16.5, 22.5, 19.2), 1.8],
		[Vector3(-16.5, 25.0, 19.2), Vector3(16.5, 25.0, 19.2), 1.5],
		[Vector3(-16.5, 21.5, 28.5), Vector3(16.5, 21.5, 28.5), 1.9],
		[Vector3(-16.5, 24.5, 19.2), Vector3(20.0, 29.5, -22.0), 3.4],
		[Vector3(16.5, 24.5, 19.2),  Vector3(-20.0, 29.5, -22.0), 3.4],
		[Vector3(-20.0, 31.0, -22.0), Vector3(20.0, 31.0, -22.0), 2.1],
		[Vector3(-20.0, 28.5, -36.0), Vector3(20.0, 28.5, -36.0), 2.2],
		[Vector3(-20.0, 31.5, -22.0), Vector3(-22.5, 52.0, -71.0), 4.2],
		[Vector3(20.0, 31.5, -22.0),  Vector3(22.5, 52.0, -71.0), 4.2],
		[Vector3(-56.0, 26.0, -10.0), Vector3(-20.0, 28.0, -22.0), 2.5],
		[Vector3(56.0, 26.0, -10.0),  Vector3(20.0, 28.0, -22.0), 2.5],
	]
	for ws in wire_spans:
		_sec_catenary(sec, ws[0], ws[1], float(ws[2]), 0.055, 14, COL_IRON_DARK, MAT_TIMBER, EM_NONE, 0.85)

	# 3. Overhead Pale Tenement Washlines & Fluttering Linen Sheets (strictly bottom hem y >= 15.8!)
	var washlines := [
		{"a": Vector3(-15.5, 19.6, 25.5), "b": Vector3(15.5, 20.0, 25.5), "sag": 1.05, "count": 6},
		{"a": Vector3(-15.5, 21.8, 18.8), "b": Vector3(15.5, 21.4, 18.8), "sag": 1.25, "count": 6},
		{"a": Vector3(-19.5, 24.5, -34.0), "b": Vector3(19.5, 24.8, -34.0), "sag": 1.45, "count": 7},
		{"a": Vector3(-15.5, 20.6, 13.5), "b": Vector3(15.5, 20.8, 13.5), "sag": 1.20, "count": 5},
	]
	for wl: Dictionary in washlines:
		var pa: Vector3 = wl.a
		var pb: Vector3 = wl.b
		var sag := float(wl.sag)
		var cnt := int(wl.count)
		_sec_catenary(sec, pa, pb, sag, 0.045, 14, COL_TIMBER, MAT_TIMBER, EM_NONE, 0.70)
		for k in cnt:
			var frac := (float(k) + 0.5) / float(cnt)
			var u := lerpf(0.10, 0.90, frac)
			var top_p := pa.lerp(pb, u)
			top_p.y -= sag * 4.0 * u * (1.0 - u)
			var sheet_w := rng.randf_range(1.4, 2.3)
			var sheet_h := rng.randf_range(1.8, 2.8)
			var pale := Color(
				rng.randf_range(0.78, 0.90),
				rng.randf_range(0.80, 0.90),
				rng.randf_range(0.82, 0.92),
				rng.randf()
			)
			_add_banner(fabric_sec, top_p, sheet_w, sheet_h, rng.randf_range(-0.18, 0.18), pale)


# ---------------------------------------------------------------------------
# Architectural Building Helpers (Tenements, Chimneys, Domes, Gasometers, Gaslamps)
# ---------------------------------------------------------------------------

static func _add_tenement(
	sec: Dictionary,
	smoke_sec: Dictionary,
	_halo_sec: Dictionary,
	base_pos: Vector3,
	sz: Vector3,
	roof_h: float,
	face_east: bool,
	detail_balcony: bool,
	rng: RandomNumberGenerator
) -> void:
	var w := sz.x
	var h := sz.y
	var d := sz.z
	var brick_col := COL_BRICK_MID if rng.randf() > 0.45 else COL_BRICK_DARK
	if rng.randf() > 0.72:
		brick_col = COL_BRICK_STONE

	# Deep foundation plinth plunging below y = 0 so hillside/street edges never float
	_sec_box(sec, base_pos + Vector3(0.0, -5.0, 0.0), Vector3(w + 0.5, 10.0, d + 0.5), Vector3.ZERO, COL_BRICK_STONE, MAT_BRICK, EM_NONE)
	# Ground floor dressed masonry story (y = 0..4.5)
	_sec_box(sec, base_pos + Vector3(0.0, 2.25, 0.0), Vector3(w, 4.5, d), Vector3.ZERO, COL_BRICK_STONE, MAT_BRICK, EM_NONE)
	# Slightly jettied upper brick tenement body (y = 4.5..h)
	var upper_h := maxf(4.0, h - 4.5)
	var uw := w + 0.45
	var ud := d + 0.45
	_sec_box(sec, base_pos + Vector3(0.0, 4.5 + upper_h * 0.5, 0.0), Vector3(uw, upper_h, ud), Vector3.ZERO, brick_col, MAT_BRICK, EM_NONE)

	# Horizontal stone belt courses & cornice eaves
	_sec_box(sec, base_pos + Vector3(0.0, 4.55, 0.0), Vector3(uw + 0.35, 0.45, ud + 0.35), Vector3.ZERO, COL_BRICK_STONE, MAT_BRICK, EM_NONE)
	_sec_box(sec, base_pos + Vector3(0.0, h - 0.2, 0.0), Vector3(uw + 0.55, 0.65, ud + 0.55), Vector3.ZERO, COL_IRON_DARK, MAT_IRON, EM_NONE)

	# Glowing multi-pane gaslit window facades on visible sides (brick_col masonry surrounds each window!)
	var face_sign := 1.0 if face_east else -1.0
	var win_h := upper_h - 1.4
	var win_y := 4.7 + win_h * 0.5
	# Street-facing X wall
	_sec_box(sec, base_pos + Vector3(face_sign * (uw * 0.5 + 0.06), win_y, 0.0), Vector3(0.18, win_h, ud * 0.88), Vector3.ZERO, brick_col, MAT_BRICK, EM_WINDOWS)
	# South & North Z facades
	_sec_box(sec, base_pos + Vector3(0.0, win_y, ud * 0.5 + 0.06), Vector3(uw * 0.88, win_h, 0.18), Vector3.ZERO, brick_col, MAT_BRICK, EM_WINDOWS)
	_sec_box(sec, base_pos + Vector3(0.0, win_y, -(ud * 0.5 + 0.06)), Vector3(uw * 0.88, win_h, 0.18), Vector3.ZERO, brick_col, MAT_BRICK, EM_WINDOWS)

	# Stone corner pilasters & mid-story cornice stringcourse for rich Victorian masonry silhouette
	for cx: float in [-1.0, 1.0]:
		for cz: float in [-1.0, 1.0]:
			_sec_box(sec, base_pos + Vector3(cx * uw * 0.49, 4.5 + upper_h * 0.5, cz * ud * 0.49), Vector3(0.65, upper_h, 0.65), Vector3.ZERO, COL_BRICK_STONE, MAT_BRICK, EM_NONE)
	if upper_h > 10.0:
		_sec_box(sec, base_pos + Vector3(0.0, 4.5 + upper_h * 0.52, 0.0), Vector3(uw + 0.32, 0.42, ud + 0.32), Vector3.ZERO, COL_BRICK_STONE, MAT_BRICK, EM_NONE)

	# Wrought-iron balcony & timber shutters on close tenements
	if detail_balcony and h > 14.0:
		var bx := base_pos.x + face_sign * (uw * 0.5 + 0.42)
		var by := 9.2
		_sec_box(sec, Vector3(bx, by, base_pos.z), Vector3(0.85, 0.22, ud * 0.62), Vector3.ZERO, COL_IRON, MAT_IRON, EM_NONE)
		_sec_box(sec, Vector3(bx + face_sign * 0.36, by + 0.85, base_pos.z), Vector3(0.10, 0.12, ud * 0.62), Vector3.ZERO, COL_IRON, MAT_IRON, EM_NONE)

	# Varied Steep Roof Silhouettes: Crow-stepped gable, Mansard hip, or Pointed Corner Turret!
	var roof_col := COL_SLATE_BLUE if rng.randf() > 0.4 else COL_SLATE
	var rad_bot := maxf(uw, ud) * 0.72
	var roof_style := rng.randi() % 3
	if roof_style == 0:
		# Classic steep Mansard roof with iron cresting & corner witch-hat turret
		_sec_cyl(sec, base_pos + Vector3(0.0, h + roof_h * 0.5, 0.0), rad_bot * 0.24, rad_bot, roof_h, 4, Vector3(0.0, PI * 0.25, 0.0), roof_col, MAT_SLATE, EM_NONE)
		_sec_box(sec, base_pos + Vector3(0.0, h + roof_h + 0.35, 0.0), Vector3(uw * 0.34, 0.65, ud * 0.34), Vector3.ZERO, COL_IRON, MAT_IRON, EM_NONE)
		var tx := base_pos.x + face_sign * uw * 0.36
		var tz := base_pos.z + ud * 0.34
		_sec_cyl(sec, Vector3(tx, h + 1.8, tz), 1.35, 1.35, 3.6, 8, Vector3.ZERO, COL_BRICK_STONE, MAT_BRICK, EM_NONE)
		_sec_cyl(sec, Vector3(tx, h + 6.4, tz), 0.14, 1.65, 5.8, 8, Vector3.ZERO, COL_COPPER, MAT_COPPER, EM_NONE)
	elif roof_style == 1:
		# Steep Northern-Gothic Crow-Stepped Gable roof!
		_sec_cyl(sec, base_pos + Vector3(0.0, h + roof_h * 0.48, 0.0), rad_bot * 0.16, rad_bot * 0.98, roof_h * 0.96, 4, Vector3(0.0, PI * 0.25, 0.0), roof_col, MAT_SLATE, EM_NONE)
		for step_i in 4:
			var sf := float(step_i) / 4.0
			var gw := ud * lerpf(0.92, 0.24, sf)
			_sec_box(sec, base_pos + Vector3(face_sign * (uw * 0.44), h + 0.8 + sf * roof_h * 0.86, 0.0), Vector3(0.75, roof_h * 0.26, gw), Vector3.ZERO, brick_col, MAT_BRICK, EM_NONE)
	else:
		# Steep double-pitched slate spire & parapet ridge
		_sec_cyl(sec, base_pos + Vector3(0.0, h + roof_h * 0.62, 0.0), 0.28, rad_bot * 0.96, roof_h * 1.24, 4, Vector3(0.0, PI * 0.25, 0.0), roof_col, MAT_SLATE, EM_NONE)
		_sec_cyl(sec, base_pos + Vector3(0.0, h + roof_h * 1.24 + 1.5, 0.0), 0.08, 0.22, 3.2, 6, Vector3.ZERO, COL_IRON, MAT_IRON, EM_NONE)

	# Rooftop attic dormer facing street
	var dx := base_pos.x + face_sign * (uw * 0.34)
	_sec_box(sec, Vector3(dx, h + roof_h * 0.36, base_pos.z), Vector3(1.8, 2.2, 1.9), Vector3.ZERO, COL_TIMBER, MAT_TIMBER, EM_NONE)
	_sec_box(sec, Vector3(dx + face_sign * 0.92, h + roof_h * 0.36, base_pos.z), Vector3(0.18, 1.4, 1.1), Vector3.ZERO, COL_GAS, MAT_GLASS, EM_GASLAMP)

	# Small rooftop brick chimney stack on most tenements
	if rng.randf() > 0.32:
		var cpos := base_pos + Vector3(-face_sign * uw * 0.24, h + roof_h * 0.45, rng.randf_range(-ud * 0.22, ud * 0.22))
		_sec_box(sec, cpos + Vector3(0.0, 2.2, 0.0), Vector3(1.15, 4.4, 1.15), Vector3.ZERO, COL_BRICK_DARK, MAT_BRICK, EM_NONE)
		_sec_box(sec, cpos + Vector3(0.0, 4.5, 0.0), Vector3(1.42, 0.35, 1.42), Vector3.ZERO, COL_IRON_DARK, MAT_IRON, EM_NONE)
		if rng.randf() > 0.55:
			_add_smoke_plume(smoke_sec, cpos + Vector3(0.0, 4.6, 0.0), 0.75, 14.0, rng.randf())


static func _add_chimney(
	sec: Dictionary,
	smoke_sec: Dictionary,
	base_pos: Vector3,
	height: float,
	base_rad: float,
	seed_v: float
) -> void:
	var top_rad := base_rad * 0.56
	_sec_cyl(sec, base_pos + Vector3(0.0, height * 0.5, 0.0), top_rad, base_rad, height, 8, Vector3.ZERO, COL_BRICK_DARK, MAT_BRICK, EM_NONE)
	# Iron tension hoops & flared furnace crown collar
	for frac: float in [0.35, 0.65, 0.92]:
		var r := lerpf(base_rad, top_rad, frac) + 0.14
		_sec_cyl(sec, base_pos + Vector3(0.0, height * frac, 0.0), r, r, 0.42, 8, Vector3.ZERO, COL_IRON, MAT_IRON, EM_NONE)
	_sec_cyl(sec, base_pos + Vector3(0.0, height + 0.4, 0.0), top_rad * 1.32, top_rad * 1.12, 0.85, 8, Vector3.ZERO, COL_IRON_DARK, MAT_IRON, EM_NONE)
	# Subtle ember furnace collar near lip
	_sec_cyl(sec, base_pos + Vector3(0.0, height + 0.1, 0.0), top_rad * 0.82, top_rad * 0.82, 0.25, 8, Vector3.ZERO, COL_BEACON, MAT_GLASS, EM_BEACON)
	# Rising billowing coal smoke plume
	_add_smoke_plume(smoke_sec, base_pos + Vector3(0.0, height + 0.7, 0.0), top_rad * 1.15, 22.0 + base_rad * 5.0, seed_v)


static func _add_gasometer(sec: Dictionary, pos: Vector3, radius: float, height: float) -> void:
	# Classic Victorian cylindrical iron gas-holder tank + skeletal vertical guide columns
	_sec_cyl(sec, pos + Vector3(0.0, height * 0.42, 0.0), radius, radius, height * 0.84, 16, Vector3.ZERO, COL_IRON_DARK, MAT_IRON, EM_NONE)
	_sec_cyl(sec, pos + Vector3(0.0, height * 0.88, 0.0), radius * 0.35, radius, height * 0.14, 16, Vector3.ZERO, COL_COPPER, MAT_COPPER, EM_NONE)
	for i in 10:
		var a := float(i) * TAU / 10.0
		var gx := pos.x + cos(a) * (radius + 0.55)
		var gz := pos.z + sin(a) * (radius + 0.55)
		_sec_box(sec, Vector3(gx, pos.y + height * 0.54, gz), Vector3(0.45, height * 1.08, 0.45), Vector3(0.0, -a, 0.0), COL_IRON, MAT_IRON, EM_NONE)
	for ry: float in [0.45, 0.78, 1.04]:
		_sec_ring(sec, pos + Vector3(0.0, height * ry, 0.0), radius + 0.2, radius + 0.85, 0.55, 16, COL_IRON, MAT_IRON, EM_NONE, true)


static func _add_copper_dome_hall(sec: Dictionary, pos: Vector3, width: float, wall_h: float, dome_h: float) -> void:
	_sec_box(sec, pos + Vector3(0.0, wall_h * 0.5 - 4.0, 0.0), Vector3(width, wall_h + 8.0, width), Vector3.ZERO, COL_BRICK_STONE, MAT_BRICK, EM_NONE)
	_sec_box(sec, pos + Vector3(0.0, wall_h * 0.52, width * 0.5 + 0.08), Vector3(width * 0.74, wall_h * 0.62, 0.22), Vector3.ZERO, COL_BRICK_STONE, MAT_BRICK, EM_WINDOWS)
	_sec_box(sec, pos + Vector3(0.0, wall_h * 0.52, -(width * 0.5 + 0.08)), Vector3(width * 0.74, wall_h * 0.62, 0.22), Vector3.ZERO, COL_BRICK_STONE, MAT_BRICK, EM_WINDOWS)
	_sec_cyl(sec, pos + Vector3(0.0, wall_h + dome_h * 0.28, 0.0), width * 0.44, width * 0.54, dome_h * 0.56, 12, Vector3.ZERO, COL_COPPER, MAT_COPPER, EM_NONE)
	_sec_cyl(sec, pos + Vector3(0.0, wall_h + dome_h * 0.74, 0.0), width * 0.14, width * 0.44, dome_h * 0.42, 12, Vector3.ZERO, COL_COPPER, MAT_COPPER, EM_NONE)
	_sec_cyl(sec, pos + Vector3(0.0, wall_h + dome_h + 1.8, 0.0), 0.22, 1.4, 3.6, 8, Vector3.ZERO, COL_BRASS, MAT_BRASS, EM_NONE)


static func _add_roof_pylon(sec: Dictionary, base_pos: Vector3, height: float) -> void:
	_sec_strut(sec, base_pos + Vector3(-1.1, 0.0, -1.1), base_pos + Vector3(-0.35, height, -0.35), 0.20, COL_IRON, MAT_IRON, EM_NONE)
	_sec_strut(sec, base_pos + Vector3(1.1, 0.0, -1.1), base_pos + Vector3(0.35, height, -0.35), 0.20, COL_IRON, MAT_IRON, EM_NONE)
	_sec_strut(sec, base_pos + Vector3(-1.1, 0.0, 1.1), base_pos + Vector3(-0.35, height, 0.35), 0.20, COL_IRON, MAT_IRON, EM_NONE)
	_sec_strut(sec, base_pos + Vector3(1.1, 0.0, 1.1), base_pos + Vector3(0.35, height, 0.35), 0.20, COL_IRON, MAT_IRON, EM_NONE)
	_sec_box(sec, base_pos + Vector3(0.0, height - 0.6, 0.0), Vector3(3.4, 0.26, 0.32), Vector3.ZERO, COL_IRON, MAT_IRON, EM_NONE)
	_sec_box(sec, base_pos + Vector3(0.0, height + 0.3, 0.0), Vector3(0.38, 0.45, 0.38), Vector3.ZERO, COL_BEACON, MAT_GLASS, EM_BEACON)


static func _add_gaslamp_bracket(sec: Dictionary, halo_sec: Dictionary, wall_pos: Vector3, dir_x: float, spread := 3.1) -> void:
	# Wrought-iron bracket projecting max 0.55m outward from corner wall, with warm gas globe & fog cone!
	var lamp_pos := wall_pos + Vector3(dir_x * 0.48, 0.35, 0.0)
	_sec_box(sec, wall_pos + Vector3(dir_x * 0.24, 0.0, 0.0), Vector3(0.55, 0.14, 0.14), Vector3.ZERO, COL_IRON, MAT_IRON, EM_NONE)
	_sec_box(sec, lamp_pos + Vector3(0.0, 0.42, 0.0), Vector3(0.54, 0.14, 0.54), Vector3.ZERO, COL_IRON_DARK, MAT_IRON, EM_NONE)
	_sec_box(sec, lamp_pos, Vector3(0.38, 0.56, 0.38), Vector3.ZERO, COL_GAS, MAT_GLASS, EM_GASLAMP)
	# Warm downward light-through-fog cone halo (watch_beams.gdshader mode 0.78)
	_sec_beam_cone(halo_sec, lamp_pos + Vector3(0.0, 0.12, 0.0), Vector3(dir_x * 0.14 * (spread - 1.5) / 1.6, -0.99, 0.0).normalized(), 0.28, spread, 8.2, 10, Color(1.00, 0.72, 0.34, 0.78))


static func _add_smoke_plume(smoke_sec: Dictionary, mouth_pos: Vector3, radius: float, height: float, seed_v: float) -> void:
	# Multi-ring open cylinder rising from chimney lip (UV.y = 0 at mouth -> 1 at tail)
	var rings := 9
	var segs := 8
	var col := Color(0.86, 0.90, 0.96, seed_v)
	var verts: PackedVector3Array = smoke_sec.verts
	var norms: PackedVector3Array = smoke_sec.norms
	var uvs: PackedVector2Array = smoke_sec.uvs
	var uv2s: PackedVector2Array = smoke_sec.uv2s
	var cols: PackedColorArray = smoke_sec.cols
	var idxs: PackedInt32Array = smoke_sec.idxs
	var base_i := verts.size()

	for r in range(rings + 1):
		var v := float(r) / float(rings)
		var rad := lerpf(radius, radius * 3.6, pow(v, 0.85))
		var py := mouth_pos.y + v * height
		for s in range(segs + 1):
			var u := float(s) / float(segs)
			var ang := u * TAU
			var n := Vector3(cos(ang), 0.0, sin(ang))
			verts.append(Vector3(mouth_pos.x + n.x * rad, py, mouth_pos.z + n.z * rad))
			norms.append(n)
			uvs.append(Vector2(u, v))
			uv2s.append(Vector2.ZERO)
			cols.append(col)

	var stride := segs + 1
	for r in rings:
		for s in segs:
			var a := base_i + r * stride + s
			var b := a + 1
			var c := a + stride
			var d := c + 1
			idxs.append_array([a, c, b, b, c, d])


static func _add_banner(fabric_sec: Dictionary, top_center: Vector3, width: float, height: float, yaw: float, col: Color) -> void:
	# Subdivided vertical cloth ribbon (UV.y = 0 at top rod -> 1 at tattered bottom hem)
	var cols_n := 4
	var rows_n := 8
	var verts: PackedVector3Array = fabric_sec.verts
	var norms: PackedVector3Array = fabric_sec.norms
	var uvs: PackedVector2Array = fabric_sec.uvs
	var uv2s: PackedVector2Array = fabric_sec.uv2s
	var cols: PackedColorArray = fabric_sec.cols
	var idxs: PackedInt32Array = fabric_sec.idxs
	var base_i := verts.size()

	var basis := Basis(Vector3.UP, yaw)
	var nrm := basis * Vector3.BACK
	for r in range(rows_n + 1):
		var v := float(r) / float(rows_n)
		for c in range(cols_n + 1):
			var u := float(c) / float(cols_n)
			var local := Vector3((u - 0.5) * width, -v * height, 0.0)
			verts.append(top_center + basis * local)
			norms.append(nrm)
			uvs.append(Vector2(u, v))
			uv2s.append(Vector2.ZERO)
			cols.append(col)

	var stride := cols_n + 1
	for r in rows_n:
		for c in cols_n:
			var a := base_i + r * stride + c
			var b := a + 1
			var cc := a + stride
			var d := cc + 1
			idxs.append_array([a, b, cc, b, d, cc])


# ---------------------------------------------------------------------------
# GPU-Animated Pale Airborne Ash, Tumbling Paper Flakes & Furnace Embers
# ---------------------------------------------------------------------------

static func _build_airborne_ash(parent: Node3D, ash_mat: Material, rng: RandomNumberGenerator) -> void:
	var count := 540
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = _unit_quad
	mm.instance_count = count

	for i in count:
		mm.set_instance_transform(i, Transform3D.IDENTITY)
		mm.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), rng.randf()))

	var mmi := MultiMeshInstance3D.new()
	mmi.name = "airborne_ash_and_flakes"
	mmi.multimesh = mm
	mmi.material_override = ash_mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.custom_aabb = AABB(Vector3(-120.0, -10.0, -120.0), Vector3(240.0, 95.0, 240.0))
	parent.add_child(mmi)


# ---------------------------------------------------------------------------
# Cached Procedural Hero & Vehicle Meshes
# ---------------------------------------------------------------------------

static func _ensure_cached_meshes() -> void:
	if _unit_quad != null:
		return

	_unit_quad = QuadMesh.new()
	_unit_quad.size = Vector2(1.0, 1.0)

	_tram_mesh = _make_tram_mesh()
	_airship_hull_mesh = _make_airship_hull_mesh()
	_airship_prop_mesh = _make_airship_prop_mesh()
	_airship_beam_mesh = _make_cone_mesh(Vector3.ZERO, Vector3.DOWN, 0.45, 7.6, 52.0, 14, Color(0.74, 0.90, 1.00, 0.58))
	_searchlight_drum_mesh = _make_searchlight_drum_mesh()
	_manual_beam_mesh = _make_cone_mesh(Vector3.ZERO, Vector3.BACK, 0.65, 9.2, 82.0, 16, Color(0.76, 0.93, 1.00, 0.44))
	_eye_barrel_mesh = _make_eye_barrel_mesh()
	_eye_beam_mesh = _make_eye_beam_mesh()
	_iris_blade_mesh = _make_iris_blade_mesh()
	_gear_ring_mesh = _make_gear_ring_mesh()
	_hand_minute_mesh = _make_clock_hand_mesh(14.0, 0.72)
	_hand_hour_mesh = _make_clock_hand_mesh(9.8, 0.96)
	_pendulum_mesh = _make_pendulum_mesh()
	_semaphore_arm_mesh = _make_semaphore_arm_mesh()


static func _make_tram_mesh() -> ArrayMesh:
	var sec := _new_sec()
	# Overhead wheel bogie & iron suspension hanger arm (origin y = 0 sits directly on the cable!)
	_sec_box(sec, Vector3(0.0, 0.15, 0.0), Vector3(2.8, 0.42, 0.45), Vector3.ZERO, COL_IRON, MAT_IRON, EM_NONE)
	_sec_cyl(sec, Vector3(-0.95, 0.15, 0.0), 0.34, 0.34, 0.52, 10, Vector3(PI * 0.5, 0.0, 0.0), COL_BRASS_DARK, MAT_BRASS, EM_NONE)
	_sec_cyl(sec, Vector3(0.95, 0.15, 0.0), 0.34, 0.34, 0.52, 10, Vector3(PI * 0.5, 0.0, 0.0), COL_BRASS_DARK, MAT_BRASS, EM_NONE)
	_sec_box(sec, Vector3(-0.85, -0.85, 0.0), Vector3(0.22, 1.8, 0.24), Vector3.ZERO, COL_IRON, MAT_IRON, EM_NONE)
	_sec_box(sec, Vector3(0.85, -0.85, 0.0), Vector3(0.22, 1.8, 0.24), Vector3.ZERO, COL_IRON, MAT_IRON, EM_NONE)
	# Riveted iron & brass tram carriage body + arched roof + warm glowing gaslit windows!
	_sec_box(sec, Vector3(0.0, -2.55, 0.0), Vector3(5.6, 2.35, 2.2), Vector3.ZERO, COL_IRON, MAT_IRON, EM_NONE)
	_sec_box(sec, Vector3(0.0, -1.25, 0.0), Vector3(5.9, 0.42, 2.45), Vector3.ZERO, COL_COPPER, MAT_COPPER, EM_NONE)
	_sec_box(sec, Vector3(0.0, -3.72, 0.0), Vector3(5.8, 0.30, 2.35), Vector3.ZERO, COL_BRASS_DARK, MAT_BRASS, EM_NONE)
	# Glowing passenger window strip on both sides
	for sz in [-1.0, 1.0]:
		_sec_box(sec, Vector3(0.0, -2.35, sz * 1.12), Vector3(4.5, 1.15, 0.10), Vector3.ZERO, COL_GAS, MAT_GLASS, EM_GASLAMP)
		# Brass vertical window mullions
		for mx: float in [-1.5, -0.5, 0.5, 1.5]:
			_sec_box(sec, Vector3(mx, -2.35, sz * 1.15), Vector3(0.14, 1.25, 0.12), Vector3.ZERO, COL_IRON_DARK, MAT_IRON, EM_NONE)
	# Front & rear brass headlamps
	for sx in [-1.0, 1.0]:
		_sec_cyl(sec, Vector3(sx * 2.86, -1.65, 0.0), 0.26, 0.26, 0.24, 8, Vector3(0.0, 0.0, PI * 0.5), COL_GAS, MAT_GLASS, EM_GASLAMP)
	return _build_array_mesh(sec)


static func _make_airship_hull_mesh() -> ArrayMesh:
	var sec := _new_sec()
	# Armored riveted dirigible hull oriented along +Z (nose at +Z = +11.5, tail at -Z = -11.5)
	var prof: Array[Vector2] = [
		Vector2(-11.8, 0.15),
		Vector2(-9.8,  1.65),
		Vector2(-6.5,  3.10),
		Vector2(-2.0,  3.95),
		Vector2(2.8,   4.05),
		Vector2(6.8,   3.35),
		Vector2(9.8,   1.85),
		Vector2(11.6,  0.22),
	]
	var segs := 14
	for pi in range(prof.size() - 1):
		var z0: float = prof[pi].x
		var r0: float = prof[pi].y
		var z1: float = prof[pi + 1].x
		var r1: float = prof[pi + 1].y
		var zmid := (z0 + z1) * 0.5
		var dlen := z1 - z0
		var col := Color(0.32, 0.42, 0.56, 0.0) if (pi % 2 == 0) else Color(0.22, 0.30, 0.42, 0.0)
		_sec_cyl(sec, Vector3(0.0, 0.0, zmid), r1, r0, dlen, segs, Vector3(PI * 0.5, 0.0, 0.0), col, MAT_IRON, EM_NONE)
		if pi > 0 and pi < prof.size() - 2:
			_sec_ring(sec, Vector3(0.0, 0.0, z1), r1 - 0.08, r1 + 0.22, 0.26, segs, COL_BRASS, MAT_BRASS, EM_NONE)
	# Brass nose mooring cap & equatorial armor keel band
	_sec_cyl(sec, Vector3(0.0, 0.0, 11.9), 0.08, 0.36, 0.9, 8, Vector3(PI * 0.5, 0.0, 0.0), COL_BRASS, MAT_BRASS, EM_NONE)
	_sec_box(sec, Vector3(0.0, -0.2, 0.2), Vector3(8.5, 0.55, 13.5), Vector3.ZERO, COL_BRASS, MAT_BRASS, EM_NONE)

	# Tail cruciform stabilizer fins (vertical rudder + horizontal planes)
	_sec_box(sec, Vector3(0.0, 0.0, -9.2), Vector3(0.32, 7.6, 4.8), Vector3.ZERO, Color(0.28, 0.36, 0.48, 0.0), MAT_IRON, EM_NONE)
	_sec_box(sec, Vector3(0.0, 0.0, -9.2), Vector3(7.8, 0.32, 4.8), Vector3.ZERO, Color(0.28, 0.36, 0.48, 0.0), MAT_IRON, EM_NONE)

	# Underslung Armored Gondola Cabin + warm amber portholes + propeller outriggers
	_sec_box(sec, Vector3(0.0, -4.3, 0.6), Vector3(2.4, 1.9, 7.4), Vector3.ZERO, COL_IRON, MAT_IRON, EM_NONE)
	_sec_box(sec, Vector3(0.0, -4.2, 4.35), Vector3(1.5, 0.55, 0.16), Vector3.ZERO, COL_GAS, MAT_GLASS, EM_GASLAMP)
	for sx: float in [-1.0, 1.0]:
		for pz: float in [-0.6, 1.0, 2.6]:
			_sec_box(sec, Vector3(sx * 1.24, -4.2, pz), Vector3(0.14, 0.52, 0.95), Vector3.ZERO, COL_GAS, MAT_GLASS, EM_GASLAMP)
		# Struts from hull to gondola & side engine pods
		_sec_strut(sec, Vector3(sx * 1.6, -2.2, 2.2), Vector3(sx * 1.1, -3.5, 2.2), 0.16, COL_BRASS, MAT_BRASS, EM_NONE)
		_sec_strut(sec, Vector3(sx * 1.6, -2.2, -1.6), Vector3(sx * 1.1, -3.5, -1.6), 0.16, COL_BRASS, MAT_BRASS, EM_NONE)
		_sec_box(sec, Vector3(sx * 2.55, -2.15, -0.4), Vector3(0.75, 0.75, 1.9), Vector3.ZERO, COL_BRASS, MAT_BRASS, EM_NONE)

	# Crimson Curfew Navigation Strobe Beacons on tail fin, bow & belly
	_sec_box(sec, Vector3(0.0, 3.65, -9.8), Vector3(0.55, 0.55, 0.55), Vector3.ZERO, COL_BEACON, MAT_GLASS, EM_BEACON)
	_sec_box(sec, Vector3(0.0, -5.35, -1.8), Vector3(0.55, 0.45, 0.55), Vector3.ZERO, COL_BEACON, MAT_GLASS, EM_BEACON)
	_sec_box(sec, Vector3(0.0, 0.0, 12.4), Vector3(0.45, 0.45, 0.45), Vector3.ZERO, COL_BEACON, MAT_GLASS, EM_BEACON)

	return _build_array_mesh(sec)


static func _make_airship_prop_mesh() -> ArrayMesh:
	var sec := _new_sec()
	_sec_cyl(sec, Vector3.ZERO, 0.24, 0.24, 0.35, 8, Vector3(PI * 0.5, 0.0, 0.0), COL_BRASS, MAT_BRASS, EM_NONE)
	_sec_box(sec, Vector3.ZERO, Vector3(0.24, 2.4, 0.08), Vector3.ZERO, COL_BRASS, MAT_BRASS, EM_NONE)
	_sec_box(sec, Vector3.ZERO, Vector3(2.4, 0.24, 0.08), Vector3.ZERO, COL_BRASS, MAT_BRASS, EM_NONE)
	return _build_array_mesh(sec)


static func _make_searchlight_drum_mesh() -> ArrayMesh:
	var sec := _new_sec()
	# Heavy riveted iron & brass carbon-arc searchlight drum facing local +Z
	_sec_cyl(sec, Vector3(0.0, 0.0, 0.0), 0.92, 0.88, 2.1, 14, Vector3(PI * 0.5, 0.0, 0.0), COL_IRON, MAT_IRON, EM_NONE)
	_sec_ring(sec, Vector3(0.0, 0.0, 1.05), 0.78, 1.02, 0.32, 14, COL_BRASS, MAT_BRASS, EM_NONE)
	# Glowing carbon-arc lens disc
	_sec_cyl(sec, Vector3(0.0, 0.0, 1.02), 0.76, 0.76, 0.14, 14, Vector3(PI * 0.5, 0.0, 0.0), COL_ARC, MAT_GLASS, EM_ARC_LENS)
	# Side yoke trunnions
	_sec_box(sec, Vector3(-1.05, -0.35, 0.0), Vector3(0.24, 1.15, 0.32), Vector3.ZERO, COL_BRASS_DARK, MAT_BRASS, EM_NONE)
	_sec_box(sec, Vector3(1.05, -0.35, 0.0), Vector3(0.24, 1.15, 0.32), Vector3.ZERO, COL_BRASS_DARK, MAT_BRASS, EM_NONE)
	return _build_array_mesh(sec)


static func _make_eye_barrel_mesh() -> ArrayMesh:
	var sec := _new_sec()
	# Monumental gimbaled brass & dark-iron Panopticon optical barrel facing local +Z!
	# Rear spherical/stepped gimbal casing
	_sec_cyl(sec, Vector3(0.0, 0.0, -1.2), 5.6, 4.8, 3.4, 24, Vector3(PI * 0.5, 0.0, 0.0), COL_IRON_DARK, MAT_IRON, EM_NONE)
	# Stepped brass collimator barrel extending forward
	_sec_cyl(sec, Vector3(0.0, 0.0, 1.5), 4.4, 5.2, 2.6, 24, Vector3(PI * 0.5, 0.0, 0.0), COL_BRASS_DARK, MAT_BRASS, EM_NONE)
	_sec_cyl(sec, Vector3(0.0, 0.0, 3.2), 3.6, 4.3, 1.4, 24, Vector3(PI * 0.5, 0.0, 0.0), COL_IRON, MAT_IRON, EM_NONE)
	# Fluted brass front lens bezel + targeting reticle fins
	_sec_ring(sec, Vector3(0.0, 0.0, 3.95), 3.05, 3.95, 0.65, 24, COL_BRASS, MAT_BRASS, EM_NONE)
	for i in 4:
		var a := float(i) * PI * 0.5
		_sec_box(sec, Vector3(cos(a) * 4.2, sin(a) * 4.2, 2.4), Vector3(0.45, 0.9, 3.6), Vector3(0.0, 0.0, a), COL_BRASS, MAT_BRASS, EM_NONE)
	# Glowing concave carbon-arc Fresnel lens core (bright cyan-ivory optic!)
	_sec_cyl(sec, Vector3(0.0, 0.0, 3.85), 3.05, 3.05, 0.25, 24, Vector3(PI * 0.5, 0.0, 0.0), COL_ARC, MAT_GLASS, EM_ARC_LENS)
	# Inner mechanical pupil ring
	_sec_ring(sec, Vector3(0.0, 0.0, 4.02), 1.45, 1.75, 0.16, 20, COL_IRON_DARK, MAT_IRON, EM_NONE)
	return _build_array_mesh(sec)


static func _make_eye_beam_mesh() -> ArrayMesh:
	var sec := _new_sec()
	# Nested dual-cone volumetric Panopticon Searchlight Beam (inner bright core + wide atmospheric scatter halo!)
	_sec_beam_cone(sec, Vector3.ZERO, Vector3.BACK, 2.2, 11.5, 124.0, 20, Color(0.84, 0.96, 1.00, 0.16))
	_sec_beam_cone(sec, Vector3.ZERO, Vector3.BACK, 3.1, 20.5, 128.0, 20, Color(0.56, 0.82, 0.98, 0.24))
	return _build_array_mesh(sec)


static func _make_iris_blade_mesh() -> ArrayMesh:
	var sec := _new_sec()
	# Articulated curved-wedge brass-and-iron shutter blade pivoted at local origin (hinge at r = 7.35)
	# Extending inward along local -X when rotation.z = 0 (closed) and swinging tangentially when open!
	_sec_box(sec, Vector3(-3.65, 0.65, 0.0), Vector3(7.6, 2.85, 0.36), Vector3(0.0, 0.0, -0.14), COL_IRON, MAT_IRON, EM_NONE)
	# Brass reinforcement spine & rivet ridge along the leading edge of each iris blade
	_sec_box(sec, Vector3(-3.75, 1.92, 0.12), Vector3(7.7, 0.42, 0.28), Vector3(0.0, 0.0, -0.14), COL_BRASS, MAT_BRASS, EM_NONE)
	_sec_box(sec, Vector3(-6.9, 0.35, 0.14), Vector3(0.95, 1.6, 0.22), Vector3(0.0, 0.0, -0.14), COL_BRASS_DARK, MAT_BRASS, EM_NONE)
	return _build_array_mesh(sec)


static func _make_gear_ring_mesh() -> ArrayMesh:
	var sec := _new_sec()
	_sec_ring(sec, Vector3.ZERO, 10.6, 12.2, 0.7, 28, COL_BRASS_DARK, MAT_BRASS, EM_NONE)
	for i in 24:
		var a := float(i) * TAU / 24.0
		_sec_box(sec, Vector3(cos(a) * 12.6, sin(a) * 12.6, 0.0), Vector3(1.1, 0.65, 0.65), Vector3(0.0, 0.0, a), COL_BRASS, MAT_BRASS, EM_NONE)
	for s in 6:
		var a := float(s) * TAU / 6.0
		_sec_box(sec, Vector3(cos(a) * 9.0, sin(a) * 9.0, 0.0), Vector3(3.4, 0.55, 0.5), Vector3(0.0, 0.0, a), COL_BRASS_DARK, MAT_BRASS, EM_NONE)
	return _build_array_mesh(sec)


static func _make_clock_hand_mesh(length: float, width: float) -> ArrayMesh:
	var sec := _new_sec()
	# Pierced Gothic-industrial brass clock hand pointing up (+Y) from pivot
	_sec_box(sec, Vector3(0.0, length * 0.42, 0.0), Vector3(width * 0.55, length * 0.84, 0.26), Vector3.ZERO, COL_IRON_DARK, MAT_IRON, EM_NONE)
	_sec_box(sec, Vector3(0.0, length * 0.46, 0.08), Vector3(width * 0.34, length * 0.88, 0.22), Vector3.ZERO, COL_BRASS, MAT_BRASS, EM_NONE)
	# Counterweight tail below pivot
	_sec_box(sec, Vector3(0.0, -length * 0.16, 0.0), Vector3(width * 0.72, length * 0.30, 0.28), Vector3.ZERO, COL_BRASS_DARK, MAT_BRASS, EM_NONE)
	# Luminous amber tip spearhead so the hand reads crisply at 115m distance!
	_sec_box(sec, Vector3(0.0, length * 0.91, 0.14), Vector3(width * 0.52, length * 0.16, 0.24), Vector3.ZERO, COL_GAS, MAT_GLASS, EM_GASLAMP)
	return _build_array_mesh(sec)


static func _make_pendulum_mesh() -> ArrayMesh:
	var sec := _new_sec()
	# Giant brass-and-iron counterweight pendulum hanging down (-Y) from pivot at y = 31.5 to y = 16.5!
	_sec_box(sec, Vector3(0.0, -7.2, 0.0), Vector3(0.45, 14.4, 0.38), Vector3.ZERO, COL_IRON, MAT_IRON, EM_NONE)
	_sec_cyl(sec, Vector3(0.0, -13.6, 0.0), 2.35, 2.35, 0.85, 18, Vector3(PI * 0.5, 0.0, 0.0), COL_BRASS, MAT_BRASS, EM_NONE)
	_sec_ring(sec, Vector3(0.0, -13.6, 0.35), 1.45, 2.45, 0.35, 18, COL_BRASS_DARK, MAT_BRASS, EM_NONE)
	_sec_cyl(sec, Vector3(0.0, -13.6, 0.32), 0.75, 0.75, 0.24, 12, Vector3(PI * 0.5, 0.0, 0.0), COL_GAS, MAT_GLASS, EM_GASLAMP)
	return _build_array_mesh(sec)


static func _make_semaphore_arm_mesh() -> ArrayMesh:
	var sec := _new_sec()
	# Articulated iron surveillance semaphore blade extending along -X from pivot
	_sec_box(sec, Vector3(-4.2, 0.0, 0.0), Vector3(8.4, 0.95, 0.28), Vector3.ZERO, COL_IRON, MAT_IRON, EM_NONE)
	_sec_box(sec, Vector3(-7.4, 0.0, 0.12), Vector3(1.8, 1.35, 0.32), Vector3.ZERO, COL_BRASS, MAT_BRASS, EM_NONE)
	_sec_box(sec, Vector3(-8.2, 0.0, 0.18), Vector3(0.65, 0.75, 0.45), Vector3.ZERO, COL_BEACON, MAT_GLASS, EM_BEACON)
	return _build_array_mesh(sec)


static func _make_cone_mesh(
	origin: Vector3,
	dir: Vector3,
	r0: float,
	r1: float,
	length: float,
	segs: int,
	col: Color
) -> ArrayMesh:
	var sec := _new_sec()
	_sec_beam_cone(sec, origin, dir, r0, r1, length, segs, col)
	return _build_array_mesh(sec)


# ---------------------------------------------------------------------------
# Low-Level Procedural Geometry Batching Primitives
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


static func _build_array_mesh(sec: Dictionary) -> ArrayMesh:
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
	var mesh := _build_array_mesh(sec)
	if mesh == null:
		return null
	return _attach_mesh(parent, node_name, mesh, mat)


static func _attach_mesh(parent: Node3D, node_name: String, mesh: Mesh, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static func _sec_box(
	sec: Dictionary,
	center: Vector3,
	sz: Vector3,
	rot: Vector3,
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

	var b := Basis.from_euler(rot)
	var hx := sz.x * 0.5
	var hy := sz.y * 0.5
	var hz := sz.z * 0.5
	var uv2 := Vector2(mat_id, em_id)

	var faces := [
		[Vector3.BACK,    Vector3(-hx, -hy, hz),  Vector3(hx, -hy, hz),   Vector3(hx, hy, hz),    Vector3(-hx, hy, hz)],
		[Vector3.FORWARD, Vector3(hx, -hy, -hz),  Vector3(-hx, -hy, -hz), Vector3(-hx, hy, -hz),  Vector3(hx, hy, -hz)],
		[Vector3.RIGHT,   Vector3(hx, -hy, hz),   Vector3(hx, -hy, -hz),  Vector3(hx, hy, -hz),   Vector3(hx, hy, hz)],
		[Vector3.LEFT,    Vector3(-hx, -hy, -hz), Vector3(-hx, -hy, hz),  Vector3(-hx, hy, hz),   Vector3(-hx, hy, -hz)],
		[Vector3.UP,      Vector3(-hx, hy, hz),   Vector3(hx, hy, hz),    Vector3(hx, hy, -hz),   Vector3(-hx, hy, -hz)],
		[Vector3.DOWN,    Vector3(-hx, -hy, -hz), Vector3(hx, -hy, -hz),  Vector3(hx, -hy, hz),   Vector3(-hx, -hy, hz)],
	]

	for f in faces:
		var bi := verts.size()
		var wn := (b * (f[0] as Vector3)).normalized()
		verts.append(center + b * (f[1] as Vector3))
		verts.append(center + b * (f[2] as Vector3))
		verts.append(center + b * (f[3] as Vector3))
		verts.append(center + b * (f[4] as Vector3))
		for k in 4:
			norms.append(wn)
			uv2s.append(uv2)
			cols.append(col)
		uvs.append_array([Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0)])
		idxs.append_array([bi, bi + 2, bi + 1, bi, bi + 3, bi + 2])


static func _sec_cyl(
	sec: Dictionary,
	center: Vector3,
	r_top: float,
	r_bot: float,
	height: float,
	segs: int,
	rot: Vector3,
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

	var b := Basis.from_euler(rot)
	var hh := height * 0.5
	var uv2 := Vector2(mat_id, em_id)
	var slope_y := (r_bot - r_top) / maxf(height, 0.001)
	var bi := verts.size()

	# Side strip
	for i in range(segs + 1):
		var u := float(i) / float(segs)
		var a := u * TAU
		var ca := cos(a)
		var sa := sin(a)
		var ln := Vector3(ca, slope_y, sa).normalized()
		var wn := (b * ln).normalized()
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

	# Top cap
	if r_top > 0.01:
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

	# Bottom cap
	if r_bot > 0.01:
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


static func _sec_ring(
	sec: Dictionary,
	center: Vector3,
	r_in: float,
	r_out: float,
	depth: float,
	segs: int,
	col: Color,
	mat_id: float,
	em_id: float,
	horizontal: bool = false
) -> void:
	# Builds a thick circular bezel/annulus ring in XY plane (or XZ plane if horizontal=true).
	var hd := depth * 0.5
	var uv2 := Vector2(mat_id, em_id)
	var verts: PackedVector3Array = sec.verts
	var norms: PackedVector3Array = sec.norms
	var uvs: PackedVector2Array = sec.uvs
	var uv2s: PackedVector2Array = sec.uv2s
	var cols: PackedColorArray = sec.cols
	var idxs: PackedInt32Array = sec.idxs

	for i in segs:
		var a0 := float(i) * TAU / float(segs)
		var a1 := float(i + 1) * TAU / float(segs)
		var p_in0 := Vector3(cos(a0) * r_in, 0.0, sin(a0) * r_in) if horizontal else Vector3(cos(a0) * r_in, sin(a0) * r_in, 0.0)
		var p_in1 := Vector3(cos(a1) * r_in, 0.0, sin(a1) * r_in) if horizontal else Vector3(cos(a1) * r_in, sin(a1) * r_in, 0.0)
		var p_out0 := Vector3(cos(a0) * r_out, 0.0, sin(a0) * r_out) if horizontal else Vector3(cos(a0) * r_out, sin(a0) * r_out, 0.0)
		var p_out1 := Vector3(cos(a1) * r_out, 0.0, sin(a1) * r_out) if horizontal else Vector3(cos(a1) * r_out, sin(a1) * r_out, 0.0)
		var ax := Vector3.UP * hd if horizontal else Vector3.BACK * hd

		# Front (+ax) & back (-ax) faces + outer & inner rim quads
		var quads := [
			[p_in0 + ax, p_out0 + ax, p_out1 + ax, p_in1 + ax, ax.normalized()],
			[p_out0 - ax, p_in0 - ax, p_in1 - ax, p_out1 - ax, -ax.normalized()],
			[p_out0 - ax, p_out1 - ax, p_out1 + ax, p_out0 + ax, (p_out0 + p_out1).normalized()],
			[p_in1 - ax, p_in0 - ax, p_in0 + ax, p_in1 + ax, -(p_in0 + p_in1).normalized()],
		]
		for q in quads:
			var bi := verts.size()
			var n: Vector3 = q[4]
			verts.append(center + (q[0] as Vector3))
			verts.append(center + (q[1] as Vector3))
			verts.append(center + (q[2] as Vector3))
			verts.append(center + (q[3] as Vector3))
			for k in 4:
				norms.append(n)
				uv2s.append(uv2)
				cols.append(col)
			uvs.append_array([Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0)])
			if horizontal:
				idxs.append_array([bi, bi + 1, bi + 2, bi, bi + 2, bi + 3])
			else:
				idxs.append_array([bi, bi + 2, bi + 1, bi, bi + 3, bi + 2])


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
	var fwd := right.cross(up).normalized()
	var basis := Basis(right, up, fwd)
	_sec_box(sec, mid, Vector3(thickness, length, thickness), basis.get_euler(), col, mat_id, em_id)


static func _sec_catenary(
	sec: Dictionary,
	p0: Vector3,
	p1: Vector3,
	sag: float,
	radius: float,
	steps: int,
	col: Color,
	mat_id: float,
	em_id: float,
	sway_weight: float
) -> void:
	var prev := p0
	for i in range(1, steps + 1):
		var u := float(i) / float(steps)
		var pt := p0.lerp(p1, u)
		var droop := 4.0 * u * (1.0 - u)
		pt.y -= sag * droop
		var seg_col := Color(col.r, col.g, col.b, clampf(droop * sway_weight, 0.0, 1.0))
		_sec_strut(sec, prev, pt, radius * 2.0, seg_col, mat_id, em_id)
		prev = pt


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
	# Open conical tube along dir: UV.y = 0 at narrow emitter, UV.y = 1 at wide far end.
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
