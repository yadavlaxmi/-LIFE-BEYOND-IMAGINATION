shader_type spatial;
// UV: metres along the wall and up. UV2: x = seed, y = 1 shop front, 0 street side, -1 side or back wall.
// Windows are really recessed: each pixel looks along the view ray to the depth of the glass.
render_mode cull_back;
global uniform float night;
uniform sampler2D plaster : repeat_enable, filter_linear_mipmap_anisotropic;   // Normal, roughness, occlusion.
varying float seed;
varying float shop;
varying vec3 wn;
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
uniform sampler2D noise : repeat_enable, filter_linear;   // Random dots; one smooth read replaces four computed ones.
float n2(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return textureLod(noise, (i + f + 0.5) / 256.0, 0.0).r; }
float box(vec2 p, vec2 a, vec2 b, float e) { vec2 s = smoothstep(a - e, a + e, p) * (1.0 - smoothstep(b - e, b + e, p)); return s.x * s.y; }
void vertex() { seed = UV2.x; shop = UV2.y; wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz); }
void fragment() {
	vec2 uv = UV;
	float e = clamp(fwidth(uv.x) + fwidth(uv.y), 0.01, 0.6);
	float floor_i = floor(uv.y / 3.2);
	float wide = mix(2.4, 3.6, fract(seed * 7.3));
	vec2 id = vec2(floor(uv.x / wide), floor_i);
	vec2 c = vec2(fract(uv.x / wide) * wide, uv.y - floor_i * 3.2);
	// The view ray in wall space: x along the wall, y up, z out of it.
	vec3 v = (INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz;
	vec3 t = normalize(cross(wn, vec3(0.0, 1.0, 0.0)));
	vec2 slide = clamp(vec2(dot(v, t), v.y) / max(dot(v, wn), 0.12), -4.0, 4.0);
	float near = 1.0 - smoothstep(0.03, 0.14, e);
	float back = step(shop, -0.5);
	vec3 wall = COLOR.rgb;
	float grime = n2(uv * vec2(0.9, 0.22) + seed * 50.0) * 0.6 + n2(uv * 3.0 + seed * 9.0) * 0.4;
	// Some back and side walls were never plastered.
	// Others have lost flakes of plaster, mostly low down.
	float flake = n2(uv * 0.9 + seed * 31.0) * 0.5 + n2(uv * 2.7 + seed * 7.0) * 0.3 + n2(uv * 8.0) * 0.2;
	float bare = back * max(step(0.7, fract(seed * 17.3)), step(0.3, fract(seed * 5.7)) * smoothstep(0.7, 0.73, flake + 0.12 * smoothstep(2.5, 0.0, uv.y)));
	vec4 tex = texture(plaster, uv / 2.4 + seed * 3.0); vec4 tex2 = texture(plaster, uv.yx / 9.3 + seed);
	vec2 slope = vec2(tex.x - 0.5, 0.5 - tex.y) * 1.3 + vec2(0.5 - tex2.y, tex2.x - 0.5) * 0.8; float ao = tex.w * mix(1.0, tex2.w, 0.5);
	vec2 br = vec2(uv.x / 0.23 + 0.5 * mod(floor(uv.y / 0.085), 2.0), uv.y / 0.085);
	float mortar = max(step(0.93, fract(br.x)), step(0.84, fract(br.y))) * near;
	vec3 brick = mix(vec3(0.4, 0.23, 0.17), vec3(0.52, 0.34, 0.25), h(floor(br)));
	wall = mix(wall, mix(brick, vec3(0.55, 0.5, 0.45), mortar), bare);
	vec2 bf = fract(br);   // Brick edges are rounded, and mortar lies deeper.
	slope += bare * near * 0.7 * vec2(smoothstep(0.8, 0.95, bf.x) - smoothstep(0.12, 0.0, bf.x), smoothstep(0.7, 0.85, bf.y) - smoothstep(0.16, 0.0, bf.y));
	ao *= 1.0 - 0.45 * mortar * bare;
	wall *= 0.74 + 0.34 * grime;
	wall *= 0.96 + 0.08 * n2(uv * 24.0) * near;
	float r = h(id + seed * 91.0);
	float has = step(mix(0.1, 0.62, back), r);
	float mid = wide * 0.5;
	float hw = mix(0.5, 0.75, fract(seed * 3.1)) * mix(1.0, 0.65, back);
	vec2 lo = vec2(mid - hw, 0.95), hi = vec2(mid + hw, 2.4);
	// Rain stains below sills and from the roof edge, and a damp, dark foot.
	float streak = n2(vec2(uv.x * 7.0, seed * 20.0)) * n2(vec2(uv.x * 2.1 + 9.0, uv.y * 0.3));
	wall *= 1.0 - 0.45 * streak * has * box(c, vec2(lo.x - 0.1, 0.05), vec2(hi.x + 0.1, 0.93), 0.2);
	wall *= 1.0 - 0.35 * streak * smoothstep(1.6, 0.0, 3.2 - c.y);
	wall *= mix(vec3(0.62, 0.6, 0.56), vec3(1.0), smoothstep(0.0, 0.9, uv.y + 0.5 * grime));
	wall *= 1.0 - 0.22 * box(c, vec2(-1.0, 3.04), vec2(99.0, 3.2), e);
	float win = box(c, lo, hi, e) * has;
	float frame = box(c, lo - 0.07, hi + 0.07, e) * has;
	// The concrete sunshade over each window, and its shadow.
	float shade = box(c, vec2(lo.x - 0.22, 2.56), vec2(hi.x + 0.22, 2.68), e) * has;
	float under = box(c, vec2(lo.x - 0.2, 2.1), vec2(hi.x + 0.24, 2.56), 0.12) * has;
	float sill = box(c, vec2(lo.x - 0.1, 0.84), vec2(hi.x + 0.1, 0.92), e) * has;
	vec3 col = wall * (1.0 - 0.38 * under);
	col = mix(col, COLOR.rgb * 0.95 + 0.06, frame * (1.0 - win));
	col = mix(col, vec3(0.62, 0.59, 0.54) * (0.8 + 0.3 * grime), max(shade, sill));
	vec2 deep = c - slide * 0.16;
	float glass_in = box(deep, lo, hi, e);
	vec2 q = (deep - lo) / (hi - lo);
	float leaf = abs(fract(q.x * 2.0) - 0.5) * 2.0;
	float wood = max(step(0.88, leaf), max(step(0.95, q.y), step(q.y, 0.05)));
	vec3 paint = mix(vec3(0.2, 0.13, 0.08), mix(vec3(0.1, 0.25, 0.22), vec3(0.55, 0.53, 0.48), step(0.6, fract(seed * 23.0))), step(0.4, fract(seed * 11.0)));
	// Behind the glass: a dim room, often with a curtain.
	vec2 room = c - slide * 0.55;
	float fold = 0.75 + 0.25 * sin(room.x * 38.0);
	vec3 cloth = 0.42 + 0.14 * cos(6.2832 * (h(id + 3.0) + vec3(0.0, 0.33, 0.67)));
	float curtain = step(0.45, h(id + 7.0)) * step(0.3, abs(q.x - 0.5) + 0.35 * h(id + 9.0));
	vec3 glass = mix(vec3(0.035, 0.045, 0.05), cloth * fold * 0.4, curtain);
	vec2 g = fract(c * vec2(7.0, 5.0));
	float bars = max(step(0.88, g.x), step(0.92, g.y)) * near;
	vec3 opening = mix(mix(glass, paint, wood), COLOR.rgb * 0.42, 1.0 - glass_in);
	opening *= 0.55 + 0.45 * smoothstep(2.4, 1.9, deep.y);
	col = mix(col, mix(opening, vec3(0.09), bars * 0.85), win);
	// An air conditioner here and there.
	float ac = box(c, vec2(hi.x + 0.12, 1.0), vec2(hi.x + 0.12 + 0.75, 1.52), e) * step(0.84, h(id + 21.0)) * has * step(1.0, floor_i) * step(hi.x + 0.95, wide);
	float fan = 1.0 - smoothstep(0.17, 0.2, length(c - vec2(hi.x + 0.4, 1.26)));
	col = mix(col, mix(vec3(0.78, 0.77, 0.73), vec3(0.16), fan * (0.6 + 0.4 * step(0.5, fract(length(c - vec2(hi.x + 0.4, 1.26)) * 26.0)))), ac);
	float clear = win * glass_in * (1.0 - wood) * (1.0 - bars) * (1.0 - curtain * 0.5);
	float rough = mix(mix(0.93, tex.z, 0.8), 0.1, clear);
	// Occlusion: corners of the window recess, under the sunshade, at the foot of the wall.
	vec2 rim = min(deep - lo, hi - deep);
	ao = mix(ao, smoothstep(-0.05, 0.22, min(rim.x, rim.y)) * 0.6 + 0.4, win);
	ao *= (1.0 - 0.45 * under) * mix(0.6, 1.0, smoothstep(0.0, 0.7, uv.y));
	slope *= 1.0 - max(win, ac);
	slope.y += 0.9 * (box(c, vec2(lo.x - 0.22, 2.64), vec2(hi.x + 0.22, 2.7), e) + box(c, vec2(lo.x - 0.1, 0.89), vec2(hi.x + 0.1, 0.94), e)) * has;
	float lit = clear * step(0.52, h(id * 1.7 + seed * 13.0)) * night;
	vec3 em = mix(vec3(1.0, 0.72, 0.38), vec3(0.8, 0.9, 1.0), step(0.7, h(id + 5.0))) * mix(vec3(1.0), cloth * 1.6, curtain) * lit * 0.9;
	if (shop > 0.5 && uv.y < 3.2) {
		float s = h(vec2(id.x, seed * 77.0));
		vec3 hue = 0.42 + 0.26 * cos(6.2832 * (s + vec3(0.0, 0.33, 0.67)));   // Sun-faded paint.
		float shutter = box(c, vec2(0.12, 0.0), vec2(wide - 0.12, 2.35), e);
		float sign_b = box(c, vec2(0.05, 2.42), vec2(wide - 0.05, 3.12), e);
		vec2 in_c = c - slide * 0.7;   // Goods on shelves, deep inside.
		vec3 goods = vec3(0.42, 0.36, 0.28) + 0.1 * cos(6.2832 * (h(floor(in_c * vec2(7.0, 3.0)) + seed) + vec3(0.0, 0.33, 0.67)));
		vec3 open_c = mix(vec3(0.1, 0.075, 0.06), goods * 0.5, step(0.18, fract(in_c.y * 3.0)) * step(0.12, fract(in_c.x * 7.0)) * step(0.25, h(floor(in_c * vec2(7.0, 3.0)) + 4.0)));
		open_c *= 0.45 + 0.55 * box(in_c, vec2(0.12, 0.0), vec2(wide - 0.12, 2.35), 0.25);
		vec3 closed_c = mix(vec3(0.4, 0.42, 0.43), hue * 0.45, 0.4) * (0.65 + 0.35 * abs(sin(c.y * 22.0)) * near + 0.2 * (1.0 - near)) * (0.8 + 0.3 * grime);
		float is_open = step(0.35, s);
		col = mix(col, mix(closed_c, open_c, is_open), shutter);
		vec3 board = mix(hue * 0.55 + 0.08, vec3(0.8, 0.78, 0.7), step(0.7, fract(s * 7.0)));
		col = mix(col, board * (0.85 + 0.25 * grime), sign_b);
		em = vec3(1.0, 0.85, 0.6) * open_c * shutter * is_open * night * 1.5 + board * sign_b * night * 0.5;
		rough = 0.8; slope *= 1.0 - max(shutter, sign_b); slope.y += shutter * (1.0 - is_open) * near * 0.6 * cos(c.y * 44.0);
		ao = mix(ao, mix(1.0, 0.45 + 0.55 * box(in_c, vec2(0.12, 0.0), vec2(wide - 0.12, 2.35), 0.4), is_open), shutter);
	}
	vec3 n = normalize(wn + (t * slope.x + vec3(0.0, 1.0, 0.0) * slope.y) * 0.9);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz); AO = ao; AO_LIGHT_AFFECT = 0.4;
	ALBEDO = col * mix(0.8, 1.0, ao); ROUGHNESS = rough; SPECULAR = mix(0.2, 0.7, clear); EMISSION = em;
}
