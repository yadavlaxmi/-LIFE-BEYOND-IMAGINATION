class_name DaySky
extends Node3D
## Sun, moon, sky, fog, rain and street lights, driven by the core's clock.
var sun := DirectionalLight3D.new()
var we := WorldEnvironment.new()
var env := Environment.new()
var mat := ShaderMaterial.new()
var sun_at := Vector3.UP         # Towards the sun, or the moon at night.
var shaft := Vector3.ZERO        # Colour and strength of light shafts.
var _tick := 0.0; var _wide := false
var rain := CPUParticles3D.new()
var dust := CPUParticles3D.new()
var pool: Array[OmniLight3D] = []
var city: City
var night := 0.0
var wet := 0.0
var fog := 0.0
var indoor := false
func _ready() -> void:
	mat.shader = load("res://shaders/sky.gdshader"); mat.set_shader_parameter("day_sky", load("res://textures/sky_day.hdr")); mat.set_shader_parameter("dusk_sky", load("res://textures/sky_dusk.hdr"))
	var sky := Sky.new(); sky.sky_material = mat; sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL; sky.radiance_size = Sky.RADIANCE_SIZE_64
	env.background_mode = Environment.BG_SKY; env.sky = sky; env.fog_sun_scatter = .25
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC; env.fog_enabled = true; env.fog_sky_affect = 0.15
	env.glow_enabled = true; env.glow_intensity = 0.5; env.glow_bloom = 0.05
	env.adjustment_enabled = true; env.adjustment_saturation = .94; env.adjustment_color_correction = Effects.film()
	quality()
	we.environment = env; add_child(we)
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS; sun.directional_shadow_max_distance = 75; sun.shadow_blur = 1.8; add_child(sun)
	for i in 8: var l := OmniLight3D.new(); l.omni_range = 22; l.light_color = Color(1, .78, .48); l.light_energy = 0; add_child(l); pool.append(l)
	for q in [[rain, 900, Vector3(0, -22, 0), .7], [dust, 60, Vector3(.4, .05, .2), 7.0]]:
		var p: CPUParticles3D = q[0]; p.amount = q[1]; p.lifetime = q[3]; p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX; p.direction = q[2].normalized(); p.spread = 2 if p == rain else 80; p.initial_velocity_min = q[2].length(); p.initial_velocity_max = q[2].length() * 1.1; p.gravity = Vector3.ZERO; p.local_coords = false; p.emitting = false; add_child(p)
	rain.emission_box_extents = Vector3(14, 1, 14); dust.emission_box_extents = Vector3(12, 2, 12)
	var rm := BoxMesh.new(); rm.size = Vector3(.012, .55, .012); var m := City.mat(Color(.75, .82, .9, .45)); m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; rm.material = m; rain.mesh = rm
	var dm := QuadMesh.new(); dm.size = Vector2(.025, .025); var m2 := m.duplicate(); m2.albedo_color = Color(1, .92, .75, .35); m2.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES; m2.albedo_texture = Effects.soft_dot(); dm.material = m2; dust.mesh = dm
func quality() -> void:
	# Screen-space occlusion darkens corners and the ground under things.
	env.ssao_enabled = Settings.preset().fx > 1; env.ssao_radius = .9; env.ssao_intensity = 1.8; env.ssao_power = 1.4; env.ssao_light_affect = .15
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if Settings.preset().fx > 1 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
func step(dt: float, pp: Vector3) -> void:
	var h: float = Sim.snap.tod / 60.0 if Sim.snap.started else 17.4
	var w: String = Sim.snap.get("weather", "clear")
	var el := sin((h - 6.2) / 12.0 * PI)          # Sun height, -1..1.
	var day := smoothstep(-0.12, 0.25, el)
	night = 1.0 - smoothstep(-0.05, 0.2, el)
	wet = move_toward(wet, 1.0 if w == "rain" else 0.0, dt * .1)
	fog = move_toward(fog, {"fog": 1.0, "haze": .35, "rain": .3}.get(w, .08), dt * .1)
	var warm := 1.0 - smoothstep(0.05, 0.5, absf(el))
	sun.rotation = Vector3(-maxf(absf(el), .12) * 1.15, (h - 12.0) * -.2 + .7, 0)
	sun.light_color = Color(1, .96, .88).lerp(Color(1, .58, .28), warm) if el > 0 else Color(.55, .65, .95)
	sun.light_energy = (.85 * smoothstep(0, .25, el) if el > 0 else .22) * (1 - fog * .75)
	sun.visible = not indoor
	sun.shadow_enabled = Settings.preset().shadows and not indoor
	var top := Color(.02, .03, .08).lerp(Color(.2, .42, .72), day).lerp(Color(.45, .48, .52), wet * day * .8)
	var hor := Color(.05, .06, .11).lerp(Color(.72, .76, .78), day).lerp(Color(1, .55, .28), warm * day * .75).lerp(Color(.55, .57, .6), wet * day * .8)
	sun_at = sun.basis.z; var gray := clampf(wet * .95 + fog * .8, 0, 1); var low := warm * day
	var glow := sun.light_color.srgb_to_linear(); var rgb := Vector3(glow.r, glow.g, glow.b)
	shaft = rgb * ((.05 + .3 * low + .22 * minf(fog, .5)) * day * (1 - wet) if el > 0 else .02) if not indoor else Vector3.ZERO
	_tick -= dt
	if _tick < 0:   # Each change also redraws the reflections, so not every frame.
		_tick = 4.0 if Sim.running else .5
		for q in [["sun_dir", sun_at], ["disc", rgb if el > 0 else Vector3(.5, .55, .65)], ["disc_size", .02 if el > 0 else .016], ["day", smoothstep(.08, .5, el)], ["dusk", smoothstep(-.16, .08, el) * (1 - smoothstep(.08, .5, el))], ["overcast", gray], ["haze", hor], ["dark", top * .6]]: mat.set_shader_parameter(q[0], q[1])
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR if indoor else Environment.AMBIENT_SOURCE_SKY; env.ambient_light_sky_contribution = .7; env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.ambient_light_color = Color(.4, .45, .62).lerp(Color(.85, .88, .95), day) if not indoor else Color(1, .93, .82)
	env.ambient_light_energy = lerpf(1.5, .95, day) if not indoor else .45
	env.fog_enabled = not indoor
	env.fog_light_color = hor; env.fog_density = .0006 + fog * .014
	RenderingServer.global_shader_parameter_set("night", night); RenderingServer.global_shader_parameter_set("wet", wet)
	rain.position = pp + Vector3.UP * 11; rain.emitting = wet > .3 and w == "rain" and not indoor
	dust.position = pp + Vector3.UP * 1.5; dust.emitting = wet < .1 and not indoor and Settings.quality != "low"
	if city:
		city.lamp_glow.emission_energy_multiplier = night * 5
		if night > .05 and not indoor and Engine.get_process_frames() % 20 == 0:
			var near := []
			for q in city.lamps: var d := q.distance_squared_to(pp); if d < 4900: near.append([d, q])
			near.sort_custom(func(a, b): return a[0] < b[0])
			for i in 8: pool[i].visible = i < near.size(); if i < near.size(): pool[i].position = near[i][1]
		for l in pool: l.light_energy = night * 13.0 if not indoor else 0.0
		for l in get_tree().get_nodes_in_group("night_lights"): l.light_energy = night * 3
	Sfx.mix("traffic", (0.03 if indoor else 0.22) * lerpf(1, .4, night), dt); Sfx.mix("birds", 0.0 if indoor else .16 * day * (1 - wet), dt)
	Sfx.mix("rain", wet * (.12 if indoor else .4) if w == "rain" else 0.0, dt); Sfx.mix("crickets", 0.0 if indoor else .05 * night * (1 - wet), dt); Sfx.mix("room", .1 if indoor else 0.0, dt)
