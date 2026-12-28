extends RefCounted

## Chapter V, Orchard of Voices: procedural living orchard canopy, twisted trunks,
## autumn copper/crimson foliage, phase-reactive hanging voice fruits, drifting
## twilight pollen, exterior corner groves, and distant silhouette ridges.
##
## Noncolliding scenery only (no PhysicsBody3D, CollisionShape3D, Area3D, Light3D,
## or floor meshes). Runtime shader handles live in root metadata "orchard_canopy".

const Visuals = preload("res://scripts/visuals.gd")
const FOLIAGE_SHADER := preload("res://shaders/orchard_canopy.gdshader")
const SHADE_SHADER := preload("res://shaders/orchard_shade.gdshader")
const META := "orchard_canopy"

const HUB_TREES: Array[Vector3] = [
	Vector3(-8.0, 0.0, -8.0),
	Vector3(8.0, 0.0, -8.0),
	Vector3(-8.0, 0.0, 8.0),
	Vector3(8.0, 0.0, 8.0),
]
const APPROACH_TREES: Array[Vector3] = [
	Vector3(-6.0, 0.0, 19.0),
	Vector3(6.0, 0.0, 19.0),
	Vector3(-6.0, 0.0, 26.0),
	Vector3(6.0, 0.0, 26.0),
	Vector3(-6.0, 0.0, 33.0),
	Vector3(6.0, 0.0, 33.0),
]

const TRUNK_COLLAR_R := 0.78
const CLEARANCE_Y := 3.10
const FRUIT_MIN_Y := 3.25
const LEAF_MIN_Y := 3.35
## One leaf cluster in this many throws a shadow, that much wider.
const SHADE_EVERY := 3
const SHADE_WIDER := 1.45

# Open exterior corner groves: strictly |x| > 20 and |z| > 19, inside x[-65,65] z[-65,40].
const CORNER_TREES: Array[Vector3] = [
	# North-West corner
	Vector3(-27.0, 0.0, -25.5),
	Vector3(-36.5, 0.0, -29.0),
	Vector3(-48.0, 0.0, -26.5),
	Vector3(-29.0, 0.0, -40.5),
	Vector3(-43.0, 0.0, -44.5),
	Vector3(-55.0, 0.0, -52.0),
	# North-East corner
	Vector3(27.0, 0.0, -25.5),
	Vector3(36.5, 0.0, -29.0),
	Vector3(48.0, 0.0, -26.5),
	Vector3(29.0, 0.0, -40.5),
	Vector3(43.0, 0.0, -44.5),
	Vector3(55.0, 0.0, -52.0),
	# South-West corner
	Vector3(-26.5, 0.0, 25.0),
	Vector3(-37.0, 0.0, 28.5),
	Vector3(-49.0, 0.0, 25.5),
	Vector3(-54.5, 0.0, 33.5),
	# South-East corner
	Vector3(26.5, 0.0, 25.0),
	Vector3(37.0, 0.0, 28.5),
	Vector3(49.0, 0.0, 25.5),
	Vector3(54.5, 0.0, 33.5),
]

const FRUIT_SHADER_CODE := """shader_type spatial;
render_mode cull_back;

uniform float wind_time = 0.0;
uniform float wind_strength = 1.0;
uniform float phase_time = 0.0;
uniform float warning_energy = 0.0;
uniform float chorus_energy = 0.0;

varying float v_body;
varying float v_belly;
varying float v_phase;
varying float v_dist;

void vertex() {
	v_body = UV2.x;
	v_belly = UV2.y;
	v_phase = INSTANCE_CUSTOM.x;
	v_dist = INSTANCE_CUSTOM.y;
	float sway_amp = INSTANCE_CUSTOM.z;

	float t = wind_time + TIME * 0.25;
	float tremor = sin(t * 7.8 + v_phase * 5.1) * (0.018 * warning_energy + 0.012 * chorus_energy);
	float ax = (sin(t * 1.42 + v_phase) * 0.085 * sway_amp * wind_strength) + tremor;
	float az = (cos(t * 1.18 + v_phase * 1.37) * 0.072 * sway_amp * wind_strength) - tremor * 0.7;

	// Pendulum rotation around branch attachment (local y = 0).
	float cx = cos(ax);
	float sx = sin(ax);
	float cz = cos(az);
	float sz = sin(az);

	vec3 p = VERTEX;
	p = vec3(p.x, p.y * cx - p.z * sx, p.y * sx + p.z * cx);
	p = vec3(p.x * cz - p.y * sz, p.x * sz + p.y * cz, p.z);
	VERTEX = p;

	vec3 n = NORMAL;
	n = vec3(n.x, n.y * cx - n.z * sx, n.y * sx + n.z * cx);
	n = vec3(n.x * cz - n.y * sz, n.x * sz + n.y * cz, n.z);
	NORMAL = normalize(n);
}

void fragment() {
	if (v_body < 0.5) {
		ALBEDO = vec3(0.22, 0.14, 0.10);
		ROUGHNESS = 0.74;
		METALLIC = 0.22;
		EMISSION = vec3(0.0);
	} else {
		float t = phase_time + TIME * 0.35;
		float calm_pulse = 0.76 + 0.24 * sin(t * 1.35 + v_phase);
		float warn_wave = 0.55 + 0.45 * pow(0.5 + 0.5 * sin(t * 4.6 - v_dist * 3.4 + v_phase * 1.9), 2.0);
		float chorus_wave = 0.72 + 0.42 * sin(t * 3.8 - v_dist * 5.2 + v_phase * 0.75)
			+ 0.24 * sin(t * 7.4 + v_phase * 2.1);

		float fresnel = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 2.1);
		float core_shape = mix(0.42, 1.12, v_belly) + fresnel * 0.55;

		vec3 calm_col = COLOR.rgb * vec3(1.05, 0.78, 0.42);
		vec3 warn_col = mix(vec3(1.0, 0.42, 0.16), vec3(0.72, 0.96, 0.78), fresnel * 0.55);
		vec3 chorus_col = mix(vec3(1.0, 0.80, 0.38), vec3(1.0, 0.96, 0.84), clamp(fresnel * 0.65 + 0.35 * v_belly, 0.0, 1.0));

		vec3 col = calm_col;
		col = mix(col, warn_col, warning_energy);
		col = mix(col, chorus_col, chorus_energy);

		float intensity = calm_pulse * 1.48;
		intensity = mix(intensity, warn_wave * 3.15, warning_energy);
		intensity = mix(intensity, max(1.6, chorus_wave) * 5.4, chorus_energy);

		ALBEDO = col * 0.72;
		ROUGHNESS = 0.18;
		SPECULAR = 0.78;
		EMISSION = col * core_shape * intensity;
	}
}
"""

const HALO_SHADER_CODE := """shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;

uniform float wind_time = 0.0;
uniform float wind_strength = 1.0;
uniform float phase_time = 0.0;
uniform float warning_energy = 0.0;
uniform float chorus_energy = 0.0;

varying float v_phase;
varying float v_dist;

void vertex() {
	v_phase = INSTANCE_CUSTOM.x;
	v_dist = INSTANCE_CUSTOM.y;
	float sway_amp = INSTANCE_CUSTOM.z;
	float drop_len = INSTANCE_CUSTOM.w;

	float t = wind_time + TIME * 0.25;
	float ax = sin(t * 1.42 + v_phase) * 0.085 * sway_amp * wind_strength;
	float az = cos(t * 1.18 + v_phase * 1.37) * 0.072 * sway_amp * wind_strength;

	vec3 world_anchor = MODEL_MATRIX[3].xyz;
	vec3 bx = normalize(MODEL_MATRIX[0].xyz);
	vec3 by = normalize(MODEL_MATRIX[1].xyz);
	vec3 bz = normalize(MODEL_MATRIX[2].xyz);
	vec3 local_swing = vec3(cos(ax) * sin(az) * drop_len, (1.0 - cos(ax) * cos(az)) * drop_len, -sin(ax) * drop_len);
	vec3 swing_offset = bx * local_swing.x + by * local_swing.y + bz * local_swing.z;
	vec3 center = world_anchor + swing_offset;

	float halo_scale = (0.82 + 0.30 * warning_energy + 0.72 * chorus_energy) * length(MODEL_MATRIX[0].xyz);
	vec3 cam_right = normalize(INV_VIEW_MATRIX[0].xyz);
	vec3 cam_up = normalize(INV_VIEW_MATRIX[1].xyz);
	vec3 world_pos = center + (cam_right * VERTEX.x + cam_up * VERTEX.y) * halo_scale;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world_pos, 1.0);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r2 = dot(p, p);
	if (r2 > 1.0) {
		discard;
	}
	float glow = exp(-r2 * 4.8) * (1.0 - smoothstep(0.60, 1.0, r2));

	float t = phase_time + TIME * 0.35;
	float calm_pulse = 0.78 + 0.22 * sin(t * 1.35 + v_phase);
	float warn_pulse = 0.58 + 0.42 * pow(0.5 + 0.5 * sin(t * 4.6 - v_dist * 3.4 + v_phase * 1.9), 2.0);
	float chorus_pulse = 0.78 + 0.38 * sin(t * 3.8 - v_dist * 5.2 + v_phase * 0.75);

	vec3 col = mix(COLOR.rgb * vec3(1.0, 0.74, 0.36), vec3(1.0, 0.50, 0.22), warning_energy);
	col = mix(col, vec3(1.0, 0.90, 0.64), chorus_energy);

	float strength = calm_pulse * 0.42;
	strength = mix(strength, warn_pulse * 0.85, warning_energy);
	strength = mix(strength, chorus_pulse * 1.65, chorus_energy);

	ALBEDO = col * strength;
	ALPHA = clamp(glow, 0.0, 1.0);
}
"""

const POLLEN_SHADER_CODE := """shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;

uniform float wind_time = 0.0;
uniform float warning_energy = 0.0;
uniform float chorus_energy = 0.0;

varying float v_alpha;
varying float v_warmth;

void vertex() {
	float seed = INSTANCE_CUSTOM.x;
	float speed = INSTANCE_CUSTOM.y;
	float size = INSTANCE_CUSTOM.z;
	v_warmth = INSTANCE_CUSTOM.w;

	float t = wind_time * 0.55 + TIME * 0.22;
	vec3 base = MODEL_MATRIX[3].xyz;

	// Toroidal vertical drift + lazy orchard swirl.
	float cycle = fract(seed * 0.137 + t * speed * 0.065);
	float y_span = 9.8;
	float y = 1.05 + cycle * y_span;
	float env = smoothstep(0.0, 0.16, cycle) * (1.0 - smoothstep(0.80, 1.0, cycle));

	float swirl_x = sin(t * 0.68 + seed * 3.1 + y * 0.35) * 1.85 + cos(t * 0.29 + seed) * 1.1;
	float swirl_z = cos(t * 0.57 + seed * 2.4 + y * 0.28) * 1.85 + sin(t * 0.34 - seed) * 1.1;
	vec3 center = vec3(base.x + swirl_x, y, base.z + swirl_z);

	float twinkle = 0.48 + 0.52 * pow(0.5 + 0.5 * sin(t * 3.6 + seed * 11.3), 1.6);
	v_alpha = env * twinkle * (0.68 + 0.24 * warning_energy + 0.58 * chorus_energy);

	float s = size * (0.85 + 0.35 * twinkle + 0.22 * chorus_energy);
	vec3 cam_right = normalize(INV_VIEW_MATRIX[0].xyz);
	vec3 cam_up = normalize(INV_VIEW_MATRIX[1].xyz);
	vec3 world_pos = center + (cam_right * VERTEX.x + cam_up * VERTEX.y) * s;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world_pos, 1.0);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r2 = dot(p, p);
	if (r2 > 1.0) {
		discard;
	}
	float dot_soft = exp(-r2 * 4.8) * (1.0 - smoothstep(0.55, 1.0, r2));

	// Blue-green twilight catching suspended pollen, warming gold during chorus.
	vec3 twilight_pollen = mix(vec3(0.42, 0.96, 0.88), vec3(0.76, 0.98, 0.82), v_warmth);
	vec3 chorus_pollen = vec3(1.0, 0.86, 0.54);
	vec3 col = mix(twilight_pollen, chorus_pollen, clamp(chorus_energy * 0.72 + v_warmth * 0.22, 0.0, 1.0));
	col = mix(col, vec3(0.92, 0.72, 0.44), warning_energy * 0.35);

	ALBEDO = col * (1.35 + 0.45 * warning_energy + 1.05 * chorus_energy);
	ALPHA = clamp(dot_soft * v_alpha, 0.0, 1.0);
}
"""

const FALLING_LEAF_SHADER_CODE := """shader_type spatial;
render_mode cull_disabled;

uniform float wind_time = 0.0;
uniform float wind_strength = 1.0;
uniform float warning_energy = 0.0;
uniform float chorus_energy = 0.0;

varying float v_vis;

void vertex() {
	float seed = INSTANCE_CUSTOM.x;
	float fall_speed = INSTANCE_CUSTOM.y;
	float radius = INSTANCE_CUSTOM.z;
	float spin = INSTANCE_CUSTOM.w;

	float t = wind_time * 0.65 + TIME * 0.25;
	float cycle = fract(seed * 0.193 + t * fall_speed * 0.075);
	float env = smoothstep(0.0, 0.12, cycle) * (1.0 - smoothstep(0.84, 1.0, cycle));
	v_vis = env;

	// Spiral downward from canopy (~9.4m) fading out gently above floor (~0.55m).
	float y = mix(9.4, 0.55, cycle);
	float spiral = t * 1.15 * spin + seed * 4.2;
	float drift_x = cos(spiral) * radius + sin(t * 0.45 + seed) * 0.9 * wind_strength;
	float drift_z = sin(spiral * 0.87) * radius + cos(t * 0.39 + seed * 1.3) * 0.9 * wind_strength;

	// 3-axis flutter tumble.
	float rx = t * 2.4 * spin + seed * 3.1;
	float ry = t * 1.9 + seed * 5.7;
	float rz = sin(t * 3.1 + seed) * 1.1;

	vec3 p = VERTEX * env;
	float cx = cos(rx); float sx = sin(rx);
	float cy = cos(ry); float sy = sin(ry);
	float cz = cos(rz); float sz = sin(rz);
	p = vec3(p.x, p.y * cx - p.z * sx, p.y * sx + p.z * cx);
	p = vec3(p.x * cy + p.z * sy, p.y, -p.x * sy + p.z * cy);
	p = vec3(p.x * cz - p.y * sz, p.x * sz + p.y * cz, p.z);

	vec3 n = NORMAL;
	n = vec3(n.x, n.y * cx - n.z * sx, n.y * sx + n.z * cx);
	n = vec3(n.x * cy + n.z * sy, n.y, -n.x * sy + n.z * cy);
	n = vec3(n.x * cz - n.y * sz, n.x * sz + n.y * cz, n.z);
	NORMAL = normalize(n);

	VERTEX = vec3(drift_x, y, drift_z) + p;
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	// Pointed lanceolate autumn leaf silhouette.
	float half_w = max(0.0, (1.0 - q.y * q.y) * (0.58 - 0.16 * q.y));
	float blade = step(abs(q.x), half_w);
	ALPHA = blade * v_vis;
	ALPHA_SCISSOR_THRESHOLD = 0.35;

	float vein = smoothstep(0.06, 0.0, abs(q.x));
	vec3 col = COLOR.rgb * mix(1.0, 0.68, vein * 0.55);
	ALBEDO = col;
	ROUGHNESS = 0.62;
	BACKLIGHT = col * vec3(0.45, 0.22, 0.08);
	EMISSION = col * (0.08 + 0.16 * warning_energy + 0.36 * chorus_energy);
}
"""

static var _bark_tex: ImageTexture
static var _bark_nrm: ImageTexture
static var _leaf_tex: ImageTexture
static var _foliage_mesh: ArrayMesh
static var _shade_mesh: ArrayMesh
static var _fruit_mesh: ArrayMesh
static var _halo_mesh: QuadMesh
static var _pollen_mesh: QuadMesh
static var _falling_leaf_mesh: QuadMesh
static var _vista_trunk_mesh: ArrayMesh
static var _vista_crown_mesh: ArrayMesh
static var _fruit_shader: Shader
static var _halo_shader: Shader
static var _pollen_shader: Shader
static var _falling_leaf_shader: Shader


# --- Public API -------------------------------------------------------------

static func build(game, root: Node3D, _st: Dictionary) -> void:
	if not is_instance_valid(root):
		return
	_ensure_cached_assets()

	var container := Node3D.new()
	container.name = "orchard_canopy"
	root.add_child(container)

	var rng := RandomNumberGenerator.new()
	rng.seed = 50711

	var foliage_frames: Array[Transform3D] = []
	var foliage_colors: Array[Color] = []
	var foliage_custom: Array[Color] = []
	var fruit_frames: Array[Transform3D] = []
	var fruit_colors: Array[Color] = []
	var fruit_custom: Array[Color] = []
	var halo_frames: Array[Transform3D] = []
	var halo_colors: Array[Color] = []
	var halo_custom: Array[Color] = []

	# 1. Hero trees: 4 grand hub patriarchs + 6 vaulted approach avenue trees.
	var hero_st := SurfaceTool.new()
	hero_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in HUB_TREES.size():
		_build_hero_tree(
			hero_st, HUB_TREES[i], true, i, rng,
			foliage_frames, foliage_colors, foliage_custom,
			fruit_frames, fruit_colors, fruit_custom,
			halo_frames, halo_colors, halo_custom
		)
	for i in APPROACH_TREES.size():
		_build_hero_tree(
			hero_st, APPROACH_TREES[i], false, i, rng,
			foliage_frames, foliage_colors, foliage_custom,
			fruit_frames, fruit_colors, fruit_custom,
			halo_frames, halo_colors, halo_custom
		)
	var hero_mesh := hero_st.commit()

	var bark_mat := _make_bark_material()
	var hero_node := MeshInstance3D.new()
	hero_node.name = "hero_trunks"
	hero_node.mesh = hero_mesh
	hero_node.material_override = bark_mat
	container.add_child(hero_node)

	# 2. Exterior corner orchard groves (|x| > 20 and |z| > 19, inside playable box).
	var corner_st := SurfaceTool.new()
	corner_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in CORNER_TREES.size():
		_build_corner_tree(
			corner_st, CORNER_TREES[i], i, rng,
			foliage_frames, foliage_colors, foliage_custom,
			fruit_frames, fruit_colors, fruit_custom,
			halo_frames, halo_colors, halo_custom
		)
	var corner_mesh := corner_st.commit()
	var corner_node := MeshInstance3D.new()
	corner_node.name = "corner_trunks"
	corner_node.mesh = corner_mesh
	corner_node.material_override = bark_mat
	container.add_child(corner_node)

	# 3. Rich swaying copper/crimson autumn foliage clusters (one MultiMesh per tree).
	var foliage_mat := ShaderMaterial.new()
	foliage_mat.shader = FOLIAGE_SHADER
	foliage_mat.set_shader_parameter("leaf_tex", _leaf_tex)
	foliage_mat.set_shader_parameter("wind_time", 0.0)
	foliage_mat.set_shader_parameter("wind_strength", 1.0)
	foliage_mat.set_shader_parameter("warning_energy", 0.0)
	foliage_mat.set_shader_parameter("chorus_energy", 0.0)
	var shade_mat := ShaderMaterial.new()
	shade_mat.shader = SHADE_SHADER
	_spawn_crowns(container, foliage_mat, shade_mat, foliage_frames, foliage_colors, foliage_custom)

	# 4. Shining hanging voice fruits + soft luminous twilight halos.
	var fruit_mat := ShaderMaterial.new()
	fruit_mat.shader = _fruit_shader
	var halo_mat := ShaderMaterial.new()
	halo_mat.shader = _halo_shader
	_spawn_multimesh(
		container, "voice_fruits", _fruit_mesh, fruit_mat,
		fruit_frames, fruit_colors, fruit_custom, true, 1.4
	)
	_spawn_multimesh(
		container, "voice_fruit_halos", _halo_mesh, halo_mat,
		halo_frames, halo_colors, halo_custom, false, 1.8
	)

	# 5. Drifting twilight pollen & spiraling falling autumn leaves.
	var pollen_mat := ShaderMaterial.new()
	pollen_mat.shader = _pollen_shader
	_build_drifting_pollen(container, pollen_mat, rng)

	var falling_leaf_mat := ShaderMaterial.new()
	falling_leaf_mat.shader = _falling_leaf_shader
	_build_drifting_leaves(container, falling_leaf_mat, rng)

	# 6. Atmospheric distant silhouette landscape (strictly outside x±65, z[-65,40]).
	_build_distant_vista(container, rng)

	var runtime := {
		"container": container,
		"foliage_mat": foliage_mat,
		"shade_mat": shade_mat,
		"fruit_mat": fruit_mat,
		"halo_mat": halo_mat,
		"pollen_mat": pollen_mat,
		"falling_leaf_mat": falling_leaf_mat,
		"wind_time": 0.0,
		"phase_time": 0.0,
		"warning_energy": 0.0,
		"chorus_energy": 0.0,
		"wind_strength": 1.0,
		"phase": "calm",
	}
	root.set_meta(META, runtime)
	if game != null and game is Object:
		var lr = game.get("level_root")
		if lr is Node3D and is_instance_valid(lr) and lr != root:
			lr.set_meta(META, runtime)


static func step(game, _st: Dictionary, delta: float, phase: String) -> void:
	var runtime := _resolve_runtime(game)
	if runtime.is_empty():
		return
	var container: Node3D = runtime.get("container")
	if not is_instance_valid(container):
		return

	var dt := clampf(delta, 0.0, 0.25)
	var p := phase.strip_edges().to_lower()
	var target_warn := 1.0 if p == "warning" else 0.0
	var target_chorus := 1.0 if p == "chorus" else 0.0
	var target_wind := 1.48 if p == "warning" else (1.30 if p == "chorus" else 1.0)
	var wind_rate := 1.65 if p == "warning" else (1.38 if p == "chorus" else 0.92)
	var phase_rate := 1.55 if p == "warning" else (1.75 if p == "chorus" else 0.90)

	var blend := clampf(dt * 3.2, 0.0, 1.0)
	runtime.warning_energy = lerpf(float(runtime.warning_energy), target_warn, blend)
	runtime.chorus_energy = lerpf(float(runtime.chorus_energy), target_chorus, blend)
	runtime.wind_strength = lerpf(float(runtime.wind_strength), target_wind, blend)
	runtime.wind_time = float(runtime.wind_time) + dt * wind_rate
	runtime.phase_time = float(runtime.phase_time) + dt * phase_rate
	runtime.phase = p

	var warn_e: float = runtime.warning_energy
	var chor_e: float = runtime.chorus_energy
	var w_time: float = runtime.wind_time
	var p_time: float = runtime.phase_time
	var w_str: float = runtime.wind_strength

	for leaves: ShaderMaterial in [runtime.foliage_mat, runtime.shade_mat]:
		leaves.set_shader_parameter("wind_time", w_time)
		leaves.set_shader_parameter("wind_strength", w_str)
		leaves.set_shader_parameter("warning_energy", warn_e)
		leaves.set_shader_parameter("chorus_energy", chor_e)

	var fruit_mat: ShaderMaterial = runtime.fruit_mat
	fruit_mat.set_shader_parameter("wind_time", w_time)
	fruit_mat.set_shader_parameter("wind_strength", w_str)
	fruit_mat.set_shader_parameter("phase_time", p_time)
	fruit_mat.set_shader_parameter("warning_energy", warn_e)
	fruit_mat.set_shader_parameter("chorus_energy", chor_e)

	var halo_mat: ShaderMaterial = runtime.halo_mat
	halo_mat.set_shader_parameter("wind_time", w_time)
	halo_mat.set_shader_parameter("wind_strength", w_str)
	halo_mat.set_shader_parameter("phase_time", p_time)
	halo_mat.set_shader_parameter("warning_energy", warn_e)
	halo_mat.set_shader_parameter("chorus_energy", chor_e)

	var pollen_mat: ShaderMaterial = runtime.pollen_mat
	pollen_mat.set_shader_parameter("wind_time", w_time)
	pollen_mat.set_shader_parameter("warning_energy", warn_e)
	pollen_mat.set_shader_parameter("chorus_energy", chor_e)

	var falling_leaf_mat: ShaderMaterial = runtime.falling_leaf_mat
	falling_leaf_mat.set_shader_parameter("wind_time", w_time)
	falling_leaf_mat.set_shader_parameter("wind_strength", w_str)
	falling_leaf_mat.set_shader_parameter("warning_energy", warn_e)
	falling_leaf_mat.set_shader_parameter("chorus_energy", chor_e)


static func _resolve_runtime(game) -> Dictionary:
	if game == null:
		return {}
	if game is Node3D and is_instance_valid(game) and game.has_meta(META):
		return game.get_meta(META)
	if game is Object:
		var lr = game.get("level_root")
		if lr is Node3D and is_instance_valid(lr) and lr.has_meta(META):
			return lr.get_meta(META)
	return {}


# --- Hero & Exterior Corner Organic Tree Construction -----------------------

static func _build_hero_tree(
	st: SurfaceTool,
	anchor: Vector3,
	is_hub: bool,
	idx: int,
	rng: RandomNumberGenerator,
	foliage_frames: Array[Transform3D],
	foliage_colors: Array[Color],
	foliage_custom: Array[Color],
	fruit_frames: Array[Transform3D],
	fruit_colors: Array[Color],
	fruit_custom: Array[Color],
	halo_frames: Array[Transform3D],
	halo_colors: Array[Color],
	halo_custom: Array[Color]
) -> void:
	var fork_h := rng.randf_range(3.75, 4.18) if is_hub else rng.randf_range(3.52, 3.92)
	var base_r := 0.66 if is_hub else 0.58
	var fork_r := 0.44 if is_hub else 0.37
	var twist_dir := 1.0 if (idx % 2 == 0) else -1.0
	var twist_phase := rng.randf_range(0.0, TAU)

	# Sculpted spiral-fluted trunk staying strictly inside TRUNK_COLLAR_R below y=3.1.
	var trunk_pts: Array[Vector3] = []
	var trunk_rads: Array[float] = []
	var trunk_rings := 10
	for k in trunk_rings:
		var u := float(k) / float(trunk_rings - 1)
		var y := lerpf(-0.35, fork_h, u)
		var swirl_r := sin(u * PI) * (0.12 if is_hub else 0.10)
		var ang := twist_phase + u * 2.1 * twist_dir
		var p := Vector3(anchor.x + cos(ang) * swirl_r, y, anchor.z + sin(ang) * swirl_r)
		var flare := pow(maxf(0.0, 1.0 - u * 3.1), 2.0) * 0.10
		var r := lerpf(base_r, fork_r, pow(u, 0.72)) + flare
		trunk_pts.append(p)
		trunk_rads.append(r)

	_append_tube(st, trunk_pts, trunk_rads, 10, 0.11, twist_dir * 0.85, anchor, TRUNK_COLLAR_R, Color(0.76, 0.73, 0.70), Color(0.88, 0.84, 0.78))

	# 5 gnarled root buttresses hugging cleanly within the 0.78m trunk collar.
	var root_count := 5 if is_hub else 4
	for r_i in root_count:
		var ra := twist_phase + TAU * float(r_i) / float(root_count) + rng.randf_range(-0.18, 0.18)
		var rdir := Vector3(cos(ra), 0.0, sin(ra))
		var rpts: Array[Vector3] = [
			anchor + rdir * 0.34 + Vector3(0.0, 1.38 + rng.randf_range(-0.12, 0.16), 0.0),
			anchor + rdir * 0.46 + Vector3(0.0, 0.78, 0.0),
			anchor + rdir * 0.56 + Vector3(0.0, 0.24, 0.0),
			anchor + rdir * 0.58 + Vector3(0.0, -0.35, 0.0),
		]
		var rrads: Array[float] = [0.14, 0.19, 0.20, 0.17]
		_append_tube(st, rpts, rrads, 6, 0.0, 0.0, anchor, TRUNK_COLLAR_R, Color(0.62, 0.58, 0.55), Color(0.50, 0.46, 0.44))

	var fork_top: Vector3 = trunk_pts[trunk_pts.size() - 1]
	var inward_dir: Vector3 = Vector3(-anchor.x, 0.0, -anchor.z).normalized() if is_hub else Vector3(-signf(anchor.x), 0.0, -0.18).normalized()
	var inward_yaw := atan2(inward_dir.z, inward_dir.x)

	# Primary boughs: deliberate cathedral vault over hub oculus & approach nave.
	var bough_specs: Array[Dictionary] = []
	if is_hub:
		# 5 grand sweeping boughs: 2 inward framing the central oculus, 2 cloister-tangential, 1 outer.
		bough_specs = [
			{"yaw": inward_yaw - 0.38, "reach": rng.randf_range(6.4, 7.6), "rise": rng.randf_range(5.4, 6.8), "r": 0.29, "arch": 1.35, "fruits": 2},
			{"yaw": inward_yaw + 0.38, "reach": rng.randf_range(6.4, 7.6), "rise": rng.randf_range(5.6, 7.0), "r": 0.28, "arch": 1.30, "fruits": 2},
			{"yaw": inward_yaw + 1.48, "reach": rng.randf_range(5.8, 7.0), "rise": rng.randf_range(4.4, 5.8), "r": 0.26, "arch": 1.05, "fruits": 2},
			{"yaw": inward_yaw - 1.48, "reach": rng.randf_range(5.8, 7.0), "rise": rng.randf_range(4.5, 5.9), "r": 0.26, "arch": 1.05, "fruits": 1},
			{"yaw": inward_yaw + PI + rng.randf_range(-0.28, 0.28), "reach": rng.randf_range(5.2, 6.4), "rise": rng.randf_range(4.2, 5.6), "r": 0.24, "arch": 0.90, "fruits": 1},
		]
	else:
		# 4 vaulted avenue boughs: 2 arcing over the path, 2 spreading along/outward.
		bough_specs = [
			{"yaw": inward_yaw - 0.26, "reach": rng.randf_range(5.4, 6.4), "rise": rng.randf_range(4.5, 5.6), "r": 0.25, "arch": 1.25, "fruits": 2},
			{"yaw": inward_yaw + 0.42, "reach": rng.randf_range(5.2, 6.2), "rise": rng.randf_range(4.8, 6.0), "r": 0.24, "arch": 1.20, "fruits": 2},
			{"yaw": inward_yaw + 1.65, "reach": rng.randf_range(4.5, 5.5), "rise": rng.randf_range(3.8, 4.9), "r": 0.22, "arch": 0.95, "fruits": 1},
			{"yaw": inward_yaw - 1.72, "reach": rng.randf_range(4.4, 5.4), "rise": rng.randf_range(3.9, 5.1), "r": 0.21, "arch": 0.90, "fruits": 1},
		]

	for b_i in bough_specs.size():
		var spec: Dictionary = bough_specs[b_i]
		var yaw: float = float(spec.yaw) + rng.randf_range(-0.12, 0.12)
		var bdir := Vector3(cos(yaw), 0.0, sin(yaw))
		var bside := Vector3(-bdir.z, 0.0, bdir.x)
		var reach: float = float(spec.reach)
		var rise: float = float(spec.rise)
		var r0: float = float(spec.r)
		var arch: float = float(spec.arch)
		var curve_sign := 1.0 if ((b_i + idx) % 2 == 0) else -1.0

		var bpts: Array[Vector3] = []
		var brads: Array[float] = []
		var segs := 8
		for k in segs:
			var u := float(k) / float(segs - 1)
			var lateral := sin(u * PI * 1.15) * 0.65 * curve_sign + sin(u * TAU) * 0.16
			var y_arch := rise * pow(u, 0.82) + sin(u * PI) * arch * 0.42
			var p := fork_top + bdir * (reach * u) + bside * lateral + Vector3(0.0, y_arch, 0.0)
			# Ensure primary bough never drops into the y < 3.4 clearance envelope or bell_walk headroom.
			p.y = maxf(p.y, _min_clearance_y(p, fork_top.y - 0.05))
			bpts.append(p)
			brads.append(lerpf(r0, r0 * 0.28, pow(u, 0.85)))

		_append_tube(st, bpts, brads, 7, 0.06, curve_sign * 0.5, anchor, -1.0, Color(0.84, 0.80, 0.74), Color(0.96, 0.90, 0.84))

		# Secondary sinuous limbs + tertiary twigs + copper/crimson foliage crowns.
		var sec_count := 4 if is_hub else 3
		for s_i in sec_count:
			var attach_idx := clampi(2 + s_i, 2, segs - 2)
			var origin: Vector3 = bpts[attach_idx]
			var s_sign := 1.0 if (s_i % 2 == 0) else -1.0
			var syaw := yaw + s_sign * rng.randf_range(0.45, 0.98)
			var sdir := Vector3(cos(syaw), 0.0, sin(syaw))
			var sside := Vector3(-sdir.z, 0.0, sdir.x)
			var s_len := rng.randf_range(2.2, 3.6) if is_hub else rng.randf_range(1.9, 3.1)
			var s_rise := rng.randf_range(1.1, 2.5)
			var sr0: float = brads[attach_idx] * 0.72

			var spts: Array[Vector3] = []
			var srads: Array[float] = []
			for sk in 5:
				var su := float(sk) / 4.0
				var sp := origin + sdir * (s_len * su) + sside * (sin(su * PI) * 0.34 * s_sign) + Vector3(0.0, s_rise * pow(su, 0.88) + sin(su * PI) * 0.28, 0.0)
				sp.y = maxf(sp.y, _min_clearance_y(sp, 3.75))
				spts.append(sp)
				srads.append(lerpf(sr0, 0.042, su))
			_append_tube(st, spts, srads, 5, 0.0, 0.0, anchor, -1.0, Color(0.90, 0.84, 0.78), Color(0.98, 0.92, 0.86))

			# Tertiary delicate forked twig reaching into the outer leaf silhouette.
			var twig_origin: Vector3 = spts[2]
			var tyaw := syaw - s_sign * rng.randf_range(0.35, 0.75)
			var tdir := Vector3(cos(tyaw), 0.0, sin(tyaw))
			var tpts: Array[Vector3] = [
				twig_origin,
				twig_origin + tdir * 0.85 + Vector3(0.0, 0.55, 0.0),
				twig_origin + tdir * 1.75 + Vector3(0.0, 1.20, 0.0),
			]
			_append_tube(st, tpts, [srads[2] * 0.7, 0.045, 0.025], 4, 0.0, 0.0, anchor, -1.0, Color(0.92, 0.86, 0.80), Color(1.0, 0.94, 0.88))

			# Rich foliage clusters hugging the secondary limb & tertiary twig.
			_emit_foliage_cluster_group(
				spts[2], spts[4], 6 if is_hub else 5, 1.35, 2.30, false, rng,
				foliage_frames, foliage_colors, foliage_custom
			)
			_emit_foliage_cluster_group(
				tpts[1], tpts[2], 4, 1.15, 1.95, false, rng,
				foliage_frames, foliage_colors, foliage_custom
			)

		# Crown-tip foliage burst on the primary bough itself.
		_emit_foliage_cluster_group(
			bpts[segs - 3], bpts[segs - 1], 7 if is_hub else 6, 1.50, 2.45, false, rng,
			foliage_frames, foliage_colors, foliage_custom
		)

		# Hang shining voice fruits directly underneath the sweeping primary bough!
		var f_count: int = int(spec.fruits)
		for f_i in f_count:
			var t_idx := clampi(1 + f_i * 2 + (b_i % 2), 1, segs - 2)
			var hang_pt: Vector3 = bpts[t_idx] + Vector3(rng.randf_range(-0.32, 0.32), -0.06, rng.randf_range(-0.32, 0.32))
			# Keep fruit tips strictly above FRUIT_MIN_Y = 3.25m (and clear of bell_walk).
			var scale_f := rng.randf_range(0.95, 1.28)
			var drop_extra := 0.55 if (f_i == 0 and b_i < 2) else 0.0
			hang_pt.y -= drop_extra
			var min_anchor_y := _min_clearance_y(hang_pt, FRUIT_MIN_Y) + 0.84 * scale_f
			hang_pt.y = maxf(hang_pt.y, min_anchor_y)
			# Add a delicate vertical stem connecting the bough down to lower-hanging pendant fruits.
			if drop_extra > 0.05 and bpts[t_idx].y > hang_pt.y + 0.08:
				_append_tube(
					st,
					[bpts[t_idx], Vector3(hang_pt.x, (bpts[t_idx].y + hang_pt.y) * 0.5, hang_pt.z), hang_pt],
					[0.028, 0.020, 0.016],
					4, 0.0, 0.0, anchor, -1.0, Color(0.76, 0.70, 0.64), Color(0.70, 0.62, 0.56)
				)
			_emit_voice_fruit(
				hang_pt, scale_f, rng,
				fruit_frames, fruit_colors, fruit_custom,
				halo_frames, halo_colors, halo_custom
			)

		# Lower framing foliage sprigs hugging the underside of the vault (strictly y >= 3.35m).
		if b_i < 3:
			_emit_foliage_cluster_group(
				bpts[1] + Vector3(0.0, 0.15, 0.0), bpts[3] + Vector3(0.0, 0.25, 0.0), 3, 1.15, 1.75, false, rng,
				foliage_frames, foliage_colors, foliage_custom
			)

	# Upper central crown plume (high above fork, completing the autumn canopy dome).
	var crown_apex := fork_top + Vector3(0.0, 5.2 if is_hub else 4.4, 0.0)
	_emit_foliage_cluster_group(
		fork_top + Vector3(0.0, 2.4, 0.0), crown_apex, 8 if is_hub else 6, 1.65, 2.55, false, rng,
		foliage_frames, foliage_colors, foliage_custom
	)


static func _build_corner_tree(
	st: SurfaceTool,
	anchor: Vector3,
	idx: int,
	rng: RandomNumberGenerator,
	foliage_frames: Array[Transform3D],
	foliage_colors: Array[Color],
	foliage_custom: Array[Color],
	fruit_frames: Array[Transform3D],
	fruit_colors: Array[Color],
	fruit_custom: Array[Color],
	halo_frames: Array[Transform3D],
	halo_colors: Array[Color],
	halo_custom: Array[Color]
) -> void:
	var fork_h := rng.randf_range(3.2, 4.4)
	var base_r := rng.randf_range(0.46, 0.62)
	var twist_dir := 1.0 if (idx % 2 == 0) else -1.0
	var twist_phase := rng.randf_range(0.0, TAU)

	# Root exterior corner trunks down into the flooded nursery bed (y = -3.6) so none float above water.
	var trunk_pts: Array[Vector3] = []
	var trunk_rads: Array[float] = []
	for k in 8:
		var u := float(k) / 7.0
		var y := lerpf(-3.6, fork_h, u)
		var lean := sin(maxf(0.0, (u - 0.35) / 0.65) * PI * 0.85) * 0.24
		var p := Vector3(anchor.x + cos(twist_phase) * lean, y, anchor.z + sin(twist_phase) * lean)
		p = _clamp_corner_point(p, anchor)
		trunk_pts.append(p)
		var sub_flare := pow(maxf(0.0, 1.0 - u * 2.4), 1.8) * (base_r * 0.52)
		trunk_rads.append(lerpf(base_r, base_r * 0.54, u) + sub_flare)

	_append_tube(st, trunk_pts, trunk_rads, 6, 0.08, twist_dir * 0.7, anchor, -1.0, Color(0.70, 0.66, 0.64), Color(0.84, 0.79, 0.75))

	var fork_top: Vector3 = trunk_pts[trunk_pts.size() - 1]
	var near_hub := anchor.length() < 52.0
	var bough_count := 4 if near_hub else 3
	for b_i in bough_count:
		var yaw := twist_phase + TAU * float(b_i) / float(bough_count) + rng.randf_range(-0.28, 0.28)
		var bdir := Vector3(cos(yaw), 0.0, sin(yaw))
		var reach := rng.randf_range(2.8, 3.85)
		var rise := rng.randf_range(3.0, 4.8)
		var bpts: Array[Vector3] = []
		var brads: Array[float] = []
		for k in 5:
			var u := float(k) / 4.0
			var p := fork_top + bdir * (reach * u) + Vector3(0.0, rise * pow(u, 0.84) + sin(u * PI) * 0.35, 0.0)
			p = _clamp_corner_point(p, anchor)
			bpts.append(p)
			brads.append(lerpf(base_r * 0.42, 0.07, u))
		_append_tube(st, bpts, brads, 5, 0.0, 0.0, anchor, -1.0, Color(0.80, 0.75, 0.72), Color(0.92, 0.86, 0.80))

		_emit_foliage_cluster_group(
			bpts[1], bpts[4], 9 if near_hub else 7, 1.55, 2.55, true, rng,
			foliage_frames, foliage_colors, foliage_custom, anchor
		)

		# Innermost corner groves echo soft distant voice fruits into the twilight.
		if near_hub and b_i < 2:
			var f_pt := _clamp_corner_point(bpts[2] + Vector3(0.0, -0.05, 0.0), anchor)
			f_pt.y = maxf(f_pt.y, 4.2)
			_emit_voice_fruit(
				f_pt, rng.randf_range(0.90, 1.12), rng,
				fruit_frames, fruit_colors, fruit_custom,
				halo_frames, halo_colors, halo_custom
			)


static func _min_clearance_y(p: Vector3, base_y: float) -> float:
	# Keep generous walking headroom above the y=3.0 bell walk (x[-13.2,13.2], z[2.6,5.5]).
	if absf(p.x) <= 13.8 and p.z >= 1.8 and p.z <= 6.4:
		return maxf(base_y, 5.75)
	return base_y


static func _clamp_corner_point(p: Vector3, anchor: Vector3) -> Vector3:
	# Keep exterior corner geometry strictly inside |x| >= 21.4, |z| >= 20.4 and inside x[-63,63], z[-63,38.5].
	var sx := -1.0 if anchor.x < 0.0 else 1.0
	var sz := -1.0 if anchor.z < 0.0 else 1.0
	var ax := clampf(absf(p.x), 21.6, 62.5)
	var out_z: float
	if sz < 0.0:
		out_z = clampf(p.z, -62.5, -20.6)
	else:
		out_z = clampf(p.z, 20.6, 38.2)
	return Vector3(sx * ax, p.y, out_z)


# --- Foliage & Voice Fruit Emission -----------------------------------------

static func _emit_foliage_cluster_group(
	p_from: Vector3,
	p_to: Vector3,
	count: int,
	min_scale: float,
	max_scale: float,
	is_corner: bool,
	rng: RandomNumberGenerator,
	frames: Array[Transform3D],
	colors: Array[Color],
	customs: Array[Color],
	corner_anchor: Vector3 = Vector3.ZERO
) -> void:
	for i in count:
		var u := (float(i) + rng.randf_range(0.1, 0.9)) / float(count)
		var jitter := Vector3(
			rng.randf_range(-1.15, 1.15),
			rng.randf_range(-0.42, 0.95),
			rng.randf_range(-1.15, 1.15)
		)
		var pos := p_from.lerp(p_to, u) + jitter
		var s := rng.randf_range(min_scale, max_scale)
		if is_corner:
			pos = _clamp_corner_point(pos, corner_anchor)
			pos.y = maxf(pos.y, 4.1)
		else:
			# Ensure lowest leaf vertex (pos.y - 0.52 * s) stays strictly >= LEAF_MIN_Y (and clear of bell_walk).
			pos.y = maxf(pos.y, _min_clearance_y(pos, LEAF_MIN_Y) + 0.56 * s)

		var basis := Basis.from_euler(Vector3(
			rng.randf_range(-0.42, 0.42),
			rng.randf_range(0.0, TAU),
			rng.randf_range(-0.42, 0.42)
		)).scaled(Vector3(s, s * rng.randf_range(0.76, 1.04), s))
		frames.append(Transform3D(basis, pos))

		var h_norm := clampf((pos.y - 4.0) / 8.5, 0.0, 1.0)
		colors.append(_sample_autumn_color(h_norm, is_corner, rng))

		var fruit_glow := 1.0 - smoothstep_f(4.2, 9.6, pos.y)
		if is_corner:
			fruit_glow *= 0.42
		customs.append(Color(
			rng.randf_range(0.0, TAU),
			fruit_glow,
			h_norm,
			rng.randf_range(0.75, 1.28)
		))


static func _sample_autumn_color(height_norm: float, is_corner: bool, rng: RandomNumberGenerator) -> Color:
	# Rich palette: Venetian crimson, burnished copper, russet bronze, spun amber-gold.
	var palette: Array[Color] = [
		Color("8e1e1c"), # deep Venetian crimson
		Color("b23222"), # rich autumn carmine-copper
		Color("cf5c24"), # burnished orchard copper
		Color("df7b2c"), # warm forged bronze-amber
		Color("6f1a20"), # shaded wine-crimson
		Color("e8983b"), # high-crown sunlit copper-gold
	]
	var roll := rng.randf()
	var c: Color
	if height_norm > 0.65 and roll > 0.42:
		c = palette[2].lerp(palette[5], rng.randf_range(0.18, 0.88))
	elif height_norm < 0.25 and roll < 0.55:
		c = palette[4].lerp(palette[0], rng.randf_range(0.15, 0.85))
	else:
		var a := palette[rng.randi() % 5]
		var b := palette[rng.randi() % 6]
		c = a.lerp(b, rng.randf_range(0.2, 0.8))
	if is_corner:
		# Slightly cooler, dusk-veiled copper/crimson in outer groves for depth separation.
		c = c.lerp(Color("4c2329"), 0.24)
	return c


static func _emit_voice_fruit(
	anchor_pos: Vector3,
	scale_f: float,
	rng: RandomNumberGenerator,
	fruit_frames: Array[Transform3D],
	fruit_colors: Array[Color],
	fruit_custom: Array[Color],
	halo_frames: Array[Transform3D],
	halo_colors: Array[Color],
	halo_custom: Array[Color]
) -> void:
	var yaw := rng.randf_range(0.0, TAU)
	var basis := Basis(Vector3.UP, yaw).scaled(Vector3(scale_f, scale_f, scale_f))
	fruit_frames.append(Transform3D(basis, anchor_pos))

	var tint := Color("ffb95c").lerp(Color("ff7e47"), rng.randf_range(0.0, 0.45))
	tint = tint.lerp(Color("ffe69e"), rng.randf_range(0.0, 0.35))
	fruit_colors.append(tint)

	var phase := rng.randf_range(0.0, TAU)
	var dist_norm := clampf(Vector2(anchor_pos.x, anchor_pos.z).length() / 42.0, 0.0, 1.5)
	var sway_amp := rng.randf_range(0.82, 1.24)
	fruit_custom.append(Color(phase, dist_norm, sway_amp, scale_f))

	# Soft luminous halo centered on fruit belly (0.56 * scale_f below branch attachment).
	var belly_drop := 0.56 * scale_f
	halo_frames.append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * (0.92 * scale_f)), anchor_pos + Vector3(0.0, -belly_drop, 0.0)))
	halo_colors.append(tint)
	halo_custom.append(Color(phase, dist_norm, sway_amp, belly_drop))


# --- Drifting Twilight Pollen & Falling Autumn Leaves -----------------------

static func _build_drifting_pollen(container: Node3D, mat: ShaderMaterial, rng: RandomNumberGenerator) -> void:
	var count := 420
	var frames: Array[Transform3D] = []
	var colors: Array[Color] = []
	var customs: Array[Color] = []
	for i in count:
		var x: float
		var z: float
		if i < 260:
			# Concentrated around the approach avenue and central hub canopy.
			x = rng.randf_range(-17.0, 17.0)
			z = rng.randf_range(-17.0, 38.0)
		else:
			# Broader twilight drift spilling toward exterior groves.
			x = rng.randf_range(-42.0, 42.0)
			z = rng.randf_range(-42.0, 38.0)
		frames.append(Transform3D(Basis.IDENTITY, Vector3(x, 0.0, z)))
		colors.append(Color.WHITE)
		customs.append(Color(
			rng.randf_range(0.0, 100.0),
			rng.randf_range(0.45, 1.15),
			rng.randf_range(0.036, 0.078),
			rng.randf()
		))
	_spawn_multimesh(
		container, "drifting_pollen", _pollen_mesh, mat, frames, colors, customs, false,
		3.5, Vector2(0.5, 11.5)
	)


static func _build_drifting_leaves(container: Node3D, mat: ShaderMaterial, rng: RandomNumberGenerator) -> void:
	var count := 115
	var frames: Array[Transform3D] = []
	var colors: Array[Color] = []
	var customs: Array[Color] = []
	for i in count:
		var x := rng.randf_range(-16.0, 16.0)
		var z := rng.randf_range(-16.0, 36.0)
		frames.append(Transform3D(Basis.IDENTITY, Vector3(x, 0.0, z)))
		colors.append(_sample_autumn_color(rng.randf_range(0.2, 0.9), false, rng))
		customs.append(Color(
			rng.randf_range(0.0, 100.0),
			rng.randf_range(0.55, 1.15),
			rng.randf_range(0.65, 1.85),
			rng.randf_range(0.7, 1.4) * (1.0 if i % 2 == 0 else -1.0)
		))
	_spawn_multimesh(
		container, "drifting_leaves", _falling_leaf_mesh, mat, frames, colors, customs, false,
		3.2, Vector2(0.4, 10.0)
	)


# --- Atmospheric Distant Silhouette Landscape (Beyond x±65, z[-65,40]) ------

static func _build_distant_vista(container: Node3D, rng: RandomNumberGenerator) -> void:
	# Playable box is x[-65,65], z[-65,40] -> center (0, -12.5), half-size (65, 52.5).
	# Keep a generous safety margin: every vista vertex sits outside x[-69.5,69.5], z[-69.5,44.5].
	var hill_mat := StandardMaterial3D.new()
	hill_mat.vertex_color_use_as_albedo = true
	hill_mat.roughness = 0.96
	hill_mat.metallic = 0.0
	hill_mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED

	var hills := MeshInstance3D.new()
	hills.name = "vista_hills"
	hills.mesh = _make_vista_ring_mesh(96, 0.0, 76.0, false)
	hills.material_override = hill_mat
	hills.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	container.add_child(hills)

	var mountains := MeshInstance3D.new()
	mountains.name = "vista_mountains"
	mountains.mesh = _make_vista_ring_mesh(84, 82.0, 152.0, true)
	mountains.material_override = hill_mat
	mountains.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	container.add_child(mountains)

	# Distant silhouetted orchard grove trees perched on the rolling hills.
	var trunk_frames: Array[Transform3D] = []
	var trunk_colors: Array[Color] = []
	var crown_frames: Array[Transform3D] = []
	var crown_colors: Array[Color] = []

	var grove_count := 108
	for i in grove_count:
		var a := TAU * float(i) / float(grove_count) + rng.randf_range(-0.025, 0.025)
		var ring_off := rng.randf_range(11.0, 46.0)
		var pos := _vista_point(a, ring_off, false)
		# Double-check clearance outside playable perimeter.
		if absf(pos.x) < 70.0 and pos.z > -70.0 and pos.z < 45.0:
			continue
		var s := rng.randf_range(1.15, 2.15)
		var yaw := rng.randf_range(0.0, TAU)
		var tilt_x := rng.randf_range(-0.14, 0.14)
		var tilt_z := rng.randf_range(-0.14, 0.14)
		var root_pos := Vector3(pos.x, pos.y - 0.65, pos.z)
		var t_basis := Basis.from_euler(Vector3(tilt_x, yaw, tilt_z)).scaled(Vector3(s, s * rng.randf_range(0.9, 1.25), s))
		trunk_frames.append(Transform3D(t_basis, root_pos))
		trunk_colors.append(Color("141d22").lerp(Color("1f292e"), rng.randf()))

		var crown_pos := root_pos + t_basis * Vector3(0.0, 4.1, 0.0)
		var cs := s * rng.randf_range(1.05, 1.48)
		var c_basis := Basis.from_euler(Vector3(rng.randf_range(-0.2, 0.2), yaw + 0.5, rng.randf_range(-0.2, 0.2))).scaled(Vector3(cs, cs * rng.randf_range(0.68, 0.92), cs))
		crown_frames.append(Transform3D(c_basis, crown_pos))
		# Muted smoky autumn-copper & twilight plum silhouettes catching horizon fog.
		var d_mix := clampf((ring_off - 11.0) / 35.0, 0.0, 1.0)
		var near_col := Color("4f2724").lerp(Color("6c3824"), rng.randf())
		var far_col := Color("1c2f38").lerp(Color("2e2834"), rng.randf())
		crown_colors.append(near_col.lerp(far_col, d_mix * 0.72))

	var sil_mat := StandardMaterial3D.new()
	sil_mat.vertex_color_use_as_albedo = true
	sil_mat.roughness = 0.94
	sil_mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED

	_spawn_multimesh(container, "vista_grove_trunks", _vista_trunk_mesh, sil_mat, trunk_frames, trunk_colors, [], false)
	# Leafy crowns, darker and redder near the wall, blue with distance.
	var groves := [[], [], []]
	for i in crown_frames.size():
		var away := crown_frames[i].origin - Vector3(0, 0, -12.5)
		var ring := 0 if i % 3 == 0 else 1
		groves[2 if away.length() > 104.0 else ring].append(crown_frames[i].scaled_local(Vector3(2.7, 2.5, 2.7)))
	var looks := [["9a4a2c", "2a1512"], ["7b6a34", "1d2016"], ["47606a", "17242c"]]
	for i in 3:
		var frames: Array[Transform3D] = []
		frames.assign(groves[i])
		if not frames.is_empty():
			_spawn_multimesh(container, "vista_grove_crowns", load("res://scripts/foliage.gd").crown(48), load("res://scripts/foliage.gd").material(Color(looks[i][0]), Color(looks[i][1]), 0.0), frames, [], [], false)


static func _vista_box_radius(angle: float) -> float:
	var ca := maxf(absf(cos(angle)), 0.001)
	var sa := maxf(absf(sin(angle)), 0.001)
	return minf(70.5 / ca, 58.0 / sa)


static func _vista_hill_y(angle: float, radial_offset: float, is_mountain: bool) -> float:
	var wave := sin(angle * 3.0 + 0.6) * 0.42 + cos(angle * 5.0 - 1.1) * 0.30 + sin(angle * 9.0 + 2.3) * 0.16 + cos(angle * 13.0) * 0.08
	# Gently lower south-facing saddle so twilight sky & horizon breathe behind the approach.
	var south_saddle := 1.0 - 0.34 * maxf(0.0, sin(angle))
	if is_mountain:
		var ridge := sin(angle * 4.0 - 0.5) * 0.45 + cos(angle * 7.0 + 1.4) * 0.32 + sin(angle * 11.0) * 0.18
		var profile := sin(clampf((radial_offset - 82.0) / 70.0, 0.0, 1.0) * PI)
		return lerpf(-22.0, (34.0 + ridge * 20.0) * south_saddle, pow(maxf(0.0, profile), 0.72))
	var t := clampf(radial_offset / 76.0, 0.0, 1.0)
	if t <= 0.02:
		return -18.0
	if t >= 0.98:
		return -20.0
	var env := sin(t * PI)
	var h := (6.5 + 16.5 * pow(env, 0.68) + wave * 8.5 * env) * south_saddle
	# Subtle ancient orchard terrace bands along the inner slope.
	var terrace := sin(radial_offset * 0.42) * 0.65 * (1.0 - t)
	return h + terrace


static func _vista_point(angle: float, radial_offset: float, is_mountain: bool) -> Vector3:
	var r := _vista_box_radius(angle) + 3.5 + radial_offset
	var cx := 0.0
	var cz := -12.5
	var x := cx + cos(angle) * r
	var z := cz + sin(angle) * r
	var y := _vista_hill_y(angle, radial_offset, is_mountain)
	return Vector3(x, y, z)


static func _make_vista_ring_mesh(angular_segs: int, r_start: float, r_end: float, is_mountain: bool) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: Array[float] = []
	if is_mountain:
		rings = [r_start, r_start + 16.0, r_start + 38.0, r_start + 56.0, r_end]
	else:
		rings = [r_start, r_start + 5.0, r_start + 16.0, r_start + 32.0, r_start + 52.0, r_end]

	var grid: Array[Array] = []
	for ri in rings.size():
		var row: Array[Vector3] = []
		for ai in angular_segs:
			var a := TAU * float(ai) / float(angular_segs)
			row.append(_vista_point(a, rings[ri], is_mountain))
		grid.append(row)

	for ri in range(rings.size() - 1):
		for ai in angular_segs:
			var an := (ai + 1) % angular_segs
			var p00: Vector3 = grid[ri][ai]
			var p01: Vector3 = grid[ri][an]
			var p10: Vector3 = grid[ri + 1][ai]
			var p11: Vector3 = grid[ri + 1][an]
			var c00 := _vista_color(p00.y, is_mountain)
			var c01 := _vista_color(p01.y, is_mountain)
			var c10 := _vista_color(p10.y, is_mountain)
			var c11 := _vista_color(p11.y, is_mountain)
			# Winding so terrain faces upward & inward toward the sanctuary.
			_emit_colored_tri(st, p00, p10, p11, c00, c10, c11)
			_emit_colored_tri(st, p00, p11, p01, c00, c11, c01)

	st.generate_normals()
	return st.commit()


static func _vista_color(y: float, is_mountain: bool) -> Color:
	if is_mountain:
		var h := clampf((y + 6.0) / 56.0, 0.0, 1.0)
		return Color("0f1b24").lerp(Color("223b48"), h)
	var h := clampf((y + 4.0) / 28.0, 0.0, 1.0)
	var low := Color("111d24")
	var mid := Color("1e3038")
	var crest := Color("2e3c42")
	return low.lerp(mid, clampf(h * 1.4, 0.0, 1.0)).lerp(crest, clampf((h - 0.45) * 1.8, 0.0, 1.0))


# --- Procedural Swept Tube & Unit Meshes ------------------------------------

static func _append_tube(
	st: SurfaceTool,
	points: Array[Vector3],
	radii: Array[float],
	sides: int,
	flute_amp: float,
	twist_rate: float,
	collar_anchor: Vector3,
	collar_r: float,
	col_start: Color,
	col_end: Color
) -> void:
	var count := points.size()
	if count < 2:
		return
	var rings: Array[Array] = []
	var ring_v: Array[float] = []
	var ring_cols: Array[Color] = []

	var prev_n := Vector3.RIGHT
	var v_accum := 0.0
	for i in count:
		var p := points[i]
		var tang: Vector3
		if i == 0:
			tang = (points[1] - points[0]).normalized()
		elif i == count - 1:
			tang = (points[count - 1] - points[count - 2]).normalized()
		else:
			tang = (points[i + 1] - points[i - 1]).normalized()
		if tang.length_squared() < 0.0001:
			tang = Vector3.UP
		if i > 0:
			v_accum += p.distance_to(points[i - 1])

		# Parallel-transport frame to prevent pinching/flipping along curved boughs.
		var n := prev_n - tang * prev_n.dot(tang)
		if n.length_squared() < 0.0001:
			n = Vector3.FORWARD if absf(tang.dot(Vector3.RIGHT)) > 0.9 else Vector3.RIGHT
			n = n - tang * n.dot(tang)
		n = n.normalized()
		var b := n.cross(tang).normalized()
		prev_n = n

		var base_r := radii[i]
		var u_t := float(i) / float(count - 1)
		var ring_pts: Array[Vector3] = []
		for s in range(sides + 1):
			var frac := float(s) / float(sides)
			var ang := frac * TAU
			var flute := 1.0 + flute_amp * sin(ang * 5.0 + v_accum * twist_rate) * (1.0 - 0.45 * u_t)
			var r := base_r * flute
			var radial := n * cos(ang) + b * sin(ang)
			var vpos := p + radial * r
			if collar_r > 0.0 and vpos.y < CLEARANCE_Y:
				var dx := vpos.x - collar_anchor.x
				var dz := vpos.z - collar_anchor.z
				var d2 := dx * dx + dz * dz
				if d2 > collar_r * collar_r:
					var scale_back := collar_r / sqrt(d2)
					vpos.x = collar_anchor.x + dx * scale_back
					vpos.z = collar_anchor.z + dz * scale_back
			ring_pts.append(vpos)
		rings.append(ring_pts)
		ring_v.append(v_accum * 0.48)
		ring_cols.append(col_start.lerp(col_end, u_t))

	for i in range(count - 1):
		var r0: Array = rings[i]
		var r1: Array = rings[i + 1]
		var v0 := ring_v[i]
		var v1 := ring_v[i + 1]
		var c0 := ring_cols[i]
		var c1 := ring_cols[i + 1]
		var p0_c := points[i]
		var p1_c := points[i + 1]
		for s in sides:
			var u0 := float(s) / float(sides)
			var u1 := float(s + 1) / float(sides)
			var a: Vector3 = r0[s]
			var b: Vector3 = r0[s + 1]
			var c: Vector3 = r1[s + 1]
			var d: Vector3 = r1[s]
			var na := (a - p0_c).normalized()
			var nb := (b - p0_c).normalized()
			var nc := (c - p1_c).normalized()
			var nd := (d - p1_c).normalized()
			# Godot CW front-face winding: (c - a) x (b - a) points outward.
			_emit_bark_tri(st, a, b, c, na, nb, nc, Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1), c0, c0, c1)
			_emit_bark_tri(st, a, c, d, na, nc, nd, Vector2(u0, v0), Vector2(u1, v1), Vector2(u0, v1), c0, c1, c1)


static func _emit_bark_tri(
	st: SurfaceTool,
	a: Vector3, b: Vector3, c: Vector3,
	na: Vector3, nb: Vector3, nc: Vector3,
	uva: Vector2, uvb: Vector2, uvc: Vector2,
	ca: Color, cb: Color, cc: Color
) -> void:
	st.set_normal(na)
	st.set_uv(uva)
	st.set_color(ca)
	st.add_vertex(a)
	st.set_normal(nb)
	st.set_uv(uvb)
	st.set_color(cb)
	st.add_vertex(b)
	st.set_normal(nc)
	st.set_uv(uvc)
	st.set_color(cc)
	st.add_vertex(c)


static func _emit_colored_tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, ca: Color, cb: Color, cc: Color) -> void:
	st.set_color(ca)
	st.add_vertex(a)
	st.set_color(cb)
	st.add_vertex(b)
	st.set_color(cc)
	st.add_vertex(c)


static func _make_foliage_sprig_mesh() -> ArrayMesh:
	# Volumetric 5-card curved autumn rosette so foliage stays lush from every viewing angle.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var card_specs: Array[Dictionary] = [
		{"yaw": 0.0, "pitch": 0.34, "roll": 0.08, "offset": Vector3(0.0, 0.04, 0.0), "size": Vector2(1.05, 1.05), "ao": 0.78},
		{"yaw": 1.26, "pitch": 0.42, "roll": -0.14, "offset": Vector3(0.06, -0.02, -0.04), "size": Vector2(1.02, 1.00), "ao": 0.88},
		{"yaw": 2.51, "pitch": 0.38, "roll": 0.16, "offset": Vector3(-0.05, 0.05, 0.05), "size": Vector2(1.04, 1.02), "ao": 0.92},
		{"yaw": 3.77, "pitch": 0.46, "roll": -0.10, "offset": Vector3(0.04, -0.05, 0.06), "size": Vector2(0.98, 0.98), "ao": 0.72},
		{"yaw": 5.02, "pitch": -0.28, "roll": 0.05, "offset": Vector3(0.0, 0.12, 0.0), "size": Vector2(1.12, 1.08), "ao": 1.00},
	]

	for spec in card_specs:
		var basis := Basis.from_euler(Vector3(float(spec.pitch), float(spec.yaw), float(spec.roll)))
		var off: Vector3 = spec.offset
		var sz: Vector2 = spec.size
		var card_ao: float = float(spec.ao)
		# 2x2 subdivided cupped card (8 triangles per card) for soft organic leaf curvature.
		var pts: Array[Array] = []
		var uvs: Array[Array] = []
		var uv2s: Array[Array] = []
		for iy in 3:
			var vy := float(iy) / 2.0
			var row_p: Array[Vector3] = []
			var row_uv: Array[Vector2] = []
			var row_uv2: Array[Vector2] = []
			for ix in 3:
				var vx := float(ix) / 2.0
				var lx := (vx - 0.5) * sz.x
				var ly := (vy - 0.5) * sz.y
				# Gentle bowl/arch curvature so cards catch directional twilight & fruit glow.
				var cup := -0.14 * (lx * lx + ly * ly) + 0.07 * ly
				var p := off + basis * Vector3(lx, ly, cup)
				row_p.append(p)
				row_uv.append(Vector2(vx, 1.0 - vy))
				var tip_flex := clampf(Vector2(lx, ly).length() * 1.45, 0.15, 1.0)
				var ao := clampf(card_ao * (0.72 + 0.34 * vy), 0.35, 1.0)
				row_uv2.append(Vector2(tip_flex, ao))
			pts.append(row_p)
			uvs.append(row_uv)
			uv2s.append(row_uv2)

		for iy in 2:
			for ix in 2:
				var p00: Vector3 = pts[iy][ix]
				var p10: Vector3 = pts[iy][ix + 1]
				var p01: Vector3 = pts[iy + 1][ix]
				var p11: Vector3 = pts[iy + 1][ix + 1]
				var n0 := (p11 - p00).cross(p10 - p00).normalized()
				var n1 := (p01 - p00).cross(p11 - p00).normalized()
				_emit_leaf_tri(st, p00, p10, p11, n0, uvs[iy][ix], uvs[iy][ix + 1], uvs[iy + 1][ix + 1], uv2s[iy][ix], uv2s[iy][ix + 1], uv2s[iy + 1][ix + 1])
				_emit_leaf_tri(st, p00, p11, p01, n1, uvs[iy][ix], uvs[iy + 1][ix + 1], uvs[iy + 1][ix], uv2s[iy][ix], uv2s[iy + 1][ix + 1], uv2s[iy + 1][ix])

	return st.commit()


## Three ragged leaves, cut out of nothing but triangles.
static func _make_shade_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for card in 3:
		var turn := Basis.from_euler(Vector3([.34, .42, -.28][card], card * TAU / 3.0, [.08, -.14, .05][card]))
		var rim: Array[Vector3] = []
		for i in 10:
			var a := TAU * i / 10.0 + card
			var out := (.52 if i % 2 == 0 else .24) * (1.0 + .16 * sin(i * 2.3 + card * 1.7))
			rim.append(turn * Vector3(cos(a) * out, sin(a) * out, 0))
		for i in 10:
			for p: Vector3 in [Vector3.ZERO, rim[i], rim[(i + 1) % 10]]:
				st.set_uv2(Vector2(clampf(p.length() * 1.45, .15, 1.0), 1.0))
				st.add_vertex(p)
	return st.commit()


static func _emit_leaf_tri(
	st: SurfaceTool,
	a: Vector3, b: Vector3, c: Vector3,
	n: Vector3,
	uva: Vector2, uvb: Vector2, uvc: Vector2,
	u2a: Vector2, u2b: Vector2, u2c: Vector2
) -> void:
	st.set_normal(n)
	st.set_uv(uva)
	st.set_uv2(u2a)
	st.add_vertex(a)
	st.set_normal(n)
	st.set_uv(uvb)
	st.set_uv2(u2b)
	st.add_vertex(b)
	st.set_normal(n)
	st.set_uv(uvc)
	st.set_uv2(u2c)
	st.add_vertex(c)


static func _make_voice_fruit_mesh() -> ArrayMesh:
	# Sculpted hanging fluted lantern-pear with slender stem & bronze calyx.
	# Origin y=0 sits at branch attachment; body hangs downward to y=-0.78.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	# Profile: [y, radius, body_mask (0=stem/calyx, 1=fruit), belly_glow]
	var profile: Array[Array] = [
		[0.00, 0.016, 0.0, 0.0],
		[-0.18, 0.014, 0.0, 0.0],
		[-0.32, 0.022, 0.0, 0.0],
		[-0.36, 0.072, 0.0, 0.0], # bronze calyx crown
		[-0.39, 0.068, 1.0, 0.38],
		[-0.46, 0.125, 1.0, 0.72],
		[-0.55, 0.172, 1.0, 1.00], # widest luminous lantern belly
		[-0.65, 0.155, 1.0, 0.92],
		[-0.73, 0.088, 1.0, 0.68],
		[-0.78, 0.014, 1.0, 0.45],
	]
	var sides := 10
	var rings: Array[Array] = []
	for row in profile:
		var y: float = float(row[0])
		var base_r: float = float(row[1])
		var is_body: float = float(row[2])
		var ring: Array[Vector3] = []
		for s in range(sides + 1):
			var ang := TAU * float(s) / float(sides)
			# Subtle 5-lobe fluted lantern ribs on the fruit belly.
			var flute := 1.0 + (0.095 * cos(ang * 5.0) if is_body > 0.5 else 0.0)
			var r := base_r * flute
			ring.append(Vector3(cos(ang) * r, y, sin(ang) * r))
		rings.append(ring)

	for ri in range(profile.size() - 1):
		var r0: Array = rings[ri]
		var r1: Array = rings[ri + 1]
		var y0: float = float(profile[ri][0])
		var y1: float = float(profile[ri + 1][0])
		var u20 := Vector2(float(profile[ri][2]), float(profile[ri][3]))
		var u21 := Vector2(float(profile[ri + 1][2]), float(profile[ri + 1][3]))
		for s in sides:
			var a: Vector3 = r0[s]
			var b: Vector3 = r0[s + 1]
			var c: Vector3 = r1[s + 1]
			var d: Vector3 = r1[s]
			# Rings descend in -Y, so CW front-face viewed from outside is (a, d, c) and (a, c, b).
			var na := (a - Vector3(0.0, y0, 0.0)).normalized()
			var nb := (b - Vector3(0.0, y0, 0.0)).normalized()
			var nc := (c - Vector3(0.0, y1, 0.0)).normalized()
			var nd := (d - Vector3(0.0, y1, 0.0)).normalized()
			_emit_fruit_tri(st, a, d, c, na, nd, nc, u20, u21, u21)
			_emit_fruit_tri(st, a, c, b, na, nc, nb, u20, u21, u20)

	st.generate_normals()
	return st.commit()


static func _emit_fruit_tri(
	st: SurfaceTool,
	a: Vector3, b: Vector3, c: Vector3,
	na: Vector3, nb: Vector3, nc: Vector3,
	u2a: Vector2, u2b: Vector2, u2c: Vector2
) -> void:
	st.set_normal(na)
	st.set_uv2(u2a)
	st.add_vertex(a)
	st.set_normal(nb)
	st.set_uv2(u2b)
	st.add_vertex(b)
	st.set_normal(nc)
	st.set_uv2(u2c)
	st.add_vertex(c)


static func _make_vista_trunk_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts: Array[Vector3] = [
		Vector3(0.0, 0.0, 0.0),
		Vector3(0.18, 1.5, 0.08),
		Vector3(-0.10, 3.0, -0.12),
		Vector3(0.06, 4.3, 0.04),
	]
	_append_tube(st, pts, [0.55, 0.42, 0.30, 0.16], 6, 0.0, 0.0, Vector3.ZERO, -1.0, Color.WHITE, Color.WHITE)
	for b_dir: Vector3 in [Vector3(1.4, 1.4, 0.5), Vector3(-1.3, 1.6, -0.6), Vector3(0.2, 1.5, -1.4)]:
		var p0: Vector3 = pts[2]
		_append_tube(st, [p0, p0 + b_dir * 0.6, p0 + b_dir], [0.20, 0.13, 0.06], 4, 0.0, 0.0, Vector3.ZERO, -1.0, Color.WHITE, Color.WHITE)
	return st.commit()


static func _make_vista_crown_mesh() -> ArrayMesh:
	# Organic sculpted multi-lobe silhouette canopy for distant orchard hills.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lobes: Array[Array] = [
		[Vector3(0.0, 0.6, 0.0), Vector3(2.4, 1.6, 2.4)],
		[Vector3(1.5, 0.1, 0.6), Vector3(1.7, 1.25, 1.6)],
		[Vector3(-1.4, 0.2, -0.5), Vector3(1.8, 1.3, 1.7)],
		[Vector3(0.2, 0.3, -1.4), Vector3(1.6, 1.15, 1.6)],
		[Vector3(-0.3, 1.35, 0.3), Vector3(1.5, 1.1, 1.5)],
	]
	for lobe in lobes:
		var center: Vector3 = lobe[0]
		var rad: Vector3 = lobe[1]
		var rings := 5
		var segs := 8
		for ri in rings:
			var phi0 := PI * float(ri) / float(rings)
			var phi1 := PI * float(ri + 1) / float(rings)
			for si in segs:
				var th0 := TAU * float(si) / float(segs)
				var th1 := TAU * float(si + 1) / float(segs)
				var p00 := _ellipsoid_pt(center, rad, phi0, th0)
				var p10 := _ellipsoid_pt(center, rad, phi0, th1)
				var p01 := _ellipsoid_pt(center, rad, phi1, th0)
				var p11 := _ellipsoid_pt(center, rad, phi1, th1)
				if ri > 0:
					_emit_colored_tri(st, p00, p01, p11, Color.WHITE, Color.WHITE, Color.WHITE)
				if ri < rings - 1:
					_emit_colored_tri(st, p00, p11, p10, Color.WHITE, Color.WHITE, Color.WHITE)
	st.generate_normals()
	return st.commit()


static func _ellipsoid_pt(c: Vector3, r: Vector3, phi: float, theta: float) -> Vector3:
	var sp := sin(phi)
	var wobble := 1.0 + 0.08 * sin(theta * 3.0 + phi * 2.0)
	return c + Vector3(sp * cos(theta) * r.x, cos(phi) * r.y, sp * sin(theta) * r.z) * wobble


# --- Procedural Textures & Materials (Cached Statically) --------------------

static func _ensure_cached_assets() -> void:
	if _bark_tex == null:
		_bark_tex = _make_bark_texture()
		_bark_nrm = Visuals.make_normal_map(_bark_tex, 2.8)
	if _leaf_tex == null:
		_leaf_tex = _make_leaf_sprig_texture()
	if _foliage_mesh == null:
		_foliage_mesh = _make_foliage_sprig_mesh()
		_shade_mesh = _make_shade_mesh()
	if _fruit_mesh == null:
		_fruit_mesh = _make_voice_fruit_mesh()
	if _halo_mesh == null:
		_halo_mesh = QuadMesh.new()
		_halo_mesh.size = Vector2(1.0, 1.0)
	if _pollen_mesh == null:
		_pollen_mesh = QuadMesh.new()
		_pollen_mesh.size = Vector2(1.0, 1.0)
	if _falling_leaf_mesh == null:
		_falling_leaf_mesh = QuadMesh.new()
		_falling_leaf_mesh.size = Vector2(0.18, 0.28)
	if _vista_trunk_mesh == null:
		_vista_trunk_mesh = _make_vista_trunk_mesh()
	if _vista_crown_mesh == null:
		_vista_crown_mesh = _make_vista_crown_mesh()
	if _fruit_shader == null:
		_fruit_shader = Shader.new()
		_fruit_shader.code = FRUIT_SHADER_CODE
	if _halo_shader == null:
		_halo_shader = Shader.new()
		_halo_shader.code = HALO_SHADER_CODE
	if _pollen_shader == null:
		_pollen_shader = Shader.new()
		_pollen_shader.code = POLLEN_SHADER_CODE
	if _falling_leaf_shader == null:
		_falling_leaf_shader = Shader.new()
		_falling_leaf_shader.code = FALLING_LEAF_SHADER_CODE


static func _make_bark_material() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = _bark_tex
	mat.normal_enabled = true
	mat.normal_texture = _bark_nrm
	mat.normal_scale = 1.3
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.88
	mat.metallic = 0.04
	return mat


static func _make_bark_texture() -> ImageTexture:
	# Long upright plates between deep furrows, with a little lichen. Tiles both ways.
	var plates := FastNoiseLite.new()
	plates.seed = 41
	plates.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	plates.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	plates.fractal_octaves = 3
	plates.frequency = 0.026
	var cut := plates.get_seamless_image(256, 56)
	cut.resize(256, 256, Image.INTERPOLATE_CUBIC)
	var speck := FastNoiseLite.new()
	speck.seed = 7
	speck.frequency = 0.05
	var fine := speck.get_seamless_image(256, 256)
	var img := Image.create(256, 256, false, Image.FORMAT_RGB8)
	var deep := Color("1c1310")
	var mid := Color("493228")
	var ridge := Color("705242")
	var lichen := Color("33524d")
	for y in 256:
		for x in 256:
			var f := fine.get_pixel(x, y).r
			var v := clampf(1.12 - cut.get_pixel(x, y).r * 1.05 + (f - 0.5) * 0.5, 0.0, 1.0)
			var col := deep.lerp(mid, smoothstep_f(0.12, 0.46, v)).lerp(ridge, smoothstep_f(0.5, 0.95, v))
			img.set_pixel(x, y, col.lerp(lichen, smoothstep_f(0.60, 0.78, f) * 0.35 * v))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


static func _make_leaf_sprig_texture() -> ImageTexture:
	# High-detail 256x256 RGBA8 botanical orchard leaf-sprig (13 veined pointed leaves + twig).
	var sz := 256
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))

	# Leaf layout: [cx, cy, angle, length, half_width, shade]
	var leaves: Array[Array] = [
		[0.50, 0.20, -PI * 0.5, 0.20, 0.095, 1.00],
		[0.37, 0.28, -2.28, 0.19, 0.088, 0.94],
		[0.63, 0.28, -0.86, 0.19, 0.088, 0.96],
		[0.27, 0.40, -2.62, 0.20, 0.092, 0.88],
		[0.73, 0.40, -0.52, 0.20, 0.092, 0.90],
		[0.43, 0.42, -1.85, 0.17, 0.084, 0.97],
		[0.57, 0.42, -1.29, 0.17, 0.084, 0.95],
		[0.24, 0.56, -2.85, 0.21, 0.094, 0.84],
		[0.76, 0.56, -0.29, 0.21, 0.094, 0.86],
		[0.38, 0.61, -2.22, 0.18, 0.088, 0.91],
		[0.62, 0.61, -0.92, 0.18, 0.088, 0.92],
		[0.32, 0.76, -2.55, 0.18, 0.086, 0.80],
		[0.68, 0.76, -0.59, 0.18, 0.086, 0.82],
	]

	for y in sz:
		var py := (float(y) + 0.5) / float(sz)
		for x in sz:
			var px := (float(x) + 0.5) / float(sz)
			var best_a := 0.0
			var best_col := Color(0.0, 0.0, 0.0, 0.0)

			# Central woody twig stem.
			if py > 0.24 and py < 0.96:
				var stem_x := 0.5 + sin(py * 9.0) * 0.012
				var sd := absf(px - stem_x)
				var sw := lerpf(0.008, 0.018, py)
				if sd < sw:
					best_a = 1.0
					best_col = Color(0.32, 0.22, 0.18, 1.0)

			# Evaluate each botanical orchard leaf with midrib, lateral veins & crisp tip.
			for lf in leaves:
				var cx: float = float(lf[0])
				var cy: float = float(lf[1])
				var ang: float = float(lf[2])
				var len_l: float = float(lf[3])
				var wid_l: float = float(lf[4])
				var shade: float = float(lf[5])

				var dx := px - cx
				var dy := py - cy
				var ca := cos(ang)
				var sa := sin(ang)
				var u := (dx * ca + dy * sa) / len_l # along leaf length [-1..1]
				var v := (-dx * sa + dy * ca) / wid_l # across leaf width [-1..1]
				if u < -1.02 or u > 1.02 or absf(v) > 1.08:
					continue

				# Pointed apple/quince leaf silhouette with gentle fine serration.
				var env := maxf(0.0, (1.0 - u * u) * (0.94 - 0.18 * u))
				var serration := 1.0 + 0.055 * sin(u * 22.0) * (1.0 - u * u)
				var edge := env * serration
				var dist := absf(v) - edge
				if dist < 0.06:
					var alpha := clampf(1.0 - smoothstep_f(-0.04, 0.06, dist), 0.0, 1.0)
					if alpha > best_a:
						var midrib := 1.0 - smoothstep_f(0.0, 0.09, absf(v))
						var lat_vein := 1.0 - smoothstep_f(0.0, 0.14, absf(sin((u * 6.5 - absf(v) * 2.8) * PI)))
						var tip_glow := smoothstep_f(-0.3, 0.9, u) * 0.16
						var edge_warm := smoothstep_f(0.55, 1.0, absf(v) / maxf(edge, 0.05)) * 0.12
						var lum := clampf(shade * (0.86 + tip_glow + edge_warm - midrib * 0.16 - lat_vein * 0.06), 0.42, 1.0)
						# Neutral warm-ivory RGB so per-instance copper/crimson colors stay ultra-vivid.
						best_col = Color(lum, lum * 0.95, lum * 0.89, alpha)
						best_a = alpha

			if best_a > 0.01:
				img.set_pixel(x, y, best_col)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


# --- MultiMesh Utility & Math Helpers ---------------------------------------

## A crown for each tree, so the ones out of sight and out of the moon's reach cost
## nothing. A thinned copy with wider leaves throws the shadow.
static func _spawn_crowns(parent: Node3D, mat: Material, shade_mat: Material, frames: Array[Transform3D], colors: Array[Color], customs: Array[Color]) -> void:
	var trees := HUB_TREES + APPROACH_TREES + CORNER_TREES
	var crowns: Array[PackedInt32Array] = []
	crowns.resize(trees.size())
	for i in frames.size():
		var at := frames[i].origin
		var nearest := 0
		for k in trees.size():
			if Vector2(at.x - trees[k].x, at.z - trees[k].z).length_squared() < Vector2(at.x - trees[nearest].x, at.z - trees[nearest].z).length_squared():
				nearest = k
		crowns[nearest].append(i)
	for k in trees.size():
		if crowns[k].is_empty():
			continue
		for shade: bool in [false, true]:
			var own: Array[Transform3D] = []
			var tints: Array[Color] = []
			var sway: Array[Color] = []
			for n in crowns[k].size():
				if shade and n % SHADE_EVERY != 0:
					continue
				var i := crowns[k][n]
				own.append(frames[i].scaled_local(Vector3.ONE * SHADE_WIDER) if shade else frames[i])
				tints.append(colors[i])
				sway.append(customs[i])
			var crown := _spawn_multimesh(parent, ("crown_shade_%d" if shade else "foliage_clusters_%d") % k, _shade_mesh if shade else _foliage_mesh, shade_mat if shade else mat, own, tints, sway, shade, 2.8)
			if shade:
				crown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY


static func _spawn_multimesh(
	parent: Node3D,
	node_name: String,
	mesh: Mesh,
	mat: Material,
	frames: Array[Transform3D],
	colors: Array[Color],
	customs: Array[Color],
	cast_shadows: bool,
	aabb_pad: float = 1.0,
	y_bounds: Vector2 = Vector2.ZERO
) -> MultiMeshInstance3D:
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = colors.size() == frames.size() and not colors.is_empty()
	batch.use_custom_data = customs.size() == frames.size() and not customs.is_empty()
	batch.mesh = mesh
	batch.instance_count = frames.size()
	var bounds := AABB()
	var has_bounds := false
	for i in frames.size():
		var xf := frames[i]
		batch.set_instance_transform(i, xf)
		if batch.use_colors:
			batch.set_instance_color(i, colors[i])
		if batch.use_custom_data:
			batch.set_instance_custom_data(i, customs[i])
		if not has_bounds:
			bounds = AABB(xf.origin, Vector3.ZERO)
			has_bounds = true
		else:
			bounds = bounds.expand(xf.origin)
	var visual := MultiMeshInstance3D.new()
	visual.name = node_name
	visual.material_override = mat
	visual.multimesh = batch
	if has_bounds:
		bounds = bounds.grow(aabb_pad)
		if y_bounds.y > y_bounds.x:
			bounds.position.y = minf(bounds.position.y, y_bounds.x)
			bounds.size.y = maxf(bounds.size.y, y_bounds.y - bounds.position.y)
		visual.custom_aabb = bounds
	if not cast_shadows:
		visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(visual)
	return visual


static func smoothstep_f(edge0: float, edge1: float, x: float) -> float:
	var t := clampf((x - edge0) / maxf(edge1 - edge0, 0.00001), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)
