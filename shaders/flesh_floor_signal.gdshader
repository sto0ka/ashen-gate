shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;

// Non-colliding animated floor signal in the Breathing Hall & Crossing Dial.
// West side (x < 0) answers to st.lung_done (emerald-teal);
// East side (x > 0) answers to st.loom_done (electric cyan-blue).
// COLOR.a < 0.5 : Crossing dial dual crescent lobes (UV in [0..1] -> [-1..1])
// COLOR.a >= 0.5: South approach twin arterial conduits (UV.x in [0..1], UV.y 0=north..1=south)

uniform float u_time = 0.0;
uniform float u_pulse = 0.0;
uniform float u_breath = 0.0;
uniform float u_systole = 0.0;
uniform float u_lung = 0.0;
uniform float u_loom = 0.0;
uniform float u_done = 0.0;

void fragment() {
	vec3 lung_col = mix(vec3(0.08, 0.92, 0.56), vec3(0.92, 0.78, 0.36), u_done * 0.45);
	vec3 loom_col = mix(vec3(0.08, 0.62, 1.00), vec3(0.92, 0.78, 0.36), u_done * 0.45);

	if (COLOR.a < 0.5) {
		// Crossing dial dual-lobe indicator (nested cleanly inside r = 2.82m)
		vec2 p = UV * 2.0 - 1.0;
		float r = length(p);
		if (r > 0.98) {
			discard;
		}
		float east = step(0.0, p.x);
		float active = mix(u_lung, u_loom, east);
		vec3 tint = mix(lung_col, loom_col, east);

		// Sculpted kidney/crescent lobe mask on each half, leaving center hub & divider crisp
		float ax = abs(p.x);
		float spine_gap = smoothstep(0.07, 0.13, ax);
		float hub_gap = smoothstep(0.17, 0.24, r);
		float outer_mask = 1.0 - smoothstep(0.84, 0.93, r);
		float lobe_fill = spine_gap * hub_gap * outer_mask;

		// Crisp inner & outer brass-etched hairline rings
		float ring_out = exp(-abs(r - 0.89) * 58.0);
		float ring_in = exp(-abs(r - 0.22) * 58.0);
		float spine_rim = exp(-abs(ax - 0.10) * 55.0) * smoothstep(0.20, 0.28, r) * (1.0 - smoothstep(0.84, 0.92, r));

		// Animated wave sweeping northward (-Y in UV -> north -Z) and radially outward on breath
		float north_prog = clamp(0.5 - p.y * 0.5, 0.0, 1.0);
		float wave_r = exp(-pow(fract(r * 1.15 - u_pulse) - 0.12, 2.0) * 48.0);
		float wave_n = exp(-pow(fract(north_prog * 0.9 - u_pulse) - 0.15, 2.0) * 32.0);

		float dormant_glow = 0.06 + 0.04 * u_breath;
		float active_glow = 0.22 + 0.16 * u_breath + 0.26 * u_systole + 0.55 * wave_r + 0.40 * wave_n;
		float fill_e = lobe_fill * mix(dormant_glow, active_glow, active);
		float rim_e = (ring_out * 0.35 + ring_in * 0.28 + spine_rim * 0.42) * mix(0.22, 0.95, active);

		// Subtle vein striations inside active lobe
		float striation = 0.5 + 0.5 * sin(r * 26.0 - u_time * 1.6 + abs(p.y) * 6.0);
		fill_e *= (0.72 + 0.28 * striation);

		ALBEDO = tint * (fill_e + rim_e);
		ALPHA = 1.0;
	} else {
		// South approach twin arterial floor conduits (x in [-1.95..1.95], z in [3.8..33.8])
		// UV.x: 0 (west -1.95) .. 1 (east +1.95); UV.y: 0 (north z=3.8) .. 1 (south z=33.8)
		float x_norm = UV.x * 2.0 - 1.0;
		float east = step(0.0, x_norm);
		float active = mix(u_lung, u_loom, east);
		vec3 tint = mix(lung_col, loom_col, east);

		// Two main arterial tracks at x_norm = ±0.42 (~ ±0.82m) with subtle sinuous breath ripple
		float ripple = sin(UV.y * 18.0 + u_time * 0.9) * 0.025 * active;
		float d_main = abs(abs(x_norm) - 0.42 - ripple);
		float core = exp(-d_main * 36.0);
		float halo = exp(-d_main * 11.0);
		float edge_rim = exp(-abs(d_main - 0.055) * 95.0);

		// Longitudinal traveling signal pulse heading north (from UV.y=1 south to UV.y=0 north)
		float travel = fract((1.0 - UV.y) * 2.4 - u_pulse);
		float surge = exp(-travel * 11.0);
		float secondary = exp(-fract(travel + 0.5) * 14.0) * 0.45;

		// Soft longitudinal end-fade near feed pipe and dial
		float end_fade = smoothstep(0.0, 0.06, UV.y) * (1.0 - smoothstep(0.94, 1.0, UV.y));

		// Small periodic node ticks along the vein
		float ticks = pow(0.5 + 0.5 * cos(UV.y * 62.8318), 10.0) * exp(-d_main * 22.0);

		float base_e = (0.055 * core + 0.03 * edge_rim) * (0.7 + 0.3 * u_breath);
		float live_e = (0.20 * core + 0.08 * halo + 0.10 * ticks + (0.78 * core + 0.24 * halo) * (surge + secondary) * (0.85 + 0.35 * u_systole));

		ALBEDO = tint * mix(base_e, live_e, active) * end_fade;
		ALPHA = 1.0;
	}
}
