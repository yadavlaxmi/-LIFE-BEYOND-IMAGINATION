shader_type sky;
// Two photographed HDR skies (day and dusk), turned so their sun matches the game's, plus our own sun, moon and stars.
uniform sampler2D day_sky : filter_linear, repeat_enable, hint_default_black;
uniform sampler2D dusk_sky : filter_linear, repeat_enable, hint_default_black;
uniform vec3 sun_dir = vec3(0.0, 1.0, 0.0);
uniform vec3 disc = vec3(1.0);      // Colour of the sun or moon.
uniform float disc_size = 0.012;
uniform float day = 1.0;
uniform float dusk = 0.0;
uniform float overcast = 0.0;
uniform vec3 haze : source_color = vec3(0.7);
uniform vec3 dark : source_color = vec3(0.02, 0.03, 0.07);
float h(vec3 p) { return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453); }
vec3 pano(sampler2D t, vec3 d) {
	float u = (atan(d.x, -d.z) - atan(sun_dir.x, -sun_dir.z)) / TAU + 0.5;
	return textureLod(t, vec2(u, clamp(acos(clamp(d.y, -1.0, 1.0)) / PI * 1024.0 / 544.0, 0.001, 0.999)), 0.0).rgb;
}
void sky() {
	vec3 d = EYEDIR;
	vec3 c = dark * (1.4 - 0.7 * max(d.y, 0.0));
	if (day > 0.0) c += pano(day_sky, d) * day;
	if (dusk > 0.0) c += pano(dusk_sky, d) * dusk;
	float up = max(d.y, 0.0);
	c = mix(c, haze * (0.75 + 0.35 * up), overcast);
	c = mix(c, haze, exp(-up * mix(14.0, 4.0, overcast)) * 0.85);    // The horizon melts into the fog.
	if (d.y < 0.0) c = mix(haze, haze * vec3(0.42, 0.38, 0.32), smoothstep(0.0, -0.25, d.y));
	if (!AT_CUBEMAP_PASS) {
		float a = acos(clamp(dot(d, sun_dir), -1.0, 1.0)); float free = (1.0 - overcast) * smoothstep(-0.02, 0.03, d.y);
		c += disc * (smoothstep(disc_size, disc_size * 0.8, a) * 6.0 + exp(-a * 22.0) * 0.5 + exp(-a * 5.0) * 0.12) * free;
		vec3 cell = floor(d * 170.0); float s = step(0.9972, h(cell)) * smoothstep(0.5, 0.1, length(fract(d * 170.0) - 0.5));
		c += vec3(0.85, 0.9, 1.0) * s * h(cell + 3.0) * free * clamp(1.0 - (day + dusk) * 6.0, 0.0, 1.0);
	}
	COLOR = c;
}
