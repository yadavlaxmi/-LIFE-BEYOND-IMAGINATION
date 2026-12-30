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
	if part != "places": await life()
	if part != "life": await places()
	print("AUTOTEST %d/%d passed" % [n - bad, n]); get_tree().quit(1 if bad else 0)
func life() -> void:
	m.leave(); await wait(1.2); ok(m.inside == "" and m.player.position.y > -2, "went outside")
	m.player.yaw += PI * .4; await wait(.8); await shot("04_street")
	var p0: Vector3 = m.player.position; var ev := InputEventKey.new(); ev.physical_keycode = KEY_W; ev.pressed = true; Input.parse_input_event(ev); await wait(2.0); ev = ev.duplicate(); ev.pressed = false; Input.parse_input_event(ev)
	ok(m.player.position.distance_to(p0) > 0.8, "walks with W (moved %.1f m)" % m.player.position.distance_to(p0)); ok(m.player.position.y > -1, "stands on the ground")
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
