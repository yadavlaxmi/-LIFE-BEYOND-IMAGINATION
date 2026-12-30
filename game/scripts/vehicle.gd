class_name Vehicle
extends CharacterBody3D
## A vehicle the player can drive. Handling lives here; fuel, wear, fines and
## ownership are decided by the C++ core.
var id := 0; var kind := "car"; var title := ""; var speed := 0.0; var steer := 0.0; var top := 14.0; var fresh := false
var rider: Human; var m: Node3D; var driver: Player
var _body: Node3D; var _lamp := SpotLight3D.new(); var _snd: AudioStreamPlayer3D; var _metres := 0.0; var _t := 0.0; var _cool := 0.0; var _dead := false; var _smoke := CPUParticles3D.new(); var _left := false
func setup(s: Dictionary, main: Node3D) -> void:
	m = main; id = int(s.id); kind = s.kind; title = s.name; top = s.top; position = Vector3(s.x, .12, s.z); rotation.y = s.yaw
	seed(hash(s.type) + id); _body = m.traffic.body(kind, true); randomize(); _body.position.y = .06; add_child(_body)
	var c := CollisionShape3D.new(); var b := BoxShape3D.new(); b.size = Vector3(1.62, 1.35, 3.9) if kind == "car" else Vector3(.6, 1.3, 1.75); c.shape = b; c.position.y = b.size.y / 2 + .04; add_child(c); floor_snap_length = .3
	if kind == "car":   # Cabin, seen in first person. Right-hand drive.
		var dark := City.mat(Color(.09, .09, .1), .8)
		for q in [[Vector3(1.4, .16, .3), Vector3(0, .98, -.72)], [Vector3(.42, .36, .12), Vector3(.36, .88, .5)], [Vector3(.42, .36, .12), Vector3(-.36, .88, .5)]]: var x := City._box(q[0], dark); x.position = q[1]; _body.add_child(x)
		var w := MeshInstance3D.new(); var tm := TorusMesh.new(); tm.inner_radius = .13; tm.outer_radius = .16; w.mesh = tm; w.material_override = dark; w.position = Vector3(.36, 1.08, -.5); w.rotation.x = 1.2; w.name = "Wheel"; _body.add_child(w)
	rider = Human.new(); _body.add_child(rider); rider.position = Vector3(.36, -.03, .3) if kind == "car" else Vector3(0, .28, .25); rider.visible = false
	_lamp.position = Vector3(0, .8, -2.0 if kind == "car" else -.8); _lamp.rotation.x = -.09; _lamp.spot_range = 38; _lamp.spot_angle = 34; _lamp.light_energy = 14; _lamp.light_color = Color(1, .95, .82); _lamp.visible = false; add_child(_lamp)
	_smoke.amount = 14; _smoke.lifetime = 1.0; _smoke.local_coords = false; _smoke.position = Vector3(.3 if kind == "car" else .12, .3, 1.95 if kind == "car" else .85); _smoke.direction = Vector3(0, .4, 1); _smoke.initial_velocity_min = .5; _smoke.initial_velocity_max = .9; _smoke.gravity = Vector3(0, .5, 0); _smoke.emitting = false
	var qm := QuadMesh.new(); qm.size = Vector2(.26, .26); var sm := City.mat(Color(.6, .6, .6, .14)); sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; sm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES; var gt := GradientTexture2D.new(); gt.fill = GradientTexture2D.FILL_RADIAL; gt.fill_from = Vector2(.5, .5); gt.fill_to = Vector2(1, .5); gt.width = 32; gt.height = 32; gt.gradient = Gradient.new(); gt.gradient.set_color(0, Color.WHITE); gt.gradient.set_color(1, Color(1, 1, 1, 0)); sm.albedo_texture = gt; qm.material = sm; _smoke.mesh = qm; add_child(_smoke)
func info() -> Dictionary:
	for s in Sim.snap.vehicles: if int(s.id) == id: return s
	return {}
func eye() -> Vector3: return Vector3(.36, 1.27, .12) if kind == "car" else Vector3(0, 1.62, .1)
func start(p: Player) -> void:
	driver = p; rider.setup(Sim.snap.player.look); rider.sitting = true; rider.visible = true; _snd = Sfx.engine(self); _snd.play(); _smoke.emitting = true; _dead = false; fresh = true
	if info().get("fuel", 0) <= 0: _dead = true; m.ui.toast("The tank is empty. Call for help from Vehicles on your phone.")
func stop_engine() -> void:
	driver = null; rider.visible = false; _smoke.emitting = false; _lamp.visible = false; steer = 0
	if _snd: _snd.queue_free(); _snd = null
func dash() -> String:
	var s := info()
	if s.is_empty(): return ""
	return "%d km/h\nPetrol %.1f L\nCondition %d" % [absf(speed) * 3.6, s.fuel, s.condition]
func exit_spot() -> Vector3:
	var q := PhysicsShapeQueryParameters3D.new(); var c := CapsuleShape3D.new(); c.radius = .32; c.height = 1.7; q.shape = c; q.exclude = [get_rid()]; var w := 1.45 if kind == "car" else .85
	for o in [Vector3(w, 0, 0), Vector3(-w, 0, 0), Vector3(0, 0, 2.8), Vector3(0, 0, -2.8), Vector3(w, 0, 2), Vector3(-w, 0, 2)]:
		var p: Vector3 = global_position + o.rotated(Vector3.UP, rotation.y); q.transform = Transform3D(Basis(), p + Vector3.UP * .95)
		if get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty(): return Vector3(p.x, .1, p.z)
	return global_position + Vector3.UP * 1.9
func report(hit := 0.0, person := false) -> void:
	if _metres < .5 and hit <= 0: return
	var r := Sim.cmd("vehicle_drive", {"vehicle": id, "metres": _metres, "hit": hit, "person": person}); _metres = 0
	if r.get("stopped", false) and not _dead: _dead = true; m.ui.toast("It won't go any further. Open Vehicles on your phone for help.")
	elif r.ok and not r.get("stopped", false): _dead = false
func _physics_process(dt: float) -> void:
	_cool -= dt
	var gas := 0.0; var turn := 0.0; var hand := false
	if driver and driver.active:
		gas = float(Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP)) - float(Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN))
		turn = float(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT)) - float(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT)); hand = Input.is_physical_key_pressed(KEY_SPACE)
	if driver == null and absf(speed) < .01: return
	if _dead and gas * signf(speed + .001) >= 0: gas = 0
	var acc := 4.2 if kind == "car" else 3.6
	if gas != 0 and gas * speed < -.05: speed = move_toward(speed, 0, 11 * dt)
	elif gas > 0: speed = move_toward(speed, top, acc * (1.05 - speed / top) * dt)
	elif gas < 0: speed = move_toward(speed, -3.5, 2.5 * dt)
	else: speed = move_toward(speed, 0, (1.3 + absf(speed) * .06) * dt)
	if hand: speed = move_toward(speed, 0, 14 * dt)
	if absf(speed) > 1.5: fresh = false
	var grip: float = 1.0 - m.sky.wet * .3
	steer = move_toward(steer, turn * .58 / (1 + absf(speed) * .13) * grip, dt * 1.8)
	rotation.y += speed / (2.5 if kind == "car" else 1.3) * tan(steer) * dt
	var f := -global_basis.z; velocity = Vector3(f.x * speed, velocity.y - 18 * dt, f.z * speed); if is_on_floor(): velocity.y = -.5
	var before := position; move_and_slide(); _metres += Vector2(position.x - before.x, position.z - before.z).length()
	var real := Vector3(velocity.x, 0, velocity.z).dot(f)
	for i in get_slide_collision_count():
		var k := get_slide_collision(i); if absf(k.get_normal().y) > .6: continue
		var lost := absf(speed) - absf(real); if lost < .4: continue
		var person: bool = k.get_collider() is Node and m.people.is_ancestor_of(k.get_collider()); var glance := absf(real) >= lost
		if glance:   # Slide along it, and turn to run beside it, or the car would grind to a halt.
			var along := f.slide(k.get_normal()); along.y = 0
			if along.length() > .05: rotation.y += f.signed_angle_to(along.normalized(), Vector3.UP) * .35
		speed = real if glance or lost <= 2 else -signf(speed) * minf(absf(speed) * .15, 1.0)
		if _cool <= 0 and (lost > 2.0 or person and lost > .8): _cool = 1.5; Sfx.play_at("door", self, 4); report(lost if not person else 0.0, person)
		break
	_t += dt; if _t > 1.5: _t = 0; report()
	_body.rotation.z = lerpf(_body.rotation.z, (steer * speed * .11 if kind == "scooter" else -steer * speed * .018), 1 - exp(-dt * 6)); _body.rotation.x = lerpf(_body.rotation.x, gas * (.02 if kind == "car" else .012), 1 - exp(-dt * 5))
	var w := _body.get_node_or_null("Wheel"); if w: w.rotation.z = steer * 3
	if _snd: _snd.pitch_scale = .55 + absf(speed) / top * 1.5 + absf(gas) * .12
	_lamp.visible = driver != null and m.sky.night > .25
