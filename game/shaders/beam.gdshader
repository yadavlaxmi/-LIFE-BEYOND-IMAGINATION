shader_type spatial;
// A lit cone of dusty air under a street lamp or in front of a headlight. UV.y runs from the lamp outwards.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
global uniform float night;
uniform vec3 tint : source_color = vec3(1.0, 0.78, 0.48);
uniform float power = 0.1;
uniform float thick = 1.0;
void fragment() {
	float edge = pow(abs(dot(normalize(NORMAL), normalize(VIEW))), 2.2);
	ALBEDO = tint * power * thick * night * edge * pow(1.0 - UV.y, 1.6) * smoothstep(0.0, 0.04, UV.y); ALPHA = 1.0;
}
