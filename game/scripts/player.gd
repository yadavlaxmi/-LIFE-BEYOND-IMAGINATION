class_name Player
extends CharacterBody3D
## Third- and first-person controller.
var human := Human.new()
var pivot := Node3D.new()
var arm := SpringArm3D.new()
var cam := Camera3D.new()
var active := false
var first_person := false
var yaw := 0.0
var pitch := -0.2
var ride: Vehicle = null
var _idle := 9.0
var shake := 0.0; var resting := false   # Resting: sitting on a bench.
var zoom := 3.4                 # Camera distance in third person.
var shape: CollisionShape3D
func _ready() -> void:
	var cs := CollisionShape3D.new(); var c := CapsuleShape3D.new()
	c.radius = 0.3; c.height = 1.75; cs.shape = c; cs.position.y = 0.89; add_child(cs); shape = cs
	floor_snap_length = 0.4
	human.steps_sound = true
	add_child(human)
	pivot.position.y = 1.55; add_child(pivot)
	arm.spring_length = 3.4; arm.margin = 0.15; arm.position.x = 0.35
	var s := SphereShape3D.new(); s.radius = 0.18; arm.shape = s
	arm.add_excluded_object(get_rid()); pivot.add_child(arm); arm.add_child(cam)
	cam.fov = 68; cam.near = 0.08; cam.far = 2500
func _unhandled_input(e: InputEvent) -> void:
	if not active: return
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_idle = 0.0
		yaw -= e.relative.x * 0.01 * Settings.sensitivity; pitch = clampf(pitch - e.relative.y * 0.01 * Settings.sensitivity, -1.3, 1.1)
	elif e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP: zoom = maxf(1.6, zoom - 0.4)
		if e.button_index == MOUSE_BUTTON_WHEEL_DOWN: zoom = minf(8.0, zoom + 0.4)
	elif e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_V: set_first(not first_person)
func set_first(v: bool) -> void:
	first_person = v; human.visible = not v and ride == null
	if ride: ride.rider.visible = not v
	arm.position.x = 0.0 if v else 0.35
func board(v: Vehicle) -> void:
	ride = v; shape.disabled = true; velocity = Vector3.ZERO; human.speed = 0; arm.add_excluded_object(v.get_rid()); zoom = 6.0 if v.kind == "car" else 4.2; yaw = v.rotation.y; pitch = -.16; v.start(self); set_first(first_person)
func alight(p: Vector3) -> void:
	var v := ride; ride = null; v.stop_engine(); arm.remove_excluded_object(v.get_rid()); zoom = 3.4; global_position = p; shape.disabled = false; pivot.position = Vector3(0, 1.55, 0); set_first(first_person)
func _physics_process(dt: float) -> void:
	# A spring arm moves its camera itself, so first person is simply length 0.
	arm.spring_length = 0.0 if first_person else zoom
	if ride:
		global_position = ride.global_position; _idle += dt
		if _idle > 1.2 and absf(ride.speed) > 1.0: yaw = lerp_angle(yaw, ride.rotation.y, 1 - exp(-dt * 3)); pitch = lerpf(pitch, -.16, 1 - exp(-dt * 2))
		pivot.position = (ride.eye().rotated(Vector3.UP, ride.rotation.y)) if first_person else Vector3(0, 1.5, 0); pivot.rotation = Vector3(pitch, yaw, 0)
		return
	shake = move_toward(shake, 0, dt * 2.5); cam.h_offset = randf_range(-.05, .05) * shake; cam.v_offset = randf_range(-.05, .05) * shake
	pivot.position.y = (1.63 if first_person else 1.55) - (.42 if resting else 0.0)
	pivot.rotation = Vector3(pitch, yaw - rotation.y, 0)
	var dir := Vector2.ZERO
	if active:
		dir.x = float(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT)) - float(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT))
		dir.y = float(Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN)) - float(Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP))
	human.blocking = active and human.prop != "phone" and (Input.is_physical_key_pressed(KEY_C) or (Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED))
	if resting:
		if dir == Vector2.ZERO: human.speed = 0; velocity = Vector3.ZERO; return
		resting = false; human.sitting = false; shape.disabled = false; global_position += Vector3(dir.x, 0, dir.y).normalized().rotated(Vector3.UP, yaw) * .7; global_position.y = .15
	var run := not human.blocking and active and Input.is_physical_key_pressed(KEY_SHIFT)
	var w := Vector3(dir.x, 0, dir.y).normalized().rotated(Vector3.UP, yaw) * (5.6 if run else (1.1 if human.blocking else 2.0))
	var h := Vector3(velocity.x, 0, velocity.z).lerp(w, 1 - exp(-dt * 10))
	velocity = Vector3(h.x, velocity.y - 18 * dt, h.z)
	if is_on_floor():
		velocity.y = -0.5
		if active and Input.is_physical_key_pressed(KEY_SPACE): velocity.y = 5.2
	move_and_slide()
	human.speed = Vector2(velocity.x, velocity.z).length()
	if w.length() > 0.1 and not human.acting(): human.rotation.y = lerp_angle(human.rotation.y, atan2(-w.x, -w.z), 1 - exp(-dt * 11))
