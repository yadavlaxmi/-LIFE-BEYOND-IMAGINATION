shader_type spatial;
// COLOR.r picks: 0 dust, 0.5 park grass, 1 road. UV.x is -1..1 across a road, UV.y metres along, UV2.x width.
render_mode cull_disabled;
global uniform float wet;
uniform sampler2D asphalt_map : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D soil_map : repeat_enable, filter_linear_mipmap_anisotropic;
// Footprints and tyre ruts near the player (see tracks.gd). They really lower the ground.
uniform sampler2D tracks : repeat_enable, filter_linear;
uniform vec2 tracks_at = vec2(1e6);
uniform bool patch = false;        // The fine mesh round the player; the big plane leaves a hole for it.
const float SIZE = 25.6;           // Metres covered by the track map.
const float SINK = 0.055;
varying vec3 wp;
varying float kind;
float pressed(vec2 p) { vec2 d = abs(p - tracks_at); return textureLod(tracks, p / SIZE, 0.0).r * (1.0 - smoothstep(9.0, 9.8, max(d.x, d.y))); }
float h(vec2 p) { p = mod(p, 512.0);  // Kalyanpur is 8 km from the origin; big numbers turn the noise into blocks.
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
uniform sampler2D noise : repeat_enable, filter_linear;   // Random dots; one smooth read replaces four computed ones.
float n2(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return textureLod(noise, (i + f + 0.5) / 256.0, 0.0).r; }
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; kind = COLOR.r;
	if (patch) VERTEX.y -= SINK * pressed(wp.xz);
}
void fragment() {
	vec2 p = wp.xz;
	float far = smoothstep(20.0, 90.0, length(VERTEX));
	float big = n2(p * 0.05), mid = n2(p * 0.6), fine = mix(n2(p * 9.0), 0.5, far);
	vec3 c; float rough = 0.95; vec2 slope = vec2(0.0); float ao = 1.0;
	vec2 hole = abs(p - tracks_at);
	if (!patch && kind < 0.1 && max(hole.x, hole.y) < 9.9) discard;
	// Normal in xy, roughness in z, occlusion in w. Two sizes hide the repeat.
	vec4 near_t = kind > 0.6 ? texture(asphalt_map, p / 1.7) : texture(soil_map, p / 2.3);
	vec4 wide_t = kind > 0.6 ? texture(asphalt_map, p.yx / 9.1) : texture(soil_map, p.yx / 11.7);
	slope = (near_t.xy - 0.5) * (kind > 0.6 ? 1.5 : 0.9) + (0.5 - wide_t.yx) * 0.7; ao = near_t.w * mix(1.0, wide_t.w, 0.5);
	float print = 0.0;
	if (kind < 0.6 && max(hole.x, hole.y) < 9.8) {
		print = pressed(p); float e = 0.05;
		vec2 g = vec2(pressed(p + vec2(e, 0.0)) - pressed(p - vec2(e, 0.0)), pressed(p + vec2(0.0, e)) - pressed(p - vec2(0.0, e)));
		slope = slope * (1.0 - 0.7 * print) + vec2(g.x, -g.y) * SINK * 13.0; ao *= 1.0 - 0.35 * print;
	}
	if (kind > 0.8) {
		c = vec3(0.215, 0.213, 0.215) * (0.75 + 0.3 * mid + 0.25 * fine);
		c = mix(c, vec3(0.42, 0.35, 0.27), smoothstep(0.72, 1.0, abs(UV.x)) * (0.35 + 0.4 * mid));
		float ax = abs(UV.x) * UV2.x * 0.5;
		float aa = max(fwidth(ax), 0.01);
		if (UV2.x > 8.0) c = mix(c, vec3(0.8), (1.0 - smoothstep(0.07, 0.07 + aa, ax)) * step(0.45, fract(UV.y / 6.0)) * (0.5 + 0.4 * fine));
		if (UV2.x > 11.0) c = mix(c, vec3(0.75, 0.7, 0.5), (1.0 - smoothstep(0.06, 0.06 + aa, abs(ax - UV2.x * 0.5 + 0.7))) * 0.6);
		float puddle = smoothstep(0.55, 0.7, big * 0.5 + mid * 0.5) * wet;
		rough = mix(mix(0.92, 0.45, wet), 0.05, puddle);
		c *= 1.0 - 0.4 * wet; slope *= 1.0 - puddle; rough = min(rough, mix(near_t.z, 0.05, wet));
	} else if (kind > 0.6) {
		c = vec3(0.5, 0.46, 0.42) * (0.75 + 0.3 * mid + 0.2 * fine);
		c *= 1.0 - 0.25 * (1.0 - far) * step(0.94, max(fract(p.x * 0.8), fract(p.y * 0.8)));
	} else if (kind > 0.3) {
		c = mix(vec3(0.16, 0.27, 0.08), vec3(0.34, 0.36, 0.14), big * 0.7 + fine * 0.3) * (0.7 + 0.5 * mid);
	} else {
		c = mix(vec3(0.42, 0.35, 0.26), vec3(0.33, 0.33, 0.18), smoothstep(0.45, 0.75, big)) * (0.75 + 0.25 * mid + 0.2 * fine);
	}
	c *= 1.0 - 0.42 * print;   // Pressed earth is darker.
	vec3 n = normalize(vec3(slope.x, 1.0, -slope.y)); if (wp.y > 3.0) n = vec3(0.0, 1.0, 0.0);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	AO = ao; AO_LIGHT_AFFECT = 0.35;
	ALBEDO = c * mix(0.75, 1.0, ao) * mix(1.0, 0.8, wet); ROUGHNESS = rough; SPECULAR = 0.35;
}
