class_name DaySky
extends Node3D
## Sun, moon, sky, fog, rain and street lights, driven by the core's clock.
var sun := DirectionalLight3D.new()
var we := WorldEnvironment.new()
var env := Environment.new()
var mat := ProceduralSkyMaterial.new()
var rain := CPUParticles3D.new()
var dust := CPUParticles3D.new()
var pool: Array[OmniLight3D] = []
var city: City
var night := 0.0
var wet := 0.0
var fog := 0.0
var indoor := false
func _ready() -> void:
	var sky := Sky.new(); sky.sky_material = mat; sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL; sky.radiance_size = Sky.RADIANCE_SIZE_64
	env.background_mode = Environment.BG_SKY; env.sky = sky; env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC; env.fog_enabled = true; env.fog_sky_affect = 0.15
	env.glow_enabled = true; env.glow_intensity = 0.5; env.glow_bloom = 0.05
	env.adjustment_enabled = true; env.adjustment_contrast = 1.06; env.adjustment_saturation = 1.08
	we.environment = env; add_child(we)
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS; sun.directional_shadow_max_distance = 90; sun.shadow_blur = 1.2; add_child(sun)
	for i in 8: var l := OmniLight3D.new(); l.omni_range = 22; l.light_color = Color(1, .78, .48); l.light_energy = 0; add_child(l); pool.append(l)
	for q in [[rain, 900, Vector3(0, -22, 0), .7], [dust, 60, Vector3(.4, .05, .2), 7.0]]:
		var p: CPUParticles3D = q[0]; p.amount = q[1]; p.lifetime = q[3]; p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX; p.direction = q[2].normalized(); p.spread = 2 if p == rain else 80; p.initial_velocity_min = q[2].length(); p.initial_velocity_max = q[2].length() * 1.1; p.gravity = Vector3.ZERO; p.local_coords = false; p.emitting = false; add_child(p)
	rain.emission_box_extents = Vector3(14, 1, 14); dust.emission_box_extents = Vector3(12, 2, 12)
	var rm := BoxMesh.new(); rm.size = Vector3(.012, .55, .012); var m := City.mat(Color(.75, .82, .9, .45)); m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; rm.material = m; rain.mesh = rm
	var dm := QuadMesh.new(); dm.size = Vector2(.025, .025); var m2 := m.duplicate(); m2.albedo_color = Color(1, .92, .75, .35); m2.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES; dm.material = m2; dust.mesh = dm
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
	sun.light_energy = (1.05 * smoothstep(0, .25, el) if el > 0 else .22) * (1 - fog * .75)
	sun.visible = not indoor
	sun.shadow_enabled = Settings.preset().shadows and not indoor
	var top := Color(.02, .03, .08).lerp(Color(.2, .42, .72), day).lerp(Color(.45, .48, .52), wet * day * .8)
	var hor := Color(.05, .06, .11).lerp(Color(.72, .76, .78), day).lerp(Color(1, .55, .28), warm * day * .75).lerp(Color(.55, .57, .6), wet * day * .8)
	mat.sky_top_color = top; mat.sky_horizon_color = hor; mat.ground_horizon_color = hor; mat.ground_bottom_color = hor * .5
	env.ambient_light_color = Color(.4, .45, .62).lerp(Color(.85, .88, .95), day) if not indoor else Color(1, .93, .82)
	env.ambient_light_energy = lerpf(.6, .55, day) if not indoor else .45
	env.fog_enabled = not indoor
	env.fog_light_color = hor; env.fog_density = .0009 + fog * .014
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
		for l in pool: l.light_energy = night * 9.0 if not indoor else 0.0
		for l in get_tree().get_nodes_in_group("night_lights"): l.light_energy = night * 3
	Sfx.mix("traffic", (0.03 if indoor else 0.22) * lerpf(1, .4, night), dt); Sfx.mix("birds", 0.0 if indoor else .16 * day * (1 - wet), dt)
	Sfx.mix("rain", wet * (.12 if indoor else .4) if w == "rain" else 0.0, dt); Sfx.mix("crickets", 0.0 if indoor else .05 * night * (1 - wet), dt); Sfx.mix("room", .1 if indoor else 0.0, dt)
