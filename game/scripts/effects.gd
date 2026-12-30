class_name Effects
extends Node3D
## Camera effects and particles: motion blur, light shafts, street light beams,
## soft shadow and occlusion quality, film colours, leaves, dust and splashes.
var sky: DaySky
var post := MeshInstance3D.new(); var pm := ShaderMaterial.new()
var beams: Array[MeshInstance3D] = []
var leaves := CPUParticles3D.new(); var drops := CPUParticles3D.new(); var puff := CPUParticles3D.new()
var _last := Transform3D(); var _cam: Camera3D; var _t := 0.0
static var _soft: GradientTexture2D
var _n := 0; var _since := 0.0; var _easy := 0
func _ready() -> void:
	add_to_group("effects"); process_priority = 100            # After the camera has moved.
	var q := QuadMesh.new(); q.size = Vector2(2, 2); post.mesh = q; pm.shader = load("res://shaders/post.gdshader"); pm.render_priority = -128; post.material_override = pm
	post.custom_aabb = AABB(Vector3.ONE * -5e4, Vector3.ONE * 1e5); post.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(post)
	var cone := CylinderMesh.new(); cone.top_radius = .16; cone.bottom_radius = 3.0; cone.height = 6.3; cone.cap_top = false; cone.cap_bottom = false; cone.radial_segments = 20; cone.rings = 1
	var bm := beam(.16)
	for i in 8: var b := MeshInstance3D.new(); b.mesh = cone; b.material_override = bm; b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; b.visible = false; add_child(b); beams.append(b)
	# Leaves let go of the nearest tree and drift down.
	_setup(leaves, 14, 6.0, Vector2(.13, .08), Color(.5, .47, .16), false); leaves.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX; leaves.emission_box_extents = Vector3(2.2, .6, 2.2); leaves.gravity = Vector3(.25, -.75, .12); leaves.initial_velocity_max = .5; leaves.spread = 180
	leaves.angular_velocity_min = -160; leaves.angular_velocity_max = 160; leaves.angle_max = 360; leaves.particle_flag_rotate_y = true; leaves.tangential_accel_min = -.5; leaves.tangential_accel_max = .5
	# Rain bursting on the ground round the player.
	_setup(drops, 160, .22, Vector2(.05, .05), Color(.8, .86, .92, .5), true); drops.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX; drops.emission_box_extents = Vector3(9, .01, 9); drops.direction = Vector3.UP; drops.spread = 35; drops.initial_velocity_min = .8; drops.initial_velocity_max = 1.5; drops.gravity = Vector3(0, -12, 0)
	_setup(puff, 10, .7, Vector2(.3, .3), Color(.6, .5, .38, .22), true); puff.one_shot = true; puff.explosiveness = .9; puff.direction = Vector3.UP; puff.spread = 70; puff.initial_velocity_min = .2; puff.initial_velocity_max = .6; puff.gravity = Vector3(0, -.2, 0); puff.scale_amount_curve = _grow()
	Settings.changed.connect(_quality); _quality()
static func beam(power: float, tint := Color(1, .78, .48)) -> ShaderMaterial:
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/beam.gdshader"); m.set_shader_parameter("power", power); m.set_shader_parameter("tint", tint); return m
static func soft_dot() -> GradientTexture2D:
	if _soft == null: _soft = GradientTexture2D.new(); _soft.fill = GradientTexture2D.FILL_RADIAL; _soft.fill_from = Vector2(.5, .5); _soft.fill_to = Vector2(1, .5); _soft.width = 32; _soft.height = 32; _soft.gradient = Gradient.new(); _soft.gradient.set_color(0, Color.WHITE); _soft.gradient.set_color(1, Color(1, 1, 1, 0))
	return _soft
static func _grow() -> Curve: var c := Curve.new(); c.max_value = 3; c.add_point(Vector2(0, .6)); c.add_point(Vector2(1, 2.6)); return c
static func fade(c: Color) -> Gradient: var g := Gradient.new(); g.set_color(0, c); g.set_color(1, Color(c, 0)); return g
func _setup(p: CPUParticles3D, n: int, life: float, size: Vector2, c: Color, soft: bool) -> void:
	p.amount = n; p.lifetime = life; p.local_coords = false; p.emitting = false; p.color_ramp = fade(c); p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(p)
	var q := QuadMesh.new(); q.size = size; var m := City.mat(Color.WHITE, 1); m.vertex_color_use_as_albedo = true; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if soft: m.albedo_texture = soft_dot(); m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	q.material = m; p.mesh = q
## Dust or spray thrown up by a wheel. The vehicle turns it on and tints it.
static func wheel_spray() -> CPUParticles3D:
	var p := CPUParticles3D.new(); p.amount = 26; p.lifetime = .9; p.local_coords = false; p.emitting = false; p.direction = Vector3(0, .55, 1); p.spread = 24; p.gravity = Vector3(0, -.6, 0); p.damping_min = 1; p.damping_max = 2; p.scale_amount_curve = _grow(); p.color_ramp = fade(Color(.62, .52, .39, .3)); p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var q := QuadMesh.new(); q.size = Vector2(.34, .34); var m := City.mat(Color.WHITE, 1); m.vertex_color_use_as_albedo = true; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.albedo_texture = soft_dot(); m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES; q.material = m; p.mesh = q
	return p
func kick(p: Vector3) -> void:
	if Settings.preset().fx > 0 and sky.wet < .1 and not sky.indoor: puff.global_position = p; puff.restart()
## Lowers the 3D resolution while the picture is slower than 30 frames a second, and raises it again when there is room.
func pace(dt: float) -> void:
	_since += dt; _n += 1
	if dt > .4: _since = 0; _n = 0; return   # Loading, or the tab was hidden.
	if _since < 1.5: return
	var ms := _since / _n * 1000.0; _since = 0; _n = 0
	var v := get_viewport(); var best: float = Settings.preset().scale; var s := v.scaling_3d_scale
	if ms > 31: _easy = 0; s = maxf(minf(.65, best), s - .1)
	elif ms < 20:
		_easy += 1
		if _easy > 3:   # Six calm seconds in a row.
			_easy = 0; s = minf(best, s + .05)
	else: _easy = 0
	if absf(s - v.scaling_3d_scale) > .01: v.scaling_3d_scale = s
func _quality() -> void:
	var p := Settings.preset()
	post.visible = p.fx > 0; pm.set_shader_parameter("blur_taps", 5 + p.fx * 2); pm.set_shader_parameter("shaft_taps", 6 + p.fx * 6)
	RenderingServer.directional_soft_shadow_filter_set_quality([RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW, RenderingServer.SHADOW_QUALITY_SOFT_LOW, RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM, RenderingServer.SHADOW_QUALITY_SOFT_HIGH][p.fx])
	RenderingServer.directional_shadow_atlas_set_size(4096 if p.fx > 1 else 2048, true)
	if sky: sky.quality()
## Film colours: a gentle S curve, cool shadows, warm highlights.
static func film() -> ImageTexture3D:
	var n := 17; var slices: Array[Image] = []
	for b in n:
		var im := Image.create(n, n, false, Image.FORMAT_RGB8)
		for g in n:
			for r in n:
				var c := Vector3(r, g, b) / float(n - 1); var l := c.dot(Vector3(.3, .59, .11))
				c = c.lerp(c * c * (Vector3.ONE * 3.0 - 2.0 * c), .28)
				c += Vector3(-.016, .004, .024) * (1.0 - smoothstep(.0, .5, l)) * smoothstep(.0, .08, l) + Vector3(.026, .01, -.022) * smoothstep(.45, .95, l)
				var gray := Vector3.ONE * c.dot(Vector3(.3, .59, .11)); c = gray.lerp(c, 1.0 - .22 * smoothstep(.75, 1.0, l))
				im.set_pixel(r, g, Color(clampf(c.x, 0, 1), clampf(c.y, 0, 1), clampf(c.z, 0, 1)))
		slices.append(im)
	var t := ImageTexture3D.new(); t.create(Image.FORMAT_RGB8, n, n, n, false, slices); return t
func _process(dt: float) -> void:
	pace(dt); var cam := get_viewport().get_camera_3d()
	if cam == null or sky == null: return
	var x := cam.get_camera_transform()
	if cam != _cam or x.origin.distance_to(_last.origin) > 3.0: _cam = cam; _last = x   # A cut, not a movement.
	pm.set_shader_parameter("last", Projection(_last.affine_inverse() * x)); _last = x
	# The same smear at any frame rate: a shutter open for 1/60 s.
	var pl: Player = cam.owner if cam.owner is Player else get_parent().player
	pm.set_shader_parameter("shutter", clampf(1.0 / 60.0 / maxf(dt, .001), .1, 1.0) * .6 if Settings.motion_blur else 0.0)
	pm.set_shader_parameter("keep", 0.0 if cam != pl.cam else (1.6 if pl.first_person else pl.arm.get_hit_length() + (2.6 if pl.ride else .9)))
	pm.set_shader_parameter("sun", x.basis.inverse() * sky.sun_at); pm.set_shader_parameter("shaft", sky.shaft)
	var p := pl.global_position if Sim.running else x.origin; var out := not sky.indoor
	drops.position = Vector3(p.x, .1, p.z); drops.emitting = out and sky.rain.emitting and Settings.preset().fx > 0
	for i in 8: var l := sky.pool[i]; beams[i].visible = out and l.visible and sky.night > .15 and l.position.y > 1; beams[i].position = l.position - Vector3.UP * 3.15
	_t -= dt
	if _t < 0 and sky.city:
		_t = 1.5; var best := INF; var at := Vector3.ZERO
		for t in sky.city.data.trees: var d := Vector2(t[0], t[1]).distance_squared_to(Vector2(p.x, p.z)); if d < best: best = d; at = Vector3(t[0], 4.0 * t[2], t[1])
		leaves.emitting = out and best < 900 and Settings.preset().fx > 0
		if leaves.emitting: leaves.position = at
