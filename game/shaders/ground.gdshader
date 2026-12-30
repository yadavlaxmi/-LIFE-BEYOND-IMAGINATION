shader_type spatial;
// COLOR.r picks: 0 dust, 0.5 park grass, 1 road. UV.x is -1..1 across a road, UV.y metres along, UV2.x width.
render_mode cull_disabled;
global uniform float wet;
varying vec3 wp;
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float n2(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y); }
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = wp.xz;
	float far = smoothstep(20.0, 90.0, length(VERTEX));
	float big = n2(p * 0.05), mid = n2(p * 0.6), fine = mix(n2(p * 9.0), 0.5, far);
	vec3 c; float rough = 0.95;
	if (COLOR.r > 0.8) {
		c = vec3(0.17, 0.17, 0.175) * (0.75 + 0.3 * mid + 0.25 * fine);
		c = mix(c, vec3(0.42, 0.35, 0.27), smoothstep(0.72, 1.0, abs(UV.x)) * (0.35 + 0.4 * mid));
		float ax = abs(UV.x) * UV2.x * 0.5;
		float aa = max(fwidth(ax), 0.01);
		if (UV2.x > 8.0) c = mix(c, vec3(0.8), (1.0 - smoothstep(0.07, 0.07 + aa, ax)) * step(0.45, fract(UV.y / 6.0)) * (0.5 + 0.4 * fine));
		if (UV2.x > 11.0) c = mix(c, vec3(0.75, 0.7, 0.5), (1.0 - smoothstep(0.06, 0.06 + aa, abs(ax - UV2.x * 0.5 + 0.7))) * 0.6);
		float puddle = smoothstep(0.55, 0.7, big * 0.5 + mid * 0.5) * wet;
		rough = mix(mix(0.92, 0.45, wet), 0.05, puddle);
		c *= 1.0 - 0.4 * wet;
	} else if (COLOR.r > 0.6) {
		c = vec3(0.5, 0.46, 0.42) * (0.75 + 0.3 * mid + 0.2 * fine);
		c *= 1.0 - 0.25 * (1.0 - far) * step(0.94, max(fract(p.x * 0.8), fract(p.y * 0.8)));
	} else if (COLOR.r > 0.3) {
		c = mix(vec3(0.16, 0.27, 0.08), vec3(0.34, 0.36, 0.14), big * 0.7 + fine * 0.3) * (0.7 + 0.5 * mid);
	} else {
		c = mix(vec3(0.42, 0.35, 0.26), vec3(0.33, 0.33, 0.18), smoothstep(0.45, 0.75, big)) * (0.75 + 0.25 * mid + 0.2 * fine);
	}
	ALBEDO = c * mix(1.0, 0.8, wet); ROUGHNESS = rough; SPECULAR = 0.35;
}
