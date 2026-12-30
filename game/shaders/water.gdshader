shader_type spatial;
global uniform float wet;
varying vec3 wp;
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
uniform sampler2D noise : repeat_enable, filter_linear;   // Random dots; one smooth read replaces four computed ones.
float n2(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return textureLod(noise, (i + f + 0.5) / 256.0, 0.0).r; }
float wave(vec2 p) { return n2(p * 0.7 + TIME * 0.35) + 0.5 * n2(p * 2.1 - TIME * 0.5) + wet * 0.5 * n2(p * 9.0 + TIME * 5.0); }
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float a = wave(wp.xz), b = wave(wp.xz + vec2(0.15, 0.0)), c = wave(wp.xz + vec2(0.0, 0.15));
	vec3 n = normalize(vec3((a - b) * 0.8, 1.0, (a - c) * 0.8));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	ALBEDO = mix(vec3(0.05, 0.13, 0.11), vec3(0.2, 0.3, 0.32), f); ROUGHNESS = 0.06; METALLIC = 0.2; SPECULAR = 0.8;
}
