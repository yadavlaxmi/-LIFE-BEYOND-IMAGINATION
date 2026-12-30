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
	print("STEPS menu"); await wait(1.0); await shot("01_menu")
	if not part in ["street", "brawl"]: m.ui.creator(); await wait(0.6); await shot("02_creator")
	m._new({"name": "Asha", "age": 24, "background": "student", "education": "graduate", "personality": "curious", "interests": ["books", "music"], "look": {"female": true, "outfit": "salwar", "top": 2, "bottom": 3, "skin": 2, "style": 1}})
	await wait(2.5)
	ok(Sim.snap.started, "game started"); ok(m.inside == "home" and m.player.position.y > 590, "starts inside the room"); ok(m.ui.prompt.visible and absf(m.ui.prompt.get_global_rect().get_center().x - get_viewport().get_visible_rect().size.x / 2) < 5, "prompt is centred"); await shot("03_home")
	print("STEPS in the game"); if part in ["", "life"]: await life()
	if part in ["", "places"]: await places()
	if part in ["", "drive"]: await drive()
	if part in ["", "cafe"]: await cafe()
	if part in ["", "district"]: await district()
	if part in ["", "street"]: await street()
	if part in ["", "brawl"]: await fresh_life(); await fight(m.player); await theft(m.player)
	if part == "speed": await speed()
	print("AUTOTEST %d/%d passed" % [n - bad, n]); get_tree().quit(1 if bad else 0)
func life() -> void:
	m.leave(); await wait(1.2); ok(m.inside == "" and m.player.position.y > -2, "went outside")
	m.player.yaw += PI * .4; await wait(.8); await shot("04_street")
	var p0: Vector3 = m.player.position; var ev := InputEventKey.new(); ev.physical_keycode = KEY_W; ev.pressed = true; Input.parse_input_event(ev); await wait(2.0); ev = ev.duplicate(); ev.pressed = false; Input.parse_input_event(ev)
	ok(m.player.position.distance_to(p0) > 0.8, "walks with W (moved %.1f m)" % m.player.position.distance_to(p0)); ok(m.player.position.y > -1, "stands on the ground"); var marks: int = 512 * 512 - m.tracks.img.get_data().count(0); ok(marks >= 10, "walking leaves footprints (%d cells)" % marks); print("STEPS %d cells, %.0f fps" % [marks, Engine.get_frames_per_second()])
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
	ok(v._wheels.size() == 2 and v._wheels[0].get_child(0).rotation.x != 0, "wheels turn"); m.get_out(); await wait(.4); ok(m.player.ride == null and m.player.position.distance_to(v.position) < 3.2 and m.player.position.y < .6, "gets off next to it")
	ok(Sim.cmd("vehicle_buy", {"place": "motors", "type": "scooter_used"}).ok, "buys a scooter"); m.sync_cars(); m.save("test"); var at := v.position; await m._load("test"); await wait(.3); ok(m.cars.size() == 2 and m.cars.values()[0].position.distance_to(at) < 1, "vehicles are saved where they were parked")
	Sim.core.execute(JSON.stringify({"cmd": "vehicle_rent", "place": "motors", "type": "car_used"})); Sim.refresh(); m.sync_cars(); var c: Vehicle = m.cars.values()[-1]; var e: Array = m.city.road_edges.filter(func(x): return x[2] >= 12 and m.city.graph.get_point_position(x[0]).distance_to(m.city.graph.get_point_position(x[1])) > 70)[0]; var a: Vector3 = m.city.graph.get_point_position(e[0]); var d: Vector3 = (m.city.graph.get_point_position(e[1]) - a).normalized()
	c.position = a + d * 6 - d.cross(Vector3.UP) * 2.5 + Vector3.UP * .15; c.rotation.y = atan2(-d.x, -d.z); m.player.board(c); key(KEY_W, true); await wait(2.6); await shot("23_car"); ok(c.speed > 5, "car reaches speed (%.0f km/h)" % (c.speed * 3.6)); m.player.set_first(true); await wait(.25); ok(m.player.cam.global_position.distance_to(c.global_position + c.eye().rotated(Vector3.UP, c.rotation.y)) < .4, "first person sits at the driver's eyes"); await shot("24_car_inside"); m.player.set_first(false); key(KEY_A, true); await wait(.5); ok(c.steer > .05, "steers left"); key(KEY_A, false); key(KEY_W, false)
	await effects(c)
	# Back to the open road first: after steering, a real building can be nearer than the test wall.
	var road := func(v: float) -> void: c.position = a + d * 6 - d.cross(Vector3.UP) * 2.5 + Vector3.UP * .15; c.rotation.y = atan2(-d.x, -d.z); c.steer = 0; c.speed = v
	road.call(0.0); await wait(.1)
	var cond: float = c.info().condition; var wall := StaticBody3D.new(); var cs := CollisionShape3D.new(); var s := BoxShape3D.new(); s.size = Vector3(30, 6, 1); cs.shape = s; wall.add_child(cs); m.add_child(wall); wall.position = c.position - c.global_basis.z * 9; wall.rotation.y = c.rotation.y; c.speed = 9; await wait(1.6); ok(c.info().condition < cond - 2, "a crash damages the car"); road.call(0.0); wall.rotation.y = c.rotation.y + 1.0; cond = c.info().condition; await wait(.8); c.speed = 12; await wait(.75); ok(c.info().condition < cond - 1 and c.speed > 3, "a glancing hit scrapes but keeps rolling (%.1f, %.1f m/s)" % [cond - c.info().condition, c.speed]); wall.queue_free(); c.speed = 0; await wait(.1); m.get_out(); await wait(.2); m.ui.phone("Vehicles"); await wait(.2); await shot("25_phone_vehicles"); m.ui.shut(); DirAccess.remove_absolute(Sim.slot_path("test"))
func effects(c: Vehicle) -> void:
	# Springs: braking dips the nose, then it settles.
	var s := Suspension.new([Vector3(-.7, 0, -1.2), Vector3(.7, 0, -1.2), Vector3(-.7, 0, 1.2), Vector3(.7, 0, 1.2)]); var low := 0.0
	for i in 60: s.step(1 / 60.0, -9, 0); low = minf(low, s.pitch)
	ok(low < -.02 and low > -.12, "braking dips the nose (%.3f)" % low); for i in 240: s.step(1 / 60.0, 0, 0)
	ok(absf(s.pitch) + absf(s.heave) + absf(s.roll) < .002, "springs settle"); for i in 60: s.step(1 / 60.0, 0, 6)
	ok(s.roll < -.005, "the body leans out of a left turn"); s.lift[0] = .05; s.step(1 / 60.0, 0, 0); ok(s._vh > 0, "a bump pushes the body up")
	# Soil keeps footprints and ruts while they are near, and forgets them when the map moves on.
	var t: Tracks = m.tracks; var p := c.global_position; t.step(p, true); var q := p + Vector3(3, 0, 2); t.foot(q, Vector3.FORWARD); ok(t.depth_at(q + Vector3.FORWARD * .05) > .3, "a foot leaves a print")
	t.tyre(p + Vector3(4, 0, 0), p + Vector3(4, 0, -1), .16); ok(t.depth_at(p + Vector3(4, 0, -.5)) > .3 and t.depth_at(p + Vector3(4.6, 0, -.5)) == 0, "a tyre leaves a rut"); t.step(p + Vector3(1, 0, 0), true); ok(t.depth_at(q + Vector3.FORWARD * .05) > .3, "prints stay when you move")
	t.step(p + Vector3(14, 0, 0), true); t.step(p + Vector3(24, 0, 0), true); ok(t.depth_at(q + Vector3.FORWARD * .05) == 0, "old prints are cleared"); t.step(p, true)
	var sc: float = Settings.preset().scale; get_viewport().scaling_3d_scale = sc; for i in 80: m.fx.pace(.05)
	ok(get_viewport().scaling_3d_scale < sc, "slow frames lower the resolution"); for i in 4000: m.fx.pace(.01)
	ok(absf(get_viewport().scaling_3d_scale - sc) < .02, "and it comes back")
	ok(m.sky.env.adjustment_color_correction is ImageTexture3D and m.fx.post.visible == (Settings.preset().fx > 0), "film colours and lens effects are on")
	var keep := Settings.quality
	for k in Settings.PRESETS: Settings.quality = k; Settings.changed.emit(); await get_tree().process_frame; ok(m.sky.env.ssao_enabled == (Settings.preset().fx > 1), "quality " + k)
	Settings.quality = keep; Settings.changed.emit()
func rate(what: String) -> void:
	await wait(1.0); var f := Engine.get_frames_drawn(); var t := Time.get_ticks_msec(); await wait(2.5); print("STEPS %-14s %.0f fps, scale %.2f" % [what, (Engine.get_frames_drawn() - f) * 1000.0 / (Time.get_ticks_msec() - t), get_viewport().scaling_3d_scale])
# Frames per second on a busy street, per quality level and without each costly part.
func speed() -> void:
	Sim._drain(150); Sim.refresh(); Sim.refresh_npcs(); m.leave_to(m.city.door("cafe")); m.people.sync(true); m.player.yaw = 1.0; await wait(6.0); var keep := Settings.quality
	Settings.quality = "medium"; Settings.apply(); await rate("medium")
	m.sky._tick = 1e9; await rate("sky at rest"); m.sky.sun.directional_shadow_max_distance = 25; await rate("near shadows"); m.sky.sun.directional_shadow_max_distance = 75; m.sky._tick = 0
	m.ui.visible = false; await rate("no menus"); m.ui.visible = true; m.people.visible = false; m.people.set_process(false); await rate("no people"); m.people.visible = true; m.people.set_process(true)
	for k in Settings.PRESETS: Settings.quality = k; Settings.apply(); await rate(k)
	Settings.quality = keep; Settings.apply()
func cafe() -> void:
	await fresh_life(); m.leave_to(m.city.door("unit_lake")); await wait(.5); ok(m.target.get("kind", "") == "unit", "unit is to let"); var pl: Dictionary = m.city.data.places.unit_lake; m.player.yaw = atan2(pl.fx, pl.fz); m.use(m.target); await wait(.3); ok(m.ui.kind == "ask", "asks for a name"); await shot("30_to_let")
	var ed: LineEdit = m.ui.screen.find_children("*", "LineEdit", true, false)[0]; ed.text = "Ravi Tea House"; ed.text_submitted.emit(ed.text); await wait(.4); ok(Sim.snap.business != null and m.ui.screen == null, "cafe opened"); ok(Sim.cmd("biz_stock", {"units": 200}).ok, "stock bought"); var who: Array = Sim.cmd("biz_candidates").people; ok(who.size() > 0 and Sim.cmd("biz_hire", {"id": int(who[0].id)}).ok, "hired someone")
	Sim._drain(120); Sim.refresh(); Sim.refresh_npcs(); m.people.sync(true); await wait(.3); ok(m.target.get("kind", "") == "door", "can enter own cafe"); await m.enter("mycafe"); await wait(.5); ok(m.inside == "mycafe" and m.player.position.y > 590, "inside own cafe"); var w: Node3D = m.people.who[int(who[0].id)].node; ok(w != null and w.global_position.distance_to(m.player.global_position) < 12, "worker is in the room"); await shot("31_my_cafe")
	if w: m.player.set_first(true); var to: Vector3 = w.global_position - m.player.global_position; m.player.yaw = atan2(-to.x, -to.z); await wait(.3); await shot("33_worker"); m.player.set_first(false); await wait(.1)
	await m.leave(); await wait(.3); ok(m.inside == "" and not m.busy and m.player.position.distance_to(m.city.door("mycafe")) < 3, "leaves own cafe by the door"); await m.enter("mycafe")
	var till: float = Sim.snap.business.till; await m.act("biz_serve", {"place": "mycafe"}); ok(Sim.snap.business.till > till, "serving earns money"); m.ui.phone("Business"); await wait(.3); await shot("32_phone_business"); m.ui.shut()
	Sim.cmd("biz_close"); await wait(1.0); ok(m.inside == "" and Sim.snap.business == null, "closing the cafe puts you outside")
func shut_in(what: String) -> void: var p: Vector3 = m.player.position; ok(not m.busy and p.y > -.5 and p.y < 1 and m.city.area_at(p) == m.city.here, what)
func district() -> void:
	await fresh_life(); var first: int = m.city.get_child_count(); m.leave_to(m.city.door("metro")); await wait(.4); ok(m.target.get("id", "") == "metro", "station offers trains"); m.use(m.target); await wait(.2); ok(m.ui.kind == "choose", "train list opens"); await shot("40_trains")
	var b: Button = m.ui.screen.find_children("*", "Button", true, false).filter(func(x): return x.text.begins_with("IIT Kanpur"))[0]; var money: float = Sim.snap.player.bank; b.pressed.emit(); await wait(3.0)
	ok(m.city.here == "kalyanpur", "the metro goes to Kalyanpur"); ok(Sim.snap.player.bank < money, "metro fare was paid"); shut_in("arrives at IIT station"); ok(m.player.position.distance_to(m.city.door("metro_iit")) < 4, "stands at the station"); m.player.yaw = 1.2; await wait(.5); await shot("41_iit_station")
	for i in 30: if m.traffic.cars.is_empty(): await wait(.2)   # Cars turn up at random moments.
	ok(m.traffic.cars.size() > 0 and m.traffic.trains.size() > 0, "traffic and trains run there"); ok(m.people.who.values().any(func(w): return w.here), "people live there")
	for id in ["dhaba", "mart", "lab", "klib"]:
		m.leave_to(m.city.door(id)); await wait(.3); ok(m.target.get("id", "") == id, "door of " + id); await m.enter(id); await wait(.2); ok(m.inside == id and m.player.position.y > 590, "inside " + id); await shot("42_" + id); await m.leave(); await wait(.2); shut_in("back outside " + id)
	ok(Sim.cmd("study", {"place": "klib", "skill": "data"}).ok, "studies in the IIT library")
	m.leave_to(m.city.door("iit_ground")); await wait(.4); ok(m.target.get("id", "") == "iit_ground", "can exercise at IIT"); await shot("43_ground")
	var g: Dictionary = m.city.data.gate; m.leave_to(Vector3(g.x - g.dx * 16, 0, g.z - g.dz * 16)); m.player.yaw = atan2(-g.dx, -g.dz); await wait(.6); await shot("44_gate"); shut_in("stands at the gate")
	m.ui.map(); await wait(.6); ok(m.ui.screen.find_children("*", "Button", true, false).any(func(x): return x.text.begins_with("Chai Adda")), "map lists the other district too"); await shot("45_map"); m.ui.shut()
	m.save("test2"); m.menu(); ok(m.city.here == "swaroop", "menu shows the temple"); await m._load("test2"); await wait(.3); ok(m.city.here == "kalyanpur" and m.player.position.distance_to(Vector3(g.x - g.dx * 16, 0, g.z - g.dz * 16)) < 2, "a save in Kalyanpur loads there"); DirAccess.remove_absolute(Sim.slot_path("test2"))
	m.leave_to(m.city.door("unit_gate")); await wait(.4); ok(m.target.get("kind", "") == "unit", "a unit is to let at the gate")
	m.leave_to(m.city.door("motors2")); await wait(.4); ok(m.target.get("kind", "") == "motors", "Kalyanpur has a garage"); m.motors(); await wait(.2); b = m.ui.screen.find_children("*", "Button", true, false).filter(func(x): return x.text.begins_with("Rent for a day: Used scooter"))[0]; b.pressed.emit(); await wait(.2); m.ui.shut(); ok(m.cars.size() == 1, "rents a scooter there")
	var v: Vehicle = m.cars.values()[0]; m.player.board(v); v.position = m.city.door("road_city"); v.fresh = false; await wait(.4); ok(m.target.get("kind", "") == "road", "GT Road leads on"); await shot("46_gt_road"); m.use(m.target); await wait(3.0)
	ok(m.city.here == "swaroop" and m.player.ride == v and v.position.distance_to(m.city.door("road_kalyanpur")) < 14, "rides to Swaroop Nagar"); shut_in("arrives on the road"); await shot("47_arrived")
	var p0 := v.position; key(KEY_W, true); await wait(1.5); key(KEY_W, false); ok(v.position.distance_to(p0) > 2, "can ride on from there (%.1f m)" % v.position.distance_to(p0)); v.speed = 0; await wait(.2); m.get_out(); await wait(.2)
	m.ride("dhaba"); await wait(3.0); ok(m.city.here == "kalyanpur" and m.player.position.distance_to(m.city.door("dhaba")) < 3, "an auto goes to Kalyanpur"); m.ride("home"); await wait(3.0); ok(m.city.here == "swaroop", "and back home"); ok(absi(m.city.get_child_count() - first) < 3, "the old district is cleared away")

func tap(k: Key) -> void: key(k, true); await get_tree().process_frame; await get_tree().process_frame; key(k, false); await get_tree().process_frame
func close_up(node: Node3D, at: Vector3, name: String) -> void:   # A picture from a free camera, beside something.
	if dir == "": return
	var c := Camera3D.new(); node.add_child(c); c.fov = 45; c.position = at; c.look_at(node.global_position + Vector3.UP * 1.1); c.make_current(); m.ui.visible = false; await wait(.35); await shot(name); m.player.cam.make_current(); m.ui.visible = true; c.queue_free()
func posed(h: Human, kind: String, t: float, name: String) -> void:   # One moment of a blow, held still for the picture.
	if dir == "": return
	h._act = kind; h._act_t = t; h._side = 1; h._guard = 2.0; h.set_process(false)
	for i in 10: h._walk_pose(0); h._acting(0)
	await close_up(h, Vector3(3.0, 1.5, -1.6), name); h.set_process(true)
func stranger(near: Vector3) -> Dictionary:   # Someone standing in the open next to the player.
	for w in m.people.who.values():
		if w.here and Sim.snap.contacts.all(func(c): return int(c.id) != w.id) and not m.people.seats.has(w.place) and w.doing != "sleeping": w.path = PackedVector3Array(); w.moving = false; w.pos = near; w.place = "park"; w.doing = "relaxing"; w.wait = 999.0; return w
	return {}
# Friends, calls, the tapri, waypoints, fights, taken bikes and the police.
func street() -> void:
	await fresh_life(); var p: Player = m.player; ok(Sim.snap.contacts.size() == 5 and Sim.snap.contacts.all(func(c): return c.contact), "five old friends are in the phone")
	m.ui.phone("Contacts"); await wait(.2); ok(m.ui.screen.find_children("*", "Button", true, false).any(func(b): return b.text == "Call"), "friends can be called"); await shot("50_contacts"); m.ui.shut()
	# An incoming call, answered with the keyboard, becomes a plan and a route.
	for i in 40: if Sim.snap.call == null: Sim._drain(1.0); Sim.refresh()
	await wait(.2); ok(Sim.snap.call != null and m.ui.ring.visible, "the phone rings"); await shot("51_ring"); await tap(KEY_P); await wait(.4); ok(m.ui.kind == "talk" and p.human.prop == "phone", "P answers the call"); await shot("52_call")
	var yes: Array = m.ui.screen.find_children("*", "Button", true, false).filter(func(b): return b.text.begins_with("Yes, I'm coming")); ok(yes.size() == 1, "the friend invites you")
	if yes.size() == 1: yes[0].pressed.emit(); await wait(.2); ok(m.nav.on and Sim.snap.invites.any(func(i): return i.status == "accepted"), "saying yes sets the route"); ok(p.human.prop == "", "puts the phone away")
	# The tapri: chai in hand, a seat, and your friend there on time.
	var tp: Dictionary = m.city.places.tapri; m.leave_to(m.city.door("tapri") + Vector3(tp.fx, 0, tp.fz) * .6); p.yaw = atan2(tp.fx, tp.fz); await wait(.6); ok(m.target.get("id", "") == "tapri", "the tapri serves you"); m.use(m.target); await wait(.2); ok(m.ui.kind == "choose", "chai menu opens"); await shot("53_tapri_menu")
	var cash: float = Sim.snap.player.bank + Sim.snap.player.cash; m.ui.screen.find_children("*", "Button", true, false).filter(func(b): return b.text.begins_with("Kulhad chai"))[0].pressed.emit(); await wait(.2); ok(Sim.snap.player.bank + Sim.snap.player.cash == cash - 15 and p.human.prop == "kulhad", "a kulhad of chai for 15 rupees"); m.ui.shut()
	var plan: Array = Sim.snap.invites.filter(func(i): return i.status == "accepted")
	if plan.size() > 0:
		Sim._drain(maxf(0, plan[0].minute - Sim.snap.minute)); Sim.refresh(); Sim.refresh_npcs(); m.people.sync(true); var fr: Dictionary = m.people.who[int(plan[0].npc)]
		for i in 130: if fr.node == null or fr.path.size() > 0: await wait(.2)
		ok(fr.doing == "waiting for you" and fr.place == "tapri" and fr.node != null, "the friend waits at the tapri (%s, %s)" % [fr.doing, fr.place])
	var stall: Node3D = m.city.get_node("tapri"); await close_up(stall, Vector3(2.6, 1.8, 5.2), "54_tapri"); await close_up(stall, Vector3(-.4, 1.65, 2.4), "55_tapri_near")
	m.sit_down("tapri"); await wait(.4); ok(p.resting and p.human.sitting, "sits on the bench"); await shot("56_bench"); key(KEY_W, true); await wait(.4); key(KEY_W, false); ok(not p.resting, "walking gets you up")
	# Waypoints: a click on the map, distance by road, and arrival.
	m.nav.clear(); m.hold(); m.ui.map(); await wait(.4); var big: MiniMap = m.ui.screen.find_children("*", "Control", true, false).filter(func(x): return x is MiniMap)[0]; var d: Vector3 = m.city.door("cafe"); var e := InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_LEFT; e.pressed = true; e.position = big._f.call(d.x, d.z) + Vector2(4, 2); big._gui_input(e); await wait(.2)
	var crow: float = m.outside_pos().distance_to(d); ok(m.nav.on and m.nav.id == "cafe", "a click on the map picks the place"); ok(m.nav.left >= crow - 8 and m.nav.left < crow * 3, "distance by road is sensible (%.0f m, straight %.0f m)" % [m.nav.left, crow]); await shot("57_map"); m.ui.shut(); await wait(.4); ok(m.ui.way.visible and m.nav._arrow.visible and m.nav._road.multimesh.get_instance_transform(3).basis.x.length() > .5, "arrow, road marks and distance are shown"); p.yaw = m.nav._arrow.rotation.y; await wait(.3); await shot("58_route")
	var far: float = m.nav.left; p.position = m.nav.ahead(30) + Vector3.UP * .2; await wait(.8); ok(m.nav.left < far - 15, "the distance falls on the way"); p.position = d + Vector3.UP * .1; await wait(.8); ok(not m.nav.on, "arriving ends the route")
	m.nav.to_place("klib"); ok(m.nav.on and m.nav.left > 5000 and m.nav._leg.distance_to(m.city.door("road_kalyanpur")) < 1, "another district leads by GT Road"); m.nav.clear()
	# The mouse arrow.
	m.leave_to(d + Vector3(8, 0, 8)); await wait(.3); await tap(KEY_Z); ok(m.pointing and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED, "Z shows the mouse arrow"); m._aim = {"pos": d, "name": "Chai Adda", "id": "cafe", "t": {"kind": "door", "id": "cafe"}, "d": 11.0}; await get_tree().process_frame; m._aim = {"pos": d, "name": "Chai Adda", "id": "cafe", "t": {"kind": "door", "id": "cafe"}, "d": 11.0}; m.point_click(); ok(not m.pointing and m.nav.id == "cafe", "a click on a far place shows the way"); m.nav.clear()
func open_spot() -> Vector3: var q: Vector3 = m.city.graph.get_closest_position_in_segment(m.city.door("cafe") + Vector3(6, 0, 30)); return q
func fight(p: Player) -> void:
	m.traffic.visible = false; var at := open_spot(); m.leave_to(at); p.yaw = 0; await wait(.4); m.brawl.clear(); var w := stranger(at + Vector3(0, 0, -1.2)); await wait(.3); ok(w.node != null, "someone stands in front of you")
	if w.node == null: return
	var rep: float = Sim.snap.player.reputation; await tap(KEY_Q); await get_tree().create_timer(.05).timeout; await shot("60_punch"); await wait(.25); ok(w.get("mood", "") in ["fight", "flee"], "a punch lands and gets an answer (%s)" % w.get("mood", "")); ok(Sim.snap.player.reputation < rep, "it costs reputation")
	var n := 0
	while w.get("mood", "") != "down" and n < 12:
		n += 1; w.path = PackedVector3Array(); w.pos = p.position + Vector3(0, 0, -1.2); if w.node: w.node.position = w.pos
		w.mood = "fight"; await tap(KEY_F)
		if n == 1: await wait(.2); await shot("61_kick")
		await wait(.72)
	if w.human: await close_up(m.player.human, Vector3(2.6, 1.7, -2.6), "61_down_near")
	ok(w.get("mood", "") == "down" and w.human.down, "they go down after a few kicks (%d)" % n); await wait(.7); await shot("62_down"); await wait(6.0); ok(w.get("mood", "") != "down" and (w.human == null or not w.human.down), "and get up again")
	var hp: float = Sim.snap.player.needs.health; m.brawl.clear(); w = stranger(p.position + Vector3(0, 0, -1.2)); await wait(.2)
	if w.node: var f := {"kind": "npc", "node": w.node, "human": w.human, "w": w, "state": "fight", "t": 0.0, "hit": .1, "path": PackedVector3Array(), "i": 0, "re": 0.0, "tag": "", "bike": null, "low": 0.0}; w.mood = "fight"; m.brawl.foes.append(f); await wait(2.5); ok(Sim.snap.player.needs.health < hp, "they hit back"); m.brawl.clear()
	key(KEY_C, true); await wait(.4); ok(p.human.blocking, "C blocks"); await close_up(p.human, Vector3(1.2, 1.6, -2.2), "63_block"); key(KEY_C, false); await posed(p.human, "punch", .15, "60_punch_near"); await posed(p.human, "kick", .31, "61_kick_near"); m.namaste(); await wait(.8); await close_up(p.human, Vector3(.9, 1.6, -2.0), "64_namaste"); await wait(1.0)
	for i in 30: if not m.busy: Sim.core.execute(JSON.stringify({"cmd": "hurt", "kind": "kick"})); Sim.refresh(); if Sim.snap.player.needs.health < 20: break
	await m.knocked_out("test"); ok(not m.busy and p.position.distance_to(m.city.door("hospital")) < 3, "a knock-out ends at the hospital"); m.traffic.visible = true
func theft(p: Player) -> void:
	m.brawl.clear(); for i in 200: if Sim.snap.stars > 0: Sim._drain(2.0); Sim.refresh()
	ok(Sim.snap.stars == 0, "the police forget after a while"); m.leave_to(m.city.door("shop")); await wait(1.4); ok(m.traffic.stands.size() > 0, "parked two-wheelers stand about (%d)" % m.traffic.stands.size())
	if m.traffic.stands.is_empty(): return
	var s: Dictionary = m.traffic.stands.values()[0]; p.position = s.n.position + s.n.global_basis.x * 1.3 + Vector3.UP * .1; p.yaw = s.n.rotation.y + 1.2; await wait(.4); ok(m.ui.prompt.text.contains("G   Take this"), "offers the parked bike"); await shot("65_parked"); await tap(KEY_G); await wait(.2); ok(p.ride != null and p.ride.info().get("stolen", false), "G takes it"); await shot("66_stolen"); m.get_out(); await wait(.2); m.give_back(m.cars.keys()[0]); await wait(.1); ok(m.cars.is_empty(), "and it can be given back")
	# From its rider, in front of people.
	var n: Node3D = m.traffic.body("bike"); m.traffic.add_child(n); n.position = open_spot(); m.traffic.cars.append({"n": n, "kind": "bike", "a": m.city.road_edges[0][0], "b": m.city.road_edges[0][1], "w": 6, "t": 0.0, "v": 0.0, "max": 0.0, "len": 2.0, "horn": 9.0, "dip": 0.0, "dipv": 0.0}); m.traffic.set_process(false); p.position = n.position + Vector3(1.2, .1, 0); p.yaw = .3; await wait(.3); await shot("67_rider"); await tap(KEY_G); await wait(.3); m.traffic.set_process(true)
	ok(p.ride != null and p.ride.kind == "bike", "takes a motorcycle from its rider"); ok(m.brawl.foes.any(func(f): return f.kind == "owner"), "the owner is left on the road"); m.brawl.foes = m.brawl.foes.filter(func(f): if f.kind == "owner": f.node.queue_free(); return f.kind != "owner"); ok(Sim.snap.stars > 0, "the police are called (%d)" % Sim.snap.stars); await shot("68_ride_off")
	for i in 40: if m.brawl.officers().is_empty(): await wait(.2)
	ok(not m.brawl.officers().is_empty(), "an officer comes by motorcycle"); ok(m.ui.stars.visible, "wanted stars are shown")
	if m.brawl.officers().is_empty(): return
	var o: Dictionary = m.brawl.officers()[0]; var far: float = o.node.global_position.distance_to(p.global_position); await wait(1.5); var now: float = o.node.global_position.distance_to(p.global_position); ok(now < far - 3 or now < 12, "and gets closer (%.0f to %.0f m)" % [far, now]); await close_up(o.node, Vector3(2.2, 1.6, -3.2), "69_police")
	m.get_out(); await wait(.2); m.brawl.foes = m.brawl.foes.filter(func(f): return f == o); o.node.global_position = p.global_position + Vector3(4, 0, 0); var money: float = Sim.snap.player.bank + Sim.snap.player.cash
	for i in 40: if Sim.snap.stars > 0 or m.busy: await wait(.25)
	await wait(.5); ok(Sim.snap.stars == 0 and Sim.snap.player.bank + Sim.snap.player.cash < money and m.cars.is_empty(), "caught: a fine, and the motorcycle goes back"); ok(not m.busy and m.brawl.officers().is_empty(), "then you are free")
