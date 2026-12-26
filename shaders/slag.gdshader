shader_type spatial;
render_mode cull_back, specular_schlick_ggx;

uniform vec3 crust_color : source_color = vec3(0.075, 0.058, 0.055);
uniform vec3 magma_mid : source_color = vec3(0.92, 0.22, 0.03);
uniform vec3 magma_hot : source_color = vec3(1.0, 0.72, 0.22);
uniform float scale = 4.2;
uniform float speed = 0.35;
uniform float motion_scale = 1.0;

varying vec2 surface;

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 axis = abs(MODEL_NORMAL_MATRIX * NORMAL);
	surface = axis.y > 0.5 ? world.xz : vec2(axis.x > axis.z ? world.z : world.x, world.y);
}

vec2 hash2(vec2 p) {
	p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)));
	return fract(sin(p) * 43758.5453);
}

float hash1(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash1(i), hash1(i + vec2(1.0, 0.0)), f.x),
		mix(hash1(i + vec2(0.0, 1.0)), hash1(i + vec2(1.0, 1.0)), f.x),
		f.y
	);
}

// Voronoi plate-edge distance: x = edge distance (0 at crack), y = nearest cell id.
vec2 voronoi_cracks(vec2 p, float drift) {
	vec2 ip = floor(p);
	vec2 fp = fract(p);
	float f1 = 8.0;
	float f2 = 8.0;
	float cid = 0.0;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 g = vec2(float(i), float(j));
			vec2 o = hash2(ip + g);
			o = 0.5 + 0.38 * sin(drift + 6.2831 * o);
			vec2 r = g + o - fp;
			float d = dot(r, r);
			if (d < f1) {
				f2 = f1;
				f1 = d;
				cid = o.x;
			} else if (d < f2) {
				f2 = d;
			}
		}
	}
	return vec2(sqrt(f2) - sqrt(f1), cid);
}

void fragment() {
	float t = TIME * speed * motion_scale;
	vec2 uv = surface * (scale * 0.22) + vec2(0.0, -t * 0.24);
	// Irregular domain warp so cooled slag plates look jagged and natural.
	float w1 = noise(uv * 1.45 + vec2(t * 0.14, -t * 0.18));
	float w2 = noise(uv * 2.9 - vec2(t * 0.11, t * 0.15));
	vec2 warped = uv + vec2(w1 - 0.5, w2 - 0.5) * 0.52;

	vec2 primary = voronoi_cracks(warped * 1.45, t * 0.55);
	vec2 secondary = voronoi_cracks(warped * 3.1 + vec2(4.2, 1.7), t * 0.38);

	// Primary fissures between large slag plates + hairline hot fractures.
	float big_crack = 1.0 - smoothstep(0.015, 0.135, primary.x);
	float big_core = 1.0 - smoothstep(0.004, 0.042, primary.x);
	float fine_crack = (1.0 - smoothstep(0.008, 0.055, secondary.x)) * (0.45 + 0.55 * w1);

	float heat = clamp(max(big_crack, fine_crack * 0.72), 0.0, 1.0);
	float core = clamp(max(big_core, fine_crack * 0.42 * w2), 0.0, 1.0);
	float pulse = 0.84 + 0.16 * sin(t * 2.4 + primary.y * 6.2831 + w1 * 3.0);

	// Dark, pitted, matte cooled basaltic/iron slag crust covering ~80% of the surface.
	float grain = noise(uv * 14.0);
	float plate_var = 0.78 + 0.36 * primary.y;
	vec3 crust = crust_color * plate_var * (0.76 + 0.34 * grain);
	// Deep cherry-red cooling lip right along each fissure.
	vec3 lip_col = vec3(0.44, 0.06, 0.01);
	vec3 col = mix(crust, lip_col, smoothstep(0.04, 0.35, heat));
	col = mix(col, magma_mid, smoothstep(0.28, 0.78, heat));
	col = mix(col, magma_hot, smoothstep(0.25, 0.90, core));

	// True raised plate bevel relief along crack edges + pitted grain.
	float bevel = smoothstep(0.035, 0.20, primary.x);
	float h0 = bevel * 0.72 + grain * 0.28;
	float gx = noise((uv + vec2(0.04, 0.0)) * 14.0) - grain;
	float gy = noise((uv + vec2(0.0, 0.04)) * 14.0) - grain;
	vec2 bslope = vec2(dFdx(bevel), dFdy(bevel)) * 18.0 + vec2(gx, gy) * 2.2;
	NORMAL_MAP = normalize(vec3(-clamp(bslope, vec2(-1.4), vec2(1.4)), 1.0)) * 0.5 + 0.5;
	NORMAL_MAP_DEPTH = 0.82;

	ALBEDO = col;
	ROUGHNESS = mix(0.90, 0.26, heat) - grain * 0.12 * (1.0 - heat);
	METALLIC = mix(0.14, 0.0, heat);
	// Crust stays completely unlit; only the molten cracks glow warmly.
	EMISSION = (magma_mid * pow(heat, 1.30) * 1.55 + magma_hot * core * 1.75) * pulse;
}
