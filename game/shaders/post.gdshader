shader_type spatial;
// Camera motion blur and light shafts. Runs after everything solid and before glass, rain and smoke.
// The browser's renderer has no volumetric fog or compositor, so this is one full-screen triangle pair.
render_mode unshaded, fog_disabled, depth_test_disabled, depth_draw_never, cull_disabled, shadows_disabled;
uniform sampler2D screen : hint_screen_texture, filter_linear, repeat_disable;
uniform sampler2D depth_t : hint_depth_texture, filter_nearest, repeat_disable;
uniform mat4 last;                 // From this frame's camera space to the last frame's.
uniform float shutter = 0.0;       // Share of the frame's movement that is smeared.
uniform float keep = 0.0;          // Anything nearer than this stays sharp: the player, the vehicle.
uniform int blur_taps = 6;
uniform int shaft_taps = 12;
uniform vec3 sun = vec3(0.0, 0.0, 1.0);   // Direction in camera space.
uniform vec3 shaft = vec3(0.0);
void vertex() { POSITION = vec4(VERTEX.xy, 1.0, 1.0); }
void fragment() {
	vec2 uv = SCREEN_UV;
	float noise = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
	vec3 col = texture(screen, uv).rgb;
	if (shutter > 0.0) {
		float z = texture(depth_t, uv).r;
		vec4 p = INV_PROJECTION_MATRIX * vec4(vec3(uv, z) * 2.0 - 1.0, 1.0);
		vec3 at = p.xyz / max(p.w, 1e-6);
		if (z < 1e-6) at = normalize(at) * 3000.0;
		if (length(at) > keep) {
			vec4 q = PROJECTION_MATRIX * vec4((last * vec4(at, 1.0)).xyz, 1.0);
			vec2 v = q.w > 0.0 ? (uv - (q.xy / q.w * 0.5 + 0.5)) * shutter : vec2(0.0);
			float l = length(v); v *= min(1.0, 0.035 / max(l, 1e-6));
			if (l > 0.0012) {
				for (int i = 1; i < blur_taps; i++) col += texture(screen, uv + v * ((float(i) + noise) / float(blur_taps) - 0.5)).rgb;
				col /= float(blur_taps);
			}
		}
	}
	if (dot(shaft, vec3(1.0)) > 0.002 && sun.z < -0.05) {
		vec4 s = PROJECTION_MATRIX * vec4(sun * 100.0, 1.0);
		vec2 to = (s.xy / s.w * 0.5 + 0.5 - uv);
		vec2 stepv = to * min(1.0, 0.55 / max(length(to), 1e-4)) / float(shaft_taps);
		float sum = 0.0; float w = 1.0; float all = 0.0;
		for (int i = 0; i < shaft_taps; i++) {
			vec2 q = uv + stepv * (float(i) + noise);
			sum += w * step(texture(depth_t, clamp(q, 0.001, 0.999)).r, 1e-6); all += w; w *= 0.93;
		}
		float a = length(to * vec2(VIEWPORT_SIZE.x / VIEWPORT_SIZE.y, 1.0));
		col += shaft * (sum / all) * exp(-a * 2.6) * smoothstep(-0.05, -0.3, sun.z);
	}
	vec2 e = uv - 0.5; col *= 1.0 - 0.42 * dot(e, e);     // Lens falloff.
	ALBEDO = col; ALPHA = 1.0;
}
