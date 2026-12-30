shader_type spatial;
// UV: metres along the wall and up. UV2: x = seed, y = 1 for a shop front.
render_mode cull_back;
global uniform float night;
varying float seed;
varying float shop;
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float n2(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y); }
float box(vec2 p, vec2 a, vec2 b, float e) { vec2 s = smoothstep(a - e, a + e, p) * (1.0 - smoothstep(b - e, b + e, p)); return s.x * s.y; }
void vertex() { seed = UV2.x; shop = UV2.y; }
void fragment() {
	vec2 uv = UV;
	float e = clamp(fwidth(uv.x) + fwidth(uv.y), 0.01, 0.6);
	float floor_i = floor(uv.y / 3.2);
	float wide = mix(2.4, 3.6, fract(seed * 7.3));
	vec2 id = vec2(floor(uv.x / wide), floor_i);
	vec2 c = vec2(fract(uv.x / wide) * wide, uv.y - floor_i * 3.2);
	vec3 wall = COLOR.rgb;
	float grime = n2(uv * vec2(0.9, 0.22) + seed * 50.0) * 0.6 + n2(uv * 3.0 + seed * 9.0) * 0.4;
	wall *= 0.78 + 0.32 * grime;
	wall *= 1.0 - 0.25 * smoothstep(0.7, 0.0, uv.y);
	wall *= 1.0 - 0.18 * box(c, vec2(-1.0, 2.98), vec2(99.0, 3.2), e);
	float r = h(id + seed * 91.0);
	float mid = wide * 0.5;
	vec2 half_w = vec2(mix(0.5, 0.75, fract(seed * 3.1)), 0.0);
	float win = box(c, vec2(mid - half_w.x, 0.95), vec2(mid + half_w.x, 2.45), e) * step(0.12, r);
	float frame = box(c, vec2(mid - half_w.x - 0.1, 0.83), vec2(mid + half_w.x + 0.1, 2.57), e) * step(0.12, r);
	float bars = clamp(step(0.88, fract(c.x * 4.5)) + step(0.9, fract(c.y * 2.6)), 0.0, 1.0) * (1.0 - smoothstep(0.03, 0.12, e));
	vec3 col = mix(wall, wall * 1.25 + 0.05, frame);
	vec3 glass = mix(vec3(0.06, 0.09, 0.11), vec3(0.2, 0.26, 0.3), n2(id * 3.0 + seed));
	col = mix(col, mix(glass, vec3(0.12), bars * 0.8), win);
	float rough = mix(0.93, 0.25, win * (1.0 - bars));
	float lit = win * step(0.52, h(id * 1.7 + seed * 13.0)) * night;
	vec3 em = mix(vec3(1.0, 0.72, 0.38), vec3(0.8, 0.9, 1.0), step(0.7, h(id + 5.0))) * lit * (1.0 - bars * 0.7) * 0.9;
	if (shop > 0.5 && uv.y < 3.2) {
		float s = h(vec2(id.x, seed * 77.0));
		vec3 hue = 0.5 + 0.5 * cos(6.2832 * (s + vec3(0.0, 0.33, 0.67)));
		float shutter = box(c, vec2(0.12, 0.0), vec2(wide - 0.12, 2.35), e);
		float sign_b = box(c, vec2(0.05, 2.42), vec2(wide - 0.05, 3.12), e);
		float letters = step(0.45, h(floor(vec2(c.x * 5.0, 1.0)) + seed)) * box(vec2(fract(c.x * 5.0), c.y), vec2(0.15, 2.6), vec2(0.85, 2.92), e) * step(0.3, c.x) * step(c.x, wide - 0.3);
		vec3 open_c = mix(vec3(0.18, 0.13, 0.1), hue * 0.5, step(0.5, h(floor(c * vec2(3.0, 2.2)) + seed)));
		vec3 closed_c = hue * 0.4 * (0.75 + 0.25 * step(0.5, fract(c.y * 7.0)));
		float is_open = step(0.25, s);
		col = mix(col, mix(closed_c, open_c, is_open), shutter);
		col = mix(col, mix(hue * 0.75, vec3(0.95), letters), sign_b);
		em = vec3(1.0, 0.85, 0.6) * open_c * shutter * is_open * night * 1.5 + mix(hue, vec3(1.0), letters) * sign_b * night * 0.6;
		rough = 0.8;
	}
	ALBEDO = col; ROUGHNESS = rough; SPECULAR = mix(0.2, 0.6, win); EMISSION = em;
}
