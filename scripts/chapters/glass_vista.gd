extends RefCounted

## Chapter IX, The Glass Parish (ch9_glass): Spectacular cyberpunk midnight city skyline
## blending monumental Neo-Gothic / Art Nouveau tower blocks, bright magenta & cyan neon
## vertical signage with original animated sigils, suspended multi-car rail trains,
## multi-altitude flying traffic streams, overhead catwalks & sagging power cables,
## believable moving street rain, neon-lit rising steam plumes, and a colossal
## volumetric Holographic Civic Saint & Great Key centerpiece framing the northern vista.
##
## Hero Composition (viewed North along x = 0 from z = 40):
##   - Foreground / Overhead: Slanted neon-catching street rain, sagging cable catenaries,
##     high Art Nouveau Gothic catwalk skybridges (y >= 33) and an overhead cross-plaza
##     elevated rail viaduct (z = -50, y = 23.2) carrying an articulated cyberpunk train.
##   - North Gateway (z = -62..-70): Express canyon rail viaduct beneath twin Art Nouveau
##     projector pylons projecting the 43m-tall Holographic Civic Saint & Great Key of the
##     Glass Parish, flanked by stepped Gothic gate skyscrapers dripping with vertical neon.
##   - North Hero Centerpiece (z = -84..-100): The Glass Basilica — monumental stepped
##     Neo-Gothic cathedral skyscraper with flying buttresses, illuminated 20m Rose Window,
##     twin belfry spires & needle telemetry crown, backed by a concave midnight amphitheater
##     skyline safely within the 180m camera far plane.
##   - 360-Degree Canyon Enclosure: Dense East, West, and South Art Nouveau / Gothic tower
##     walls, under-city abyss decks, side canyon rails, sweeping searchlights & rising steam.
##
## Contract:
##   - Strictly non-colliding scenery: zero colliders, zero Light3D, zero WorldEnvironment edits.
##   - Zero gameplay or save-state writes.
##   - Playable open plaza: x[-60..60], z[-58..48], floor y = 0.
##     All bulky architecture stays strictly outside x[-61.8..61.8], z[-59.8..49.8].
##     Overhead spans crossing the plaza stay strictly above y = 22.5.
##   - Public API:
##       static func build(game, root: Node3D, st: Dictionary) -> void
##       static func step(game, st: Dictionary, delta: float, phase: String = "live") -> void
##     Phases: "live", "blackout" (temporary rolling grid outages), "free" (finale).

const VISTA_SHADER := preload("res://shaders/glass_vista.gdshader")
const NEON_SHADER := preload("res://shaders/glass_vista_neon.gdshader")
const HOLO_SHADER := preload("res://shaders/glass_vista_holo.gdshader")
const META := "glass_vista"

# Playable plaza & strict exterior architectural clearance bounds.
const PLAY_MIN_X := -60.0
const PLAY_MAX_X := 60.0
const PLAY_MIN_Z := -58.0
const PLAY_MAX_Z := 48.0
const SAFE_MIN_X := -61.8
const SAFE_MAX_X := 61.8
const SAFE_MIN_Z := -59.8
const SAFE_MAX_Z := 49.8
const OVERHEAD_MIN_Y := 22.5

# Material archetypes encoded in UV2.x / INSTANCE_CUSTOM.x for glass_vista.gdshader
const MAT_SLATE := 0.00
const MAT_IRON := 0.25
const MAT_GLASS := 0.50
const MAT_BRASS := 0.75
const MAT_CABLE := 1.00

# Emissive modes encoded in UV2.y / INSTANCE_CUSTOM.y for glass_vista.gdshader
const EM_NONE := 0.00
const EM_WINDOWS := 0.22
const EM_CYAN := 0.45
const EM_MAGENTA := 0.65
const EM_AMBER := 0.85
const EM_HEADLIGHT := 0.98

# Hero focal anchors (all strictly outside playable rect and well inside camera far 180m from z=40).
const HOLO_POS := Vector3(0.0, 52.0, -68.5)
const BASILICA_POS := Vector3(0.0, 0.0, -90.0)


# --- Specialized Inline FX Shaders (Cached Statically) ----------------------

const RAIN_STREAK_SHADER_CODE := """shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform float u_time = 0.0;
uniform float u_blackout = 0.0;
uniform float u_free = 0.0;
uniform vec2 u_wind_dir = vec2(0.42, 0.91);

varying float v_alpha;
varying float v_tint_pick;

void vertex() {
	vec3 seed3 = INSTANCE_CUSTOM.xyz;
	float sp = INSTANCE_CUSTOM.w;

	vec2 wdir = normalize(u_wind_dir);
	float fall_spd = (18.5 + sp * 7.0) * mix(1.0, 0.82, u_free);
	float slant_spd = (2.6 + sp * 1.9) * mix(1.0, 0.65, u_free);
	vec3 vel = vec3(wdir.x * slant_spd, -fall_spd, wdir.y * slant_spd);

	vec3 box = vec3(54.0, 28.0, 54.0);
	vec3 moved = seed3 * box + vel * u_time;

	// Wrap horizontally around camera; stay strictly above plaza floor y = 0.22.
	vec2 rel_xz = mod(moved.xz - CAMERA_POSITION_WORLD.xz, box.xz) - box.xz * 0.5;
	float rel_y = mod(moved.y, box.y) + 0.22;
	vec3 center = vec3(CAMERA_POSITION_WORLD.x + rel_xz.x, rel_y, CAMERA_POSITION_WORLD.z + rel_xz.y);

	float cam_dist = length(center - CAMERA_POSITION_WORLD);
	// Strictly non-obstructing: invisible within 2.5m of camera lens.
	float near_fade = smoothstep(2.5, 5.6, cam_dist);
	float far_fade = 1.0 - smoothstep(18.0, 26.5, cam_dist);
	float ground_fade = smoothstep(0.22, 1.05, center.y);

	vec3 cam_fwd = normalize(-INV_VIEW_MATRIX[2].xyz);
	vec3 dir_proj = vel - cam_fwd * dot(vel, cam_fwd);
	float dlen = length(dir_proj);
	vec3 along = dlen > 0.001 ? (dir_proj / dlen) : vec3(0.0, -1.0, 0.0);
	vec3 across = normalize(cross(cam_fwd, along));

	float streak_len = 0.85 + sp * 0.58;
	float streak_w = 0.014 + sp * 0.009;
	vec3 world_pos = center + across * (VERTEX.x * streak_w) + along * (VERTEX.y * streak_len);

	v_tint_pick = fract(seed3.x * 7.3 + seed3.z * 11.1 + center.x * 0.015);
	float vis_scale = mix(0.22, 0.13, u_blackout) + u_free * 0.08;
	v_alpha = near_fade * far_fade * ground_fade * vis_scale;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world_pos, 1.0);
}

void fragment() {
	if (v_alpha < 0.004) {
		discard;
	}
	float core_x = 1.0 - smoothstep(0.0, 0.5, abs(UV.x - 0.5));
	float taper_y = smoothstep(0.0, 0.22, UV.y) * (1.0 - smoothstep(0.58, 1.0, UV.y));

	vec3 c_cold = vec3(0.38, 0.54, 0.72);
	vec3 c_cyan = vec3(0.24, 0.92, 1.00);
	vec3 c_mag = vec3(1.00, 0.28, 0.72);
	vec3 c_gold = vec3(1.00, 0.86, 0.56);

	vec3 neon_catch = mix(c_cyan, c_mag, step(0.52, v_tint_pick));
	neon_catch = mix(neon_catch, c_gold, u_free * 0.35 * step(0.70, v_tint_pick));
	vec3 rain_col = mix(c_cold, neon_catch, mix(0.62, 0.18, u_blackout));

	ALBEDO = rain_col;
	ALPHA = clamp(core_x * taper_y * v_alpha, 0.0, 0.42);
}
"""

const RAIN_CURTAIN_SHADER_CODE := """shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform float u_time = 0.0;
uniform float u_blackout = 0.0;
uniform float u_free = 0.0;

float hash21(vec2 p) {
	p = fract(p * vec2(127.13, 311.71));
	p += dot(p, p + 41.37);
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

void fragment() {
	float seed = COLOR.r;
	float pal = COLOR.g;
	vec2 uv = vec2(UV.x * 16.0 + UV.y * 1.4 + seed * 7.0, UV.y * 5.0 - u_time * 3.6);
	float streaks = noise2(uv) * 0.65 + noise2(uv * vec2(2.6, 1.4) + vec2(3.1, -u_time * 2.4)) * 0.35;
	float rain = pow(smoothstep(0.32, 0.86, streaks), 1.6);

	float edge = smoothstep(0.0, 0.18, UV.x) * (1.0 - smoothstep(0.82, 1.0, UV.x))
		* smoothstep(0.0, 0.16, UV.y) * (1.0 - smoothstep(0.78, 1.0, UV.y));

	vec3 c_cyan = vec3(0.10, 0.56, 0.72);
	vec3 c_mag = vec3(0.68, 0.14, 0.48);
	vec3 c_col = mix(c_cyan, c_mag, pal);
	c_col = mix(c_col, vec3(0.16, 0.22, 0.34), u_blackout * 0.78);
	c_col = mix(c_col, mix(c_cyan, vec3(0.85, 0.74, 0.45), 0.35), u_free * 0.45);

	ALBEDO = c_col;
	ALPHA = clamp(rain * edge * mix(0.16, 0.07, u_blackout), 0.0, 0.24);
}
"""

const STEAM_SHADER_CODE := """shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

uniform float u_time = 0.0;
uniform float u_blackout = 0.0;
uniform float u_free = 0.0;
uniform vec2 u_wind_dir = vec2(0.42, 0.91);

varying float v_alpha;
varying float v_age;
varying float v_seed;
varying float v_tint;

void vertex() {
	float phase = INSTANCE_CUSTOM.x;
	float speed = INSTANCE_CUSTOM.y;
	float base_size = INSTANCE_CUSTOM.z;
	float tint_id = INSTANCE_CUSTOM.w;

	float age = fract(phase + u_time * speed);
	v_age = age;
	v_seed = phase * 23.7;
	v_tint = tint_id;

	vec3 origin = MODEL_MATRIX[3].xyz;
	vec2 wdir = normalize(u_wind_dir);
	float rise = age * (8.5 + base_size * 1.15);
	float drift = age * age * 2.8;
	float sway = sin(u_time * 1.1 + phase * 17.0 + age * 4.2) * (0.45 + 1.0 * age);
	vec3 center = origin + vec3(wdir.x * drift + sway, rise, wdir.y * drift - sway * 0.65);

	float sz = base_size * mix(0.42, 1.85, age);
	float env = smoothstep(0.0, 0.16, age) * (1.0 - smoothstep(0.55, 1.0, age));
	v_alpha = env * 0.26;

	vec3 cam_right = normalize(INV_VIEW_MATRIX[0].xyz);
	vec3 cam_up = normalize(INV_VIEW_MATRIX[1].xyz);
	float spin = phase * 6.283 + age * 0.95;
	float cs = cos(spin);
	float sn = sin(spin);
	vec2 rv = vec2(VERTEX.x * cs - VERTEX.y * sn, VERTEX.x * sn + VERTEX.y * cs);
	vec3 world_pos = center + (cam_right * rv.x + cam_up * rv.y) * sz;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world_pos, 1.0);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r2 = dot(p, p);
	if (r2 > 1.0 || v_alpha < 0.004) {
		discard;
	}
	float billow = 0.76 + 0.24 * sin(p.x * 4.2 + v_seed) * cos(p.y * 3.8 - v_seed * 0.7);
	float soft = exp(-r2 * 2.6) * (1.0 - smoothstep(0.46, 1.0, r2)) * billow;

	// Catch neon magenta, hyper-cyan, or warm street-grate amber underlighting!
	vec3 c_cyan = vec3(0.14, 0.68, 0.84);
	vec3 c_mag = vec3(0.84, 0.18, 0.56);
	vec3 c_amb = vec3(0.76, 0.48, 0.22);
	vec3 neon_lit = mix(c_cyan, c_mag, step(0.35, v_tint));
	neon_lit = mix(neon_lit, c_amb, step(0.72, v_tint));

	vec3 cold_mist = vec3(0.14, 0.17, 0.24);
	vec3 col = mix(neon_lit, cold_mist, v_age * 0.55);
	col = mix(col, cold_mist * 0.75, u_blackout * 0.80);
	col = mix(col, mix(neon_lit, vec3(0.65, 0.88, 0.96), 0.35), u_free * 0.40);

	ALBEDO = col;
	ALPHA = clamp(soft * v_alpha, 0.0, 0.42);
}
"""

const BEAM_SHADER_CODE := """shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform float u_time = 0.0;
uniform float u_blackout = 0.0;
uniform float u_blackout_surge = 0.0;
uniform float u_free = 0.0;

void fragment() {
	// COLOR.rgb = beam color tint; COLOR.a = mode (<0.5 hologram emitter beam, >=0.5 sky searchlight)
	float is_search = step(0.5, COLOR.a);
	float edge = pow(smoothstep(0.04, 0.82, abs(dot(normalize(NORMAL), normalize(VIEW)))), 1.45);
	float along = smoothstep(0.0, 0.12, UV.y) * (1.0 - smoothstep(0.28, 1.0, UV.y));

	// Rain dust shimmer streaking downward through volumetric light cone.
	float shimmer = 0.78 + 0.22 * sin(UV.x * 28.0 + u_time * 1.4) * sin(UV.y * 22.0 + u_time * 6.5);
	float sputter = mix(1.0, 0.15 + 0.45 * step(0.2, sin(u_time * 19.0 + UV.x * 7.0)), u_blackout);
	sputter *= (1.0 - u_blackout_surge * 0.75);

	vec3 col = COLOR.rgb;
	col = mix(col, mix(col, vec3(1.00, 0.88, 0.60), 0.35), u_free * 0.55);
	float base_str = mix(0.28, 0.14, is_search) * (1.0 + u_free * 0.35);

	ALBEDO = col * shimmer * sputter * 1.35;
	ALPHA = clamp(edge * along * base_str * sputter, 0.0, 0.42);
}
"""

const TRAFFIC_SHADER_CODE := """shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// GPU-driven multi-altitude flying traffic light ribbons & twin head/tail beams.
// Instance transform encodes the lane directly:
//   origin      = lane center C
//   basis.x     = lane half-vector D (vehicle moves from C - D to C + D)
//   basis.y     = unit up U
//   basis.z     = unit right S
// INSTANCE_CUSTOM:
//   x = phase [0..1]
//   y = lane speed (loops / sec)
//   z = craft length scale [0.7..1.6]
//   w = palette (<0.5 cyan-head/magenta-tail, >=0.5 white-gold-head/crimson-tail)

uniform float u_time = 0.0;
uniform float u_blackout = 0.0;
uniform float u_free = 0.0;

varying float v_u;
varying float v_v;
varying float v_fade;
varying float v_pal;

void vertex() {
	float phase = INSTANCE_CUSTOM.x;
	float spd = INSTANCE_CUSTOM.y;
	float sz = INSTANCE_CUSTOM.z;
	v_pal = INSTANCE_CUSTOM.w;

	vec3 center_lane = MODEL_MATRIX[3].xyz;
	vec3 half_vec = MODEL_MATRIX[0].xyz;
	vec3 up_dir = normalize(MODEL_MATRIX[1].xyz);
	vec3 side_dir = normalize(MODEL_MATRIX[2].xyz);
	vec3 fwd_dir = normalize(half_vec);

	float rate = spd * mix(1.0, 0.52, u_blackout) * mix(1.0, 1.24, u_free);
	float u_pos = fract(phase + u_time * rate) * 2.0 - 1.0;

	// Subtle organic banking/bobbing strictly <= 0.4m vertically.
	float bob = sin(u_time * 2.1 + phase * 31.0) * 0.32;
	vec3 craft_pos = center_lane + half_vec * u_pos + up_dir * bob;

	// Smooth fade at both ends of each sky-lane so traffic never pops in or out.
	float end_fade = smoothstep(-1.0, -0.82, u_pos) * (1.0 - smoothstep(0.82, 1.0, u_pos));
	v_fade = end_fade * mix(1.0, 0.55, u_blackout) * (1.0 + u_free * 0.25);

	// Quad VERTEX.x in [-0.5..0.5] maps along craft travel direction (nose=+0.5, tail=-0.5),
	// VERTEX.y in [-0.5..0.5] maps width/height perpendicular to camera ray for billboard visibility!
	vec3 to_cam = normalize(CAMERA_POSITION_WORLD - craft_pos);
	vec3 raw_side = cross(fwd_dir, to_cam);
	vec3 bill_side = length(raw_side) > 0.001 ? normalize(raw_side) : side_dir;

	float trail_len = 8.2 * sz;
	float ribbon_w = 0.72 * sz;
	vec3 world_pos = craft_pos + fwd_dir * (VERTEX.x * trail_len) + bill_side * (VERTEX.y * ribbon_w);

	v_u = UV.x; // 0 = tail tip, 1 = blazing nose headlight
	v_v = UV.y;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world_pos, 1.0);
}

void fragment() {
	if (v_fade < 0.01) {
		discard;
	}
	float core_v = exp(-pow((v_v - 0.5) * 4.4, 2.0));
	// Twin tail-light / headlight separation across ribbon thickness.
	float twin = exp(-pow((abs(v_v - 0.5) - 0.22) * 11.0, 2.0));

	// Tail streak (v_u: 0.0..0.76) -> Craft cabin glow (0.76..0.90) -> Headlight flare (0.88..1.0).
	float tail_env = smoothstep(0.0, 0.68, v_u) * (1.0 - smoothstep(0.76, 0.90, v_u));
	float head_env = smoothstep(0.80, 0.95, v_u) * (1.0 - smoothstep(0.95, 1.0, v_u));

	vec3 tail_c = mix(vec3(1.00, 0.12, 0.56), vec3(1.00, 0.18, 0.12), step(0.5, v_pal));
	vec3 head_c = mix(vec3(0.28, 0.96, 1.00), vec3(1.00, 0.90, 0.68), step(0.5, v_pal));
	tail_c = mix(tail_c, vec3(1.00, 0.56, 0.84), u_free * 0.25);

	vec3 col = tail_c * tail_env * (core_v * 0.7 + twin * 1.15) * 2.4
		+ head_c * head_env * (core_v * 1.8 + twin * 1.2) * 3.8;
	float a = clamp((tail_env * 0.65 + head_env * 1.15) * (core_v * 0.8 + twin * 0.65) * v_fade, 0.0, 0.95);

	ALBEDO = col;
	ALPHA = a;
}
"""


# --- Static Procedural Asset Cache ------------------------------------------

static var _unit_quad: QuadMesh
static var _sign_mesh: ArrayMesh
static var _beam_cone_mesh: ArrayMesh
static var _rain_shader: Shader
static var _rain_curtain_shader: Shader
static var _steam_shader: Shader
static var _beam_shader: Shader
static var _traffic_shader: Shader
static var _last_runtime: Dictionary = {}


# --- Public API -------------------------------------------------------------

static func build(game, root: Node3D, st: Dictionary) -> void:
	if not is_instance_valid(root):
		return
	_ensure_cached_assets()

	var container := Node3D.new()
	container.name = "glass_vista"
	root.add_child(container)

	var rng := RandomNumberGenerator.new()
	rng.seed = 90927

	var arch_mat := ShaderMaterial.new()
	arch_mat.shader = VISTA_SHADER
	arch_mat.set_shader_parameter("u_use_instance_custom", false)

	var neon_mat := ShaderMaterial.new()
	neon_mat.shader = NEON_SHADER
	neon_mat.set_shader_parameter("u_use_instance_custom", true)

	var holo_mat := ShaderMaterial.new()
	holo_mat.shader = HOLO_SHADER

	var rain_mat := ShaderMaterial.new()
	rain_mat.shader = _rain_shader

	var curtain_mat := ShaderMaterial.new()
	curtain_mat.shader = _rain_curtain_shader

	var steam_mat := ShaderMaterial.new()
	steam_mat.shader = _steam_shader

	var beam_mat := ShaderMaterial.new()
	beam_mat.shader = _beam_shader

	var traffic_mat := ShaderMaterial.new()
	traffic_mat.shader = _traffic_shader

	# Per-sector geometry accumulators keep static AABBs outside playable bounds and crisp for culling.
	var sectors := {
		"north": _new_sector(),
		"south": _new_sector(),
		"west": _new_sector(),
		"east": _new_sector(),
		"overhead": _new_sector(),
	}

	# 1. Under-city abyss wet street canyon skirt (strictly outside playable plaza).
	_build_abyss_decks(sectors, rng)

	# 2. The Glass Basilica — monumental North-Center Neo-Gothic / Art Nouveau cathedral skyscraper.
	_build_glass_basilica(sectors.north, rng)

	# 3. Monumental Art Nouveau / Gothic tower blocks across 360-degree skyline amphitheater.
	_build_north_skyline(sectors.north, rng)
	_build_east_west_canyons(sectors.west, sectors.east, rng)
	_build_south_skyline(sectors.south, rng)

	# 4. Overhead Art Nouveau / Gothic catwalks, elevated rail viaducts & sagging cable catenaries.
	_build_overhead_and_viaducts(sectors, rng)

	# 5. Twin Hologram Emitter Pylons at north gateway + 3D volumetric Giant Civic Saint & Great Key.
	_build_holo_pylons(sectors.north)
	var holo_rig := _build_hologram_monument(container, holo_mat, arch_mat, beam_mat)

	# Commit batched sector architecture & vertical neon signage MultiMeshes.
	for sname: String in sectors.keys():
		_commit_sector(container, sname, sectors[sname], arch_mat, neon_mat)

	# 6. Four animated articulated cyberpunk rail trains on elevated & canyon viaducts.
	var trains := _build_rail_trains(container, arch_mat)

	# 7. Multi-altitude GPU-driven flying traffic streams (180+ vehicles + light ribbons).
	_build_sky_traffic(container, traffic_mat, rng)

	# 8. Sweeping midnight skyline searchlights.
	var searchlights := _build_searchlights(container, beam_mat)

	# 9. Moving street rain streaks, distant canyon rain curtains & neon-lit rising steam plumes.
	_build_rain_and_steam(container, rain_mat, curtain_mat, steam_mat, rng)

	var raw_init := str(st.get("phase", st.get("glass_phase", "")))
	if raw_init.strip_edges().is_empty():
		if bool(st.get("crown_done", false)):
			raw_init = "free"
		elif float(st.get("blackout", 0.0)) > 0.0:
			raw_init = "blackout"
		else:
			raw_init = "live"
	var init_phase := _normalize_phase(raw_init)
	var init_black := 1.0 if init_phase == "blackout" else 0.0
	var init_free := 1.0 if init_phase == "free" else 0.0

	var runtime := {
		"container": container,
		"arch_mat": arch_mat,
		"neon_mat": neon_mat,
		"holo_mat": holo_mat,
		"rain_mat": rain_mat,
		"curtain_mat": curtain_mat,
		"steam_mat": steam_mat,
		"beam_mat": beam_mat,
		"traffic_mat": traffic_mat,
		"holo_rig": holo_rig,
		"trains": trains,
		"searchlights": searchlights,
		"time": 0.0,
		"blackout": init_black,
		"blackout_surge": 0.0,
		"surge_cd": 1.6,
		"free": init_free,
		"free_wave": init_free,
		"prev_phase": init_phase,
	}

	root.set_meta(META, runtime)
	if game != null and game is Object:
		var lr = game.get("level_root")
		if lr is Node3D and is_instance_valid(lr) and lr != root:
			lr.set_meta(META, runtime)
	_last_runtime = runtime

	_apply_runtime(runtime, 0.0)


static func step(game, st: Dictionary, delta: float, phase: String = "live") -> void:
	var runtime := _resolve_runtime(game)
	if runtime.is_empty():
		return
	var container: Node3D = runtime.get("container")
	if not is_instance_valid(container):
		return

	var dt := clampf(delta, 0.0, 0.1)
	var raw_phase := phase if not phase.strip_edges().is_empty() else str(st.get("phase", "live"))
	var norm_phase := _normalize_phase(raw_phase)

	var target_black := 1.0 if norm_phase == "blackout" else 0.0
	var target_free := 1.0 if norm_phase == "free" else 0.0

	var prev_phase: String = str(runtime.prev_phase)
	if norm_phase != prev_phase:
		if norm_phase == "blackout":
			runtime.blackout_surge = 1.0
			runtime.surge_cd = 1.8
		elif norm_phase == "free":
			runtime.free_wave = 0.0
			runtime.blackout_surge = 0.0
		runtime.prev_phase = norm_phase

	runtime.time = float(runtime.time) + dt
	var b_rate := 1.45 if target_black > float(runtime.blackout) else 0.95
	var f_rate := 0.72 if target_free > float(runtime.free) else 0.85
	runtime.blackout = move_toward(float(runtime.blackout), target_black, dt * b_rate)
	runtime.free = move_toward(float(runtime.free), target_free, dt * f_rate)

	if target_free > 0.5:
		runtime.free_wave = minf(1.0, float(runtime.free_wave) + dt * 0.42)
	else:
		runtime.free_wave = move_toward(float(runtime.free_wave), 0.0, dt * 0.75)

	# Intermittent temporary grid-outage surges during blackout phase.
	runtime.blackout_surge = maxf(0.0, float(runtime.blackout_surge) - dt * 1.35)
	if float(runtime.blackout) > 0.35:
		runtime.surge_cd = float(runtime.surge_cd) - dt
		if float(runtime.surge_cd) <= 0.0:
			var t: float = float(runtime.time)
			var jitter := 0.5 + 0.5 * sin(t * 13.7 + cos(t * 5.9) * 2.4)
			runtime.blackout_surge = 0.65 + 0.35 * jitter
			runtime.surge_cd = 2.1 + jitter * 2.4

	_apply_runtime(runtime, dt)


static func _apply_runtime(runtime: Dictionary, dt: float) -> void:
	var t: float = float(runtime.time)
	var b: float = _smoothstep(0.0, 1.0, float(runtime.blackout))
	var b_surge: float = clampf(float(runtime.blackout_surge), 0.0, 1.0)
	var f: float = _smoothstep(0.0, 1.0, float(runtime.free))
	var f_wave: float = _smoothstep(0.0, 1.0, float(runtime.free_wave))

	var arch_mat: ShaderMaterial = runtime.arch_mat
	arch_mat.set_shader_parameter("u_time", t)
	arch_mat.set_shader_parameter("u_blackout", b)
	arch_mat.set_shader_parameter("u_blackout_surge", b_surge)
	arch_mat.set_shader_parameter("u_free", f)
	arch_mat.set_shader_parameter("u_free_wave", f_wave)

	var neon_mat: ShaderMaterial = runtime.neon_mat
	neon_mat.set_shader_parameter("u_time", t)
	neon_mat.set_shader_parameter("u_blackout", b)
	neon_mat.set_shader_parameter("u_blackout_surge", b_surge)
	neon_mat.set_shader_parameter("u_free", f)
	neon_mat.set_shader_parameter("u_free_wave", f_wave)

	var holo_mat: ShaderMaterial = runtime.holo_mat
	holo_mat.set_shader_parameter("u_time", t)
	holo_mat.set_shader_parameter("u_blackout", b)
	holo_mat.set_shader_parameter("u_blackout_surge", b_surge)
	holo_mat.set_shader_parameter("u_free", f)

	var rain_mat: ShaderMaterial = runtime.rain_mat
	rain_mat.set_shader_parameter("u_time", t)
	rain_mat.set_shader_parameter("u_blackout", b)
	rain_mat.set_shader_parameter("u_free", f)

	var curtain_mat: ShaderMaterial = runtime.curtain_mat
	curtain_mat.set_shader_parameter("u_time", t)
	curtain_mat.set_shader_parameter("u_blackout", b)
	curtain_mat.set_shader_parameter("u_free", f)

	var steam_mat: ShaderMaterial = runtime.steam_mat
	steam_mat.set_shader_parameter("u_time", t)
	steam_mat.set_shader_parameter("u_blackout", b)
	steam_mat.set_shader_parameter("u_free", f)

	var beam_mat: ShaderMaterial = runtime.beam_mat
	beam_mat.set_shader_parameter("u_time", t)
	beam_mat.set_shader_parameter("u_blackout", b)
	beam_mat.set_shader_parameter("u_blackout_surge", b_surge)
	beam_mat.set_shader_parameter("u_free", f)

	var traffic_mat: ShaderMaterial = runtime.traffic_mat
	traffic_mat.set_shader_parameter("u_time", t)
	traffic_mat.set_shader_parameter("u_blackout", b)
	traffic_mat.set_shader_parameter("u_free", f)

	# Animate 3D Hologram Monument astrolabe rings & subtle buoyant elevation.
	var holo_rig: Dictionary = runtime.holo_rig
	var rig_node: Node3D = holo_rig.get("rig")
	if is_instance_valid(rig_node):
		var lift := f * 2.2 + sin(t * 1.15) * 0.45
		rig_node.position = HOLO_POS + Vector3(0.0, lift, 0.0)
		var ring_a: Node3D = holo_rig.get("ring_a")
		var ring_b: Node3D = holo_rig.get("ring_b")
		var spin_mul := lerpf(1.0, 0.25, b) * lerpf(1.0, 1.45, f)
		if is_instance_valid(ring_a):
			ring_a.rotation.z += dt * 0.34 * spin_mul
			ring_a.rotation.y = sin(t * 0.45) * 0.22
		if is_instance_valid(ring_b):
			ring_b.rotation.z -= dt * 0.52 * spin_mul
			ring_b.rotation.x = 0.28 + cos(t * 0.38) * 0.14

	# Animate 4 articulated cyberpunk rail trains along their elevated & canyon viaducts.
	var train_speed_mul := lerpf(1.0, 0.28, b) * lerpf(1.0, 1.25, f)
	var trains: Array = runtime.trains
	for tr: Dictionary in trains:
		var node: Node3D = tr.node
		if not is_instance_valid(node):
			continue
		var prog: float = float(tr.progress) + dt * float(tr.speed) * train_speed_mul
		prog = fposmod(prog, 1.0)
		tr.progress = prog
		var p0: Vector3 = tr.start
		var p1: Vector3 = tr.end
		node.position = p0.lerp(p1, prog)

	# Sweep midnight searchlights slowly across the rainy clouds.
	var lights: Array = runtime.searchlights
	for sl: Dictionary in lights:
		var pivot: Node3D = sl.pivot
		if not is_instance_valid(pivot):
			continue
		var spd: float = float(sl.speed) * lerpf(1.0, 0.30, b)
		var ph: float = float(sl.phase)
		pivot.rotation.z = float(sl.base_tilt) + sin(t * spd + ph) * float(sl.sweep_z)
		pivot.rotation.x = float(sl.base_pitch) + cos(t * spd * 0.73 + ph * 1.4) * float(sl.sweep_x)


# --- Sector Accumulator & Static Cache --------------------------------------

static func _new_sector() -> Dictionary:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return {
		"st": st,
		"has_geo": false,
		"sign_frames": [] as Array[Transform3D],
		"sign_colors": [] as Array[Color],
		"sign_customs": [] as Array[Color],
	}


static func _commit_sector(
	parent: Node3D,
	sname: String,
	sec: Dictionary,
	arch_mat: Material,
	neon_mat: Material
) -> void:
	if bool(sec.has_geo):
		var st: SurfaceTool = sec.st
		st.generate_normals()
		var mesh := st.commit()
		var mi := MeshInstance3D.new()
		mi.name = "sector_%s_arch" % sname
		mi.mesh = mesh
		mi.material_override = arch_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(mi)

	var frames: Array[Transform3D] = sec.sign_frames
	if not frames.is_empty():
		_spawn_multimesh(
			parent,
			"sector_%s_neon_signs" % sname,
			_sign_mesh,
			neon_mat,
			frames,
			sec.sign_colors,
			sec.sign_customs,
			false,
			Vector3(0.4, 0.4, 0.4)
		)


static func _ensure_cached_assets() -> void:
	if _unit_quad == null:
		_unit_quad = QuadMesh.new()
		_unit_quad.size = Vector2(1.0, 1.0)
	if _sign_mesh == null:
		_sign_mesh = _build_sign_panel_mesh()
	if _beam_cone_mesh == null:
		_beam_cone_mesh = _build_beam_cone_mesh(16)
	if _rain_shader == null:
		_rain_shader = Shader.new()
		_rain_shader.code = RAIN_STREAK_SHADER_CODE
	if _rain_curtain_shader == null:
		_rain_curtain_shader = Shader.new()
		_rain_curtain_shader.code = RAIN_CURTAIN_SHADER_CODE
	if _steam_shader == null:
		_steam_shader = Shader.new()
		_steam_shader.code = STEAM_SHADER_CODE
	if _beam_shader == null:
		_beam_shader = Shader.new()
		_beam_shader.code = BEAM_SHADER_CODE
	if _traffic_shader == null:
		_traffic_shader = Shader.new()
		_traffic_shader.code = TRAFFIC_SHADER_CODE


static func _build_sign_panel_mesh() -> ArrayMesh:
	# Unit-scaled double-sided vertical sign box (width 1.0, height 1.0, depth 0.16)
	# with clean 0..1 UVs on both front (+Z) and back (-Z) faces so blade signs read from both sides!
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hw := 0.5
	var hh := 0.5
	var hd := 0.08
	var white := Color(1, 1, 1, 1)
	# Front face (+Z)
	_st_quad_uv(st, Vector3(-hw, -hh, hd), Vector3(hw, -hh, hd), Vector3(hw, hh, hd), Vector3(-hw, hh, hd), white)
	# Back face (-Z)
	_st_quad_uv(st, Vector3(hw, -hh, -hd), Vector3(-hw, -hh, -hd), Vector3(-hw, hh, -hd), Vector3(hw, hh, -hd), white)
	# Side trims (thin dark edges)
	var rim := Color(0.18, 0.22, 0.30, 1.0)
	_st_quad_uv(st, Vector3(hw, -hh, hd), Vector3(hw, -hh, -hd), Vector3(hw, hh, -hd), Vector3(hw, hh, hd), rim)
	_st_quad_uv(st, Vector3(-hw, -hh, -hd), Vector3(-hw, -hh, hd), Vector3(-hw, hh, hd), Vector3(-hw, hh, -hd), rim)
	_st_quad_uv(st, Vector3(-hw, hh, hd), Vector3(hw, hh, hd), Vector3(hw, hh, -hd), Vector3(-hw, hh, -hd), rim)
	_st_quad_uv(st, Vector3(-hw, -hh, -hd), Vector3(hw, -hh, -hd), Vector3(hw, -hh, hd), Vector3(-hw, -hh, hd), rim)
	st.generate_normals()
	return st.commit()


static func _build_beam_cone_mesh(segs: int) -> ArrayMesh:
	# Open tapered volumetric light cone from y = 0 (radius 0.14) to y = 1 (radius 1.0).
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r0 := 0.14
	var r1 := 1.0
	var white := Color(1, 1, 1, 1)
	for i in segs:
		var u0 := float(i) / float(segs)
		var u1 := float(i + 1) / float(segs)
		var a0 := TAU * u0
		var a1 := TAU * u1
		var p00 := Vector3(cos(a0) * r0, 0.0, sin(a0) * r0)
		var p10 := Vector3(cos(a1) * r0, 0.0, sin(a1) * r0)
		var p11 := Vector3(cos(a1) * r1, 1.0, sin(a1) * r1)
		var p01 := Vector3(cos(a0) * r1, 1.0, sin(a0) * r1)
		_st_tri_uv_col(st, p00, p01, p11, Vector2(u0, 0.0), Vector2(u0, 1.0), Vector2(u1, 1.0), white)
		_st_tri_uv_col(st, p00, p11, p10, Vector2(u0, 0.0), Vector2(u1, 1.0), Vector2(u1, 0.0), white)
	st.generate_normals()
	return st.commit()


# --- 1. Under-City Abyss Street Decks ---------------------------------------

static func _build_abyss_decks(sectors: Dictionary, _rng: RandomNumberGenerator) -> void:
	# Deep midnight street canyon floors & glowing road-median light channels strictly outside plaza.
	var dark_deck := Color(0.55, 0.60, 0.72, 0.25)
	var curb_col := Color(0.75, 0.80, 0.90, 0.35)

	# North canyon street chasm (z = -62..-126, y = -12)
	_sec_box(sectors.north, Vector3(0.0, -13.0, -94.0), Vector3(220.0, 2.0, 64.0), Vector3.ZERO, dark_deck, MAT_SLATE, EM_NONE)
	# Plaza perimeter parapet coping wall skirts plunging into the abyss (strictly outside SAFE bounds).
	_sec_box(sectors.north, Vector3(0.0, -6.2, -61.8), Vector3(128.0, 12.0, 1.8), Vector3.ZERO, curb_col, MAT_SLATE, EM_NONE)
	_sec_box(sectors.north, Vector3(0.0, -0.4, -61.0), Vector3(126.0, 0.35, 0.45), Vector3.ZERO, Color(1, 1, 1, 0.2), MAT_IRON, EM_CYAN)
	# Glowing under-city highway light strips along the north abyss.
	for zi: float in [-70.0, -78.0, -104.0]:
		_sec_box(sectors.north, Vector3(0.0, -11.7, zi), Vector3(165.0, 0.28, 0.65), Vector3.ZERO, Color(1, 1, 1, 0.3), MAT_GLASS, EM_CYAN if zi > -75.0 else EM_MAGENTA)

	# South canyon skirt (z = +51..+106)
	_sec_box(sectors.south, Vector3(0.0, -13.0, 78.0), Vector3(220.0, 2.0, 54.0), Vector3.ZERO, dark_deck, MAT_SLATE, EM_NONE)
	_sec_box(sectors.south, Vector3(0.0, -6.2, 51.4), Vector3(128.0, 12.0, 1.8), Vector3.ZERO, curb_col, MAT_SLATE, EM_NONE)
	_sec_box(sectors.south, Vector3(0.0, -0.4, 50.6), Vector3(126.0, 0.35, 0.45), Vector3.ZERO, Color(1, 1, 1, 0.4), MAT_IRON, EM_MAGENTA)

	# West & East canyon street chasms (x = -63..-122 and +63..+122)
	_sec_box(sectors.west, Vector3(-92.0, -13.0, -5.0), Vector3(58.0, 2.0, 134.0), Vector3.ZERO, dark_deck, MAT_SLATE, EM_NONE)
	_sec_box(sectors.west, Vector3(-63.2, -6.2, -5.0), Vector3(1.8, 12.0, 114.0), Vector3.ZERO, curb_col, MAT_SLATE, EM_NONE)
	_sec_box(sectors.west, Vector3(-62.4, -0.4, -5.0), Vector3(0.45, 0.35, 112.0), Vector3.ZERO, Color(1, 1, 1, 0.5), MAT_IRON, EM_MAGENTA)
	_sec_box(sectors.west, Vector3(-72.0, -11.7, -5.0), Vector3(0.65, 0.28, 128.0), Vector3.ZERO, Color(1, 1, 1, 0.6), MAT_GLASS, EM_CYAN)

	_sec_box(sectors.east, Vector3(92.0, -13.0, -5.0), Vector3(58.0, 2.0, 134.0), Vector3.ZERO, dark_deck, MAT_SLATE, EM_NONE)
	_sec_box(sectors.east, Vector3(63.2, -6.2, -5.0), Vector3(1.8, 12.0, 114.0), Vector3.ZERO, curb_col, MAT_SLATE, EM_NONE)
	_sec_box(sectors.east, Vector3(62.4, -0.4, -5.0), Vector3(0.45, 0.35, 112.0), Vector3.ZERO, Color(1, 1, 1, 0.7), MAT_IRON, EM_CYAN)
	_sec_box(sectors.east, Vector3(72.0, -11.7, -5.0), Vector3(0.65, 0.28, 128.0), Vector3.ZERO, Color(1, 1, 1, 0.8), MAT_GLASS, EM_MAGENTA)


# --- 2. The Glass Basilica (North Center Hero Cathedral Skyscraper) ---------

static func _build_glass_basilica(sec: Dictionary, _rng: RandomNumberGenerator) -> void:
	# Positioned at (0, 0, -90), front facade at z = -81.5 (dist from z=40 is 121.5m..162m at peak y=88).
	var bx := BASILICA_POS.x
	var bz := BASILICA_POS.z
	var slate := Color(0.84, 0.88, 1.0, 0.15)
	var iron := Color(0.86, 0.90, 0.98, 0.20)
	var glass := Color(0.90, 0.96, 1.0, 0.18)
	var brass := Color(1.0, 0.94, 0.82, 0.22)
	var neon_w := Color(1.0, 1.0, 1.0, 0.15)

	# Stepped Neo-Gothic plinth & main nave core (width 34m, depth 17m, rising to y=68m).
	_sec_box(sec, Vector3(bx, 18.0, bz), Vector3(34.0, 48.0, 17.0), Vector3.ZERO, glass, MAT_GLASS, EM_WINDOWS)
	_sec_box(sec, Vector3(bx, 50.0, bz - 1.5), Vector3(24.0, 26.0, 14.0), Vector3.ZERO, glass, MAT_GLASS, EM_WINDOWS)
	_sec_box(sec, Vector3(bx, 68.0, bz - 2.0), Vector3(14.5, 16.0, 11.0), Vector3.ZERO, slate, MAT_SLATE, EM_WINDOWS)

	# Tapered Art Nouveau glass-and-iron crown pyramid + needle telemetry spire (top y = 89m).
	_sec_cyl(sec, Vector3(bx, 79.5, bz - 2.0), 6.2, 1.2, 10.0, 8, Vector3.ZERO, iron, MAT_IRON, EM_NONE)
	_sec_cyl(sec, Vector3(bx, 86.8, bz - 2.0), 0.75, 0.14, 9.5, 6, Vector3.ZERO, brass, MAT_BRASS, EM_NONE)
	# Pulsing crown beacon orb & double Art Nouveau neon crown rings.
	_sec_cyl(sec, Vector3(bx, 89.2, bz - 2.0), 0.95, 0.95, 1.8, 8, Vector3.ZERO, neon_w, MAT_GLASS, EM_AMBER)
	for ry: float in [63.5, 73.5, 81.5]:
		var rad := 10.5 if ry < 65.0 else (7.6 if ry < 76.0 else 3.8)
		_sec_ring_h(sec, Vector3(bx, ry, bz - 2.0), rad, 0.42, 16, neon_w, MAT_GLASS, EM_CYAN if ry > 70.0 else EM_MAGENTA)

	# Heavy Gothic corner buttress piers & vertical glowing neon veins running full height.
	for sx: float in [-1.0, 1.0]:
		# Main outer twin belfry towers (x = ±18.5, height 76m)
		var tx := bx + sx * 18.2
		_sec_box(sec, Vector3(tx, 26.0, bz + 1.2), Vector3(7.4, 68.0, 9.0), Vector3.ZERO, slate, MAT_SLATE, EM_WINDOWS)
		_sec_cyl(sec, Vector3(tx, 65.5, bz + 1.2), 3.6, 0.45, 14.0, 6, Vector3.ZERO, brass, MAT_BRASS, EM_NONE)
		_sec_cyl(sec, Vector3(tx, 73.5, bz + 1.2), 0.55, 0.55, 1.4, 8, Vector3.ZERO, neon_w, MAT_GLASS, EM_AMBER)
		# Vertical electric cyan / magenta neon ribs climbing both belfry towers.
		_sec_box(sec, Vector3(tx - sx * 3.4, 31.0, bz + 5.85), Vector3(0.45, 58.0, 0.45), Vector3.ZERO, neon_w, MAT_GLASS, EM_CYAN if sx > 0.0 else EM_MAGENTA)
		_sec_box(sec, Vector3(tx + sx * 3.4, 31.0, bz + 5.85), Vector3(0.45, 58.0, 0.45), Vector3.ZERO, neon_w, MAT_GLASS, EM_MAGENTA if sx > 0.0 else EM_CYAN)

		# Flying buttress arches stepping outward on East & West flanks of the Basilica!
		for tier in range(3):
			var fy := 18.0 + float(tier) * 14.5
			var p_in := Vector3(bx + sx * 12.5, fy + 7.5, bz - 1.0)
			var p_out := Vector3(bx + sx * 24.5, fy, bz - 1.0)
			_sec_strut(sec, p_in, p_out, 0.95, iron, MAT_IRON, EM_NONE)
			_sec_strut(sec, p_in + Vector3(0, 0.9, 0.6), p_out + Vector3(0, 0.9, 0.6), 0.24, neon_w, MAT_GLASS, EM_CYAN if tier % 2 == 0 else EM_MAGENTA)
		# Outer flying-buttress pinnacle pier.
		_sec_box(sec, Vector3(bx + sx * 25.0, 22.0, bz - 1.0), Vector3(3.8, 56.0, 6.2), Vector3.ZERO, slate, MAT_SLATE, EM_NONE)
		_sec_cyl(sec, Vector3(bx + sx * 25.0, 53.5, bz - 1.0), 1.9, 0.22, 8.0, 6, Vector3.ZERO, brass, MAT_BRASS, EM_NONE)

	# Monumental Illuminated Cyber-Gothic ROSE WINDOW on the south face (facing player at z = +40)!
	var rose_c := Vector3(bx, 48.0, bz + 8.9)
	var rose_r := 9.2
	_sec_ring_v_z(sec, rose_c, rose_r + 0.85, 0.85, 24, iron, MAT_IRON, EM_NONE)
	_sec_ring_v_z(sec, rose_c, rose_r, 0.42, 24, neon_w, MAT_GLASS, EM_MAGENTA)
	_sec_ring_v_z(sec, rose_c, rose_r * 0.60, 0.34, 18, neon_w, MAT_GLASS, EM_CYAN)
	_sec_ring_v_z(sec, rose_c, rose_r * 0.25, 0.32, 12, neon_w, MAT_GLASS, EM_AMBER)
	for i in 12:
		var ang := TAU * float(i) / 12.0
		var p_spoke := rose_c + Vector3(cos(ang) * rose_r, sin(ang) * rose_r, 0.0)
		_sec_strut(sec, rose_c, p_spoke, 0.20, neon_w, MAT_GLASS, EM_CYAN if i % 2 == 0 else EM_MAGENTA)

	# Pointed Gothic Front Portal Arch framing the lower Basilica nave.
	_sec_pointed_arch_z(sec, Vector3(bx, 6.0, bz + 8.8), 11.5, 24.0, 1.15, iron, MAT_IRON, EM_NONE)
	_sec_pointed_arch_z(sec, Vector3(bx, 6.0, bz + 9.2), 10.6, 23.2, 0.32, neon_w, MAT_GLASS, EM_CYAN)

	# Twin huge vertical Parish neon banners mounted on the Basilica's flanking belfries!
	_add_neon_sign(sec, Vector3(bx - 18.2, 34.0, bz + 6.8), 0.0, Vector2(3.8, 22.0), 0.02, 0.00, 0.15, 0.12)
	_add_neon_sign(sec, Vector3(bx + 18.2, 34.0, bz + 6.8), 0.0, Vector2(3.8, 22.0), 0.34, 0.33, 0.25, 0.68)


# --- 3. 360-Degree Monumental Art Nouveau / Gothic Tower Skyline ------------

static func _build_north_skyline(sec: Dictionary, rng: RandomNumberGenerator) -> void:
	# Concave amphitheater arc across North horizon: EVERY tower stays strictly z < -61.5
	# and max distance from (0, 2, 40) stays safely <= 172m (well inside camera far 180m!).
	# Format: [x, z, w, d, h, style, neon_em, sign_dir_yaw]
	# style: 0=Gothic Buttress Spire, 1=Art Nouveau Domed Glass, 2=Stepped Cyberpunk Monolith, 3=Twin-Crown Arch Tower
	var north_towers := [
		# Near-North Hero Gate Towers framing the Giant Hologram & Glass Basilica
		[-34.0, -70.0, 15.0, 13.0, 66.0, 0, EM_MAGENTA, 0.18],
		[34.0, -70.0, 15.0, 13.0, 68.0, 0, EM_CYAN, -0.18],
		[-54.0, -70.0, 16.0, 14.0, 58.0, 1, EM_CYAN, 0.30],
		[54.0, -70.0, 16.0, 14.0, 60.0, 1, EM_MAGENTA, -0.30],
		[-74.0, -68.0, 17.0, 15.0, 64.0, 3, EM_MAGENTA, 0.45],
		[74.0, -68.0, 17.0, 15.0, 62.0, 3, EM_CYAN, -0.45],

		# Mid-North Dense Canyon Tier (z = -82..-96)
		[-44.0, -86.0, 16.0, 15.0, 74.0, 2, EM_CYAN, 0.12],
		[44.0, -86.0, 16.0, 15.0, 72.0, 2, EM_MAGENTA, -0.12],
		[-64.0, -82.0, 18.0, 16.0, 70.0, 0, EM_MAGENTA, 0.25],
		[64.0, -82.0, 18.0, 16.0, 72.0, 0, EM_CYAN, -0.25],
		[-22.0, -104.0, 15.0, 14.0, 78.0, 3, EM_CYAN, 0.0],
		[22.0, -104.0, 15.0, 14.0, 76.0, 3, EM_MAGENTA, 0.0],

		# Deep North Amphitheater Horizon Silhouettes (pulled inward at wide X to beat 180m far clip!)
		[-40.0, -106.0, 17.0, 15.0, 72.0, 1, EM_MAGENTA, 0.0],
		[40.0, -106.0, 17.0, 15.0, 74.0, 1, EM_CYAN, 0.0],
		[-58.0, -98.0, 16.0, 15.0, 66.0, 2, EM_CYAN, 0.0],
		[58.0, -98.0, 16.0, 15.0, 68.0, 2, EM_MAGENTA, 0.0],
		[0.0, -112.0, 20.0, 14.0, 76.0, 0, EM_CYAN, 0.0],
		[-14.0, -114.0, 14.0, 12.0, 64.0, 2, EM_MAGENTA, 0.0],
		[14.0, -114.0, 14.0, 12.0, 66.0, 2, EM_CYAN, 0.0],
		[-82.0, -78.0, 18.0, 16.0, 60.0, 1, EM_CYAN, 0.4],
		[82.0, -78.0, 18.0, 16.0, 58.0, 1, EM_MAGENTA, -0.4],
	]

	for i in north_towers.size():
		var t: Array = north_towers[i]
		var pos := Vector3(float(t[0]), 0.0, float(t[1]))
		var size := Vector3(float(t[2]), float(t[4]), float(t[3]))
		var style: int = int(t[5])
		var neon_em: float = float(t[6])
		var sector_id := fposmod(float(i) * 0.17 + 0.09, 1.0)
		_build_tower_block(sec, pos, size, style, neon_em, sector_id, rng)

		# Mount monumental vertical neon blade signs on foreground & mid-north hero towers!
		if pos.z > -92.0 and absf(pos.x) > 26.0:
			var inward_x := -signf(pos.x)
			var sign_h := clampf(size.y * 0.42, 16.0, 28.0)
			var sign_w := rng.randf_range(3.0, 4.4)
			var sign_y := size.y * 0.50 + rng.randf_range(-4.0, 5.0)
			# South-facing facade vertical sign
			var s_pos := Vector3(pos.x + inward_x * (size.x * 0.34), sign_y, pos.z + size.z * 0.5 + 1.1)
			_add_neon_sign(sec, s_pos, float(t[7]), Vector2(sign_w, sign_h), rng.randf(), 0.0 if neon_em == EM_MAGENTA else 0.33, sector_id, rng.randf())
			# Cantilevered side blade sign projecting into the northern avenue (strictly z < -61.0!)
			if pos.z < -63.0:
				var blade_pos := Vector3(pos.x + inward_x * (size.x * 0.5 + 2.4), sign_y - 5.0, pos.z + size.z * 0.18)
				_sec_box(sec, blade_pos - Vector3(inward_x * 1.4, sign_h * 0.3, 0.0), Vector3(2.8, 0.45, 0.45), Vector3.ZERO, Color(0.7, 0.75, 0.85, sector_id), MAT_IRON, EM_NONE)
				_sec_box(sec, blade_pos - Vector3(inward_x * 1.4, -sign_h * 0.3, 0.0), Vector3(2.8, 0.45, 0.45), Vector3.ZERO, Color(0.7, 0.75, 0.85, sector_id), MAT_IRON, EM_NONE)
				_add_neon_sign(sec, blade_pos, 0.0, Vector2(sign_w * 0.85, sign_h * 0.82), rng.randf(), 0.33 if neon_em == EM_MAGENTA else 0.0, sector_id, rng.randf())


static func _build_east_west_canyons(sec_w: Dictionary, sec_e: Dictionary, rng: RandomNumberGenerator) -> void:
	# Dense 2-tier Art Nouveau / Gothic metropolis walls flanking West (x <= -63) and East (x >= +63).
	var z_slots := [-52.0, -34.0, -16.0, 2.0, 20.0, 38.0, 54.0]
	for side_idx in 2:
		var sx := -1.0 if side_idx == 0 else 1.0
		var sec := sec_w if side_idx == 0 else sec_e
		var face_yaw := PI * 0.5 if sx < 0.0 else -PI * 0.5

		# Front street-wall canyon blocks (inner face at |x| = 65.5, well outside SAFE_MAX_X = 61.8!)
		for zi in z_slots.size():
			var zc: float = z_slots[zi]
			var w := rng.randf_range(14.0, 17.5)
			var d := rng.randf_range(14.0, 16.5)
			var h := rng.randf_range(44.0, 68.0)
			if zi == 0 or zi == 1:
				h += 8.0 # Rise taller approaching the northern Glass Basilica!
			var xc := sx * (65.5 + w * 0.5)
			var style := (zi + side_idx) % 4
			var neon_em := EM_MAGENTA if ((zi + side_idx) % 2 == 0) else EM_CYAN
			var sector_id := fposmod(float(zi) * 0.14 + float(side_idx) * 0.45, 1.0)
			_build_tower_block(sec, Vector3(xc, 0.0, zc), Vector3(w, h, d), style, neon_em, sector_id, rng)

			# Ground-level Art Nouveau arched colonnade along the plaza-facing canyon rim.
			var arch_x := sx * 65.1
			_sec_pointed_arch_x(sec, Vector3(arch_x, 0.0, zc), d * 0.72, 11.5, 0.65, Color(0.82, 0.86, 0.95, sector_id), MAT_IRON, EM_NONE)
			_sec_pointed_arch_x(sec, Vector3(arch_x - sx * 0.35, 0.0, zc), d * 0.66, 10.8, 0.22, Color(1, 1, 1, sector_id), MAT_GLASS, neon_em)

			# Projecting vertical neon blade signs facing the plaza & angling toward viewers at z=40!
			var sign_h := rng.randf_range(14.0, 24.0)
			var sign_w := rng.randf_range(2.6, 3.8)
			var sign_y := rng.randf_range(16.0, h * 0.66)
			# Flush plaza-facing sign
			var flush_pos := Vector3(sx * 64.4, sign_y, zc + rng.randf_range(-2.5, 2.5))
			_add_neon_sign(sec, flush_pos, face_yaw, Vector2(sign_w, sign_h), rng.randf(), 0.0 if neon_em == EM_MAGENTA else 0.33, sector_id, rng.randf())
			# Cantilevered perpendicular blade sign (readable head-on when looking North from z=40!)
			if zi < 5:
				var blade_x := sx * 63.8
				var blade_pos := Vector3(blade_x, sign_y - 3.0, zc + d * 0.34)
				_sec_box(sec, Vector3(sx * 64.9, blade_pos.y + sign_h * 0.32, blade_pos.z), Vector3(2.4, 0.38, 0.38), Vector3.ZERO, Color(0.7, 0.75, 0.85, sector_id), MAT_IRON, EM_NONE)
				_sec_box(sec, Vector3(sx * 64.9, blade_pos.y - sign_h * 0.32, blade_pos.z), Vector3(2.4, 0.38, 0.38), Vector3.ZERO, Color(0.7, 0.75, 0.85, sector_id), MAT_IRON, EM_NONE)
				_add_neon_sign(sec, blade_pos, 0.0, Vector2(sign_w * 0.80, sign_h * 0.80), rng.randf(), 0.66 if zi % 3 == 0 else (0.33 if neon_em == EM_MAGENTA else 0.0), sector_id, rng.randf())

		# Second towering skyline row behind the canyon walls (|x| = 86..106)
		for bi in 6:
			var zb := -48.0 + float(bi) * 19.0 + rng.randf_range(-3.0, 3.0)
			var bw := rng.randf_range(16.0, 21.0)
			var bd := rng.randf_range(15.0, 19.0)
			var bh := rng.randf_range(58.0, 82.0)
			var bx := sx * (86.0 + bw * 0.5)
			var sector_id := fposmod(float(bi) * 0.19 + 0.31 + float(side_idx) * 0.2, 1.0)
			_build_tower_block(sec, Vector3(bx, 0.0, zb), Vector3(bw, bh, bd), (bi + 2) % 4, EM_CYAN if bi % 2 == 0 else EM_MAGENTA, sector_id, rng)


static func _build_south_skyline(sec: Dictionary, rng: RandomNumberGenerator) -> void:
	# Closing 360-degree midnight skyline wall behind player (strictly z >= +53.5).
	var south_x := [-64.0, -44.0, -24.0, 0.0, 24.0, 44.0, 64.0]
	for i in south_x.size():
		var xc: float = south_x[i]
		var w := 17.0 if i == 3 else rng.randf_range(14.0, 17.5)
		var d := rng.randf_range(14.0, 17.0)
		var h := 66.0 if i == 3 else rng.randf_range(44.0, 64.0)
		var zc := 54.0 + d * 0.5 + (6.0 if absf(xc) < 12.0 else 0.0)
		var neon_em := EM_CYAN if i % 2 == 0 else EM_MAGENTA
		var sector_id := fposmod(float(i) * 0.16 + 0.55, 1.0)
		_build_tower_block(sec, Vector3(xc, 0.0, zc), Vector3(w, h, d), i % 4, neon_em, sector_id, rng)
		# North-facing vertical neon sign visible when player turns south.
		_add_neon_sign(sec, Vector3(xc, h * 0.48, zc - d * 0.5 - 1.1), PI, Vector2(3.4, 18.0), rng.randf(), 0.0 if neon_em == EM_MAGENTA else 0.33, sector_id, rng.randf())

	# Second deep south skyline silhouette tier (z = 82..94).
	for j in 5:
		var xb := -54.0 + float(j) * 27.0
		var bh := rng.randf_range(56.0, 74.0)
		_build_tower_block(sec, Vector3(xb, 0.0, 86.0), Vector3(19.0, bh, 16.0), (j + 1) % 4, EM_MAGENTA if j % 2 == 0 else EM_CYAN, fposmod(float(j) * 0.21, 1.0), rng)


static func _build_tower_block(
	sec: Dictionary,
	base: Vector3,
	size: Vector3,
	style: int,
	neon_em: float,
	sector_id: float,
	rng: RandomNumberGenerator
) -> void:
	# Richly layered Art Nouveau / Gothic skyscraper descending to y = -12 so no base floats!
	var w := size.x
	var h := size.y
	var d := size.z
	var abyss := 12.0
	var total_h := h + abyss
	var mid_y := (h - abyss) * 0.5

	var body_tint := Color(
		rng.randf_range(0.76, 0.96),
		rng.randf_range(0.80, 0.98),
		rng.randf_range(0.88, 1.00),
		sector_id
	)
	var trim_tint := Color(0.84, 0.88, 0.96, sector_id)
	var brass_tint := Color(1.0, 0.94, 0.80, sector_id)
	var neon_col := Color(1.0, 1.0, 1.0, sector_id)
	var alt_em := EM_CYAN if neon_em == EM_MAGENTA else EM_MAGENTA

	# Main glazed / masonry lower shaft.
	var lower_h := total_h * 0.68
	var lower_cy := -abyss + lower_h * 0.5
	_sec_box(sec, Vector3(base.x, lower_cy, base.z), Vector3(w, lower_h, d), Vector3.ZERO, body_tint, MAT_GLASS, EM_WINDOWS)

	# Stepped Art Nouveau / Gothic setback upper tier.
	var upper_h := total_h * 0.34
	var upper_cy := -abyss + lower_h + upper_h * 0.5 - 0.5
	var uw := w * 0.74
	var ud := d * 0.74
	_sec_box(sec, Vector3(base.x, upper_cy, base.z), Vector3(uw, upper_h, ud), Vector3.ZERO, body_tint, MAT_SLATE if style == 0 else MAT_GLASS, EM_WINDOWS)

	# Four heavy Gothic corner buttress pilasters running up the main shaft.
	var pil_w := maxf(1.2, w * 0.11)
	var pil_d := maxf(1.2, d * 0.11)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var px := base.x + sx * (w * 0.5 - pil_w * 0.35)
			var pz := base.z + sz * (d * 0.5 - pil_d * 0.35)
			_sec_box(sec, Vector3(px, lower_cy + 1.2, pz), Vector3(pil_w, lower_h + 2.4, pil_d), Vector3.ZERO, trim_tint, MAT_SLATE, EM_NONE)
			# Pointed Gothic pinnacle cap on every corner pilaster!
			_sec_cyl(sec, Vector3(px, -abyss + lower_h + 4.4, pz), pil_w * 0.55, 0.12, 4.4, 4, Vector3.ZERO, brass_tint, MAT_BRASS, EM_NONE)

	# Horizontal Art Nouveau cornice collar & glowing neon penthouse bands.
	var ledge_y := -abyss + lower_h
	_sec_box(sec, Vector3(base.x, ledge_y, base.z), Vector3(w + 1.1, 1.1, d + 1.1), Vector3.ZERO, trim_tint, MAT_IRON, EM_NONE)
	_sec_box(sec, Vector3(base.x, ledge_y + 0.65, base.z), Vector3(w + 1.35, 0.36, d + 1.35), Vector3.ZERO, neon_col, MAT_GLASS, neon_em)
	_sec_box(sec, Vector3(base.x, h - 1.2, base.z), Vector3(uw + 0.9, 0.42, ud + 0.9), Vector3.ZERO, neon_col, MAT_GLASS, alt_em)

	# Vertical neon architectural vein climbing center of facade.
	_sec_box(sec, Vector3(base.x, mid_y + 4.0, base.z + d * 0.5 + 0.18), Vector3(0.36, lower_h * 0.85, 0.32), Vector3.ZERO, neon_col, MAT_GLASS, neon_em)
	_sec_box(sec, Vector3(base.x + w * 0.5 + 0.18, mid_y + 4.0, base.z), Vector3(0.32, lower_h * 0.85, 0.36), Vector3.ZERO, neon_col, MAT_GLASS, neon_em)
	_sec_box(sec, Vector3(base.x - w * 0.5 - 0.18, mid_y + 4.0, base.z), Vector3(0.32, lower_h * 0.85, 0.36), Vector3.ZERO, neon_col, MAT_GLASS, neon_em)

	# Distinctive Art Nouveau / Neo-Gothic Rooftop Crown Architecture (4 silhouettes!).
	if style == 0:
		# Steep Gothic Lantern Spire + aircraft beacon.
		_sec_cyl(sec, Vector3(base.x, h + 5.5, base.z), minf(uw, ud) * 0.42, 0.45, 11.5, 6, Vector3.ZERO, brass_tint, MAT_BRASS, EM_NONE)
		_sec_cyl(sec, Vector3(base.x, h + 14.0, base.z), 0.30, 0.08, 7.5, 6, Vector3.ZERO, trim_tint, MAT_IRON, EM_NONE)
		_sec_cyl(sec, Vector3(base.x, h + 18.0, base.z), 0.58, 0.58, 1.1, 6, Vector3.ZERO, neon_col, MAT_GLASS, EM_AMBER)
	elif style == 1:
		# Art Nouveau Ribbed Glass Observatory Dome + glowing equator ring.
		var dome_r := minf(uw, ud) * 0.44
		_sec_cyl(sec, Vector3(base.x, h + dome_r * 0.38, base.z), dome_r, dome_r * 0.72, dome_r * 0.76, 10, Vector3.ZERO, body_tint, MAT_GLASS, EM_WINDOWS)
		_sec_cyl(sec, Vector3(base.x, h + dome_r * 0.96, base.z), dome_r * 0.72, 0.35, dome_r * 0.48, 10, Vector3.ZERO, brass_tint, MAT_BRASS, EM_NONE)
		_sec_ring_h(sec, Vector3(base.x, h + dome_r * 0.72, base.z), dome_r * 0.80, 0.34, 14, neon_col, MAT_GLASS, neon_em)
		_sec_cyl(sec, Vector3(base.x, h + dome_r * 1.45, base.z), 0.48, 0.48, 1.0, 6, Vector3.ZERO, neon_col, MAT_GLASS, EM_AMBER)
	elif style == 2:
		# Stepped Cyberpunk Crown Penthouse + twin telemetry masts.
		_sec_box(sec, Vector3(base.x, h + 3.6, base.z), Vector3(uw * 0.58, 7.2, ud * 0.58), Vector3.ZERO, trim_tint, MAT_IRON, EM_WINDOWS)
		_sec_box(sec, Vector3(base.x, h + 7.4, base.z), Vector3(uw * 0.64, 0.48, ud * 0.64), Vector3.ZERO, neon_col, MAT_GLASS, neon_em)
		for mx: float in [-1.0, 1.0]:
			_sec_cyl(sec, Vector3(base.x + mx * uw * 0.22, h + 12.2, base.z), 0.24, 0.08, 9.5, 6, Vector3.ZERO, trim_tint, MAT_IRON, EM_NONE)
			_sec_cyl(sec, Vector3(base.x + mx * uw * 0.22, h + 17.1, base.z), 0.45, 0.45, 0.9, 6, Vector3.ZERO, neon_col, MAT_GLASS, EM_AMBER)
	else:
		# Twin-Pylon Art Nouveau Arch Crown (dramatic open keyhole silhouette against midnight sky!).
		var px_off := uw * 0.34
		for sx: float in [-1.0, 1.0]:
			_sec_box(sec, Vector3(base.x + sx * px_off, h + 5.5, base.z), Vector3(uw * 0.26, 11.0, ud * 0.42), Vector3.ZERO, trim_tint, MAT_SLATE, EM_NONE)
			_sec_cyl(sec, Vector3(base.x + sx * px_off, h + 12.5, base.z), 0.45, 0.45, 0.9, 6, Vector3.ZERO, neon_col, MAT_GLASS, EM_AMBER)
		_sec_pointed_arch_z(sec, Vector3(base.x, h + 2.5, base.z), uw * 0.68, 11.5, 0.72, brass_tint, MAT_BRASS, EM_NONE)
		_sec_pointed_arch_z(sec, Vector3(base.x, h + 2.5, base.z + 0.5), uw * 0.62, 10.8, 0.26, neon_col, MAT_GLASS, neon_em)


# --- 4. Overhead Catwalks, Rail Viaducts & Sagging Cable Catenaries ---------

static func _build_overhead_and_viaducts(sectors: Dictionary, rng: RandomNumberGenerator) -> void:
	var ov: Dictionary = sectors.overhead
	var iron := Color(0.84, 0.88, 0.96, 0.35)
	var brass := Color(1.0, 0.92, 0.76, 0.40)
	var neon := Color(1.0, 1.0, 1.0, 0.35)

	# A. Three Monumental Overhead Art Nouveau / Gothic Catwalk Skybridges (ALL strictly y >= 28.5!)
	# Framed cleanly so they NEVER block the Giant Hologram or Glass Basilica from z = 40.
	var skybridges := [
		{"z": -24.0, "y": 44.5, "w": 3.4, "em": EM_CYAN},
		{"z": 4.0, "y": 33.5, "w": 3.2, "em": EM_MAGENTA},
		{"z": 26.0, "y": 28.8, "w": 3.0, "em": EM_CYAN},
	]
	for sb: Dictionary in skybridges:
		var zc: float = float(sb.z)
		var yc: float = float(sb.y)
		var bw: float = float(sb.w)
		var em: float = float(sb.em)
		var span_x := 132.0 # Connects West wall (-66) to East wall (+66).

		# Catwalk deck, twin iron side trusses, glowing underside neon strips & arched ribs.
		_sec_box(ov, Vector3(0.0, yc, zc), Vector3(span_x, 0.72, bw), Vector3.ZERO, iron, MAT_IRON, EM_NONE)
		_sec_box(ov, Vector3(0.0, yc - 0.52, zc), Vector3(span_x, 0.24, 0.42), Vector3.ZERO, neon, MAT_GLASS, em)
		for sz: float in [-1.0, 1.0]:
			var rail_z := zc + sz * (bw * 0.48)
			_sec_box(ov, Vector3(0.0, yc + 1.55, rail_z), Vector3(span_x, 0.28, 0.24), Vector3.ZERO, iron, MAT_IRON, EM_NONE)
			_sec_box(ov, Vector3(0.0, yc + 0.92, rail_z), Vector3(span_x, 0.16, 0.16), Vector3.ZERO, neon, MAT_GLASS, EM_MAGENTA if em == EM_CYAN else EM_CYAN)
		# Gothic arched overhead ribs & diagonal truss verticals every 11m.
		for k in range(-5, 6):
			var rx := float(k) * 11.5
			_sec_box(ov, Vector3(rx, yc + 1.8, zc - bw * 0.48), Vector3(0.32, 3.6, 0.32), Vector3.ZERO, brass, MAT_BRASS, EM_NONE)
			_sec_box(ov, Vector3(rx, yc + 1.8, zc + bw * 0.48), Vector3(0.32, 3.6, 0.32), Vector3.ZERO, brass, MAT_BRASS, EM_NONE)
			_sec_box(ov, Vector3(rx, yc + 3.6, zc), Vector3(0.34, 0.32, bw + 0.4), Vector3.ZERO, brass, MAT_BRASS, EM_NONE)
			# Hanging glowing glass-parish lantern beneath every second bay (still strictly y >= 27.0!).
			if k % 2 == 0:
				_sec_cyl(ov, Vector3(rx, yc - 1.25, zc), 0.36, 0.28, 1.05, 6, Vector3.ZERO, neon, MAT_GLASS, EM_AMBER)

	# B. Hero Overhead Cross-Plaza Elevated Rail Viaduct (z = -50.0, deck y = 23.6, lowest girder y = 22.8 >= 22.5!)
	_build_viaduct_span_x(ov, -50.0, 23.6, 134.0, EM_CYAN)

	# C. North Canyon Express Rail Viaduct (strictly outside plaza at z = -62.8, deck y = 15.5!)
	_build_viaduct_span_x(sectors.north, -62.8, 15.5, 168.0, EM_MAGENTA)
	# Supporting Gothic piers in the north abyss (strictly z = -62.8 < SAFE_MIN_Z!).
	for px: float in [-64.0, -40.0, -18.0, 18.0, 40.0, 64.0]:
		_sec_box(sectors.north, Vector3(px, 1.5, -62.8), Vector3(2.8, 27.0, 3.2), Vector3.ZERO, iron, MAT_SLATE, EM_NONE)
		_sec_box(sectors.north, Vector3(px, 12.5, -61.1), Vector3(0.4, 5.0, 0.3), Vector3.ZERO, neon, MAT_GLASS, EM_CYAN)

	# D. West & East Canyon Longitudinal Side-Rail Viaducts (strictly outside plaza at x = ±63.8, y = 18.2!)
	_build_viaduct_span_z(sectors.west, -63.8, 18.2, 122.0, EM_MAGENTA)
	_build_viaduct_span_z(sectors.east, 63.8, 18.2, 122.0, EM_CYAN)

	# E. Dense Overhead Sagging Catenary Power & Data Cables (54 spans across plaza & canyons!)
	# Lowest sag over the playable rectangle is mathematically enforced >= 23.2m!
	var cable_z_anchors := [-54.0, -44.0, -34.0, -24.0, -14.0, -4.0, 6.0, 16.0, 26.0, 36.0, 44.0]
	for zi in cable_z_anchors.size():
		var z0: float = cable_z_anchors[zi]
		for b_idx in 4:
			var y_left := rng.randf_range(28.5, 48.0)
			var y_right := y_left + rng.randf_range(-4.5, 4.5)
			y_right = clampf(y_right, 28.5, 50.0)
			var z1 := z0 + rng.randf_range(-7.0, 7.0)
			var sag := rng.randf_range(2.2, 4.4)
			# Ensure even lowest point of catenary clears y >= 23.4!
			var min_end_y := minf(y_left, y_right)
			sag = minf(sag, maxf(1.2, min_end_y - 23.6))
			var p0 := Vector3(-65.5, y_left, z0)
			var p1 := Vector3(65.5, y_right, z1)
			var rad := 0.085 if b_idx == 0 else 0.055
			_sec_catenary(ov, p0, p1, sag, rad, 12)

	# Longitudinal diagonal high-tension trunk cables linking skybridges & north viaduct.
	for sx: float in [-46.0, -24.0, 24.0, 46.0]:
		_sec_catenary(ov, Vector3(sx, 45.2, -24.0), Vector3(sx + 6.0, 34.2, 4.0), 2.4, 0.075, 10)
		_sec_catenary(ov, Vector3(sx, 34.2, 4.0), Vector3(sx - 5.0, 29.6, 26.0), 1.9, 0.075, 10)
		_sec_catenary(ov, Vector3(sx, 45.2, -24.0), Vector3(sx * 0.85, 25.0, -50.0), 1.6, 0.070, 10)


static func _build_viaduct_span_x(sec: Dictionary, zc: float, y_deck: float, span_x: float, em_strip: float) -> void:
	var iron := Color(0.78, 0.84, 0.94, 0.42)
	var neon := Color(1.0, 1.0, 1.0, 0.42)
	# Main rail box girder (bottom at y_deck - 0.85 -> for y_deck=23.6, bottom=22.75 >= 22.5!).
	_sec_box(sec, Vector3(0.0, y_deck - 0.35, zc), Vector3(span_x, 0.95, 3.6), Vector3.ZERO, iron, MAT_IRON, EM_NONE)
	# Twin steel rails on top.
	_sec_box(sec, Vector3(0.0, y_deck + 0.25, zc - 1.15), Vector3(span_x, 0.26, 0.26), Vector3.ZERO, iron, MAT_BRASS, EM_NONE)
	_sec_box(sec, Vector3(0.0, y_deck + 0.25, zc + 1.15), Vector3(span_x, 0.26, 0.26), Vector3.ZERO, iron, MAT_BRASS, EM_NONE)
	# Glowing neon transit guide strips on both flanks.
	_sec_box(sec, Vector3(0.0, y_deck - 0.25, zc + 1.88), Vector3(span_x, 0.26, 0.16), Vector3.ZERO, neon, MAT_GLASS, em_strip)
	_sec_box(sec, Vector3(0.0, y_deck - 0.25, zc - 1.88), Vector3(span_x, 0.26, 0.16), Vector3.ZERO, neon, MAT_GLASS, em_strip)
	# Art Nouveau overhead pantograph signal portals spaced along viaduct.
	var count := int(span_x / 18.0)
	for i in range(-count / 2, count / 2 + 1):
		var px := float(i) * 18.0
		_sec_box(sec, Vector3(px, y_deck + 2.4, zc - 2.0), Vector3(0.36, 4.8, 0.36), Vector3.ZERO, iron, MAT_IRON, EM_NONE)
		_sec_box(sec, Vector3(px, y_deck + 2.4, zc + 2.0), Vector3(0.36, 4.8, 0.36), Vector3.ZERO, iron, MAT_IRON, EM_NONE)
		_sec_box(sec, Vector3(px, y_deck + 4.85, zc), Vector3(0.42, 0.36, 4.4), Vector3.ZERO, iron, MAT_BRASS, EM_NONE)
		_sec_box(sec, Vector3(px, y_deck + 4.55, zc), Vector3(0.30, 0.20, 3.6), Vector3.ZERO, neon, MAT_GLASS, EM_AMBER)


static func _build_viaduct_span_z(sec: Dictionary, xc: float, y_deck: float, span_z: float, em_strip: float) -> void:
	var iron := Color(0.78, 0.84, 0.94, 0.52)
	var neon := Color(1.0, 1.0, 1.0, 0.52)
	_sec_box(sec, Vector3(xc, y_deck - 0.35, -5.0), Vector3(3.4, 0.95, span_z), Vector3.ZERO, iron, MAT_IRON, EM_NONE)
	_sec_box(sec, Vector3(xc - signf(xc) * 1.78, y_deck - 0.25, -5.0), Vector3(0.18, 0.28, span_z), Vector3.ZERO, neon, MAT_GLASS, em_strip)
	for k in range(-3, 4):
		var pz := -5.0 + float(k) * 18.0
		_sec_box(sec, Vector3(xc, y_deck * 0.5 - 6.0, pz), Vector3(2.2, y_deck + 12.0, 2.2), Vector3.ZERO, iron, MAT_SLATE, EM_NONE)


# --- 5. Hologram Emitter Pylons & Giant Civic Saint + Great Key Monument ----

static func _build_holo_pylons(sec: Dictionary) -> void:
	# Twin monumental Art Nouveau Hologram Emitter Pylons flanking the north gateway (x = ±16, z = -66.5).
	var iron := Color(0.84, 0.88, 0.98, 0.12)
	var brass := Color(1.0, 0.94, 0.78, 0.12)
	var neon := Color(1.0, 1.0, 1.0, 0.12)
	for sx: float in [-1.0, 1.0]:
		var px := sx * 15.5
		var pz := -67.5
		_sec_box(sec, Vector3(px, 4.0, pz), Vector3(4.6, 32.0, 4.6), Vector3.ZERO, iron, MAT_SLATE, EM_NONE)
		_sec_cyl(sec, Vector3(px, 21.5, pz), 2.5, 1.7, 4.5, 8, Vector3.ZERO, brass, MAT_BRASS, EM_NONE)
		# Emitter projector lens dish angled upward toward the Giant Hologram.
		_sec_cyl(sec, Vector3(px - sx * 0.6, 24.4, pz - 0.3), 1.9, 2.4, 1.4, 10, Vector3(0.0, 0.0, sx * 0.26), iron, MAT_IRON, EM_NONE)
		_sec_cyl(sec, Vector3(px - sx * 0.9, 25.0, pz - 0.4), 1.5, 1.5, 0.45, 10, Vector3(0.0, 0.0, sx * 0.26), neon, MAT_GLASS, EM_CYAN if sx > 0.0 else EM_MAGENTA)
		# Glowing conduit ribs climbing the pylon.
		_sec_box(sec, Vector3(px, 9.0, pz + 2.42), Vector3(0.45, 22.0, 0.25), Vector3.ZERO, neon, MAT_GLASS, EM_CYAN if sx > 0.0 else EM_MAGENTA)
		_sec_ring_h(sec, Vector3(px, 19.6, pz), 2.8, 0.30, 12, neon, MAT_GLASS, EM_MAGENTA if sx > 0.0 else EM_CYAN)


static func _build_hologram_monument(
	parent: Node3D,
	holo_mat: ShaderMaterial,
	arch_mat: ShaderMaterial,
	beam_mat: ShaderMaterial
) -> Dictionary:
	var rig := Node3D.new()
	rig.name = "hologram_civic_saint_key"
	rig.position = HOLO_POS
	parent.add_child(rig)

	# 3-layer curved holographic projection assembly (height 43m, width 29m) with true 3D depth parallax!
	# Layer 0 (z = -2.2): Back Sacred Geometry Astrolabe & Art Nouveau Glass Wings
	# Layer 1 (z =  0.0): Monumental Civic Saint Hooded Figure & Nimbus Halo
	# Layer 2 (z = +2.2): Front Heroic Great Key of the Glass Parish + Telemetry HUD
	var layer_specs := [
		{"name": "holo_aura_wings", "z": -2.2, "w": 30.0, "h": 44.0, "curve": 2.4, "r": 0.15},
		{"name": "holo_civic_saint", "z": 0.0, "w": 28.0, "h": 43.0, "curve": 1.6, "r": 0.50},
		{"name": "holo_great_key", "z": 2.3, "w": 27.0, "h": 42.0, "curve": 1.0, "r": 0.88},
	]
	for ls: Dictionary in layer_specs:
		var mi := MeshInstance3D.new()
		mi.name = str(ls.name)
		mi.mesh = _build_curved_holo_panel(float(ls.w), float(ls.h), float(ls.curve), Color(float(ls.r), 1.0, 1.0, 1.0))
		mi.position = Vector3(0.0, 0.0, float(ls.z))
		mi.material_override = holo_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		rig.add_child(mi)

	# Two real 3D counter-rotating holographic astrolabe halo rings framing the Civic Saint's crown!
	var ring_a := MeshInstance3D.new()
	ring_a.name = "holo_halo_outer"
	ring_a.position = Vector3(0.0, 9.8, -0.8)
	ring_a.mesh = _build_3d_holo_ring_mesh(14.8, 0.32, 32, EM_CYAN)
	ring_a.material_override = arch_mat
	ring_a.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rig.add_child(ring_a)

	var ring_b := MeshInstance3D.new()
	ring_b.name = "holo_halo_inner"
	ring_b.position = Vector3(0.0, 9.8, 0.8)
	ring_b.mesh = _build_3d_holo_ring_mesh(11.2, 0.28, 28, EM_MAGENTA)
	ring_b.material_override = arch_mat
	ring_b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rig.add_child(ring_b)

	# Twin volumetric upward projector cones shooting from the emitter pylons (x=±15.5, y=24.8, z=-67.5)
	# up into the Hologram base!
	for sx: float in [-1.0, 1.0]:
		var beam := MeshInstance3D.new()
		beam.name = "holo_projector_beam_%s" % ("e" if sx > 0.0 else "w")
		beam.mesh = _build_colored_beam_mesh(
			Color(0.08, 0.92, 1.00, 0.20) if sx > 0.0 else Color(1.00, 0.16, 0.62, 0.20)
		)
		beam.material_override = beam_mat
		beam.position = Vector3(sx * 14.6, 24.8, -67.8)
		beam.rotation = Vector3(0.0, 0.0, sx * 0.34)
		beam.scale = Vector3(9.5, 29.0, 9.5)
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(beam)

	return {"rig": rig, "ring_a": ring_a, "ring_b": ring_b}


static func _build_curved_holo_panel(width: float, height: float, curve_depth: float, col: Color) -> ArrayMesh:
	# Gently concave arc facing south (+Z) so hologram reads volumetrically across the full plaza width!
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 14
	var hh := height * 0.5
	for i in segs:
		var u0 := float(i) / float(segs)
		var u1 := float(i + 1) / float(segs)
		var x0 := (u0 - 0.5) * width
		var x1 := (u1 - 0.5) * width
		var z0 := pow((u0 - 0.5) * 2.0, 2.0) * curve_depth
		var z1 := pow((u1 - 0.5) * 2.0, 2.0) * curve_depth
		var p00 := Vector3(x0, -hh, z0)
		var p10 := Vector3(x1, -hh, z1)
		var p11 := Vector3(x1, hh, z1)
		var p01 := Vector3(x0, hh, z0)
		_st_tri_uv_col(st, p00, p10, p11, Vector2(u0, 0.0), Vector2(u1, 0.0), Vector2(u1, 1.0), col)
		_st_tri_uv_col(st, p00, p11, p01, Vector2(u0, 0.0), Vector2(u1, 1.0), Vector2(u0, 1.0), col)
	st.generate_normals()
	return st.commit()


static func _build_3d_holo_ring_mesh(radius: float, tube_r: float, segs: int, em_mode: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var col := Color(1.0, 1.0, 1.0, 0.12)
	for i in segs:
		var a0 := TAU * float(i) / float(segs)
		var a1 := TAU * float(i + 1) / float(segs)
		var p0 := Vector3(cos(a0) * radius, sin(a0) * radius, 0.0)
		var p1 := Vector3(cos(a1) * radius, sin(a1) * radius, 0.0)
		_st_strut(st, p0, p1, tube_r, col, MAT_GLASS, em_mode)
		# Small Art Nouveau compass tick every 4th segment.
		if i % 4 == 0:
			var p_out := Vector3(cos(a0) * (radius + 1.55), sin(a0) * (radius + 1.55), 0.0)
			_st_strut(st, p0, p_out, tube_r * 0.72, col, MAT_GLASS, EM_AMBER)
	st.generate_normals()
	return st.commit()


static func _build_colored_beam_mesh(col: Color) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 14
	var r0 := 0.14
	var r1 := 1.0
	for i in segs:
		var u0 := float(i) / float(segs)
		var u1 := float(i + 1) / float(segs)
		var a0 := TAU * u0
		var a1 := TAU * u1
		var p00 := Vector3(cos(a0) * r0, 0.0, sin(a0) * r0)
		var p10 := Vector3(cos(a1) * r0, 0.0, sin(a1) * r0)
		var p11 := Vector3(cos(a1) * r1, 1.0, sin(a1) * r1)
		var p01 := Vector3(cos(a0) * r1, 1.0, sin(a0) * r1)
		_st_tri_uv_col(st, p00, p01, p11, Vector2(u0, 0.0), Vector2(u0, 1.0), Vector2(u1, 1.0), col)
		_st_tri_uv_col(st, p00, p11, p10, Vector2(u0, 0.0), Vector2(u1, 1.0), Vector2(u1, 0.0), col)
	st.generate_normals()
	return st.commit()


# --- 6. Animated Articulated Cyberpunk Rail Trains --------------------------

static func _build_rail_trains(parent: Node3D, arch_mat: Material) -> Array:
	var train_mesh_x := _build_articulated_train_mesh(5, true)
	var train_mesh_z := _build_articulated_train_mesh(4, false)

	var train_specs := [
		# 1. Hero Cross-Plaza Elevated Sky-Rail Train (sweeps East->West at z=-50, y=24.0 above plaza!)
		{
			"name": "train_overhead_express",
			"mesh": train_mesh_x,
			"start": Vector3(-76.0, 24.0, -50.0),
			"end": Vector3(76.0, 24.0, -50.0),
			"rot_y": 0.0,
			"speed": 0.072,
			"progress": 0.36,
		},
		# 2. North Canyon Express Train (sweeps West->East right beneath the Giant Hologram at z=-62.8!)
		{
			"name": "train_north_canyon",
			"mesh": train_mesh_x,
			"start": Vector3(88.0, 15.9, -62.8),
			"end": Vector3(-88.0, 15.9, -62.8),
			"rot_y": PI,
			"speed": 0.088,
			"progress": 0.62,
		},
		# 3. West Canyon Commuter Rail (runs North->South strictly outside plaza at x=-63.8!)
		{
			"name": "train_west_canyon",
			"mesh": train_mesh_z,
			"start": Vector3(-63.8, 18.6, -68.0),
			"end": Vector3(-63.8, 18.6, 62.0),
			"rot_y": 0.0,
			"speed": 0.064,
			"progress": 0.18,
		},
		# 4. East Canyon Commuter Rail (runs South->North strictly outside plaza at x=+63.8!)
		{
			"name": "train_east_canyon",
			"mesh": train_mesh_z,
			"start": Vector3(63.8, 18.6, 62.0),
			"end": Vector3(63.8, 18.6, -68.0),
			"rot_y": PI,
			"speed": 0.068,
			"progress": 0.74,
		},
	]

	var trains := []
	for spec: Dictionary in train_specs:
		var mi := MeshInstance3D.new()
		mi.name = str(spec.name)
		mi.mesh = spec.mesh
		mi.material_override = arch_mat
		mi.rotation.y = float(spec.rot_y)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(mi)
		trains.append({
			"node": mi,
			"start": spec.start,
			"end": spec.end,
			"speed": float(spec.speed),
			"progress": float(spec.progress),
		})
	return trains


static func _build_articulated_train_mesh(cars: int, along_x: bool) -> ArrayMesh:
	# Sculpted Art Nouveau streamlined cyberpunk rail train with glowing passenger windows,
	# neon trim strips, bright white-cyan headlights, and magenta-crimson taillights.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var car_len := 6.6
	var gap := 0.55
	var step_len := car_len + gap
	var total_len := float(cars) * step_len
	var hull_col := Color(0.75, 0.80, 0.90, 0.25)
	var trim_col := Color(1.0, 0.92, 0.76, 0.25)
	var win_col := Color(1.0, 1.0, 1.0, 0.25)
	var head_col := Color(0.70, 0.98, 1.00, 0.25)
	var tail_col := Color(1.00, 0.12, 0.42, 0.25)

	for i in cars:
		var offs := (float(i) - float(cars - 1) * 0.5) * step_len
		var c := Vector3(offs, 1.45, 0.0) if along_x else Vector3(0.0, 1.45, offs)
		var body_sz := Vector3(car_len, 2.35, 2.55) if along_x else Vector3(2.55, 2.35, car_len)
		var roof_sz := Vector3(car_len * 0.94, 0.42, 1.95) if along_x else Vector3(1.95, 0.42, car_len * 0.94)
		var win_sz := Vector3(car_len * 0.84, 0.82, 2.66) if along_x else Vector3(2.66, 0.82, car_len * 0.84)
		var strip_sz := Vector3(car_len * 0.96, 0.18, 2.64) if along_x else Vector3(2.64, 0.18, car_len * 0.96)

		_st_box(st, c, body_sz, Vector3.ZERO, hull_col, MAT_IRON, EM_NONE)
		_st_box(st, c + Vector3(0.0, 1.32, 0.0), roof_sz, Vector3.ZERO, trim_col, MAT_BRASS, EM_NONE)
		# Glowing illuminated passenger window ribbon on both sides.
		_st_box(st, c + Vector3(0.0, 0.22, 0.0), win_sz, Vector3.ZERO, win_col, MAT_GLASS, EM_CYAN)
		# Lower magenta undercarriage neon trim.
		_st_box(st, c + Vector3(0.0, -0.78, 0.0), strip_sz, Vector3.ZERO, win_col, MAT_GLASS, EM_MAGENTA)

		# Coupling bellows between cars.
		if i < cars - 1:
			var coup := Vector3(offs + step_len * 0.5, 1.35, 0.0) if along_x else Vector3(0.0, 1.35, offs + step_len * 0.5)
			var csz := Vector3(gap + 0.15, 1.75, 1.95) if along_x else Vector3(1.95, 1.75, gap + 0.15)
			_st_box(st, coup, csz, Vector3.ZERO, Color(0.42, 0.46, 0.55, 0.25), MAT_SLATE, EM_NONE)

	# Streamlined Art Nouveau nose & headlight at +axis end, taillight at -axis end.
	var half_span := total_len * 0.5
	var nose_p := Vector3(half_span + 0.45, 1.25, 0.0) if along_x else Vector3(0.0, 1.25, half_span + 0.45)
	var tail_p := Vector3(-half_span - 0.45, 1.25, 0.0) if along_x else Vector3(0.0, 1.25, -half_span - 0.45)
	var end_sz := Vector3(1.4, 1.85, 2.1) if along_x else Vector3(2.1, 1.85, 1.4)
	_st_box(st, nose_p, end_sz, Vector3.ZERO, trim_col, MAT_BRASS, EM_NONE)
	_st_box(st, tail_p, end_sz, Vector3.ZERO, trim_col, MAT_BRASS, EM_NONE)
	var lamp_sz := Vector3(0.32, 0.65, 1.85) if along_x else Vector3(1.85, 0.65, 0.32)
	var nose_l := nose_p + (Vector3(0.68, -0.1, 0.0) if along_x else Vector3(0.0, -0.1, 0.68))
	var tail_l := tail_p - (Vector3(0.68, -0.1, 0.0) if along_x else Vector3(0.0, -0.1, 0.68))
	_st_box(st, nose_l, lamp_sz, Vector3.ZERO, head_col, MAT_GLASS, EM_HEADLIGHT)
	_st_box(st, tail_l, lamp_sz, Vector3.ZERO, tail_col, MAT_GLASS, EM_HEADLIGHT)

	st.generate_normals()
	return st.commit()


# --- 7. GPU-Driven Multi-Altitude Flying Traffic Streams --------------------

static func _build_sky_traffic(parent: Node3D, traffic_mat: ShaderMaterial, rng: RandomNumberGenerator) -> void:
	# 12 distinct multi-altitude aerial highways (overhead plaza lanes strictly y >= 29.0!).
	# Each lane: [center, half_travel_vec, craft_count, base_speed]
	var lanes := [
		# High overhead cross-plaza arterial lanes (strictly y >= 30.0!)
		[Vector3(0.0, 31.0, -34.0), Vector3(88.0, 0.0, 0.0), 16, 0.068],
		[Vector3(0.0, 36.5, -14.0), Vector3(-88.0, 0.0, 0.0), 14, 0.076],
		[Vector3(0.0, 49.0, -40.0), Vector3(92.0, 0.0, 0.0), 16, 0.084],
		[Vector3(0.0, 56.0, 8.0), Vector3(-86.0, 0.0, 0.0), 12, 0.070],
		# North canyon dense traffic rivers framing the Hologram & Basilica (strictly z < -61.5!)
		[Vector3(0.0, 19.5, -73.0), Vector3(96.0, 0.0, 0.0), 18, 0.082],
		[Vector3(0.0, 26.0, -76.5), Vector3(-96.0, 0.0, 0.0), 18, 0.090],
		[Vector3(0.0, 42.0, -78.5), Vector3(98.0, 0.0, 0.0), 16, 0.074],
		[Vector3(0.0, 62.0, -96.0), Vector3(-104.0, 0.0, 0.0), 16, 0.064],
		# East & West deep canyon vertical-deck traffic streams (strictly |x| >= 68!)
		[Vector3(-73.0, 14.0, -4.0), Vector3(0.0, 0.0, 74.0), 14, 0.078],
		[Vector3(-77.5, 29.0, -4.0), Vector3(0.0, 0.0, -74.0), 14, 0.082],
		[Vector3(73.0, 14.0, -4.0), Vector3(0.0, 0.0, -74.0), 14, 0.078],
		[Vector3(77.5, 29.0, -4.0), Vector3(0.0, 0.0, 74.0), 14, 0.082],
	]

	var frames: Array[Transform3D] = []
	var customs: Array[Color] = []
	var bounds := AABB(Vector3(-108.0, 10.0, -104.0), Vector3(216.0, 58.0, 182.0))

	for lane: Array in lanes:
		var c: Vector3 = lane[0]
		var half_v: Vector3 = lane[1]
		var cnt: int = int(lane[2])
		var spd: float = float(lane[3])
		var fwd := half_v.normalized()
		var up := Vector3.UP
		var side := fwd.cross(up).normalized()
		for i in cnt:
			var jitter_y := rng.randf_range(-1.4, 1.4)
			var jitter_s := rng.randf_range(-2.2, 2.2)
			var lc := c + up * jitter_y + side * jitter_s
			var xf := Transform3D(Basis(half_v, up, side), lc)
			frames.append(xf)
			var ph := fposmod(float(i) / float(cnt) + rng.randf_range(-0.03, 0.03), 1.0)
			var sp := spd * rng.randf_range(0.86, 1.18)
			var sz := rng.randf_range(0.78, 1.38)
			var pal := rng.randf()
			customs.append(Color(ph, sp, sz, pal))

	var mm := _spawn_multimesh(
		parent,
		"sky_traffic_streams",
		_unit_quad,
		traffic_mat,
		frames,
		[] as Array[Color],
		customs,
		false,
		Vector3.ZERO
	)
	mm.custom_aabb = bounds


# --- 8. Sweeping Midnight Skyline Searchlights ------------------------------

static func _build_searchlights(parent: Node3D, beam_mat: ShaderMaterial) -> Array:
	var beam_cyan := _build_colored_beam_mesh(Color(0.10, 0.90, 1.00, 0.85))
	var beam_mag := _build_colored_beam_mesh(Color(1.00, 0.16, 0.64, 0.85))
	var specs := [
		{"pos": Vector3(-34.0, 66.0, -70.0), "tilt": -0.34, "pitch": 0.12, "sz": 0.24, "sx": 0.14, "spd": 0.36, "ph": 0.4, "cyan": true},
		{"pos": Vector3(34.0, 68.0, -70.0), "tilt": 0.34, "pitch": 0.10, "sz": 0.26, "sx": 0.14, "spd": 0.32, "ph": 2.1, "cyan": false},
		{"pos": Vector3(-54.0, 58.0, -70.0), "tilt": -0.26, "pitch": 0.16, "sz": 0.20, "sx": 0.12, "spd": 0.28, "ph": 4.0, "cyan": false},
		{"pos": Vector3(54.0, 60.0, -70.0), "tilt": 0.26, "pitch": 0.16, "sz": 0.22, "sx": 0.12, "spd": 0.30, "ph": 5.2, "cyan": true},
		{"pos": Vector3(-74.0, 52.0, -18.0), "tilt": -0.42, "pitch": 0.08, "sz": 0.18, "sx": 0.16, "spd": 0.26, "ph": 1.3, "cyan": true},
		{"pos": Vector3(74.0, 54.0, -18.0), "tilt": 0.42, "pitch": 0.08, "sz": 0.18, "sx": 0.16, "spd": 0.29, "ph": 3.5, "cyan": false},
		{"pos": Vector3(-22.0, 74.0, -102.0), "tilt": -0.18, "pitch": 0.14, "sz": 0.22, "sx": 0.10, "spd": 0.24, "ph": 0.9, "cyan": false},
		{"pos": Vector3(22.0, 74.0, -102.0), "tilt": 0.18, "pitch": 0.14, "sz": 0.22, "sx": 0.10, "spd": 0.25, "ph": 2.8, "cyan": true},
	]
	var out := []
	for i in specs.size():
		var sp: Dictionary = specs[i]
		var pivot := Node3D.new()
		pivot.name = "searchlight_%d" % i
		pivot.position = sp.pos
		parent.add_child(pivot)

		var cone := MeshInstance3D.new()
		cone.mesh = beam_cyan if bool(sp.cyan) else beam_mag
		cone.material_override = beam_mat
		cone.scale = Vector3(7.5, 58.0, 7.5)
		cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pivot.add_child(cone)

		out.append({
			"pivot": pivot,
			"base_tilt": float(sp.tilt),
			"base_pitch": float(sp.pitch),
			"sweep_z": float(sp.sz),
			"sweep_x": float(sp.sx),
			"speed": float(sp.spd),
			"phase": float(sp.ph),
		})
	return out


# --- 9. Moving Street Rain, Canyon Rain Curtains & Neon-Lit Steam -----------

static func _build_rain_and_steam(
	parent: Node3D,
	rain_mat: ShaderMaterial,
	curtain_mat: ShaderMaterial,
	steam_mat: ShaderMaterial,
	rng: RandomNumberGenerator
) -> void:
	# A. 1400 GPU Camera-Wrapping Neon-Catching Street Rain Streaks (strictly non-obstructing near lens).
	var rain_count := 1400
	var r_frames: Array[Transform3D] = []
	var r_customs: Array[Color] = []
	r_frames.resize(rain_count)
	r_customs.resize(rain_count)
	for i in rain_count:
		r_frames[i] = Transform3D.IDENTITY
		r_customs[i] = Color(rng.randf(), rng.randf(), rng.randf(), rng.randf())
	var rain_mm := _spawn_multimesh(
		parent,
		"street_rain_volume",
		_unit_quad,
		rain_mat,
		r_frames,
		[] as Array[Color],
		r_customs,
		false,
		Vector3.ZERO
	)
	rain_mm.custom_aabb = AABB(Vector3(-85.0, -2.0, -85.0), Vector3(170.0, 65.0, 170.0))

	# B. Distant Neon-Lit Canyon Rain Curtains (14 translucent vertical rain veils outside playable rect).
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var curtain_specs := [
		[Vector3(-34.0, 32.0, -64.5), 42.0, 58.0, 0.0, 0.15],
		[Vector3(34.0, 32.0, -64.5), 42.0, 58.0, 0.0, 0.85],
		[Vector3(0.0, 38.0, -76.0), 68.0, 68.0, 0.0, 0.45],
		[Vector3(-42.0, 40.0, -92.0), 58.0, 72.0, 0.12, 0.80],
		[Vector3(42.0, 40.0, -92.0), 58.0, 72.0, -0.12, 0.20],
		[Vector3(-64.5, 28.0, -28.0), 48.0, 52.0, PI * 0.5, 0.78],
		[Vector3(-64.5, 28.0, 18.0), 48.0, 52.0, PI * 0.5, 0.22],
		[Vector3(64.5, 28.0, -28.0), 48.0, 52.0, -PI * 0.5, 0.25],
		[Vector3(64.5, 28.0, 18.0), 48.0, 52.0, -PI * 0.5, 0.82],
		[Vector3(0.0, 30.0, 53.5), 76.0, 54.0, PI, 0.50],
	]
	for idx in curtain_specs.size():
		var cs: Array = curtain_specs[idx]
		var center: Vector3 = cs[0]
		var cw: float = float(cs[1])
		var ch: float = float(cs[2])
		var yaw: float = float(cs[3])
		var pal: float = float(cs[4])
		var b := Basis(Vector3.UP, yaw)
		var col := Color(float(idx) / float(curtain_specs.size()), pal, 1.0, 1.0)
		var p00 := center + b * Vector3(-cw * 0.5, -ch * 0.5, 0.0)
		var p10 := center + b * Vector3(cw * 0.5, -ch * 0.5, 0.0)
		var p11 := center + b * Vector3(cw * 0.5, ch * 0.5, 0.0)
		var p01 := center + b * Vector3(-cw * 0.5, ch * 0.5, 0.0)
		_st_tri_uv_col(st, p00, p10, p11, Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), col)
		_st_tri_uv_col(st, p00, p11, p01, Vector2(0, 0), Vector2(1, 1), Vector2(0, 1), col)
	st.generate_normals()
	var curtain_mi := MeshInstance3D.new()
	curtain_mi.name = "canyon_rain_curtains"
	curtain_mi.mesh = st.commit()
	curtain_mi.material_override = curtain_mat
	curtain_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(curtain_mi)

	# C. 240 Billowing Street & Exhaust Steam Plumes rising along outer plaza grates, viaducts & towers!
	# Every emitter origin is strictly outside the playable rectangle!
	var vent_origins: Array[Vector3] = []
	# North rim grates & chasm exhausts (z = -62..-74)
	for x in range(-58, 60, 12):
		vent_origins.append(Vector3(float(x), -1.5, -62.5))
	for x: float in [-42.0, -22.0, 0.0, 22.0, 42.0]:
		vent_origins.append(Vector3(x, -6.5, -70.0))
	# West & East plaza-edge street steam grates (|x| = 63.5)
	for z in range(-50, 48, 14):
		vent_origins.append(Vector3(-63.5, -1.2, float(z)))
		vent_origins.append(Vector3(63.5, -1.2, float(z)))
	# South rim vents (z = +52.5)
	for x in range(-48, 52, 16):
		vent_origins.append(Vector3(float(x), -1.2, 52.5))
	# High-altitude tower condenser chimneys
	for hp: Vector3 in [
		Vector3(-34.0, 52.0, -70.0),
		Vector3(34.0, 54.0, -70.0),
		Vector3(-68.0, 38.0, -24.0),
		Vector3(68.0, 38.0, -24.0),
	]:
		vent_origins.append(hp)

	var s_frames: Array[Transform3D] = []
	var s_customs: Array[Color] = []
	var puffs_per_vent := 6
	for v_idx in vent_origins.size():
		var origin := vent_origins[v_idx]
		var tint_id := fposmod(float(v_idx) * 0.37, 1.0)
		for p in puffs_per_vent:
			var jitter := Vector3(rng.randf_range(-1.2, 1.2), rng.randf_range(-0.4, 0.8), rng.randf_range(-1.2, 1.2))
			s_frames.append(Transform3D(Basis.IDENTITY, origin + jitter))
			var ph := fposmod(float(p) / float(puffs_per_vent) + rng.randf_range(0.0, 0.14), 1.0)
			var spd := rng.randf_range(0.09, 0.17)
			var sz := rng.randf_range(3.6, 6.8) if origin.y < 10.0 else rng.randf_range(5.0, 8.5)
			s_customs.append(Color(ph, spd, sz, tint_id))

	var steam_mm := _spawn_multimesh(
		parent,
		"street_steam_plumes",
		_unit_quad,
		steam_mat,
		s_frames,
		[] as Array[Color],
		s_customs,
		false,
		Vector3(8.0, 18.0, 8.0)
	)
	steam_mm.custom_aabb = AABB(Vector3(-92.0, -14.0, -92.0), Vector3(184.0, 96.0, 168.0))


# --- Neon Sign Placement Helper ---------------------------------------------

static func _add_neon_sign(
	sec: Dictionary,
	center: Vector3,
	yaw: float,
	size: Vector2,
	style: float,
	palette: float,
	sector_id: float,
	seed_val: float
) -> void:
	var b := Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3(size.x, size.y, 1.0))
	sec.sign_frames.append(Transform3D(b, center))
	sec.sign_colors.append(Color(1.0, 1.0, 1.0, 1.0))
	sec.sign_customs.append(Color(style, palette, sector_id, seed_val))


# --- Sector SurfaceTool Primitives ------------------------------------------

static func _sec_box(
	sec: Dictionary,
	center: Vector3,
	size: Vector3,
	rot_euler: Vector3,
	col: Color,
	mat_type: float,
	em_mode: float
) -> void:
	sec.has_geo = true
	_st_box(sec.st, center, size, rot_euler, col, mat_type, em_mode)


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
	_st_cyl(sec.st, center, r_bot, r_top, height, segs, rot_euler, col, mat_type, em_mode)


static func _sec_strut(
	sec: Dictionary,
	p0: Vector3,
	p1: Vector3,
	rad: float,
	col: Color,
	mat_type: float,
	em_mode: float
) -> void:
	sec.has_geo = true
	_st_strut(sec.st, p0, p1, rad, col, mat_type, em_mode)


static func _sec_ring_h(
	sec: Dictionary,
	center: Vector3,
	radius: float,
	rad_tube: float,
	segs: int,
	col: Color,
	mat_type: float,
	em_mode: float
) -> void:
	sec.has_geo = true
	for i in segs:
		var a0 := TAU * float(i) / float(segs)
		var a1 := TAU * float(i + 1) / float(segs)
		var p0 := center + Vector3(cos(a0) * radius, 0.0, sin(a0) * radius)
		var p1 := center + Vector3(cos(a1) * radius, 0.0, sin(a1) * radius)
		_st_strut(sec.st, p0, p1, rad_tube, col, mat_type, em_mode)


static func _sec_ring_v_z(
	sec: Dictionary,
	center: Vector3,
	radius: float,
	rad_tube: float,
	segs: int,
	col: Color,
	mat_type: float,
	em_mode: float
) -> void:
	sec.has_geo = true
	for i in segs:
		var a0 := TAU * float(i) / float(segs)
		var a1 := TAU * float(i + 1) / float(segs)
		var p0 := center + Vector3(cos(a0) * radius, sin(a0) * radius, 0.0)
		var p1 := center + Vector3(cos(a1) * radius, sin(a1) * radius, 0.0)
		_st_strut(sec.st, p0, p1, rad_tube, col, mat_type, em_mode)


static func _sec_pointed_arch_z(
	sec: Dictionary,
	base_center: Vector3,
	span_w: float,
	height: float,
	tube_r: float,
	col: Color,
	mat_type: float,
	em_mode: float
) -> void:
	# Pointed Neo-Gothic lancet arch lying in XY plane facing +Z.
	sec.has_geo = true
	var hw := span_w * 0.5
	var spring_y := height * 0.52
	var steps := 6
	for sx: float in [-1.0, 1.0]:
		var prev := base_center + Vector3(sx * hw, 0.0, 0.0)
		var spring := base_center + Vector3(sx * hw, spring_y, 0.0)
		_st_strut(sec.st, prev, spring, tube_r, col, mat_type, em_mode)
		prev = spring
		for i in range(1, steps + 1):
			var t := float(i) / float(steps)
			var px := sx * hw * (1.0 - pow(t, 1.25))
			var py := spring_y + (height - spring_y) * sin(t * PI * 0.5)
			var cur := base_center + Vector3(px, py, 0.0)
			_st_strut(sec.st, prev, cur, tube_r, col, mat_type, em_mode)
			prev = cur


static func _sec_pointed_arch_x(
	sec: Dictionary,
	base_center: Vector3,
	span_z: float,
	height: float,
	tube_r: float,
	col: Color,
	mat_type: float,
	em_mode: float
) -> void:
	# Pointed Neo-Gothic lancet arch lying in YZ plane facing ±X.
	sec.has_geo = true
	var hz := span_z * 0.5
	var spring_y := height * 0.52
	var steps := 5
	for sz: float in [-1.0, 1.0]:
		var prev := base_center + Vector3(0.0, 0.0, sz * hz)
		var spring := base_center + Vector3(0.0, spring_y, sz * hz)
		_st_strut(sec.st, prev, spring, tube_r, col, mat_type, em_mode)
		prev = spring
		for i in range(1, steps + 1):
			var t := float(i) / float(steps)
			var pz := sz * hz * (1.0 - pow(t, 1.25))
			var py := spring_y + (height - spring_y) * sin(t * PI * 0.5)
			var cur := base_center + Vector3(0.0, py, pz)
			_st_strut(sec.st, prev, cur, tube_r, col, mat_type, em_mode)
			prev = cur


static func _sec_catenary(
	sec: Dictionary,
	p0: Vector3,
	p1: Vector3,
	sag: float,
	rad: float,
	segs: int
) -> void:
	sec.has_geo = true
	var uv2 := Vector2(MAT_CABLE, EM_NONE)
	var prev := p0
	var prev_sway := 0.0
	for i in range(1, segs + 1):
		var t := float(i) / float(segs)
		var arch := 4.0 * t * (1.0 - t)
		var cur := p0.lerp(p1, t) - Vector3(0.0, sag * arch, 0.0)
		var cur_sway := arch
		var c0 := Color(0.75, 0.80, 0.90, prev_sway)
		var c1 := Color(0.75, 0.80, 0.90, cur_sway)
		_st_wire_seg(sec.st, prev, cur, rad, c0, c1, uv2)
		prev = cur
		prev_sway = cur_sway


# --- Low-Level SurfaceTool Mesh Builders ------------------------------------

static func _st_strut(
	st: SurfaceTool,
	p0: Vector3,
	p1: Vector3,
	rad: float,
	col: Color,
	mat_type: float,
	em_mode: float
) -> void:
	var d := p1 - p0
	var length := d.length()
	if length < 0.001:
		return
	var up := d / length
	var ref := Vector3.UP if absf(up.y) < 0.92 else Vector3.RIGHT
	var side := up.cross(ref).normalized() * rad
	var fwd := side.cross(up).normalized() * rad
	var uv2 := Vector2(mat_type, em_mode)
	var ring0 := [p0 - side - fwd, p0 + side - fwd, p0 + side + fwd, p0 - side + fwd]
	var ring1 := [p1 - side - fwd, p1 + side - fwd, p1 + side + fwd, p1 - side + fwd]
	for i in 4:
		var ni := (i + 1) % 4
		_st_tri_mat(st, ring0[i], ring1[i], ring1[ni], col, uv2)
		_st_tri_mat(st, ring0[i], ring1[ni], ring0[ni], col, uv2)


static func _st_wire_seg(
	st: SurfaceTool,
	p0: Vector3,
	p1: Vector3,
	rad: float,
	col0: Color,
	col1: Color,
	uv2: Vector2
) -> void:
	var d := p1 - p0
	var length := d.length()
	if length < 0.001:
		return
	var up := d / length
	var ref := Vector3.UP if absf(up.y) < 0.92 else Vector3.RIGHT
	var side := up.cross(ref).normalized() * rad
	var fwd := side.cross(up).normalized() * rad
	var r0 := [p0 + side, p0 - side * 0.5 + fwd * 0.866, p0 - side * 0.5 - fwd * 0.866]
	var r1 := [p1 + side, p1 - side * 0.5 + fwd * 0.866, p1 - side * 0.5 - fwd * 0.866]
	for i in 3:
		var ni := (i + 1) % 3
		st.set_color(col0); st.set_uv2(uv2); st.add_vertex(r0[i])
		st.set_color(col1); st.set_uv2(uv2); st.add_vertex(r1[i])
		st.set_color(col1); st.set_uv2(uv2); st.add_vertex(r1[ni])
		st.set_color(col0); st.set_uv2(uv2); st.add_vertex(r0[i])
		st.set_color(col1); st.set_uv2(uv2); st.add_vertex(r1[ni])
		st.set_color(col0); st.set_uv2(uv2); st.add_vertex(r0[ni])


static func _st_box(
	st: SurfaceTool,
	center: Vector3,
	size: Vector3,
	rot_euler: Vector3,
	col: Color,
	mat_type: float,
	em_mode: float
) -> void:
	var b := Basis.from_euler(rot_euler)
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


static func _st_quad_mat(
	st: SurfaceTool,
	a: Vector3,
	b: Vector3,
	c: Vector3,
	d: Vector3,
	col: Color,
	uv2: Vector2
) -> void:
	_st_tri_mat(st, a, b, c, col, uv2)
	_st_tri_mat(st, a, c, d, col, uv2)


static func _st_tri_mat(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, col: Color, uv2: Vector2) -> void:
	for p: Vector3 in [a, b, c]:
		st.set_color(col)
		st.set_uv2(uv2)
		st.add_vertex(p)


static func _st_quad_uv(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	_st_tri_uv_col(st, a, b, c, Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), col)
	_st_tri_uv_col(st, a, c, d, Vector2(0, 0), Vector2(1, 1), Vector2(0, 1), col)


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


# --- MultiMesh & Utility Helpers --------------------------------------------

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


static func _normalize_phase(phase: String) -> String:
	var p := phase.strip_edges().to_lower()
	match p:
		"blackout", "outage", "dark", "surge", "brownout":
			return "blackout"
		"free", "finale", "liberated", "open", "awake":
			return "free"
		_:
			return "live"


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
