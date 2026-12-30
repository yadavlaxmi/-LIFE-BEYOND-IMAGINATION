extends Node
## Plays the game by itself. Run with: -- --autotest [--shots=/abs/dir]
var m: Node3D
var bad := 0
var n := 0
var dir := ""
var part := ""
func ok(c: bool, what: String) -> void:
	n += 1
	if not c: bad += 1; print("FAIL  ", what)
func wait(s: float) -> void: await get_tree().create_timer(s).timeout
func shot(name: String) -> void:
	if dir == "": return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [dir, name])
func interview() -> void:
	ok(Sim.cmd("apply", {"career": "software"}).ok, "applied for a job")
	var at: int = int(Sim.snap.player.applications[0].minute); Sim._drain(at - Sim.snap.minute); Sim.refresh(); m.put_in("office"); m.interview(); await wait(.3); ok(m.ui.kind == "interview", "interview opens")
	for i in 3:
		var ed: LineEdit = m.ui.screen.find_children("*", "LineEdit", true, false)[0]; ed.text = "First I check the logs and reproduce the bug, then I write a test, because users need it and my team learns from the example"; ed.text_submitted.emit(ed.text); await wait(.3)
	await shot("07b_interview"); ok(Sim.snap.player.applications[0].status in ["offer", "rejected"], "interview gives a result"); m.ui.shut()
	if Sim.snap.player.applications[0].status == "offer": ok(Sim.cmd("offer", {"career": "software", "action": "accept"}).ok and Sim.snap.player.job != null, "job accepted")
func _ready() -> void:
	m = get_parent()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="): dir = a.trim_prefix("--shots=")
		if a.begins_with("--part="): part = a.trim_prefix("--part=")
	await wait(1.0); await shot("01_menu")
	m.ui.creator(); await wait(0.6); await shot("02_creator")
	m._new({"name": "Asha", "age": 24, "background": "student", "education": "graduate", "personality": "curious", "interests": ["books", "music"], "look": {"female": true, "outfit": "salwar", "top": 2, "bottom": 3, "skin": 2, "style": 1}})
	await wait(2.5)
	ok(Sim.snap.started, "game started"); ok(m.inside == "home" and m.player.position.y > 590, "starts inside the room"); ok(m.ui.prompt.visible and absf(m.ui.prompt.get_global_rect().get_center().x - get_viewport().get_visible_rect().size.x / 2) < 5, "prompt is centred"); await shot("03_home")
	if part in ["", "life"]: await life()
	if part in ["", "places"]: await places()
	if part in ["", "drive"]: await drive()
	if part in ["", "cafe"]: await cafe()
	print("AUTOTEST %d/%d passed" % [n - bad, n]); get_tree().quit(1 if bad else 0)
func life() -> void:
	m.leave(); await wait(1.2); ok(m.inside == "" and m.player.position.y > -2, "went outside")
	m.player.yaw += PI * .4; await wait(.8); await shot("04_street")
	var p0: Vector3 = m.player.position; var ev := InputEventKey.new(); ev.physical_keycode = KEY_W; ev.pressed = true; Input.parse_input_event(ev); await wait(2.0); ev = ev.duplicate(); ev.pressed = false; Input.parse_input_event(ev)
	ok(m.player.position.distance_to(p0) > 0.8, "walks with W (moved %.1f m)" % m.player.position.distance_to(p0)); ok(m.player.position.y > -1, "stands on the ground")
	m.player.set_first(true); await wait(.2); ok(m.player.cam.global_position.distance_to(m.player.global_position + Vector3.UP * 1.63) < .4, "first person on foot is at eye height"); m.player.set_first(false); await wait(.2); ok(m.player.cam.global_position.distance_to(m.player.global_position) > 1.6, "third person is behind the player")
	var t0: float = Sim.snap.minute; await wait(2.0); ok(Sim.snap.minute > t0, "clock runs")
	Sim._drain(130); Sim.refresh(); Sim.refresh_npcs(); m.people.sync(true)
	var cash: int = int(Sim.snap.player.cash + Sim.snap.player.bank); m.ride("cafe"); await wait(1.8); ok(int(Sim.snap.player.cash + Sim.snap.player.bank) < cash, "auto fare was paid"); m.player.yaw = 1.0; await wait(.6); await shot("05_cafe_street")
	await m.enter("cafe"); ok(m.inside == "cafe", "entered cafe"); ok(m.player.position.y > 590, "is indoors in the cafe"); await wait(.5); await shot("06_cafe")
	var h: float = Sim.snap.player.needs.hunger; ok(Sim.cmd("buy", {"place": "cafe", "item": "thali"}).ok and Sim.snap.player.needs.hunger > h, "eating works")
	var w := {}
	for x in m.people.who.values(): if x.node: w = x; break
	ok(not w.is_empty(), "people are in the cafe")
	if not w.is_empty():
		m.player.position = w.node.position + Vector3(0, 0.1, 1.4); m.player.yaw = .5; m.talk(w); await wait(.4); ok(m.ui.kind == "talk", "conversation opens")
		var ed: LineEdit = m.ui.screen.find_children("*", "LineEdit", true, false)[0]
		for line in ["Namaste, kaise ho?", "I am looking for a job in software", "आपका नाम क्या है?"]:
			ed.text = line; ed.text_submitted.emit(line); await wait(.5 if not AI.ready_ai else 9.0)
		await shot("07_talk"); var c: Array = Sim.snap.contacts.filter(func(k): return int(k.id) == w.id); ok(c.size() == 1 and c[0].memories.size() > 0, "NPC remembers"); m.ui.shut()
	for a in ["", "Jobs", "Bank", "Contacts", "Messages", "Plans", "Me", "News", "Notes"]:
		m.ui.phone(a); await wait(.12)
		if a in ["", "Jobs", "Me"]: await shot("08_phone_" + (a if a != "" else "home"))
	m.ui.map(); await wait(.8); await shot("09_map"); m.ui.shut()
	await interview()
func places() -> void:
	for id in Interiors.LIST:
		if id == "mycafe": continue
		m.put_in(id); await wait(.35); ok(absf(m.player.position.y - m.rooms.rooms[id].spawn.y) < .3, "stands on the floor in " + id)
		for q in m.rooms.rooms[id].points: ok(q.pos.distance_to(m.rooms.rooms[id].spawn) < 14, "point %s in %s" % [q.act, id])
		if id in ["office", "library", "school", "hospital"]: await shot("10_" + id)
	m.people.leave(); m.inside = ""; m.sky.indoor = false; m.player.position = m.city.door("park") + Vector3.UP * .2; await wait(1.2); await shot("11_park")
	m.player.position = Vector3(-514, .2, 158); m.player.yaw = 0; m.player.pitch = .12; await wait(1.0); await shot("12_temple")
	m.player.position = m.city.door("metro") + Vector3.UP * .2; m.player.yaw = 2.6; m.player.pitch = 0.1; await wait(.8); await shot("13_metro")
	if dir != "":
		var f := Engine.get_frames_drawn(); var t := Time.get_ticks_msec(); await wait(4.0); print("FPS  %.1f outdoors, quality %s, %d draw calls" % [(Engine.get_frames_drawn() - f) * 1000.0 / (Time.get_ticks_msec() - t), Settings.quality, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
	var to: int = (20 * 60 - int(Sim.snap.tod) + 1440) % 1440; Sim._drain(to); Sim.refresh(); Sim.refresh_npcs(); m.people.sync(true)
	m.player.position = m.city.door("cafe") + Vector3.UP * .2; m.player.yaw = 1.0; m.player.pitch = -.1; await wait(1.5); await shot("14_night")
	m.save("test"); await wait(.2); var before: String = Sim.core.save_text(); Sim.running = false; Sim.cmd("deposit", {"amount": 100}); await m._load("test"); ok(Sim.snap.player.name == "Asha", "load works"); ok(absf(JSON.parse_string(before).clock - JSON.parse_string(Sim.core.save_text()).clock) < 3, "time restored"); ok(m.player.position.distance_to(m.city.door("cafe")) < 4, "position restored")
	var f2 := FileAccess.open(Sim.slot_path("test"), FileAccess.WRITE); f2.store_string("{broken"); f2.close(); m.save("test"); m.save("test"); ok(not Sim.slot_info("test").is_empty(), "survives a damaged save")
	for x in ["", ".bak"]: DirAccess.remove_absolute(Sim.slot_path("test") + x)
func key(k: Key, down: bool) -> void: var e := InputEventKey.new(); e.physical_keycode = k; e.keycode = k; e.pressed = down; Input.parse_input_event(e)
func fresh_life() -> void: await m._new({"name": "Ravi", "age": 30, "background": "comfortable", "education": "graduate", "interests": ["food"], "look": {"outfit": "shirt", "top": 1, "bottom": 6, "skin": 2, "style": 1}}); Sim._drain(150); Sim.refresh(); m.leave_to(m.city.door("motors")); await wait(.6)
func drive() -> void:
	await fresh_life(); ok(m.target.get("kind", "") == "motors", "garage offers service"); m.player.yaw = atan2(m.city.data.places.motors.fx, m.city.data.places.motors.fz); await wait(.3); await shot("20_garage")
	m.motors(); await wait(.2); ok(m.ui.kind == "choose", "garage menu opens"); await shot("21_garage_menu")
	var b: Button = m.ui.screen.find_children("*", "Button", true, false).filter(func(x): return x.text.begins_with("Rent for a day: Used scooter"))[0]; b.pressed.emit(); await wait(.2); ok(m.cars.size() == 1, "scooter appears"); m.ui.shut()
	var v: Vehicle = m.cars.values()[0]; m.player.position = v.position + Vector3(1.1, .2, 0).rotated(Vector3.UP, v.rotation.y); await wait(.4); ok(m.target.get("kind", "") == "car", "can get on the scooter"); m.use(m.target); await wait(.2); ok(m.player.ride == v, "is riding")
	var p0 := v.position; var f: float = v.info().fuel; key(KEY_W, true); await wait(2.6); await shot("22_scooter"); var far := v.position.distance_to(p0); ok(far > 6, "scooter drives (%.1f m)" % far); key(KEY_W, false); key(KEY_SPACE, true); await wait(1.6); key(KEY_SPACE, false); ok(absf(v.speed) < .2, "brakes stop it"); ok(v.info().fuel < f, "petrol is used"); ok(v.position.y > -.2 and v.position.y < .5, "stays on the ground")
	m.get_out(); await wait(.4); ok(m.player.ride == null and m.player.position.distance_to(v.position) < 3.2 and m.player.position.y < .6, "gets off next to it")
	ok(Sim.cmd("vehicle_buy", {"place": "motors", "type": "scooter_used"}).ok, "buys a scooter"); m.sync_cars(); m.save("test"); var at := v.position; await m._load("test"); await wait(.3); ok(m.cars.size() == 2 and m.cars.values()[0].position.distance_to(at) < 1, "vehicles are saved where they were parked")
	Sim.core.execute(JSON.stringify({"cmd": "vehicle_rent", "place": "motors", "type": "car_used"})); Sim.refresh(); m.sync_cars(); var c: Vehicle = m.cars.values()[-1]; var e: Array = m.city.road_edges.filter(func(x): return x[2] >= 12 and m.city.graph.get_point_position(x[0]).distance_to(m.city.graph.get_point_position(x[1])) > 70)[0]; var a: Vector3 = m.city.graph.get_point_position(e[0]); var d: Vector3 = (m.city.graph.get_point_position(e[1]) - a).normalized()
	c.position = a + d * 6 - d.cross(Vector3.UP) * 2.5 + Vector3.UP * .15; c.rotation.y = atan2(-d.x, -d.z); m.player.board(c); key(KEY_W, true); await wait(2.6); await shot("23_car"); ok(c.speed > 5, "car reaches speed (%.0f km/h)" % (c.speed * 3.6)); m.player.set_first(true); await wait(.25); ok(m.player.cam.global_position.distance_to(c.global_position + c.eye().rotated(Vector3.UP, c.rotation.y)) < .4, "first person sits at the driver's eyes"); await shot("24_car_inside"); m.player.set_first(false); key(KEY_A, true); await wait(.5); ok(c.steer > .05, "steers left"); key(KEY_A, false); key(KEY_W, false)
	# Back to the open road first: after steering, a real building can be nearer than the test wall.
	var road := func(v: float) -> void: c.position = a + d * 6 - d.cross(Vector3.UP) * 2.5 + Vector3.UP * .15; c.rotation.y = atan2(-d.x, -d.z); c.steer = 0; c.speed = v
	road.call(0.0); await wait(.1)
	var cond: float = c.info().condition; var wall := StaticBody3D.new(); var cs := CollisionShape3D.new(); var s := BoxShape3D.new(); s.size = Vector3(30, 6, 1); cs.shape = s; wall.add_child(cs); m.add_child(wall); wall.position = c.position - c.global_basis.z * 9; wall.rotation.y = c.rotation.y; c.speed = 9; await wait(1.6); ok(c.info().condition < cond - 2, "a crash damages the car"); road.call(0.0); wall.rotation.y = c.rotation.y + 1.0; cond = c.info().condition; await wait(.8); c.speed = 12; await wait(.75); ok(c.info().condition < cond - 1 and c.speed > 3, "a glancing hit scrapes but keeps rolling (%.1f, %.1f m/s)" % [cond - c.info().condition, c.speed]); wall.queue_free(); c.speed = 0; await wait(.1); m.get_out(); await wait(.2); m.ui.phone("Vehicles"); await wait(.2); await shot("25_phone_vehicles"); m.ui.shut(); DirAccess.remove_absolute(Sim.slot_path("test"))
func cafe() -> void:
	await fresh_life(); m.leave_to(m.city.door("unit_lake")); await wait(.5); ok(m.target.get("kind", "") == "unit", "unit is to let"); var pl: Dictionary = m.city.data.places.unit_lake; m.player.yaw = atan2(pl.fx, pl.fz); m.use(m.target); await wait(.3); ok(m.ui.kind == "ask", "asks for a name"); await shot("30_to_let")
	var ed: LineEdit = m.ui.screen.find_children("*", "LineEdit", true, false)[0]; ed.text = "Ravi Tea House"; ed.text_submitted.emit(ed.text); await wait(.4); ok(Sim.snap.business != null and m.ui.screen == null, "cafe opened"); ok(Sim.cmd("biz_stock", {"units": 200}).ok, "stock bought"); var who: Array = Sim.cmd("biz_candidates").people; ok(who.size() > 0 and Sim.cmd("biz_hire", {"id": int(who[0].id)}).ok, "hired someone")
	Sim._drain(120); Sim.refresh(); Sim.refresh_npcs(); m.people.sync(true); await wait(.3); ok(m.target.get("kind", "") == "door", "can enter own cafe"); await m.enter("mycafe"); await wait(.5); ok(m.inside == "mycafe" and m.player.position.y > 590, "inside own cafe"); var w: Node3D = m.people.who[int(who[0].id)].node; ok(w != null and w.global_position.distance_to(m.player.global_position) < 12, "worker is in the room"); await shot("31_my_cafe")
	if w: m.player.set_first(true); var to: Vector3 = w.global_position - m.player.global_position; m.player.yaw = atan2(-to.x, -to.z); await wait(.3); await shot("33_worker"); m.player.set_first(false); await wait(.1)
	var till: float = Sim.snap.business.till; await m.act("biz_serve", {"place": "mycafe"}); ok(Sim.snap.business.till > till, "serving earns money"); m.ui.phone("Business"); await wait(.3); await shot("32_phone_business"); m.ui.shut()
	Sim.cmd("biz_close"); await wait(1.0); ok(m.inside == "" and Sim.snap.business == null, "closing the cafe puts you outside")
