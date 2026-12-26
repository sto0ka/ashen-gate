extends RefCounted

## Chapter VII, The Long Relay: monumental kinetic subterranean civic utility vista.
## Half-Life-inspired environmental storytelling framed around the northbound tram
## ((0,2,77) -> (0,2,38)) and westbound tram ((52,2,52) -> (0,2,52)):
##   - Brass, verdigris patina, damp basalt, deep teal cavern haze, orange shift lights.
##   - Exchange IV (special vista island x 20..43, z 12..46): close-up kinetic centerpiece
##     with twin brass flywheels, 4 reciprocating pistons, vertical dispatch lift cage,
##     eye-level pneumatic organ switchboards, overhead gliding gantry + swinging crate,
##     buckling catwalk, spillway waterfalls, and tilting patina beacon spire.
##   - Grand North Exchange & 27m Governor Wheel, Great Siphon Lock (West) with 3-tier
##     counter-rotating turbines, Shaft-City terraces, cavernous vault ribs, tiered
##     aqueducts & waterfalls, 100+ moving pneumatic air-mail capsules, patrolling cliff
##     crane, billowing steam plumes, welding & rupture spark showers, volumetric deep-teal
##     light shafts.
##   - Physical & atmospheric disaster reaction on st.shift_done, mechanical & luminous
##     recovery on st.line_done.
##
## Noncolliding scenery only: zero colliders, zero gameplay, zero WorldEnvironment
## overrides, zero Light3D nodes. Every vertex, mesh AABB, MultiMesh custom_aabb, and
## animated element stays strictly outside x[-26..74], z[-46..84] OR strictly inside
## the vista island x[20..43], z[12..46].

const VISTA_SHADER := preload("res://shaders/relay_vista.gdshader")
const META := "relay_vista"

# Strict forbidden playable rectangle and allowed Vista Island bounds.
const PLAY_MIN_X := -26.0
const PLAY_MAX_X := 74.0
const PLAY_MIN_Z := -46.0
const PLAY_MAX_Z := 84.0
const ISL_MIN_X := 20.0
const ISL_MAX_X := 43.0
const ISL_MIN_Z := 12.0
const ISL_MAX_Z := 46.0

# Material archetypes encoded in INSTANCE_CUSTOM.x / UV2.x
const MAT_BASALT := 0.00
const MAT_IRON := 0.33
const MAT_PATINA := 0.66
const MAT_BRASS := 1.00

# Emissive modes encoded in INSTANCE_CUSTOM.y / UV2.y
const EM_NONE := 0.00
const EM_WINDOWS := 0.34
const EM_BEACON := 0.64
const EM_RELAY := 0.90

# --- Specialized Inline FX Shaders (Cached Statically) ----------------------

const AQUEDUCT_WATER_SHADER_CODE := """shader_type spatial;
render_mode cull_disabled, blend_mix, specular_schlick_ggx;

uniform float u_time = 0.0;
uniform float u_disaster = 0.0;
uniform float u_recovery = 0.0;

varying vec3 v_world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.5);
	return fract(p.x * p.y);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float is_fall = COLOR.r;
	float active_dis = clamp(u_disaster * (1.0 - u_recovery), 0.0, 1.0);
	float speed = mix(1.0, 2.35, active_dis) * mix(1.0, 1.25, u_recovery);

	vec2 flow_uv = UV * vec2(mix(4.0, 3.0, is_fall), mix(18.0, 9.0, is_fall));
	flow_uv.y -= u_time * speed * mix(0.65, 2.4, is_fall);

	float n1 = noise2(flow_uv);
	float n2 = noise2(flow_uv * 2.15 + vec2(1.7, -u_time * speed * 1.1));
	float ripples = n1 * 0.6 + n2 * 0.4;
	float foam = smoothstep(mix(0.68, 0.44, is_fall), 0.94, ripples + active_dis * 0.16);

	vec3 deep_teal = vec3(0.04, 0.24, 0.28);
	vec3 bright_teal = vec3(0.14, 0.56, 0.58);
	vec3 surge_col = vec3(0.16, 0.36, 0.34);
	vec3 restored_col = vec3(0.20, 0.72, 0.69);

	vec3 base = mix(deep_teal, bright_teal, ripples);
	base = mix(base, surge_col, active_dis * 0.42);
	base = mix(base, restored_col, u_recovery * 0.48);

	vec3 foam_col = mix(vec3(0.55, 0.92, 0.90), vec3(0.86, 0.97, 0.96), is_fall);
	vec3 col = mix(base, foam_col, foam * (0.45 + 0.45 * is_fall));

	float edge_fade = 1.0;
	if (is_fall > 0.5) {
		edge_fade = smoothstep(0.0, 0.14, UV.x) * (1.0 - smoothstep(0.86, 1.0, UV.x))
			* smoothstep(0.0, 0.08, UV.y) * (1.0 - smoothstep(0.76, 1.0, UV.y));
	}

	float cam_dist = length(v_world_pos - CAMERA_POSITION_WORLD);
	float haze = smoothstep(45.0, 185.0, cam_dist) * 0.55;
	vec3 haze_col = vec3(0.05, 0.20, 0.24);

	ALBEDO = mix(col, haze_col, haze);
	ROUGHNESS = mix(0.14, 0.52, foam);
	METALLIC = 0.08;
	EMISSION = mix(col * (0.35 + 0.35 * is_fall + 0.30 * u_recovery), haze_col * 0.2, haze);
	ALPHA = clamp(mix(0.86, 0.74, is_fall) * edge_fade, 0.0, 1.0);
}
"""

const LIGHT_SHAFT_SHADER_CODE := """shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform float u_time = 0.0;
uniform float u_disaster = 0.0;
uniform float u_recovery = 0.0;

varying float v_seed;
varying float v_strength;

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
	v_seed = INSTANCE_CUSTOM.x;
	v_strength = INSTANCE_CUSTOM.y;
}

void fragment() {
	float depth = clamp(UV.y * 2.0, 0.0, 1.0);
	float edge = pow(smoothstep(0.05, 0.78, abs(dot(normalize(NORMAL), normalize(VIEW)))), 1.35);
	float falloff = smoothstep(0.0, 0.12, depth) * (1.0 - smoothstep(0.20, 1.0, depth));

	vec2 mote_uv = vec2(UV.x * 26.0, depth * 32.0) + vec2(u_time * 0.14 + v_seed * 5.0, -u_time * 0.55);
	vec2 cell = floor(mote_uv);
	vec2 off = vec2(hash21(cell), hash21(cell + 11.3)) * 0.56 + 0.22;
	float mote = (1.0 - smoothstep(0.04, 0.18, length(fract(mote_uv) - off))) * step(0.86, hash21(cell + 27.1));

	float active_dis = clamp(u_disaster * (1.0 - u_recovery), 0.0, 1.0);
	float flicker = 1.0 - active_dis * (0.28 + 0.22 * sin(u_time * 13.0 + v_seed * 19.0));

	vec3 teal_beam = mix(vec3(0.11, 0.52, 0.58), vec3(0.24, 0.78, 0.80), u_recovery * 0.45);
	vec3 alarm_tint = vec3(0.62, 0.26, 0.14);
	vec3 col = mix(teal_beam, alarm_tint, active_dis * 0.34);

	ALBEDO = col * (0.80 + mote * 1.25) * COLOR.rgb;
	ALPHA = clamp(v_strength * edge * falloff * flicker * (0.62 + mote * 0.25), 0.0, 0.55);
}
"""

const STEAM_PLUME_SHADER_CODE := """shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

uniform float u_time = 0.0;
uniform float u_disaster = 0.0;
uniform float u_recovery = 0.0;

varying float v_alpha;
varying float v_age;
varying float v_seed;
varying float v_rupture;

void vertex() {
	float phase = INSTANCE_CUSTOM.x;
	float speed = INSTANCE_CUSTOM.y;
	float base_size = INSTANCE_CUSTOM.z;
	float mode = INSTANCE_CUSTOM.w; // <0.5 calm vent, >=0.5 disaster-rupture blowout

	float active_dis = clamp(u_disaster * (1.0 - u_recovery), 0.0, 1.0);
	v_rupture = step(0.5, mode);
	float vis_gate = mix(1.0, active_dis, v_rupture);

	float rate = speed * mix(1.0, 1.85, active_dis);
	float age = fract(phase + u_time * rate);
	v_age = age;
	v_seed = phase * 19.3;

	vec3 origin = MODEL_MATRIX[3].xyz;
	vec3 drift_dir = normalize(MODEL_MATRIX[1].xyz);
	float travel = age * mix(4.0, 6.0, v_rupture) * mix(1.0, 1.20, active_dis);
	// Clamped safe wobble around nozzle axis (stays <= 1.6m laterally).
	vec3 side_a = normalize(MODEL_MATRIX[0].xyz);
	vec3 side_b = normalize(MODEL_MATRIX[2].xyz);
	float sway = sin(u_time * 1.9 + phase * 17.0 + age * 4.5) * (0.40 + 0.85 * age);
	float sway2 = cos(u_time * 1.5 + phase * 23.0 + age * 3.8) * (0.32 + 0.70 * age);
	vec3 center = origin + drift_dir * travel + side_a * sway + side_b * sway2;

	float size = base_size * mix(0.45, 1.55, age) * mix(1.0, 1.28, active_dis) * vis_gate;
	float env = smoothstep(0.0, 0.14, age) * (1.0 - smoothstep(0.58, 1.0, age));
	v_alpha = env * vis_gate * mix(0.28, 0.48, v_rupture + active_dis * 0.45);

	vec3 cam_right = normalize(INV_VIEW_MATRIX[0].xyz);
	vec3 cam_up = normalize(INV_VIEW_MATRIX[1].xyz);
	float spin = phase * 6.283 + age * 1.4;
	float cs = cos(spin);
	float sn = sin(spin);
	vec2 rv = vec2(VERTEX.x * cs - VERTEX.y * sn, VERTEX.x * sn + VERTEX.y * cs);
	vec3 world_pos = center + (cam_right * rv.x + cam_up * rv.y) * size;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world_pos, 1.0);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r2 = dot(p, p);
	if (r2 > 1.0 || v_alpha < 0.004) {
		discard;
	}
	float billow = 0.78 + 0.22 * sin(p.x * 4.2 + v_seed) * cos(p.y * 4.2 - v_seed * 0.7);
	float soft = exp(-r2 * 2.8) * (1.0 - smoothstep(0.50, 1.0, r2)) * billow;

	float active_dis = clamp(u_disaster * (1.0 - u_recovery), 0.0, 1.0);
	vec3 calm_col = vec3(0.32, 0.62, 0.64);
	vec3 hot_col = vec3(0.76, 0.56, 0.44);
	vec3 col = mix(calm_col, hot_col, (v_rupture * 0.55 + active_dis * 0.35) * (1.0 - v_age * 0.6));
	col *= COLOR.rgb;

	ALBEDO = col;
	ALPHA = clamp(soft * v_alpha, 0.0, 0.62);
}
"""

const SPARK_SHADER_CODE := """shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform float u_time = 0.0;
uniform float u_disaster = 0.0;
uniform float u_recovery = 0.0;

varying float v_heat;

float hash11(float p) {
	return fract(sin(p * 127.1 + 311.7) * 43758.5453);
}

void vertex() {
	float seed = INSTANCE_CUSTOM.x;
	float speed = INSTANCE_CUSTOM.y;
	float spread = INSTANCE_CUSTOM.z;
	float dis_only = INSTANCE_CUSTOM.w; // 0.0 = industrial welder, 1.0 = disaster short-circuit shower

	float active_dis = clamp(u_disaster * (1.0 - u_recovery), 0.0, 1.0);
	float gate = mix(1.0, active_dis, dis_only);

	// Periodic bursts for normal welding; continuous torrent during disaster!
	float burst_cycle = sin(u_time * (1.4 + hash11(seed * 3.1) * 1.2) + floor(seed * 12.0));
	float burst = mix(smoothstep(-0.15, 0.45, burst_cycle), 1.0, active_dis);
	float enable = gate * burst;

	float cycle = fract(seed + u_time * speed * mix(0.95, 1.45, active_dis));
	float life = cycle * mix(1.10, 1.45, active_dis);

	vec3 origin = MODEL_MATRIX[3].xyz;
	float az = hash11(seed * 17.3) * 6.2831853;
	float radial = (0.35 + 0.65 * hash11(seed * 29.7)) * spread;
	// Horizontal travel stays within <= 2.2m of emitter origin.
	vec3 v0 = vec3(cos(az) * radial, 1.6 + hash11(seed * 41.1) * 2.4, sin(az) * radial);
	vec3 gravity = vec3(0.0, -9.2, 0.0);

	vec3 center = origin + v0 * life + 0.5 * gravity * life * life;
	vec3 vel = v0 + gravity * life;

	float fade = smoothstep(0.0, 0.06, cycle) * (1.0 - smoothstep(0.55, 1.0, cycle));
	v_heat = fade * enable * (1.0 - cycle * 0.45);

	// Stretch quad along instantaneous screen-projected velocity vector.
	vec3 cam_fwd = normalize(-INV_VIEW_MATRIX[2].xyz);
	vec3 dir_proj = vel - cam_fwd * dot(vel, cam_fwd);
	float dlen = length(dir_proj);
	vec3 along = dlen > 0.001 ? (dir_proj / dlen) : normalize(INV_VIEW_MATRIX[1].xyz);
	vec3 across = normalize(cross(cam_fwd, along));

	float streak_len = clamp(0.18 + length(vel) * 0.055, 0.18, 0.85) * enable;
	float streak_w = 0.065 * enable;
	vec3 world_pos = center + across * (VERTEX.x * streak_w) + along * (VERTEX.y * streak_len);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world_pos, 1.0);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r2 = dot(p, p);
	if (r2 > 1.0 || v_heat < 0.01) {
		discard;
	}
	float core = exp(-r2 * 5.2);
	vec3 hot_white = vec3(1.0, 0.94, 0.72);
	vec3 molten_orange = vec3(1.0, 0.42, 0.08);
	vec3 col = mix(molten_orange, hot_white, clamp(core * 0.85 + v_heat * 0.35, 0.0, 1.0));
	ALBEDO = col * (2.6 + 1.4 * v_heat) * COLOR.rgb;
	ALPHA = clamp(core * v_heat, 0.0, 1.0);
}
"""

# --- Static Asset Cache -----------------------------------------------------

static var _unit_box: BoxMesh
static var _unit_cyl: CylinderMesh
static var _unit_cone: CylinderMesh
static var _unit_quad: QuadMesh
static var _shaft_cone: CylinderMesh
static var _capsule_mesh: ArrayMesh
static var _water_shader: Shader
static var _shaft_shader: Shader
static var _steam_shader: Shader
static var _spark_shader: Shader
static var _last_runtime: Dictionary = {}


# --- Public API -------------------------------------------------------------

static func build(game, root: Node3D, st: Dictionary) -> void:
	if not is_instance_valid(root):
		return
	_ensure_cached_assets()

	var container := Node3D.new()
	container.name = "relay_vista"
	root.add_child(container)

	var rng := RandomNumberGenerator.new()
	rng.seed = 70719

	var inst_mat := ShaderMaterial.new()
	inst_mat.shader = VISTA_SHADER
	inst_mat.set_shader_parameter("u_use_instance_custom", true)

	var hero_mat := ShaderMaterial.new()
	hero_mat.shader = VISTA_SHADER
	hero_mat.set_shader_parameter("u_use_instance_custom", false)

	var water_mat := ShaderMaterial.new()
	water_mat.shader = _water_shader

	var shaft_mat := ShaderMaterial.new()
	shaft_mat.shader = _shaft_shader

	var steam_mat := ShaderMaterial.new()
	steam_mat.shader = _steam_shader

	var spark_mat := ShaderMaterial.new()
	spark_mat.shader = _spark_shader

	# Per-zone accumulators keep EVERY MeshInstance3D & MultiMeshInstance3D AABB zone-local!
	var zones := {
		"island": _new_zone_acc(),
		"north": _new_zone_acc(),
		"west": _new_zone_acc(),
		"east": _new_zone_acc(),
		"south": _new_zone_acc(),
	}
	var capsule_routes: Array[Dictionary] = []
	var kinetic := {}

	# Mist closes the shaft below the lowest piers; without it the sky showed under the city.
	var mist := MeshInstance3D.new()
	mist.name = "vista_mist_floor"
	var disc := PlaneMesh.new()
	disc.size = Vector2(900, 900)
	mist.mesh = disc
	mist.position.y = -33.0
	mist.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var murk := StandardMaterial3D.new()
	murk.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	murk.disable_fog = true
	murk.albedo_color = Color(0.010, 0.034, 0.046).linear_to_srgb()
	mist.material_override = murk
	container.add_child(mist)

	# 1. Special Vista Island (x 20..43, z 12..46): Exchange IV Pneumatic Centerpiece.
	_build_vista_island(container, zones.island, hero_mat, capsule_routes, kinetic, rng)

	# 2. Exterior North (z <= -47.5): Grand Exchange Arch, 27m Governor Wheel, North Aqueducts.
	_build_north_abyss(container, zones.north, hero_mat, capsule_routes, kinetic, rng)

	# 3. Exterior West (x <= -27.5): Great Siphon Lock, 3-Tier Turbines, West Shaft-City & Organ.
	_build_west_canyon(container, zones.west, hero_mat, capsule_routes, kinetic, rng)

	# 4. Exterior East (x >= 75.5): Boiler Stacks, Pressure Silos & Sorting Bridges.
	_build_east_stacks(zones.east, capsule_routes, rng)

	# 5. Exterior South (z >= 85.5): Southern Cistern Wall, Aqueduct & Relay Conduits.
	_build_south_cistern(zones.south, capsule_routes, rng)

	# Commit batched MultiMeshes and water meshes strictly per zone.
	for zname: String in zones.keys():
		var acc: Dictionary = zones[zname]
		_commit_zone_batches(container, zname, acc, inst_mat, water_mat, shaft_mat, steam_mat, spark_mat)

	# Build pneumatic air-mail capsules MultiMeshes (grouped per zone).
	var capsule_batches := _build_capsule_batches(container, capsule_routes, inst_mat, rng)

	var shift_done := bool(st.get("shift_done", false))
	var line_done := bool(st.get("line_done", false))
	var init_dis := 1.0 if (shift_done or line_done) else 0.0
	var init_rec := 1.0 if line_done else 0.0

	var runtime := {
		"container": container,
		"inst_mat": inst_mat,
		"hero_mat": hero_mat,
		"water_mat": water_mat,
		"shaft_mat": shaft_mat,
		"steam_mat": steam_mat,
		"spark_mat": spark_mat,
		"kinetic": kinetic,
		"capsule_batches": capsule_batches,
		"time": 0.0,
		"wheel_phase": 0.0,
		"turbine_phase": 0.0,
		"beacon_phase": 0.0,
		"gantry_phase": 0.0,
		"crane_phase": 0.0,
		"lift_phase": 0.0,
		"disaster": init_dis,
		"recovery": init_rec,
		"shock": 0.0,
		"prev_shift": shift_done,
		"prev_line": line_done,
	}

	root.set_meta(META, runtime)
	if game != null and game is Object:
		var lr = game.get("level_root")
		if lr is Node3D and is_instance_valid(lr) and lr != root:
			lr.set_meta(META, runtime)
	_last_runtime = runtime

	# Synchronize frame-0 transforms & uniforms immediately to st.
	_apply_runtime(runtime, 0.0)


static func step(game, st: Dictionary, delta: float) -> void:
	var runtime := _resolve_runtime(game)
	if runtime.is_empty():
		return
	var container: Node3D = runtime.get("container")
	if not is_instance_valid(container):
		return

	var dt := clampf(delta, 0.0, 0.1)
	var shift_done := bool(st.get("shift_done", false))
	var line_done := bool(st.get("line_done", false))

	if shift_done and not bool(runtime.prev_shift):
		runtime.shock = 1.0
	if line_done and not bool(runtime.prev_line):
		runtime.shock = maxf(float(runtime.shock), 0.45)
	runtime.prev_shift = shift_done
	runtime.prev_line = line_done

	var target_dis := 1.0 if (shift_done or line_done) else 0.0
	var target_rec := 1.0 if line_done else 0.0

	# Snappy disaster collapse (~1.6s), dignified hydraulic winch recovery (~3.2s).
	var dis_rate := 1.85 if target_dis > float(runtime.disaster) else 1.2
	var rec_rate := 0.72 if target_rec > float(runtime.recovery) else 1.5
	runtime.disaster = move_toward(float(runtime.disaster), target_dis, dt * dis_rate)
	runtime.recovery = move_toward(float(runtime.recovery), target_rec, dt * rec_rate)
	runtime.shock = maxf(0.0, float(runtime.shock) - dt * 0.55)
	runtime.time = float(runtime.time) + dt

	_apply_runtime(runtime, dt)


static func _apply_runtime(runtime: Dictionary, dt: float) -> void:
	var t: float = float(runtime.time)
	var dis: float = float(runtime.disaster)
	var rec: float = float(runtime.recovery)
	var shock: float = float(runtime.shock)
	var active_dis := clampf(dis * (1.0 - rec), 0.0, 1.0)
	var eased_dis := _smoothstep(0.0, 1.0, active_dis)

	# Push shared state uniforms to all shaders.
	for key in ["inst_mat", "hero_mat"]:
		var mat: ShaderMaterial = runtime[key]
		mat.set_shader_parameter("u_time", t)
		mat.set_shader_parameter("u_disaster", dis)
		mat.set_shader_parameter("u_recovery", rec)
		mat.set_shader_parameter("u_shock", shock)
	for key in ["water_mat", "shaft_mat", "steam_mat", "spark_mat"]:
		var mat: ShaderMaterial = runtime[key]
		mat.set_shader_parameter("u_time", t)
		mat.set_shader_parameter("u_disaster", dis)
		mat.set_shader_parameter("u_recovery", rec)

	# Drive mechanical phases: smooth in normal, sputtering/stalling in disaster, brisk on recovery.
	var sputter := sin(t * 9.3) * 0.25 + sin(t * 21.7) * 0.14
	var wheel_speed := lerpf(0.36, 0.04 + sputter * 0.18, eased_dis) * lerpf(1.0, 1.28, rec)
	var turb_speed := lerpf(0.55, 0.06 + sputter * 0.22, eased_dis) * lerpf(1.0, 1.22, rec)
	var beacon_speed := lerpf(0.75, 2.85, eased_dis) * lerpf(1.0, 1.10, rec)
	var gantry_speed := lerpf(0.32, 0.0, eased_dis) * lerpf(1.0, 1.15, rec)
	var crane_speed := lerpf(0.24, 0.0, eased_dis) * lerpf(1.0, 1.12, rec)
	var lift_speed := lerpf(0.42, 0.0, eased_dis) * lerpf(1.0, 1.18, rec)

	runtime.wheel_phase = float(runtime.wheel_phase) + dt * wheel_speed
	runtime.turbine_phase = float(runtime.turbine_phase) + dt * turb_speed
	runtime.beacon_phase = float(runtime.beacon_phase) + dt * beacon_speed
	runtime.gantry_phase = float(runtime.gantry_phase) + dt * gantry_speed
	runtime.crane_phase = float(runtime.crane_phase) + dt * crane_speed
	runtime.lift_phase = float(runtime.lift_phase) + dt * lift_speed

	var wp: float = float(runtime.wheel_phase)
	var tp: float = float(runtime.turbine_phase)
	var bp: float = float(runtime.beacon_phase)
	var gp: float = float(runtime.gantry_phase)
	var cp: float = float(runtime.crane_phase)
	var lp: float = float(runtime.lift_phase)
	var k: Dictionary = runtime.kinetic

	# --- Vista Island Hero Machinery ---
	if k.has("island_wheel_s"):
		var ws: Node3D = k.island_wheel_s
		ws.rotation.z = wp * 1.45
		ws.rotation.x = sin(t * 17.0) * 0.035 * eased_dis
	if k.has("island_wheel_w"):
		var ww: Node3D = k.island_wheel_w
		ww.rotation.x = -wp * 1.45
		ww.rotation.z = cos(t * 15.5) * 0.035 * eased_dis

	if k.has("island_pistons"):
		var pistons: Array = k.island_pistons
		for i in pistons.size():
			var pnode: Node3D = pistons[i]
			var base_y: float = float(pnode.get_meta("base_y", 7.0))
			var ph := wp * 2.6 + float(i) * (PI * 0.5)
			var stroke := sin(ph) * lerpf(2.35, 0.35, eased_dis)
			var stall_drop := -1.1 * eased_dis * (1.0 if (i % 2 == 0) else 0.35)
			pnode.position.y = base_y + stroke + stall_drop

	if k.has("island_lift"):
		var lift: Node3D = k.island_lift
		var normal_y := 2.5 + sin(lp) * 12.5
		lift.position.y = lerpf(normal_y, -5.5, eased_dis)
		lift.rotation.x = eased_dis * deg_to_rad(11.0) + sin(t * 13.0) * 0.018 * eased_dis
		lift.rotation.z = eased_dis * deg_to_rad(-8.5)

	if k.has("island_spire"):
		var spire: Node3D = k.island_spire
		var base_y: float = float(spire.get_meta("base_y", 28.5))
		var tilt := eased_dis * deg_to_rad(13.5) + sin(t * 6.2) * 0.018 * eased_dis
		# Subtle 1.4-deg battle-scarred lean remains after recovery for environmental storytelling.
		var scar := rec * deg_to_rad(1.4)
		spire.rotation.z = tilt + scar
		spire.rotation.x = (tilt * 0.65) + scar * 0.5
		spire.position.y = base_y - eased_dis * 1.25

	if k.has("island_beacon"):
		var beacon: Node3D = k.island_beacon
		beacon.rotation.y = bp

	if k.has("island_trolley"):
		var trolley: Node3D = k.island_trolley
		var x_pos := 31.5 + sin(gp) * 5.6
		trolley.position.x = x_pos
		trolley.rotation.z = eased_dis * deg_to_rad(-19.0) + sin(t * 11.0) * 0.025 * eased_dis
		if k.has("island_crate"):
			var crate: Node3D = k.island_crate
			crate.position.y = -2.4 - eased_dis * 2.5
			var swing_amp := lerpf(0.06, 0.36, eased_dis)
			crate.rotation.z = sin(t * 2.65) * swing_amp + eased_dis * 0.12
			crate.rotation.x = cos(t * 2.10) * swing_amp * 0.65

	if k.has("island_catwalk"):
		var cw: Node3D = k.island_catwalk
		var buckle := eased_dis * deg_to_rad(-31.0) + rec * deg_to_rad(-4.5)
		cw.rotation.z = buckle + sin(t * 8.4) * 0.02 * eased_dis

	# --- North Hero Machinery ---
	if k.has("north_governor"):
		var ng: Node3D = k.north_governor
		ng.rotation.z = -wp
		ng.rotation.y = sin(t * 4.5) * 0.04 * eased_dis

	if k.has("north_pend_l") and k.has("north_pend_r"):
		var pl: Node3D = k.north_pend_l
		var pr: Node3D = k.north_pend_r
		var amp := lerpf(0.14, 0.34, eased_dis)
		pl.rotation.z = sin(t * 1.35) * amp + eased_dis * 0.14
		pr.rotation.z = -sin(t * 1.35 + 0.6) * amp - eased_dis * 0.11

	if k.has("north_truss"):
		var nt: Node3D = k.north_truss
		# Pivots downward at west hinge x=-23.5, staying strictly in z=-52.5 plane!
		nt.rotation.z = -eased_dis * deg_to_rad(13.0) - rec * deg_to_rad(1.2) + sin(t * 7.2) * 0.015 * eased_dis

	# --- West Hero Machinery ---
	if k.has("west_turbines"):
		var turbs: Array = k.west_turbines
		for i in turbs.size():
			var tring: Node3D = turbs[i]
			var dir_sign := 1.0 if (i % 2 == 0) else -1.0
			if i == 1:
				# Middle turbine jams violently during disaster.
				var jam := lerpf(1.0, 0.05, eased_dis)
				tring.rotation.y = tp * dir_sign * 1.15 * jam + sin(t * 18.0) * 0.06 * eased_dis
				tring.rotation.z = eased_dis * deg_to_rad(5.5)
			else:
				tring.rotation.y = tp * dir_sign * (0.9 + 0.15 * float(i))

	if k.has("west_crane"):
		var wc: Node3D = k.west_crane
		wc.position.z = 41.0 + sin(cp) * 20.0
		if k.has("west_boom"):
			var wb: Node3D = k.west_boom
			wb.rotation.z = eased_dis * deg_to_rad(17.5) + sin(t * 5.2) * 0.02 * eased_dis
		if k.has("west_payload"):
			var wpay: Node3D = k.west_payload
			wpay.position.y = -4.2 - eased_dis * 3.2
			wpay.rotation.x = sin(t * 2.2) * lerpf(0.05, 0.30, eased_dis)
			wpay.rotation.z = cos(t * 1.9) * lerpf(0.04, 0.22, eased_dis)

	# --- Kinetic Pneumatic Air-Mail Capsules ---
	var cap_batches: Array = runtime.capsule_batches
	var cap_speed_scale := lerpf(1.0, 0.10, eased_dis) * lerpf(1.0, 1.32, rec)
	for batch_info: Dictionary in cap_batches:
		var mm: MultiMesh = batch_info.multimesh
		var caps: Array = batch_info.capsules
		for idx in caps.size():
			var c: Dictionary = caps[idx]
			var step_u: float = dt * float(c.speed) * cap_speed_scale
			if eased_dis > 0.2:
				step_u += sin(t * (7.5 + float(c.seed) * 5.0) + float(c.seed) * 11.0) * dt * 0.05 * eased_dis
			var u := fposmod(float(c.u) + step_u, 1.0)
			c.u = u
			var u_eval := u if bool(c.forward) else (1.0 - u)
			var pos := _eval_quad(c.p0, c.p1, c.p2, u_eval)
			var tan_vec := _eval_quad_tan(c.p0, c.p1, c.p2, u_eval)
			if not bool(c.forward):
				tan_vec = -tan_vec
			if tan_vec.length_squared() < 0.0001:
				tan_vec = Vector3.FORWARD
			else:
				tan_vec = tan_vec.normalized()
			var up_ref := Vector3.UP if absf(tan_vec.dot(Vector3.UP)) < 0.94 else Vector3.RIGHT
			var basis := Basis.looking_at(tan_vec, up_ref).scaled(Vector3.ONE * float(c.scale))
			mm.set_instance_transform(idx, Transform3D(basis, pos))
			c.pos = pos


# --- Zone 1: Special Vista Island (Exchange IV, x 20..43, z 12..46) ---------

static func _build_vista_island(
	container: Node3D,
	acc: Dictionary,
	hero_mat: ShaderMaterial,
	capsule_routes: Array[Dictionary],
	kinetic: Dictionary,
	rng: RandomNumberGenerator
) -> void:
	# Strictly inside x in [20.8, 42.2], z in [12.8, 45.2]. Center: (31.5, 0, 29.0).
	var cx := 31.5
	var cz := 29.0

	# Deep abyssal plinth & octagonal core shaft (y = -34 .. +24).
	_add_box(acc, Vector3(cx, -5.0, cz), Vector3(11.6, 58.0, 18.0), Vector3.ZERO, Color("b4c2c4"), MAT_BASALT, EM_NONE, 0.05)
	_add_box(acc, Vector3(cx, -6.0, cz), Vector3(15.2, 54.0, 12.6), Vector3.ZERO, Color("a2b2b6"), MAT_BASALT, EM_NONE, 0.05)

	# Heavy patina copper drum tanks hugging the core waist.
	for z_off in [-8.2, 8.2]:
		_add_cyl(acc, Vector3(cx, 5.5, cz + z_off), 4.1, 17.5, Vector3.ZERO, Color("a4d8d0"), MAT_PATINA, EM_NONE, 0.12)
		for hy in [-1.5, 3.0, 7.5, 12.0]:
			_add_cyl(acc, Vector3(cx, hy, cz + z_off), 4.35, 0.55, Vector3.ZERO, Color("ffd99b"), MAT_BRASS, EM_NONE, 0.15)

	# Brass pressure accumulator domes on East & West flanks.
	for sx in [-1.0, 1.0]:
		_add_cyl(acc, Vector3(cx + sx * 6.8, 12.0, cz), 2.35, 11.0, Vector3.ZERO, Color("f6ce8e"), MAT_BRASS, EM_NONE, 0.16)
		_add_cone(acc, Vector3(cx + sx * 6.8, 18.8, cz), 2.45, 2.8, Vector3.ZERO, Color("9ed4cc"), MAT_PATINA, EM_NONE, 0.16)
		_add_box(acc, Vector3(cx + sx * 8.95, 11.5, cz), Vector3(0.28, 9.4, 0.65), Vector3.ZERO, Color.WHITE, MAT_BRASS, EM_RELAY, 0.2)

	# Four monumental corner basalt-and-brass caisson piers + diagonal iron buttress braces!
	var corners: Array[Vector2] = [
		Vector2(23.2, 15.6),
		Vector2(39.8, 15.6),
		Vector2(23.2, 42.4),
		Vector2(39.8, 42.4),
	]
	for i in corners.size():
		var c := corners[i]
		_add_box(acc, Vector3(c.x, -6.0, c.y), Vector3(3.4, 58.0, 3.4), Vector3.ZERO, Color("adbac0"), MAT_BASALT, EM_NONE, 0.08)
		for ty in [-14.0, -2.0, 9.0, 19.0, 23.0]:
			_add_box(acc, Vector3(c.x, ty, c.y), Vector3(4.0, 0.72, 4.0), Vector3.ZERO, Color("f0c684"), MAT_BRASS, EM_NONE, 0.1)
		_add_cone(acc, Vector3(c.x, 25.4, c.y), 2.2, 4.2, Vector3.ZERO, Color("8fd0c6"), MAT_PATINA, EM_NONE, 0.12)
		# Corner copper exhaust chimney pipe + warm orange shift-lantern beacons
		_add_cyl(acc, Vector3(c.x, 28.4, c.y), 0.52, 3.8, Vector3.ZERO, Color("f0c684"), MAT_BRASS, EM_NONE, 0.14)
		_add_box(acc, Vector3(c.x, 23.6, c.y), Vector3(1.6, 1.35, 1.6), Vector3.ZERO, Color.WHITE, MAT_BRASS, EM_BEACON, 0.15, float(i) * 0.23)
		_add_box(acc, Vector3(c.x, 5.2, c.y), Vector3(3.7, 0.55, 3.7), Vector3.ZERO, Color.WHITE, MAT_BRASS, EM_BEACON, 0.15, float(i) * 0.31 + 0.1)
		# Diagonal riveted iron buttress strut bracing each pier into the core!
		var to_core := Vector3(cx - c.x, 0.0, cz - c.y).normalized()
		var yaw := atan2(to_core.x, to_core.z)
		_add_box(acc, Vector3(lerpf(c.x, cx, 0.32), -9.5, lerpf(c.y, cz, 0.32)), Vector3(0.95, 12.5, 1.15), Vector3(0.46, yaw, 0.0), Color("80969e"), MAT_IRON, EM_NONE, 0.1)

	# Perimeter arched iron-and-stone viaduct galleries linking the four corner piers.
	for deck_y in [-4.5, 14.2, 20.5]:
		for sz in [15.6, 42.4]:
			_add_box(acc, Vector3(cx, deck_y, sz), Vector3(16.2, 1.35, 2.3), Vector3.ZERO, Color("9ab0b8"), MAT_IRON, EM_NONE, 0.12)
			_add_box(acc, Vector3(cx, deck_y + 0.85, sz), Vector3(16.6, 0.35, 2.55), Vector3.ZERO, Color("f0c784"), MAT_BRASS, EM_NONE, 0.12)
		for sx in [23.2, 39.8]:
			_add_box(acc, Vector3(sx, deck_y, cz), Vector3(2.3, 1.35, 26.2), Vector3.ZERO, Color("9ab0b8"), MAT_IRON, EM_NONE, 0.12)
			_add_box(acc, Vector3(sx, deck_y + 0.85, cz), Vector3(2.55, 0.35, 26.6), Vector3.ZERO, Color("f0c784"), MAT_BRASS, EM_NONE, 0.12)

	# Eye-level Brass Pneumatic Organ Switchboard Manifolds on South (z=42.8) & West (x=22.4)!
	# Framed directly at tram passenger eye height (y = 0..5) for rich Half-Life close-up detail!
	for k in 7:
		var mx := 26.7 + float(k) * 1.6
		var mh := 3.6 + float(k % 3) * 0.9
		_add_cyl(acc, Vector3(mx, 1.8, 42.9), 0.32, mh, Vector3.ZERO, Color("f5cc88"), MAT_BRASS, EM_NONE, 0.16)
		_add_box(acc, Vector3(mx, 1.8 + mh * 0.5 + 0.2, 43.05), Vector3(0.45, 0.36, 0.45), Vector3.ZERO, Color.WHITE, MAT_BRASS, EM_RELAY if k % 2 == 0 else EM_BEACON, 0.18, float(k) * 0.19)
	for k in 7:
		var mz := 20.6 + float(k) * 2.8
		var mh := 3.8 + float((k + 1) % 3) * 0.9
		_add_cyl(acc, Vector3(22.4, 1.8, mz), 0.32, mh, Vector3.ZERO, Color("f5cc88"), MAT_BRASS, EM_NONE, 0.16)
		_add_box(acc, Vector3(22.25, 1.8 + mh * 0.5 + 0.2, mz), Vector3(0.45, 0.36, 0.45), Vector3.ZERO, Color.WHITE, MAT_BRASS, EM_RELAY if k % 2 == 1 else EM_BEACON, 0.18, float(k) * 0.21)

	# Hanging Brass Dispatch Signal Bells & Tension Chains under the y=14.2 South & West galleries
	for bx in [27.5, 35.5]:
		_add_cyl(acc, Vector3(bx, 11.4, 42.3), 0.10, 4.6, Vector3.ZERO, Color("7e949c"), MAT_IRON, EM_NONE, 0.1)
		_add_cone(acc, Vector3(bx, 8.7, 42.3), 0.85, 1.25, Vector3.ZERO, Color("f5cc88"), MAT_BRASS, EM_NONE, 0.12)
	for bz in [22.0, 36.0]:
		_add_cyl(acc, Vector3(23.1, 11.4, bz), 0.10, 4.6, Vector3.ZERO, Color("7e949c"), MAT_IRON, EM_NONE, 0.1)
		_add_cone(acc, Vector3(23.1, 8.7, bz), 0.85, 1.25, Vector3.ZERO, Color("f5cc88"), MAT_BRASS, EM_NONE, 0.12)

	# Recessed Clerical Observation Galleries with glowing orange shift-window banks
	for gy in [1.8, 11.2, 17.6]:
		_add_box(acc, Vector3(cx, gy, 40.9), Vector3(12.2, 2.8, 2.2), Vector3.ZERO, Color("8da3aa"), MAT_IRON, EM_NONE, 0.1)
		_add_box(acc, Vector3(cx, gy, 42.08), Vector3(11.4, 2.0, 0.22), Vector3.ZERO, Color.WHITE, MAT_BRASS, EM_WINDOWS, 0.12, gy * 0.13)
		_add_box(acc, Vector3(24.7, gy, cz), Vector3(2.2, 2.8, 20.6), Vector3.ZERO, Color("8da3aa"), MAT_IRON, EM_NONE, 0.1)
		_add_box(acc, Vector3(23.52, gy, cz), Vector3(0.22, 2.0, 19.6), Vector3.ZERO, Color.WHITE, MAT_BRASS, EM_WINDOWS, 0.12, gy * 0.19 + 0.3)
		_add_box(acc, Vector3(39.48, gy, cz), Vector3(0.22, 2.0, 19.6), Vector3.ZERO, Color.WHITE, MAT_BRASS, EM_WINDOWS, 0.12, gy * 0.17 + 0.6)
		_add_box(acc, Vector3(cx, gy, 15.92), Vector3(11.4, 2.0, 0.22), Vector3.ZERO, Color.WHITE, MAT_BRASS, EM_WINDOWS, 0.12, gy * 0.21 + 0.4)

	# Elevated Island Coolant Aqueduct Trough & Cascading Spillway Waterfalls!
	_add_box(acc, Vector3(cx, 15.0, cz), Vector3(3.4, 1.1, 27.6), Vector3.ZERO, Color("80c2ba"), MAT_PATINA, EM_NONE, 0.08)
	_add_water_quad(acc.water_st, Vector3(cx, 15.62, cz), Vector3(2.3, 0.0, 26.8), false)
	_add_waterfall_quad(acc.water_st, Vector3(25.2, 15.5, 29.0), Vector3(24.4, -22.0, 29.0), 1.8)
	_add_waterfall_quad(acc.water_st, Vector3(31.5, 15.5, 42.6), Vector3(31.5, -22.0, 43.2), 2.0)

	# --- Exposed Pneumatic Speaking-Tube Carousel & Express Loops on the Island ---
	var island_tubes: Array[Array] = [
		[Vector3(26.2, -20.0, 43.4), Vector3(26.2, 4.0, 43.8), Vector3(26.2, 24.0, 43.2), 0.17, 3],
		[Vector3(36.8, 24.0, 43.2), Vector3(36.8, 4.0, 43.8), Vector3(36.8, -20.0, 43.4), 0.16, 3],
		[Vector3(24.5, 2.5, 43.5), Vector3(31.5, 14.5, 43.7), Vector3(38.5, 2.5, 43.5), 0.22, 2],
		[Vector3(22.0, -20.0, 21.5), Vector3(21.8, 4.0, 21.5), Vector3(22.0, 24.0, 21.5), 0.18, 3],
		[Vector3(22.0, 24.0, 36.5), Vector3(21.8, 4.0, 36.5), Vector3(22.0, -20.0, 36.5), 0.17, 3],
		[Vector3(21.9, 3.0, 18.0), Vector3(21.7, 15.5, 29.0), Vector3(21.9, 3.0, 40.0), 0.20, 3],
		[Vector3(41.0, -18.0, 23.0), Vector3(41.2, 4.0, 23.0), Vector3(41.0, 22.0, 23.0), 0.16, 2],
		[Vector3(31.5, -18.0, 14.2), Vector3(31.5, 4.0, 13.8), Vector3(31.5, 22.0, 14.2), 0.15, 2],
	]
	for tdef in island_tubes:
		_add_tube_curve(acc, tdef[0], tdef[1], tdef[2], 0.42, 10)
		capsule_routes.append({
			"zone": "island", "p0": tdef[0], "p1": tdef[1], "p2": tdef[2],
			"speed": tdef[3], "count": tdef[4], "scale": 0.92,
		})

	# --- Articulated Hero Kinetic Machinery on Vista Island ---
	kinetic.island_wheel_s = _spawn_hero_wheel(container, "island_flywheel_south", Vector3(cx, 7.2, 42.6), 4.1, 0.52, 0.72, 10, Vector3.FORWARD, hero_mat)
	kinetic.island_wheel_w = _spawn_hero_wheel(container, "island_flywheel_west", Vector3(22.5, 7.2, cz), 4.1, 0.52, 0.72, 10, Vector3.RIGHT, hero_mat)

	# 4 Reciprocating Brass Pneumatic Pistons
	var pistons: Array = []
	var piston_pts: Array[Vector3] = [
		Vector3(25.6, 8.5, 19.6),
		Vector3(37.4, 8.5, 19.6),
		Vector3(25.6, 8.5, 38.4),
		Vector3(37.4, 8.5, 38.4),
	]
	for i in piston_pts.size():
		var pp := piston_pts[i]
		_add_cyl(acc, pp + Vector3(0, -1.8, 0), 1.05, 8.5, Vector3.ZERO, Color("90cdc5"), MAT_PATINA, EM_NONE, 0.12)
		var pnode := _spawn_piston_head(container, "island_piston_%d" % i, pp, hero_mat)
		pnode.set_meta("base_y", pp.y)
		pistons.append(pnode)
	kinetic.island_pistons = pistons

	# West Facade Vertical Dispatch Lift Cage & Guide Rails (visible from Northbound Tram!)
	for dz in [-1.45, 1.45]:
		_add_box(acc, Vector3(22.6, 2.0, 24.8 + dz), Vector3(0.32, 34.0, 0.32), Vector3.ZERO, Color("869ca4"), MAT_IRON, EM_NONE, 0.12)
	kinetic.island_lift = _spawn_dispatch_lift(container, "island_dispatch_lift", Vector3(22.4, 2.5, 24.8), hero_mat)

	# Overhead South Gantry Rail + Gliding Trolley + Swinging Brass Dispatch Crate
	_add_box(acc, Vector3(cx, 16.9, 41.2), Vector3(15.2, 0.55, 0.95), Vector3.ZERO, Color("8da0a8"), MAT_IRON, EM_NONE, 0.25)
	var trolley := _spawn_gantry_trolley(container, "island_gantry_trolley", Vector3(cx, 16.5, 41.2), hero_mat)
	var crate := _spawn_hanging_crate(trolley, "island_hanging_crate", Vector3(0.0, -2.4, 0.0), hero_mat)
	kinetic.island_trolley = trolley
	kinetic.island_crate = crate

	# Cantilevered Maintenance Catwalk on SW flank (buckles sharply during disaster!)
	kinetic.island_catwalk = _spawn_buckling_catwalk(container, "island_catwalk_sw", Vector3(24.9, 10.6, 38.6), 3.1, hero_mat)

	# Crowning Patina Dome, Tilting Acoustic Spire & Rotating Shift-Beacon Ring (y = 22..44)
	_add_cyl(acc, Vector3(cx, 23.6, cz), 7.6, 3.8, Vector3.ZERO, Color("92cfc7"), MAT_PATINA, EM_NONE, 0.12)
	_add_cone(acc, Vector3(cx, 27.6, cz), 7.4, 4.6, Vector3.ZERO, Color("7ebcb4"), MAT_PATINA, EM_NONE, 0.14)
	var spire := _spawn_island_spire(container, "island_spire_crown", Vector3(cx, 28.5, cz), hero_mat)
	spire.set_meta("base_y", 28.5)
	kinetic.island_spire = spire
	kinetic.island_beacon = _spawn_beacon_ring(spire, "island_beacon_ring", Vector3(0.0, 2.8, 0.0), 4.2, hero_mat)

	# Vista Island Steam Plumes, Sparks & Overhead Teal Light Shaft (strictly inset!)
	_add_steam_vent(acc, Vector3(26.0, 23.5, 22.0), Vector3(0.0, 1.0, 0.0), 6, 2.5, false, rng)
	_add_steam_vent(acc, Vector3(37.0, 23.5, 36.0), Vector3(0.0, 1.0, 0.0), 6, 2.5, false, rng)
	_add_steam_vent(acc, Vector3(25.5, 12.2, 40.5), Vector3(-0.30, 0.93, 0.10), 10, 3.0, true, rng)
	_add_steam_vent(acc, Vector3(36.4, 15.0, 40.2), Vector3(0.25, 0.94, 0.10), 9, 2.9, true, rng)
	_add_steam_vent(acc, Vector3(25.0, 17.5, 29.0), Vector3(-0.20, 0.97, 0.0), 9, 3.0, true, rng)

	_add_spark_shower(acc, Vector3(27.2, 16.1, 41.2), 24, 1.10, false, rng)
	_add_spark_shower(acc, Vector3(23.8, 10.2, 38.6), 34, 1.20, true, rng)
	_add_spark_shower(acc, Vector3(35.8, 16.0, 41.2), 30, 1.15, true, rng)
	_add_spark_shower(acc, Vector3(31.5, 30.2, 29.0), 32, 1.35, true, rng)

	_add_light_shaft(acc, Vector3(cx, 30.0, cz), 7.2, 48.0, Vector3(0.05, 0.0, -0.05), 0.16, rng)


# --- Zone 2: Exterior North (z <= -47.5) ------------------------------------

static func _build_north_abyss(
	container: Node3D,
	acc: Dictionary,
	hero_mat: ShaderMaterial,
	capsule_routes: Array[Dictionary],
	kinetic: Dictionary,
	rng: RandomNumberGenerator
) -> void:
	# Strictly z <= -47.5. Hero vanishing point for Northbound Tram (0, 2, 77) -> (0, 2, 38)!

	# 1. Foreground Breakaway Pneumatic Truss Bridge (x = -23.5..+22.5, y = 12.2, z = -52.5)
	kinetic.north_truss = _spawn_breakaway_truss(container, "north_breakaway_truss", Vector3(-23.5, 12.2, -52.5), 46.0, hero_mat)
	for sx in [-25.5, 25.5]:
		_add_box(acc, Vector3(sx, -8.0, -52.5), Vector3(5.2, 72.0, 5.2), Vector3.ZERO, Color("9eb0b6"), MAT_BASALT, EM_NONE, 0.08)
		_add_box(acc, Vector3(sx, 12.2, -52.5), Vector3(6.0, 2.2, 6.0), Vector3.ZERO, Color("f0c684"), MAT_BRASS, EM_NONE, 0.15)
		_add_box(acc, Vector3(sx, 14.5, -50.1), Vector3(2.4, 1.4, 0.5), Vector3.ZERO, Color.WHITE, MAT_BRASS, EM_BEACON, 0.2, sx * 0.03)

	# Suspended Chasm Cable-Way Lanterns strung high across the foreground north abyss!
	for cable_z in [-50.5, -63.0]:
		var cy := 34.0 if cable_z > -55.0 else 44.0
		_add_cyl(acc, Vector3(0.0, cy, cable_z), 0.16, 118.0, Vector3(0.0, 0.0, PI * 0.5), Color("7d929a"), MAT_IRON, EM_NONE, 0.08)
		for lx in [-42.0, -24.0, -9.0, 9.0, 24.0, 42.0]:
			_add_cyl(acc, Vector3(lx, cy - 1.4, cable_z), 0.10, 2.4, Vector3.ZERO, Color("7d929a"), MAT_IRON, EM_NONE, 0.08)
			_add_box(acc, Vector3(lx, cy - 2.9, cable_z), Vector3(1.1, 1.35, 1.1), Vector3.ZERO, Color.WHITE, MAT_BRASS, EM_BEACON, 0.12, lx * 0.05)

	# 2. Near North Civic Aqueduct (z = -60.5, spanning x = -124..+148, y = 19.5)
	_build_aqueduct_span_x(acc, -124.0, 148.0, -60.5, 19.5, 15, 4.2, true, rng)
	for wx in [-48.0, -14.0, 14.0, 52.0]:
		_add_waterfall_quad(acc.water_st, Vector3(wx, 18.8, -58.3), Vector3(wx, -34.0, -57.2), 3.4)

	# Deep Abyssal Pneumatic Trunk Mains & Glowing Sump Conduits down at y = -26..-34!
	for my in [-24.0, -32.0]:
		_add_cyl(acc, Vector3(0.0, my, -56.5), 1.85, 196.0, Vector3(0.0, 0.0, PI * 0.5), Color("7cbab2"), MAT_PATINA, EM_NONE, 0.08)
		for rx in [-40.0, -16.0, 16.0, 40.0]:
			_add_cyl(acc, Vector3(rx, my, -56.5), 2.3, 1.1, Vector3(0.0, 0.0, PI * 0.5), Color("efc582"), MAT_BRASS, EM_NONE, 0.1)

	# 3. THE GRAND EXCHANGE ARCH & COLOSSAL 27m RELAY GOVERNOR WHEEL (x = 0, y = 31.5, z = -74)
	for sx in [-24.0, 24.0]:
		_add_box(acc, Vector3(sx, 18.0, -74.0), Vector3(11.5, 136.0, 12.0), Vector3.ZERO, Color("9cb0b8"), MAT_BASALT, EM_NONE, 0.06)
		_add_box(acc, Vector3(sx, 18.0, -67.8), Vector3(8.4, 98.0, 0.6), Vector3.ZERO, Color.WHITE, MAT_BRASS, EM_WINDOWS, 0.1, sx * 0.02 + 0.4)
		for band_y in [-12.0, 6.0, 24.0, 46.0, 66.0]:
			_add_box(acc, Vector3(sx, band_y, -74.0), Vector3(12.8, 1.5, 13.0), Vector3.ZERO, Color("edc482"), MAT_BRASS, EM_NONE, 0.1)
		_add_cone(acc, Vector3(sx, 90.0, -74.0), 6.4, 11.0, Vector3.ZERO, Color("78bab2"), MAT_PATINA, EM_NONE, 0.08)
	_add_box(acc, Vector3(0.0, 52.0, -74.0), Vector3(58.0, 7.2, 10.0), Vector3.ZERO, Color("8da5ad"), MAT_PATINA, EM_NONE, 0.08)
	_add_box(acc, Vector3(0.0, 56.2, -74.0), Vector3(60.0, 1.8, 11.2), Vector3.ZERO, Color("f0c682"), MAT_BRASS, EM_NONE, 0.1)
	_add_box(acc, Vector3(0.0, 72.0, -74.0), Vector3(62.0, 5.5, 8.5), Vector3.ZERO, Color("8398a0"), MAT_IRON, EM_NONE, 0.08)
	_add_box(acc, Vector3(0.0, 52.0, -68.7), Vector3(36.0, 1.6, 0.45), Vector3.ZERO, Color.WHITE, MAT_BRASS, EM_BEACON, 0.15, 0.12)
	_add_box(acc, Vector3(0.0, 48.2, -68.7), Vector3(32.0, 0.85, 0.45), Vector3.ZERO, Color.WHITE, MAT_BRASS, EM_RELAY, 0.15, 0.44)

	# Elevated above the Near North Aqueduct so the ENTIRE 27m wheel shines down the tram axis!
	kinetic.north_governor = _spawn_hero_wheel(container, "north_governor_wheel", Vector3(0.0, 31.5, -71.0), 13.5, 1.45, 1.9, 16, Vector3.FORWARD, hero_mat)
	kinetic.north_pend_l = _spawn_pendulum(container, "north_pendulum_l", Vector3(-12.5, 17.5, -71.5), 14.5, hero_mat)
	kinetic.north_pend_r = _spawn_pendulum(container, "north_pendulum_r", Vector3(12.5, 17.5, -71.5), 14.5, hero_mat)

	# Monumental Overhead Cavern Vault Ribs spanning the underground chasm!
	for rz in [-86.0, -128.0]:
		_build_cavern_rib_x(acc, -118.0, 138.0, rz, 68.0, 28.0)

	# 4. Far North High Aqueduct (z = -104, y = 41) + Giant Cascades
	_build_aqueduct_span_x(acc, -138.0, 162.0, -104.0, 41.0, 14, 5.2, true, rng)
	for wx in [-64.0, -20.0, 22.0, 68.0]:
		_add_waterfall_quad(acc.water_st, Vector3(wx, 40.0, -101.0), Vector3(wx, -36.0, -99.5), 4.8)

	# 5. North Arterial Pneumatic Express Tube Highways & 46 Air-Mail Capsules!
	var north_tubes: Array[Array] = [
		[Vector3(-96.0, 8.0, -54.5), Vector3(0.0, 11.0, -55.0), Vector3(112.0, 8.0, -54.5), 0.11, 8],
		[Vector3(112.0, 3.5, -55.5), Vector3(0.0, 5.5, -56.0), Vector3(-96.0, 3.5, -55.5), 0.12, 8],
		[Vector3(-88.0, 26.5, -65.0), Vector3(0.0, 32.0, -65.5), Vector3(106.0, 26.5, -65.0), 0.09, 7],
		[Vector3(106.0, -6.0, -64.0), Vector3(0.0, -10.5, -64.5), Vector3(-88.0, -6.0, -64.0), 0.10, 7],
		[Vector3(-76.0, 44.0, -76.0), Vector3(-42.0, 26.0, -72.0), Vector3(-24.0, 4.0, -72.0), 0.15, 4],
		[Vector3(82.0, 44.0, -76.0), Vector3(44.0, 26.0, -72.0), Vector3(24.0, 4.0, -72.0), 0.14, 4],
		[Vector3(-34.0, -34.0, -68.0), Vector3(-34.0, 12.0, -68.0), Vector3(-34.0, 58.0, -68.0), 0.13, 4],
		[Vector3(34.0, 58.0, -68.0), Vector3(34.0, 12.0, -68.0), Vector3(34.0, -34.0, -68.0), 0.13, 4],
	]
	for tdef in north_tubes:
		_add_tube_curve(acc, tdef[0], tdef[1], tdef[2], 0.62, 14)
		capsule_routes.append({
			"zone": "north", "p0": tdef[0], "p1": tdef[1], "p2": tdef[2],
			"speed": tdef[3], "count": tdef[4], "scale": 1.35,
		})

	# 6. Stepped North Shaft-City Terraces & Deep Distant Megastructures (z = -64..-172)
	for i in 36:
		var side_sign := -1.0 if (i % 2 == 0) else 1.0
		var tx := side_sign * rng.randf_range(34.0, 138.0) + (12.0 if side_sign > 0.0 else 0.0)
		var tz := rng.randf_range(-132.0, -64.0)
		var w := rng.randf_range(8.0, 19.0)
		var d := rng.randf_range(8.0, 18.0)
		var top_y := rng.randf_range(26.0, 74.0)
		var bot_y := -48.0
		var h := top_y - bot_y
		var mat_t := MAT_BASALT if (i % 3 != 0) else MAT_PATINA
		_add_box(acc, Vector3(tx, bot_y + h * 0.5, tz), Vector3(w, h, d), Vector3.ZERO, Color("90a6ae"), mat_t, EM_NONE, 0.04)
		_add_box(acc, Vector3(tx, top_y + 0.6, tz), Vector3(w + 1.0, 1.2, d + 1.0), Vector3.ZERO, Color("e6bd7c"), MAT_BRASS, EM_NONE, 0.05)
		if rng.randf() > 0.28:
			var win_h := rng.randf_range(12.0, 34.0)
			var win_y := rng.randf_range(4.0, top_y - win_h * 0.5 - 2.0)
			_add_box(acc, Vector3(tx, win_y, tz + d * 0.5 + 0.18), Vector3(w * 0.78, win_h, 0.3), Vector3.ZERO, Color.WHITE, MAT_BRASS, EM_WINDOWS, 0.06, rng.randf())
		if i % 3 == 0:
			_add_cyl(acc, Vector3(tx + w * 0.25, top_y + 7.5, tz), rng.randf_range(1.1, 2.2), 15.0, Vector3.ZERO, Color("8da2a8"), MAT_IRON, EM_NONE, 0.06)

	for i in 18:
		var tx := lerpf(-136.0, 160.0, float(i) / 17.0) + rng.randf_range(-5.0, 5.0)
		var tz := rng.randf_range(-170.0, -138.0)
		var w := rng.randf_range(14.0, 26.0)
		var h := rng.randf_range(95.0, 155.0)
		_add_box(acc, Vector3(tx, -44.0 + h * 0.5, tz), Vector3(w, h, 16.0), Vector3.ZERO, Color("66808a"), MAT_BASALT, EM_NONE, 0.02)
		if i % 2 == 0:
			_add_box(acc, Vector3(tx, rng.randf_range(10.0, 52.0), tz + 8.3), Vector3(w * 0.68, 22.0, 0.4), Vector3.ZERO, Color.WHITE, MAT_BRASS, EM_WINDOWS, 0.04, rng.randf())
		if i % 3 == 1:
			_add_cone(acc, Vector3(tx, -44.0 + h + 9.0, tz), w * 0.42, 18.0, Vector3.ZERO, Color("689c98"), MAT_PATINA, EM_NONE, 0.02)

	# Steam plumes, sparks & deep-teal volumetric light shafts in North Chasm (strictly z <= -52)
	_add_steam_vent(acc, Vector3(-24.0, 32.0, -68.0), Vector3(0.18, 0.98, 0.0), 8, 4.8, false, rng)
	_add_steam_vent(acc, Vector3(24.0, 32.0, -68.0), Vector3(-0.18, 0.98, 0.0), 8, 4.8, false, rng)
	_add_steam_vent(acc, Vector3(20.5, 11.5, -53.5), Vector3(-0.22, 0.96, 0.0), 12, 5.2, true, rng)
	_add_steam_vent(acc, Vector3(0.0, 31.0, -70.0), Vector3(0.0, 0.95, 0.15), 11, 5.8, true, rng)

	_add_spark_shower(acc, Vector3(-16.0, 12.8, -52.5), 24, 1.5, false, rng)
	_add_spark_shower(acc, Vector3(21.5, 10.5, -52.5), 48, 1.9, true, rng)
	_add_spark_shower(acc, Vector3(0.0, 18.0, -70.5), 44, 2.0, true, rng)

	_add_light_shaft(acc, Vector3(-32.0, 38.0, -86.0), 14.0, 116.0, Vector3(0.10, 0.0, 0.16), 0.18, rng)
	_add_light_shaft(acc, Vector3(0.0, 44.0, -88.0), 17.0, 126.0, Vector3(0.05, 0.0, 0.0), 0.20, rng)
	_add_light_shaft(acc, Vector3(36.0, 38.0, -86.0), 14.0, 116.0, Vector3(0.10, 0.0, -0.16), 0.18, rng)
	_add_light_shaft(acc, Vector3(-76.0, 46.0, -118.0), 18.0, 134.0, Vector3(0.08, 0.0, 0.14), 0.15, rng)
	_add_light_shaft(acc, Vector3(78.0, 46.0, -118.0), 18.0, 134.0, Vector3(0.08, 0.0, -0.14), 0.15, rng)


# --- Zone 3: Exterior West (x <= -27.5) -------------------------------------

static func _build_west_canyon(
	container: Node3D,
	acc: Dictionary,
	hero_mat: ShaderMaterial,
	capsule_routes: Array[Dictionary],
	kinetic: Dictionary,
	rng: RandomNumberGenerator
) -> void:
	# Strictly x <= -27.5. Hero vanishing point for Westbound Tram (52, 2, 52) -> (0, 2, 52)
	# AND left-flank panorama for Northbound Tram (0, 2, 77) -> (0, 2, 38)!

	# 1. West North-South Civic Aqueduct (x = -47.0, z = -44..+116, y = 15.5)
	# Bay 6-7 spans z = 43.3..57.8, creating a dramatic framed arch centered right on z = 52!
	_build_aqueduct_span_z(acc, -44.0, 116.0, -47.0, 15.5, 11, 4.2, true, rng)
	for wz in [-18.0, 14.0, 38.0, 66.0, 92.0]:
		_add_waterfall_quad(acc.water_st, Vector3(-44.8, 14.8, wz), Vector3(-43.6, -34.0, wz), 3.0)

	# 2. THE GREAT SIPHON LOCK & 3-TIER COUNTER-ROTATING TURBINE SPIRE (x = -68, z = 52)
	var sx := -68.0
	var sz := 52.0
	_add_cyl(acc, Vector3(sx, 14.0, sz), 8.2, 126.0, Vector3.ZERO, Color("99adb4"), MAT_BASALT, EM_NONE, 0.08)
	_add_cyl(acc, Vector3(sx, 16.0, sz), 8.8, 56.0, Vector3.ZERO, Color("7ebcb4"), MAT_PATINA, EM_NONE, 0.12)
	_add_cone(acc, Vector3(sx, 82.0, sz), 8.8, 14.0, Vector3.ZERO, Color("74b8b0"), MAT_PATINA, EM_NONE, 0.1)
	_add_cyl(acc, Vector3(sx, 93.0, sz), 0.75, 16.0, Vector3.ZERO, Color("f4cc86"), MAT_BRASS, EM_NONE, 0.12)
	for ang_deg in [-32.0, 0.0, 32.0]:
		var a := deg_to_rad(ang_deg)
		var lp := Vector3(sx + cos(a) * 9.05, 20.0, sz + sin(a) * 9.05)
		_add_box(acc, lp, Vector3(0.45, 44.0, 0.9), Vector3(0.0, -a, 0.0), Color.WHITE, MAT_BRASS, EM_RELAY if ang_deg == 0.0 else EM_BEACON, 0.18, ang_deg * 0.01 + 0.2)

	# Lower turbine visible THROUGH the z=52 aqueduct arch; upper twin turbines tower above it!
	var turbs: Array = []
	var t_specs: Array[Array] = [
		[6.0, 10.8, 4.6, 16],
		[22.5, 9.8, 4.8, 14],
		[35.5, 9.0, 4.2, 12],
	]
	for i in t_specs.size():
		var ts := t_specs[i]
		var tring := _spawn_turbine_ring(container, "west_siphon_turbine_%d" % i, Vector3(sx, float(ts[0]), sz), float(ts[1]), float(ts[2]), int(ts[3]), hero_mat)
		turbs.append(tring)
	kinetic.west_turbines = turbs

	# Twin Flanking Intake Aqueduct Bridges pouring into the Great Siphon (x = -134..-75, z = 36 & 68)
	for iz in [36.0, 68.0]:
		_build_aqueduct_span_x(acc, -134.0, -75.0, iz, 22.0, 5, 3.8, false, rng)
		_add_waterfall_quad(acc.water_st, Vector3(-75.2, 21.4, iz), Vector3(-74.6, -24.0, iz), 2.8)

	# Monumental Overhead West Cavern Vault Ribs framing the deep canyon!
	for rx in [-88.0, -130.0]:
		_build_cavern_rib_z(acc, -32.0, 124.0, rx, 62.0, 26.0)

	# 3. West Cliff Shaft-City Terraces & "The Great Speaking-Tube Organ" (x = -30..-42, z = -36..+105)
	for i in 12:
		var wz := -36.0 + float(i) * 12.2
		var wx := -33.5 - (float(i % 3) * 2.6)
		var top_y := 18.0 + float((i * 7) % 5) * 6.5
		var h := top_y + 38.0
		_add_box(acc, Vector3(wx, -38.0 + h * 0.5, wz), Vector3(6.2, h, 8.8), Vector3.ZERO, Color("9eb2b8"), MAT_BASALT if i % 2 == 0 else MAT_IRON, EM_NONE, 0.08)
		_add_box(acc, Vector3(wx, top_y + 0.5, wz), Vector3(7.0, 1.0, 9.4), Vector3.ZERO, Color("ecc280"), MAT_BRASS, EM_NONE, 0.1)
		_add_box(acc, Vector3(wx + 3.22, rng.randf_range(2.0, top_y - 6.0), wz), Vector3(0.28, rng.randf_range(8.0, 18.0), 6.8), Vector3.ZERO, Color.WHITE, MAT_BRASS, EM_WINDOWS, 0.1, float(i) * 0.17)
		_add_box(acc, Vector3(wx + 3.5, 4.5 + float(i % 3) * 4.5, wz), Vector3(1.1, 0.45, 7.6), Vector3.ZERO, Color("f0c784"), MAT_BRASS, EM_NONE, 0.12)
		if i % 2 == 0:
			_add_box(acc, Vector3(wx + 3.6, 8.0 + float(i % 3) * 3.5, wz), Vector3(0.65, 1.1, 1.4), Vector3.ZERO, Color.WHITE, MAT_BRASS, EM_BEACON, 0.14, float(i) * 0.21)

	# Vertical Speaking-Tube Organ Bundles & Express Loops along West Canyon (39 capsules!)
	var west_tubes: Array[Array] = [
		[Vector3(-39.5, -30.0, 18.0), Vector3(-39.5, 10.0, 18.0), Vector3(-39.5, 48.0, 18.0), 0.15, 4],
		[Vector3(-39.5, 48.0, 26.0), Vector3(-39.5, 10.0, 26.0), Vector3(-39.5, -30.0, 26.0), 0.14, 4],
		[Vector3(-39.5, -30.0, 46.0), Vector3(-39.5, 12.0, 46.0), Vector3(-39.5, 52.0, 46.0), 0.16, 4],
		[Vector3(-39.5, 52.0, 58.0), Vector3(-39.5, 12.0, 58.0), Vector3(-39.5, -30.0, 58.0), 0.15, 4],
		[Vector3(-39.5, -30.0, 72.0), Vector3(-39.5, 10.0, 72.0), Vector3(-39.5, 46.0, 72.0), 0.14, 3],
		[Vector3(-42.5, 7.5, -38.0), Vector3(-42.5, 11.5, 36.0), Vector3(-42.5, 7.5, 110.0), 0.10, 7],
		[Vector3(-42.5, 1.5, 110.0), Vector3(-42.5, -1.5, 36.0), Vector3(-42.5, 1.5, -38.0), 0.11, 7],
		[Vector3(-56.0, 36.0, 16.0), Vector3(-58.0, 24.0, 36.0), Vector3(-60.0, 12.0, 48.0), 0.14, 3],
		[Vector3(-56.0, 36.0, 88.0), Vector3(-58.0, 24.0, 68.0), Vector3(-60.0, 12.0, 56.0), 0.14, 3],
	]
	for tdef in west_tubes:
		_add_tube_curve(acc, tdef[0], tdef[1], tdef[2], 0.56, 12)
		capsule_routes.append({
			"zone": "west", "p0": tdef[0], "p1": tdef[1], "p2": tdef[2],
			"speed": tdef[3], "count": tdef[4], "scale": 1.22,
		})

	# 4. Patrolling West Cliff Gantry Crane (rail at x = -35.8, z = 14..68, y = 22.5)
	_add_box(acc, Vector3(-35.8, 22.9, 41.0), Vector3(1.6, 0.9, 58.0), Vector3.ZERO, Color("8da0a8"), MAT_IRON, EM_NONE, 0.18)
	var crane := _spawn_west_crane(container, "west_cliff_crane", Vector3(-35.8, 22.2, 41.0), hero_mat)
	kinetic.west_crane = crane
	kinetic.west_boom = crane.get_node("boom")
	kinetic.west_payload = crane.get_node("boom/payload")

	# 5. Deep Western Abyssal Megastructures (x = -88..-158)
	for i in 28:
		var wx := rng.randf_range(-156.0, -88.0)
		var wz := rng.randf_range(-38.0, 122.0)
		var w := rng.randf_range(11.0, 24.0)
		var d := rng.randf_range(11.0, 24.0)
		var top_y := rng.randf_range(34.0, 96.0)
		var h := top_y + 48.0
		_add_box(acc, Vector3(wx, -48.0 + h * 0.5, wz), Vector3(w, h, d), Vector3.ZERO, Color("728b94"), MAT_BASALT if i % 3 != 0 else MAT_PATINA, EM_NONE, 0.03)
		if rng.randf() > 0.30:
			_add_box(acc, Vector3(wx + w * 0.5 + 0.25, rng.randf_range(6.0, top_y - 10.0), wz), Vector3(0.35, rng.randf_range(14.0, 32.0), d * 0.72), Vector3.ZERO, Color.WHITE, MAT_BRASS, EM_WINDOWS, 0.05, rng.randf())
		if i % 4 == 0:
			_add_cone(acc, Vector3(wx, top_y + 7.5, wz), w * 0.44, 15.0, Vector3.ZERO, Color("6ea8a4"), MAT_PATINA, EM_NONE, 0.04)

	# Steam plumes, sparks & deep-teal light shafts in West Canyon (strictly x <= -34)
	_add_steam_vent(acc, Vector3(-68.0, 44.0, 52.0), Vector3(0.15, 0.98, 0.0), 8, 5.0, false, rng)
	_add_steam_vent(acc, Vector3(-38.0, 18.0, 34.0), Vector3(0.12, 0.99, 0.0), 6, 3.4, false, rng)
	_add_steam_vent(acc, Vector3(-62.0, 22.5, 52.0), Vector3(0.32, 0.93, 0.0), 12, 5.4, true, rng)
	_add_steam_vent(acc, Vector3(-40.0, 15.5, 58.0), Vector3(0.18, 0.96, 0.0), 10, 4.2, true, rng)

	_add_spark_shower(acc, Vector3(-35.8, 22.0, 44.0), 22, 1.35, false, rng)
	_add_spark_shower(acc, Vector3(-60.5, 22.0, 52.0), 46, 1.9, true, rng)
	_add_spark_shower(acc, Vector3(-35.8, 21.5, 54.0), 34, 1.45, true, rng)

	_add_light_shaft(acc, Vector3(-86.0, 42.0, 52.0), 16.0, 124.0, Vector3(0.0, 0.0, -0.12), 0.21, rng)
	_add_light_shaft(acc, Vector3(-78.0, 36.0, 16.0), 14.0, 112.0, Vector3(0.10, 0.0, -0.10), 0.17, rng)
	_add_light_shaft(acc, Vector3(-78.0, 36.0, 86.0), 14.0, 112.0, Vector3(-0.10, 0.0, -0.10), 0.17, rng)
	_add_light_shaft(acc, Vector3(-118.0, 48.0, 52.0), 20.0, 138.0, Vector3(0.0, 0.0, -0.10), 0.15, rng)


# --- Zone 4: Exterior East (x >= 75.5) --------------------------------------

static func _build_east_stacks(
	acc: Dictionary,
	capsule_routes: Array[Dictionary],
	rng: RandomNumberGenerator
) -> void:
	# Strictly x >= 75.5. Completes 360-degree underground basin behind Westbound boarding.
	for i in 10:
		var ez := -34.0 + float(i) * 16.0
		var ex := 85.0 + float(i % 3) * 8.0
		var r := rng.randf_range(4.2, 6.8)
		var top_y := rng.randf_range(26.0, 56.0)
		var h := top_y + 42.0
		_add_cyl(acc, Vector3(ex, -42.0 + h * 0.5, ez), r, h, Vector3.ZERO, Color("92b8b4"), MAT_PATINA if i % 2 == 0 else MAT_BASALT, EM_NONE, 0.08)
		for hy in [-6.0, 8.0, 20.0]:
			_add_cyl(acc, Vector3(ex, hy, ez), r + 0.45, 0.9, Vector3.ZERO, Color("efc682"), MAT_BRASS, EM_NONE, 0.1)
		_add_cone(acc, Vector3(ex, top_y + 4.5, ez), r + 0.3, 9.0, Vector3.ZERO, Color("7cbab2"), MAT_PATINA, EM_NONE, 0.08)
		_add_box(acc, Vector3(ex - r - 0.2, 10.0, ez), Vector3(0.35, 16.0, 3.6), Vector3.ZERO, Color.WHITE, MAT_BRASS, EM_WINDOWS, 0.08, rng.randf())

	for i in 18:
		var ex := rng.randf_range(114.0, 162.0)
		var ez := rng.randf_range(-40.0, 118.0)
		var w := rng.randf_range(12.0, 24.0)
		var h := rng.randf_range(80.0, 138.0)
		_add_box(acc, Vector3(ex, -46.0 + h * 0.5, ez), Vector3(w, h, rng.randf_range(12.0, 22.0)), Vector3.ZERO, Color("708892"), MAT_BASALT, EM_NONE, 0.03)
		if i % 2 == 0:
			_add_box(acc, Vector3(ex - w * 0.5 - 0.25, rng.randf_range(8.0, 44.0), ez), Vector3(0.35, 22.0, 10.0), Vector3.ZERO, Color.WHITE, MAT_BRASS, EM_WINDOWS, 0.05, rng.randf())

	var east_tubes: Array[Array] = [
		[Vector3(80.5, 11.0, -38.0), Vector3(80.5, 15.0, 42.0), Vector3(80.5, 11.0, 114.0), 0.11, 7],
		[Vector3(80.5, 4.5, 114.0), Vector3(80.5, 2.0, 42.0), Vector3(80.5, 4.5, -38.0), 0.12, 7],
	]
	for tdef in east_tubes:
		_add_tube_curve(acc, tdef[0], tdef[1], tdef[2], 0.56, 12)
		capsule_routes.append({
			"zone": "east", "p0": tdef[0], "p1": tdef[1], "p2": tdef[2],
			"speed": tdef[3], "count": tdef[4], "scale": 1.2,
		})

	_add_steam_vent(acc, Vector3(88.0, 34.0, 24.0), Vector3(-0.15, 0.98, 0.0), 7, 4.4, false, rng)
	_add_steam_vent(acc, Vector3(86.0, 28.0, 62.0), Vector3(-0.20, 0.97, 0.0), 9, 4.6, true, rng)
	_add_light_shaft(acc, Vector3(108.0, 42.0, 44.0), 15.0, 118.0, Vector3(0.0, 0.0, 0.12), 0.16, rng)
	_add_light_shaft(acc, Vector3(106.0, 40.0, -6.0), 14.0, 114.0, Vector3(0.08, 0.0, 0.10), 0.15, rng)


# --- Zone 5: Exterior South (z >= 85.5) -------------------------------------

static func _build_south_cistern(
	acc: Dictionary,
	capsule_routes: Array[Dictionary],
	rng: RandomNumberGenerator
) -> void:
	# Strictly z >= 85.5. Frames the left flank of Westbound Tram and rear of Northbound Tram.
	_build_aqueduct_span_x(acc, -118.0, 140.0, 96.5, 17.5, 13, 4.2, true, rng)
	for wx in [-32.0, 16.0, 64.0]:
		_add_waterfall_quad(acc.water_st, Vector3(wx, 16.8, 94.2), Vector3(wx, -32.0, 93.4), 3.0)

	for i in 22:
		var sx := lerpf(-118.0, 142.0, float(i) / 21.0) + rng.randf_range(-3.0, 3.0)
		var sz := rng.randf_range(108.0, 150.0)
		var w := rng.randf_range(10.0, 20.0)
		var d := rng.randf_range(10.0, 18.0)
		var top_y := rng.randf_range(28.0, 74.0)
		var h := top_y + 46.0
		_add_box(acc, Vector3(sx, -46.0 + h * 0.5, sz), Vector3(w, h, d), Vector3.ZERO, Color("80969e"), MAT_BASALT if i % 3 != 0 else MAT_PATINA, EM_NONE, 0.04)
		if rng.randf() > 0.25:
			_add_box(acc, Vector3(sx, rng.randf_range(6.0, top_y - 10.0), sz - d * 0.5 - 0.25), Vector3(w * 0.72, 20.0, 0.35), Vector3.ZERO, Color.WHITE, MAT_BRASS, EM_WINDOWS, 0.06, rng.randf())
		if i % 3 == 0:
			_add_box(acc, Vector3(sx, 14.0, sz - d * 0.5 - 0.5), Vector3(2.8, 1.3, 0.6), Vector3.ZERO, Color.WHITE, MAT_BRASS, EM_BEACON, 0.08, rng.randf())

	var south_tubes: Array[Array] = [
		[Vector3(-92.0, 9.5, 91.0), Vector3(18.0, 13.0, 91.5), Vector3(118.0, 9.5, 91.0), 0.11, 7],
		[Vector3(118.0, 3.5, 92.0), Vector3(18.0, 1.0, 92.5), Vector3(-92.0, 3.5, 92.0), 0.12, 7],
	]
	for tdef in south_tubes:
		_add_tube_curve(acc, tdef[0], tdef[1], tdef[2], 0.56, 12)
		capsule_routes.append({
			"zone": "south", "p0": tdef[0], "p1": tdef[1], "p2": tdef[2],
			"speed": tdef[3], "count": tdef[4], "scale": 1.25,
		})

	_add_steam_vent(acc, Vector3(18.0, 22.0, 102.0), Vector3(0.0, 0.98, -0.15), 7, 4.3, false, rng)
	_add_steam_vent(acc, Vector3(-18.0, 18.0, 98.0), Vector3(0.0, 0.97, -0.18), 9, 4.6, true, rng)
	_add_light_shaft(acc, Vector3(-12.0, 42.0, 120.0), 16.0, 122.0, Vector3(-0.10, 0.0, 0.0), 0.16, rng)
	_add_light_shaft(acc, Vector3(58.0, 42.0, 120.0), 16.0, 120.0, Vector3(-0.10, 0.0, -0.08), 0.15, rng)


# --- Aqueduct, Vault Rib & Pneumatic Tube Builders --------------------------

static func _build_cavern_rib_x(acc: Dictionary, x0: float, x1: float, z_pos: float, base_y: float, rise: float) -> void:
	var segs := 10
	for i in segs:
		var t0 := float(i) / float(segs)
		var t1 := float(i + 1) / float(segs)
		var a := Vector3(lerpf(x0, x1, t0), base_y + sin(t0 * PI) * rise, z_pos)
		var b := Vector3(lerpf(x0, x1, t1), base_y + sin(t1 * PI) * rise, z_pos)
		var d := b - a
		var ang := atan2(d.y, d.x)
		_add_box(acc, (a + b) * 0.5, Vector3(d.length() + 1.5, 4.2, 4.8), Vector3(0.0, 0.0, ang), Color("687f88"), MAT_BASALT, EM_NONE, 0.02)
		_add_box(acc, (a + b) * 0.5 - Vector3(0.0, 2.2, 0.0), Vector3(d.length() + 1.2, 0.75, 5.2), Vector3(0.0, 0.0, ang), Color("d6ad6e"), MAT_BRASS, EM_NONE, 0.03)


static func _build_cavern_rib_z(acc: Dictionary, z0: float, z1: float, x_pos: float, base_y: float, rise: float) -> void:
	var segs := 10
	for i in segs:
		var t0 := float(i) / float(segs)
		var t1 := float(i + 1) / float(segs)
		var a := Vector3(x_pos, base_y + sin(t0 * PI) * rise, lerpf(z0, z1, t0))
		var b := Vector3(x_pos, base_y + sin(t1 * PI) * rise, lerpf(z0, z1, t1))
		var d := b - a
		var ang := -atan2(d.y, d.z)
		_add_box(acc, (a + b) * 0.5, Vector3(4.8, 4.2, d.length() + 1.5), Vector3(ang, 0.0, 0.0), Color("687f88"), MAT_BASALT, EM_NONE, 0.02)
		_add_box(acc, (a + b) * 0.5 - Vector3(0.0, 2.2, 0.0), Vector3(5.2, 0.75, d.length() + 1.2), Vector3(ang, 0.0, 0.0), Color("d6ad6e"), MAT_BRASS, EM_NONE, 0.03)


static func _build_aqueduct_span_x(
	acc: Dictionary,
	x0: float,
	x1: float,
	z_pos: float,
	deck_y: float,
	bays: int,
	width: float,
	has_lamps: bool,
	_rng: RandomNumberGenerator
) -> void:
	var total_len := x1 - x0
	var cx := (x0 + x1) * 0.5
	var bay_w := total_len / float(bays)
	var hw := width * 0.5
	_add_box(acc, Vector3(cx, deck_y - 1.1, z_pos), Vector3(total_len, 2.2, width), Vector3.ZERO, Color("9ab0b6"), MAT_BASALT, EM_NONE, 0.05)
	for side in [-1.0, 1.0]:
		_add_box(acc, Vector3(cx, deck_y + 0.55, z_pos + side * (hw - 0.35)), Vector3(total_len, 1.25, 0.7), Vector3.ZERO, Color("84c0b8"), MAT_PATINA, EM_NONE, 0.06)
		_add_box(acc, Vector3(cx, deck_y + 1.25, z_pos + side * (hw - 0.35)), Vector3(total_len, 0.28, 0.88), Vector3.ZERO, Color("f0c784"), MAT_BRASS, EM_NONE, 0.06)
	_add_water_quad(acc.water_st, Vector3(cx, deck_y + 0.45, z_pos), Vector3(total_len - 0.8, 0.0, width - 1.5), false)
	for i in range(bays + 1):
		var px := x0 + float(i) * bay_w
		var pier_h := deck_y + 46.0
		_add_box(acc, Vector3(px, -46.0 + pier_h * 0.5, z_pos), Vector3(2.8, pier_h, width + 0.8), Vector3.ZERO, Color("8ea2a8"), MAT_BASALT, EM_NONE, 0.04)
		_add_box(acc, Vector3(px, deck_y - 2.4, z_pos), Vector3(3.4, 0.85, width + 1.3), Vector3.ZERO, Color("e8bf7e"), MAT_BRASS, EM_NONE, 0.06)
		if i < bays:
			var mid_x := px + bay_w * 0.5
			var haunch := bay_w * 0.34
			_add_box(acc, Vector3(px + bay_w * 0.22, deck_y - 4.2, z_pos), Vector3(haunch, 1.8, width * 0.82), Vector3(0.0, 0.0, 0.52), Color("96acb2"), MAT_BASALT, EM_NONE, 0.04)
			_add_box(acc, Vector3(px + bay_w * 0.78, deck_y - 4.2, z_pos), Vector3(haunch, 1.8, width * 0.82), Vector3(0.0, 0.0, -0.52), Color("96acb2"), MAT_BASALT, EM_NONE, 0.04)
			if has_lamps:
				_add_box(acc, Vector3(mid_x, deck_y - 1.3, z_pos + hw + 0.25), Vector3(1.4, 0.9, 0.45), Vector3.ZERO, Color.WHITE, MAT_BRASS, EM_BEACON, 0.08, float(i) * 0.13)
				_add_box(acc, Vector3(mid_x, deck_y - 1.3, z_pos - hw - 0.25), Vector3(1.4, 0.9, 0.45), Vector3.ZERO, Color.WHITE, MAT_BRASS, EM_BEACON, 0.08, float(i) * 0.13 + 0.5)


static func _build_aqueduct_span_z(
	acc: Dictionary,
	z0: float,
	z1: float,
	x_pos: float,
	deck_y: float,
	bays: int,
	width: float,
	has_lamps: bool,
	_rng: RandomNumberGenerator
) -> void:
	var total_len := z1 - z0
	var cz := (z0 + z1) * 0.5
	var bay_w := total_len / float(bays)
	var hw := width * 0.5
	_add_box(acc, Vector3(x_pos, deck_y - 1.1, cz), Vector3(width, 2.2, total_len), Vector3.ZERO, Color("9ab0b6"), MAT_BASALT, EM_NONE, 0.05)
	for side in [-1.0, 1.0]:
		_add_box(acc, Vector3(x_pos + side * (hw - 0.35), deck_y + 0.55, cz), Vector3(0.7, 1.25, total_len), Vector3.ZERO, Color("84c0b8"), MAT_PATINA, EM_NONE, 0.06)
		_add_box(acc, Vector3(x_pos + side * (hw - 0.35), deck_y + 1.25, cz), Vector3(0.88, 0.28, total_len), Vector3.ZERO, Color("f0c784"), MAT_BRASS, EM_NONE, 0.06)
	_add_water_quad(acc.water_st, Vector3(x_pos, deck_y + 0.45, cz), Vector3(width - 1.5, 0.0, total_len - 0.8), true)
	for i in range(bays + 1):
		var pz := z0 + float(i) * bay_w
		var pier_h := deck_y + 46.0
		_add_box(acc, Vector3(x_pos, -46.0 + pier_h * 0.5, pz), Vector3(width + 0.8, pier_h, 2.8), Vector3.ZERO, Color("8ea2a8"), MAT_BASALT, EM_NONE, 0.04)
		_add_box(acc, Vector3(x_pos, deck_y - 2.4, pz), Vector3(width + 1.3, 0.85, 3.4), Vector3.ZERO, Color("e8bf7e"), MAT_BRASS, EM_NONE, 0.06)
		if i < bays:
			var mid_z := pz + bay_w * 0.5
			var haunch := bay_w * 0.34
			_add_box(acc, Vector3(x_pos, deck_y - 4.2, pz + bay_w * 0.22), Vector3(width * 0.82, 1.8, haunch), Vector3(-0.52, 0.0, 0.0), Color("96acb2"), MAT_BASALT, EM_NONE, 0.04)
			_add_box(acc, Vector3(x_pos, deck_y - 4.2, pz + bay_w * 0.78), Vector3(width * 0.82, 1.8, haunch), Vector3(0.52, 0.0, 0.0), Color("96acb2"), MAT_BASALT, EM_NONE, 0.04)
			if has_lamps:
				_add_box(acc, Vector3(x_pos + hw + 0.25, deck_y - 1.3, mid_z), Vector3(0.45, 0.9, 1.4), Vector3.ZERO, Color.WHITE, MAT_BRASS, EM_BEACON, 0.08, float(i) * 0.17)


static func _add_tube_curve(acc: Dictionary, p0: Vector3, p1: Vector3, p2: Vector3, radius: float, segs: int) -> void:
	for i in segs:
		var t0 := float(i) / float(segs)
		var t1 := float(i + 1) / float(segs)
		var a := _eval_quad(p0, p1, p2, t0)
		var b := _eval_quad(p0, p1, p2, t1)
		var seg_vec := b - a
		var slen := seg_vec.length()
		if slen < 0.05:
			continue
		var dir := seg_vec / slen
		var up_ref := Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.94 else Vector3.RIGHT
		var x_axis := up_ref.cross(dir).normalized()
		var z_axis := dir.cross(x_axis).normalized()
		var basis := Basis(x_axis * radius, dir * (slen + 0.14), z_axis * radius)
		acc.cyl_f.append(Transform3D(basis, (a + b) * 0.5))
		acc.cyl_c.append(Color("9ed4cc") if (i % 2 == 0) else Color("7cbcb6"))
		acc.cyl_u.append(Color(MAT_PATINA, EM_NONE, 0.16, float(i) * 0.11))
		var fbasis := Basis(x_axis * (radius * 1.38), dir * 0.42, z_axis * (radius * 1.38))
		acc.cyl_f.append(Transform3D(fbasis, a))
		acc.cyl_c.append(Color("f5cb86"))
		acc.cyl_u.append(Color(MAT_BRASS, EM_NONE, 0.18, float(i) * 0.19))


static func _build_capsule_batches(
	container: Node3D,
	routes: Array[Dictionary],
	inst_mat: ShaderMaterial,
	rng: RandomNumberGenerator
) -> Array[Dictionary]:
	var by_zone := {}
	for r: Dictionary in routes:
		var zname: String = str(r.zone)
		if not by_zone.has(zname):
			by_zone[zname] = []
		var cnt: int = int(r.count)
		for k in cnt:
			var u0 := fposmod(float(k) / float(maxi(cnt, 1)) + rng.randf_range(0.0, 0.08), 1.0)
			by_zone[zname].append({
				"p0": r.p0,
				"p1": r.p1,
				"p2": r.p2,
				"u": u0,
				"pos": r.p0,
				"speed": float(r.speed) * rng.randf_range(0.88, 1.14),
				"forward": true,
				"scale": float(r.scale),
				"seed": rng.randf(),
			})

	var batches: Array[Dictionary] = []
	for zname: String in by_zone.keys():
		var caps: Array = by_zone[zname]
		if caps.is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = true
		mm.mesh = _capsule_mesh
		mm.instance_count = caps.size()
		var bounds := AABB()
		var has_b := false
		for i in caps.size():
			var c: Dictionary = caps[i]
			mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, c.p0))
			mm.set_instance_color(i, Color("ffd794") if (i % 3 != 0) else Color("ffae5e"))
			mm.set_instance_custom_data(i, Color(MAT_BRASS, EM_BEACON, 0.45, float(c.seed)))
			for pt: Vector3 in [c.p0, c.p1, c.p2]:
				if not has_b:
					bounds = AABB(pt, Vector3.ZERO)
					has_b = true
				else:
					bounds = bounds.expand(pt)
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "airmail_capsules_" + zname
		mmi.material_override = inst_mat
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if has_b:
			mmi.custom_aabb = bounds.grow(1.2)
		container.add_child(mmi)
		batches.append({"zone": zname, "multimesh": mm, "capsules": caps})
	return batches


# --- Merged SurfaceTool Articulated Hero Machinery Builders -----------------

static func _spawn_hero_wheel(
	parent: Node3D,
	node_name: String,
	pos: Vector3,
	radius: float,
	rim_thick: float,
	rim_depth: float,
	spokes: int,
	face_axis: Vector3,
	mat: ShaderMaterial
) -> Node3D:
	var pivot := Node3D.new()
	pivot.name = node_name
	pivot.position = pos
	parent.add_child(pivot)

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var col_brass := Color("f6ce8c")
	var col_patina := Color("82c4bc")
	var col_iron := Color("7f949c")

	var rim_segs := spokes * 2
	for i in rim_segs:
		var a0 := TAU * float(i) / float(rim_segs)
		var a1 := TAU * float(i + 1) / float(rim_segs)
		var amid := (a0 + a1) * 0.5
		var seg_len := 2.0 * radius * sin(PI / float(rim_segs)) + rim_thick * 0.35
		var p := Vector3(cos(amid) * radius, sin(amid) * radius, 0.0)
		_st_box(st, p, Vector3(rim_thick, seg_len, rim_depth), Vector3(0.0, 0.0, amid), col_brass, MAT_BRASS, EM_NONE)
		var pin := Vector3(cos(amid) * (radius - rim_thick * 0.9), sin(amid) * (radius - rim_thick * 0.9), 0.0)
		_st_box(st, pin, Vector3(rim_thick * 0.55, seg_len * 0.88, rim_depth * 0.72), Vector3(0.0, 0.0, amid), col_patina, MAT_PATINA, EM_NONE)
		if i % 2 == 0:
			var plamp := Vector3(cos(amid) * (radius + rim_thick * 0.52), sin(amid) * (radius + rim_thick * 0.52), 0.0)
			_st_box(st, plamp, Vector3(rim_thick * 0.45, seg_len * 0.42, rim_depth * 0.78), Vector3(0.0, 0.0, amid), Color.WHITE, MAT_BRASS, EM_BEACON)

	for i in spokes:
		var a := TAU * float(i) / float(spokes)
		var sp_len := radius - rim_thick * 0.4
		var p := Vector3(cos(a) * sp_len * 0.5, sin(a) * sp_len * 0.5, 0.0)
		_st_box(st, p, Vector3(sp_len, rim_thick * 0.44, rim_depth * 0.55), Vector3(0.0, 0.0, a), col_iron if i % 2 == 1 else col_brass, MAT_IRON if i % 2 == 1 else MAT_BRASS, EM_NONE)

	_st_cyl(st, Vector3.ZERO, radius * 0.24, radius * 0.24, rim_depth * 1.45, 14, Vector3(PI * 0.5, 0.0, 0.0), col_patina, MAT_PATINA, EM_NONE)
	_st_cyl(st, Vector3.ZERO, radius * 0.13, radius * 0.13, rim_depth * 1.75, 12, Vector3(PI * 0.5, 0.0, 0.0), Color.WHITE, MAT_BRASS, EM_RELAY)

	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	if absf(face_axis.x) > 0.5:
		mi.rotation.y = PI * 0.5
	pivot.add_child(mi)
	return pivot


static func _spawn_piston_head(parent: Node3D, node_name: String, pos: Vector3, mat: ShaderMaterial) -> Node3D:
	var pivot := Node3D.new()
	pivot.name = node_name
	pivot.position = pos
	parent.add_child(pivot)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_st_cyl(st, Vector3(0.0, 0.0, 0.0), 0.55, 0.55, 5.2, 10, Vector3.ZERO, Color("f6ce8c"), MAT_BRASS, EM_NONE)
	_st_box(st, Vector3(0.0, 2.5, 0.0), Vector3(2.2, 0.9, 2.2), Vector3.ZERO, Color("8da0a8"), MAT_IRON, EM_NONE)
	_st_box(st, Vector3(0.0, 3.05, 0.0), Vector3(1.8, 0.32, 1.8), Vector3.ZERO, Color.WHITE, MAT_BRASS, EM_BEACON)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	pivot.add_child(mi)
	return pivot


static func _spawn_dispatch_lift(parent: Node3D, node_name: String, pos: Vector3, mat: ShaderMaterial) -> Node3D:
	var pivot := Node3D.new()
	pivot.name = node_name
	pivot.position = pos
	parent.add_child(pivot)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Open riveted brass-and-iron vertical cargo lift cage (strictly inside island x>=21.3!)
	_st_box(st, Vector3(0.0, -1.6, 0.0), Vector3(1.7, 0.28, 2.4), Vector3.ZERO, Color("8298a0"), MAT_IRON, EM_NONE)
	_st_box(st, Vector3(0.0, 1.6, 0.0), Vector3(1.7, 0.28, 2.4), Vector3.ZERO, Color("f2c884"), MAT_BRASS, EM_NONE)
	for sx in [-0.78, 0.78]:
		for sz in [-1.1, 1.1]:
			_st_box(st, Vector3(sx, 0.0, sz), Vector3(0.14, 3.2, 0.14), Vector3.ZERO, Color("8ca0a8"), MAT_IRON, EM_NONE)
	# Illuminated dispatch mail-cargo stacks & roof shift beacon
	_st_box(st, Vector3(0.0, -0.65, 0.0), Vector3(1.15, 1.5, 1.65), Vector3.ZERO, Color("8cc8c0"), MAT_PATINA, EM_NONE)
	_st_box(st, Vector3(0.0, 1.98, 0.0), Vector3(0.75, 0.55, 1.35), Vector3.ZERO, Color.WHITE, MAT_BRASS, EM_BEACON)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	pivot.add_child(mi)
	return pivot


static func _spawn_gantry_trolley(parent: Node3D, node_name: String, pos: Vector3, mat: ShaderMaterial) -> Node3D:
	var pivot := Node3D.new()
	pivot.name = node_name
	pivot.position = pos
	parent.add_child(pivot)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_st_box(st, Vector3(0.0, 0.2, 0.0), Vector3(2.8, 1.0, 1.8), Vector3.ZERO, Color("8ca0a8"), MAT_IRON, EM_NONE)
	_st_box(st, Vector3(0.0, 0.85, 0.0), Vector3(2.2, 0.45, 1.4), Vector3.ZERO, Color("f0c784"), MAT_BRASS, EM_NONE)
	_st_box(st, Vector3(0.0, 0.2, 0.95), Vector3(1.6, 0.42, 0.18), Vector3.ZERO, Color.WHITE, MAT_BRASS, EM_BEACON)
	for sx in [-0.75, 0.75]:
		_st_cyl(st, Vector3(sx, -1.3, 0.0), 0.08, 0.08, 2.6, 6, Vector3.ZERO, Color("7e9298"), MAT_IRON, EM_NONE)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	pivot.add_child(mi)
	return pivot


static func _spawn_hanging_crate(parent: Node3D, node_name: String, pos: Vector3, mat: ShaderMaterial) -> Node3D:
	var pivot := Node3D.new()
	pivot.name = node_name
	pivot.position = pos
	parent.add_child(pivot)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for sx in [-0.75, 0.75]:
		_st_cyl(st, Vector3(sx, 0.9, 0.0), 0.07, 0.07, 2.2, 6, Vector3.ZERO, Color("7c9098"), MAT_IRON, EM_NONE)
	_st_box(st, Vector3(0.0, -0.8, 0.0), Vector3(2.4, 1.9, 1.6), Vector3.ZERO, Color("8ac6be"), MAT_PATINA, EM_NONE)
	_st_box(st, Vector3(0.0, -0.8, 0.0), Vector3(2.55, 0.35, 1.75), Vector3.ZERO, Color("f5cc88"), MAT_BRASS, EM_NONE)
	_st_box(st, Vector3(0.0, -0.8, 0.85), Vector3(1.4, 0.65, 0.14), Vector3.ZERO, Color.WHITE, MAT_BRASS, EM_BEACON)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	pivot.add_child(mi)
	return pivot


static func _spawn_buckling_catwalk(parent: Node3D, node_name: String, pivot_pos: Vector3, length: float, mat: ShaderMaterial) -> Node3D:
	var pivot := Node3D.new()
	pivot.name = node_name
	pivot.position = pivot_pos
	parent.add_child(pivot)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_st_box(st, Vector3(-length * 0.5, 0.0, 0.0), Vector3(length, 0.32, 2.1), Vector3.ZERO, Color("8da0a8"), MAT_IRON, EM_NONE)
	for sz in [-0.95, 0.95]:
		_st_box(st, Vector3(-length * 0.5, 0.85, sz), Vector3(length, 0.12, 0.12), Vector3.ZERO, Color("f0c784"), MAT_BRASS, EM_NONE)
		for k in 3:
			_st_box(st, Vector3(-0.3 - float(k) * (length * 0.42), 0.45, sz), Vector3(0.12, 0.9, 0.12), Vector3.ZERO, Color("f0c784"), MAT_BRASS, EM_NONE)
	_st_box(st, Vector3(-length + 0.2, 0.9, 0.0), Vector3(0.28, 0.55, 0.85), Vector3.ZERO, Color.WHITE, MAT_BRASS, EM_BEACON)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	pivot.add_child(mi)
	return pivot


static func _spawn_island_spire(parent: Node3D, node_name: String, pos: Vector3, mat: ShaderMaterial) -> Node3D:
	var pivot := Node3D.new()
	pivot.name = node_name
	pivot.position = pos
	parent.add_child(pivot)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_st_cyl(st, Vector3(0.0, 2.2, 0.0), 3.4, 2.2, 4.4, 12, Vector3.ZERO, Color("88c6be"), MAT_PATINA, EM_NONE)
	_st_cyl(st, Vector3(0.0, 6.2, 0.0), 1.4, 0.65, 5.2, 10, Vector3.ZERO, Color("f6ce8c"), MAT_BRASS, EM_NONE)
	_st_cyl(st, Vector3(0.0, 11.4, 0.0), 0.52, 0.14, 5.8, 8, Vector3.ZERO, Color("f6ce8c"), MAT_BRASS, EM_NONE)
	_st_box(st, Vector3(0.0, 8.2, 0.0), Vector3(6.4, 0.38, 0.38), Vector3.ZERO, Color("f0c684"), MAT_BRASS, EM_NONE)
	_st_box(st, Vector3(0.0, 8.2, 0.0), Vector3(0.38, 0.38, 6.4), Vector3.ZERO, Color("f0c684"), MAT_BRASS, EM_NONE)
	_st_cyl(st, Vector3(0.0, 14.4, 0.0), 0.55, 0.55, 1.2, 10, Vector3.ZERO, Color.WHITE, MAT_BRASS, EM_RELAY)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	pivot.add_child(mi)
	return pivot


static func _spawn_beacon_ring(parent: Node3D, node_name: String, pos: Vector3, radius: float, mat: ShaderMaterial) -> Node3D:
	var pivot := Node3D.new()
	pivot.name = node_name
	pivot.position = pos
	parent.add_child(pivot)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 8:
		var a := TAU * float(i) / 8.0
		var p := Vector3(cos(a) * radius, 0.0, sin(a) * radius)
		_st_box(st, p, Vector3(0.85, 1.35, 0.85), Vector3(0.0, -a, 0.0), Color.WHITE, MAT_BRASS, EM_BEACON)
		var arm := Vector3(cos(a) * radius * 0.5, 0.0, sin(a) * radius * 0.5)
		_st_box(st, arm, Vector3(radius, 0.25, 0.25), Vector3(0.0, -a, 0.0), Color("f0c682"), MAT_BRASS, EM_NONE)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	pivot.add_child(mi)
	return pivot


static func _spawn_breakaway_truss(parent: Node3D, node_name: String, pivot_pos: Vector3, length: float, mat: ShaderMaterial) -> Node3D:
	var pivot := Node3D.new()
	pivot.name = node_name
	pivot.position = pivot_pos
	parent.add_child(pivot)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var h := 3.6
	var d := 2.4
	for sy in [-h * 0.5, h * 0.5]:
		for sz in [-d * 0.5, d * 0.5]:
			_st_box(st, Vector3(length * 0.5, sy, sz), Vector3(length, 0.48, 0.48), Vector3.ZERO, Color("8da0a8"), MAT_IRON, EM_NONE)
	var bays := 10
	var bw := length / float(bays)
	for i in range(bays + 1):
		var bx := float(i) * bw
		for sz in [-d * 0.5, d * 0.5]:
			_st_box(st, Vector3(bx, 0.0, sz), Vector3(0.38, h, 0.38), Vector3.ZERO, Color("8da0a8"), MAT_IRON, EM_NONE)
		if i < bays:
			var diag_len := sqrt(bw * bw + h * h)
			var ang := atan2(h, bw) * (1.0 if i % 2 == 0 else -1.0)
			for sz in [-d * 0.5, d * 0.5]:
				_st_box(st, Vector3(bx + bw * 0.5, 0.0, sz), Vector3(diag_len, 0.28, 0.28), Vector3(0.0, 0.0, ang), Color("96acb2"), MAT_IRON, EM_NONE)
			_st_box(st, Vector3(bx + bw * 0.5, -h * 0.5 - 0.55, d * 0.5), Vector3(1.1, 0.72, 0.55), Vector3.ZERO, Color.WHITE, MAT_BRASS, EM_BEACON)
	for sy in [-0.65, 0.75]:
		_st_cyl(st, Vector3(length * 0.5, sy, 0.0), 0.52, 0.52, length, 10, Vector3(0.0, 0.0, PI * 0.5), Color("f5cc88"), MAT_BRASS, EM_NONE)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	pivot.add_child(mi)
	return pivot


static func _spawn_pendulum(parent: Node3D, node_name: String, pivot_pos: Vector3, length: float, mat: ShaderMaterial) -> Node3D:
	var pivot := Node3D.new()
	pivot.name = node_name
	pivot.position = pivot_pos
	parent.add_child(pivot)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_st_cyl(st, Vector3(0.0, -length * 0.5, 0.0), 0.28, 0.28, length, 8, Vector3.ZERO, Color("889ea6"), MAT_IRON, EM_NONE)
	_st_cyl(st, Vector3(0.0, -length, 0.0), 2.4, 2.4, 1.35, 14, Vector3(PI * 0.5, 0.0, 0.0), Color("f5cc88"), MAT_BRASS, EM_NONE)
	_st_cyl(st, Vector3(0.0, -length, 0.0), 1.15, 1.15, 1.55, 12, Vector3(PI * 0.5, 0.0, 0.0), Color.WHITE, MAT_BRASS, EM_BEACON)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	pivot.add_child(mi)
	return pivot


static func _spawn_turbine_ring(
	parent: Node3D,
	node_name: String,
	pos: Vector3,
	radius: float,
	height: float,
	blades: int,
	mat: ShaderMaterial
) -> Node3D:
	var pivot := Node3D.new()
	pivot.name = node_name
	pivot.position = pos
	parent.add_child(pivot)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in blades:
		var a := TAU * float(i) / float(blades)
		var seg_w := 2.0 * radius * sin(PI / float(blades)) * 0.92
		var p := Vector3(cos(a) * radius, 0.0, sin(a) * radius)
		for sy in [-height * 0.45, height * 0.45]:
			_st_box(st, p + Vector3(0.0, sy, 0.0), Vector3(1.15, 0.72, seg_w * 1.15), Vector3(0.0, -a, 0.0), Color("f4cc86"), MAT_BRASS, EM_NONE)
		_st_box(st, p, Vector3(1.85, height * 0.88, 0.45), Vector3(0.0, -a + 0.36, 0.0), Color("82c4bc"), MAT_PATINA, EM_NONE)
		if i % 2 == 0:
			var lp := Vector3(cos(a) * (radius + 0.55), 0.0, sin(a) * (radius + 0.55))
			_st_box(st, lp, Vector3(0.32, height * 0.52, 0.55), Vector3(0.0, -a, 0.0), Color.WHITE, MAT_BRASS, EM_BEACON)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	pivot.add_child(mi)
	return pivot


static func _spawn_west_crane(parent: Node3D, node_name: String, pos: Vector3, mat: ShaderMaterial) -> Node3D:
	var carriage := Node3D.new()
	carriage.name = node_name
	carriage.position = pos
	parent.add_child(carriage)

	var st_c := SurfaceTool.new()
	st_c.begin(Mesh.PRIMITIVE_TRIANGLES)
	_st_box(st_c, Vector3(0.0, 0.8, 0.0), Vector3(3.4, 2.2, 5.2), Vector3.ZERO, Color("8da0a8"), MAT_IRON, EM_NONE)
	_st_box(st_c, Vector3(1.75, 0.8, 0.0), Vector3(0.35, 1.2, 3.6), Vector3.ZERO, Color.WHITE, MAT_BRASS, EM_BEACON)
	st_c.generate_normals()
	var cmi := MeshInstance3D.new()
	cmi.mesh = st_c.commit()
	cmi.material_override = mat
	carriage.add_child(cmi)

	var boom := Node3D.new()
	boom.name = "boom"
	boom.position = Vector3(-1.2, 1.4, 0.0)
	carriage.add_child(boom)

	var st_b := SurfaceTool.new()
	st_b.begin(Mesh.PRIMITIVE_TRIANGLES)
	_st_box(st_b, Vector3(-5.2, 0.0, 0.0), Vector3(10.8, 1.1, 1.4), Vector3.ZERO, Color("f0c684"), MAT_BRASS, EM_NONE)
	_st_box(st_b, Vector3(-5.2, 1.1, 0.0), Vector3(10.2, 0.35, 0.85), Vector3.ZERO, Color("8da0a8"), MAT_IRON, EM_NONE)
	_st_box(st_b, Vector3(-10.4, 0.0, 0.0), Vector3(0.7, 0.9, 1.5), Vector3.ZERO, Color.WHITE, MAT_BRASS, EM_BEACON)
	st_b.generate_normals()
	var bmi := MeshInstance3D.new()
	bmi.mesh = st_b.commit()
	bmi.material_override = mat
	boom.add_child(bmi)

	var payload := Node3D.new()
	payload.name = "payload"
	payload.position = Vector3(-9.2, -4.2, 0.0)
	boom.add_child(payload)

	var st_p := SurfaceTool.new()
	st_p.begin(Mesh.PRIMITIVE_TRIANGLES)
	_st_cyl(st_p, Vector3(0.0, 2.0, 0.0), 0.12, 0.12, 4.4, 6, Vector3.ZERO, Color("82969e"), MAT_IRON, EM_NONE)
	_st_cyl(st_p, Vector3(0.0, -1.2, 0.0), 1.45, 1.45, 3.4, 12, Vector3.ZERO, Color("f5cc88"), MAT_BRASS, EM_NONE)
	_st_cyl(st_p, Vector3(0.0, -1.2, 0.0), 1.58, 1.58, 0.55, 12, Vector3.ZERO, Color.WHITE, MAT_BRASS, EM_RELAY)
	st_p.generate_normals()
	var pmi := MeshInstance3D.new()
	pmi.mesh = st_p.commit()
	pmi.material_override = mat
	payload.add_child(pmi)
	return carriage


# --- FX Emitter Builders (Per-Zone Steam, Sparks, Light Shafts, Water) ------

static func _add_steam_vent(
	acc: Dictionary,
	origin: Vector3,
	dir: Vector3,
	puffs: int,
	base_size: float,
	disaster_only: bool,
	rng: RandomNumberGenerator
) -> void:
	var up_d := dir.normalized()
	var ref := Vector3.RIGHT if absf(up_d.dot(Vector3.RIGHT)) < 0.9 else Vector3.FORWARD
	var side_a := up_d.cross(ref).normalized()
	var side_b := side_a.cross(up_d).normalized()
	var basis := Basis(side_a, up_d, side_b)
	for i in puffs:
		acc.steam_f.append(Transform3D(basis, origin))
		acc.steam_c.append(Color(1.0, 1.0, 1.0, 1.0))
		acc.steam_u.append(Color(
			float(i) / float(maxi(puffs, 1)) + rng.randf_range(0.0, 0.12),
			rng.randf_range(0.24, 0.36),
			base_size * rng.randf_range(0.82, 1.20),
			1.0 if disaster_only else 0.0
		))


static func _add_spark_shower(
	acc: Dictionary,
	origin: Vector3,
	count: int,
	spread: float,
	disaster_only: bool,
	rng: RandomNumberGenerator
) -> void:
	for _i in count:
		acc.spark_f.append(Transform3D(Basis.IDENTITY, origin))
		acc.spark_c.append(Color(1.0, rng.randf_range(0.84, 1.0), rng.randf_range(0.62, 0.92), 1.0))
		acc.spark_u.append(Color(
			rng.randf(),
			rng.randf_range(0.75, 1.35),
			spread,
			1.0 if disaster_only else 0.0
		))


static func _add_light_shaft(
	acc: Dictionary,
	pos: Vector3,
	radius: float,
	height: float,
	rot_euler: Vector3,
	strength: float,
	rng: RandomNumberGenerator
) -> void:
	var basis := Basis.from_euler(rot_euler).scaled(Vector3(radius, height, radius))
	acc.shaft_f.append(Transform3D(basis, pos))
	acc.shaft_c.append(Color(0.85, 1.0, 1.0, 1.0))
	acc.shaft_u.append(Color(rng.randf(), strength, 0.0, 0.0))


static func _add_water_quad(st: SurfaceTool, center: Vector3, size_xz: Vector3, flow_along_z: bool) -> void:
	var hx := size_xz.x * 0.5
	var hz := size_xz.z * 0.5
	var p00 := center + Vector3(-hx, 0.0, -hz)
	var p10 := center + Vector3(hx, 0.0, -hz)
	var p11 := center + Vector3(hx, 0.0, hz)
	var p01 := center + Vector3(-hx, 0.0, hz)
	var uv00 := Vector2(0.0, 0.0)
	var uv10 := Vector2(1.0, 0.0) if flow_along_z else Vector2(0.0, 1.0)
	var uv11 := Vector2(1.0, 1.0)
	var uv01 := Vector2(0.0, 1.0) if flow_along_z else Vector2(1.0, 0.0)
	var c := Color(0.0, 1.0, 1.0, 1.0)
	_st_tri_uv(st, p00, p10, p11, uv00, uv10, uv11, c)
	_st_tri_uv(st, p00, p11, p01, uv00, uv11, uv01, c)


static func _add_waterfall_quad(st: SurfaceTool, top: Vector3, bot: Vector3, width: float) -> void:
	var drop := bot - top
	var horiz := Vector3(drop.x, 0.0, drop.z)
	var right := Vector3.RIGHT if horiz.length_squared() < 0.001 else horiz.cross(Vector3.UP).normalized()
	if right.length_squared() < 0.001:
		right = Vector3.RIGHT
	var hr := right * (width * 0.5)
	var p00 := top - hr
	var p10 := top + hr
	var p11 := bot + hr
	var p01 := bot - hr
	var c := Color(1.0, 1.0, 1.0, 1.0)
	_st_tri_uv(st, p00, p10, p11, Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0), c)
	_st_tri_uv(st, p00, p11, p01, Vector2(0.0, 0.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0), c)


# --- Zone Batch Accumulator Helpers -----------------------------------------

static func _new_zone_acc() -> Dictionary:
	var wst := SurfaceTool.new()
	wst.begin(Mesh.PRIMITIVE_TRIANGLES)
	return {
		"box_f": [] as Array[Transform3D], "box_c": [] as Array[Color], "box_u": [] as Array[Color],
		"cyl_f": [] as Array[Transform3D], "cyl_c": [] as Array[Color], "cyl_u": [] as Array[Color],
		"cone_f": [] as Array[Transform3D], "cone_c": [] as Array[Color], "cone_u": [] as Array[Color],
		"steam_f": [] as Array[Transform3D], "steam_c": [] as Array[Color], "steam_u": [] as Array[Color],
		"spark_f": [] as Array[Transform3D], "spark_c": [] as Array[Color], "spark_u": [] as Array[Color],
		"shaft_f": [] as Array[Transform3D], "shaft_c": [] as Array[Color], "shaft_u": [] as Array[Color],
		"water_st": wst,
	}


static func _add_box(
	acc: Dictionary,
	pos: Vector3,
	size: Vector3,
	rot_euler: Vector3,
	col: Color,
	mat_type: float,
	em_mode: float,
	stress: float = 0.05,
	seed_val: float = -1.0
) -> void:
	var basis := Basis.from_euler(rot_euler).scaled(size)
	var sv := seed_val if seed_val >= 0.0 else fposmod(pos.x * 0.073 + pos.z * 0.119 + pos.y * 0.041, 1.0)
	acc.box_f.append(Transform3D(basis, pos))
	acc.box_c.append(col)
	acc.box_u.append(Color(mat_type, em_mode, stress, sv))


static func _add_cyl(
	acc: Dictionary,
	pos: Vector3,
	radius: float,
	height: float,
	rot_euler: Vector3,
	col: Color,
	mat_type: float,
	em_mode: float,
	stress: float = 0.05,
	seed_val: float = -1.0
) -> void:
	var basis := Basis.from_euler(rot_euler).scaled(Vector3(radius, height, radius))
	var sv := seed_val if seed_val >= 0.0 else fposmod(pos.x * 0.091 + pos.z * 0.067 + pos.y * 0.053, 1.0)
	acc.cyl_f.append(Transform3D(basis, pos))
	acc.cyl_c.append(col)
	acc.cyl_u.append(Color(mat_type, em_mode, stress, sv))


static func _add_cone(
	acc: Dictionary,
	pos: Vector3,
	radius: float,
	height: float,
	rot_euler: Vector3,
	col: Color,
	mat_type: float,
	em_mode: float,
	stress: float = 0.05
) -> void:
	var basis := Basis.from_euler(rot_euler).scaled(Vector3(radius, height, radius))
	var sv := fposmod(pos.x * 0.059 + pos.z * 0.083, 1.0)
	acc.cone_f.append(Transform3D(basis, pos))
	acc.cone_c.append(col)
	acc.cone_u.append(Color(mat_type, em_mode, stress, sv))


static func _commit_zone_batches(
	container: Node3D,
	zname: String,
	acc: Dictionary,
	inst_mat: ShaderMaterial,
	water_mat: ShaderMaterial,
	shaft_mat: ShaderMaterial,
	steam_mat: ShaderMaterial,
	spark_mat: ShaderMaterial
) -> void:
	if not acc.box_f.is_empty():
		_spawn_multimesh(container, "arch_boxes_" + zname, _unit_box, inst_mat, acc.box_f, acc.box_c, acc.box_u, zname == "island", Vector3(0.25, 0.25, 0.25))
	if not acc.cyl_f.is_empty():
		_spawn_multimesh(container, "arch_cyls_" + zname, _unit_cyl, inst_mat, acc.cyl_f, acc.cyl_c, acc.cyl_u, zname == "island", Vector3(0.25, 0.25, 0.25))
	if not acc.cone_f.is_empty():
		_spawn_multimesh(container, "arch_cones_" + zname, _unit_cone, inst_mat, acc.cone_f, acc.cone_c, acc.cone_u, false, Vector3(0.25, 0.25, 0.25))
	if not acc.shaft_f.is_empty():
		_spawn_multimesh(container, "teal_light_shafts_" + zname, _shaft_cone, shaft_mat, acc.shaft_f, acc.shaft_c, acc.shaft_u, false, Vector3(0.4, 0.4, 0.4))
	if not acc.steam_f.is_empty():
		_spawn_multimesh(container, "steam_plumes_" + zname, _unit_quad, steam_mat, acc.steam_f, acc.steam_c, acc.steam_u, false, Vector3(2.8, 7.5, 2.8))
	if not acc.spark_f.is_empty():
		_spawn_multimesh(container, "industrial_sparks_" + zname, _unit_quad, spark_mat, acc.spark_f, acc.spark_c, acc.spark_u, false, Vector3(2.2, 10.5, 2.2))

	var wst: SurfaceTool = acc.water_st
	wst.generate_normals()
	var wmesh := wst.commit()
	if wmesh != null and wmesh.get_surface_count() > 0:
		var wnode := MeshInstance3D.new()
		wnode.name = "aqueduct_waters_" + zname
		wnode.mesh = wmesh
		wnode.material_override = water_mat
		wnode.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		container.add_child(wnode)


# --- SurfaceTool Primitive Helpers ------------------------------------------

static func _st_box(st: SurfaceTool, center: Vector3, size: Vector3, rot_euler: Vector3, col: Color, mat_type: float, em_mode: float) -> void:
	var b := Basis.from_euler(rot_euler)
	var h := size * 0.5
	var c := [
		center + b * Vector3(-h.x, -h.y, -h.z),
		center + b * Vector3(h.x, -h.y, -h.z),
		center + b * Vector3(h.x, h.y, -h.z),
		center + b * Vector3(-h.x, h.y, -h.z),
		center + b * Vector3(-h.x, -h.y, h.z),
		center + b * Vector3(h.x, -h.y, h.z),
		center + b * Vector3(h.x, h.y, h.z),
		center + b * Vector3(-h.x, h.y, h.z),
	]
	var faces := [
		[4, 5, 6, 7],
		[1, 0, 3, 2],
		[5, 1, 2, 6],
		[0, 4, 7, 3],
		[7, 6, 2, 3],
		[0, 1, 5, 4],
	]
	var uv2 := Vector2(mat_type, em_mode)
	for f in faces:
		_st_tri_mat(st, c[f[0]], c[f[1]], c[f[2]], col, uv2)
		_st_tri_mat(st, c[f[0]], c[f[2]], c[f[3]], col, uv2)


static func _st_cyl(
	st: SurfaceTool,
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


static func _st_tri_mat(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, col: Color, uv2: Vector2) -> void:
	for p: Vector3 in [a, b, c]:
		st.set_color(col)
		st.set_uv2(uv2)
		st.add_vertex(p)


static func _st_tri_uv(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, uva: Vector2, uvb: Vector2, uvc: Vector2, col: Color) -> void:
	st.set_color(col)
	st.set_uv(uva)
	st.add_vertex(a)
	st.set_color(col)
	st.set_uv(uvb)
	st.add_vertex(b)
	st.set_color(col)
	st.set_uv(uvc)
	st.add_vertex(c)


# --- Cached Procedural Meshes & MultiMesh Utility ---------------------------

static func _ensure_cached_assets() -> void:
	if _unit_box == null:
		_unit_box = BoxMesh.new()
		_unit_box.size = Vector3.ONE
	if _unit_cyl == null:
		_unit_cyl = CylinderMesh.new()
		_unit_cyl.top_radius = 1.0
		_unit_cyl.bottom_radius = 1.0
		_unit_cyl.height = 1.0
		_unit_cyl.radial_segments = 12
	if _unit_cone == null:
		_unit_cone = CylinderMesh.new()
		_unit_cone.top_radius = 0.08
		_unit_cone.bottom_radius = 1.0
		_unit_cone.height = 1.0
		_unit_cone.radial_segments = 10
	if _unit_quad == null:
		_unit_quad = QuadMesh.new()
		_unit_quad.size = Vector2.ONE
	if _shaft_cone == null:
		_shaft_cone = CylinderMesh.new()
		_shaft_cone.top_radius = 0.36
		_shaft_cone.bottom_radius = 1.0
		_shaft_cone.height = 1.0
		_shaft_cone.radial_segments = 14
		_shaft_cone.cap_top = false
		_shaft_cone.cap_bottom = false
	if _capsule_mesh == null:
		_capsule_mesh = _make_capsule_mesh()
	if _water_shader == null:
		_water_shader = Shader.new()
		_water_shader.code = AQUEDUCT_WATER_SHADER_CODE
	if _shaft_shader == null:
		_shaft_shader = Shader.new()
		_shaft_shader.code = LIGHT_SHAFT_SHADER_CODE
	if _steam_shader == null:
		_steam_shader = Shader.new()
		_steam_shader.code = STEAM_PLUME_SHADER_CODE
	if _spark_shader == null:
		_spark_shader = Shader.new()
		_spark_shader.code = SPARK_SHADER_CODE


static func _make_capsule_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rot := Vector3(PI * 0.5, 0.0, 0.0)
	_st_cyl(st, Vector3(0.0, 0.0, 0.0), 0.34, 0.34, 1.5, 10, rot, Color("ffd990"), MAT_BRASS, EM_BEACON)
	_st_cyl(st, Vector3(0.0, 0.0, -0.95), 0.34, 0.10, 0.45, 10, rot, Color.WHITE, MAT_BRASS, EM_BEACON)
	_st_cyl(st, Vector3(0.0, 0.0, 0.95), 0.12, 0.34, 0.45, 10, rot, Color("ffe0a0"), MAT_BRASS, EM_BEACON)
	for sz in [-0.52, 0.52]:
		_st_cyl(st, Vector3(0.0, 0.0, sz), 0.40, 0.40, 0.16, 10, rot, Color("7e949c"), MAT_IRON, EM_NONE)
	st.generate_normals()
	return st.commit()


static func _spawn_multimesh(
	parent: Node3D,
	node_name: String,
	mesh: Mesh,
	mat: Material,
	frames: Array[Transform3D],
	colors: Array[Color],
	customs: Array[Color],
	cast_shadows: bool,
	aabb_pad: Vector3 = Vector3(0.25, 0.25, 0.25)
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


static func _eval_quad(p0: Vector3, p1: Vector3, p2: Vector3, t: float) -> Vector3:
	var omt := 1.0 - t
	return p0 * (omt * omt) + p1 * (2.0 * omt * t) + p2 * (t * t)


static func _eval_quad_tan(p0: Vector3, p1: Vector3, p2: Vector3, t: float) -> Vector3:
	return (p1 - p0) * (2.0 * (1.0 - t)) + (p2 - p1) * (2.0 * t)


static func _smoothstep(edge0: float, edge1: float, x: float) -> float:
	var t := clampf((x - edge0) / maxf(edge1 - edge0, 0.00001), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


static func _resolve_runtime(game) -> Dictionary:
	if game != null:
		if game is Node3D and is_instance_valid(game) and game.has_meta(META):
			return game.get_meta(META)
		if game is Object:
			var lr = game.get("level_root")
			if lr is Node3D and is_instance_valid(lr) and lr.has_meta(META):
				return lr.get_meta(META)
	if not _last_runtime.is_empty():
		var c = _last_runtime.get("container")
		if c is Node3D and is_instance_valid(c):
			return _last_runtime
	return {}
