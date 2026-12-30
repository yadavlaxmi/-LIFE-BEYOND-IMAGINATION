extends Node3D
## Joins the world, the UI and the simulation core.
var city := City.new(); var player := Player.new(); var people := People.new(); var traffic := Traffic.new(); var sky := DaySky.new(); var rooms := Interiors.new(); var ui := UI.new()
var inside := ""; var out_pos := Vector3.ZERO; var target := {}; var menu_cam := Camera3D.new(); var busy := false; var _auto := 0.0; var _t := 0.0; var cars := {}
func _ready() -> void:
	add_child(sky); add_child(city); city.build(); add_child(rooms); rooms.build(); add_child(player); add_child(people); add_child(traffic); add_child(ui); add_child(menu_cam)
	menu_cam.far = 2500; menu_cam.fov = 55; sky.city = city; ui.world = self; people.city = city; people.player = player; people.interiors = rooms; traffic.setup(city, player); ui.mini.city = city; ui.mini.player = player; ui.mini.home = outside_pos
	player.human.setup({}); player.position = city.door("temple") + Vector3.UP; player.set_physics_process(false); Sfx.start()
	ui.new_game.connect(_new); ui.load_slot.connect(_load); ui.save_slot.connect(save); ui.to_menu.connect(func(): save("auto"); menu()); ui.closed.connect(resume); ui.travel.connect(ride); ui.rescue.connect(rescue)
	menu()
	if "--autotest" in OS.get_cmdline_user_args(): add_child(load("res://scripts/autotest.gd").new())
func outside_pos() -> Vector3: return out_pos if inside != "" else player.global_position
func menu() -> void: Sim.running = false; player.active = false; player.human.visible = false; menu_cam.make_current(); Input.mouse_mode = Input.MOUSE_MODE_VISIBLE; sky.indoor = false; city.visible = true; traffic.visible = true; ui.main_menu()
func _new(c: Dictionary) -> void:
	var r := Sim.cmd("new_game", {"character": c}); if not r.ok: ui.toast(r.msg); return
	Sim.refresh_npcs(); await ui.black(); ui.shut(false); begin("home", city.door("home")); await ui.clear(1.0); ui.toast("You wake up in your rented room. Your phone is on Tab.")
func _load(slot: String) -> void:
	await ui.black(); var r := Sim.load_game(slot)
	if not r.ok: ui.toast(r.msg); await ui.clear(); return
	ui.shut(false); var w: Dictionary = r.world; var p: Array = w.get("pos", []); begin(w.get("inside", "home"), Vector3(p[0], p[1], p[2]) if p.size() == 3 else city.door("home")); player.yaw = w.get("yaw", 0.0); await ui.clear()
func sync_cars() -> void:
	var have := {}
	for s in Sim.snap.vehicles:
		var id := int(s.id); have[id] = true
		if not cars.has(id): var v := Vehicle.new(); add_child(v); v.setup(s, self); cars[id] = v
	for id in cars.keys():
		if have.has(id): continue
		if player.ride == cars[id]: player.alight(cars[id].exit_spot())
		cars[id].queue_free(); cars.erase(id)
	traffic.parked = cars.values().filter(func(v): return v != player.ride)
func get_out() -> void:
	var v := player.ride; if v == null: return
	if absf(v.speed) > 2.5: ui.toast("Slow down first."); return
	v.speed = 0; v.report(); player.alight(v.exit_spot()); park(v); sync_cars()
func park(v: Vehicle) -> void: ui.say_result(Sim.cmd("vehicle_park", {"vehicle": v.id, "x": v.position.x, "z": v.position.z, "yaw": v.rotation.y, "on_road": city.on_main_road(v.position)}))
func rescue(id: int) -> void:
	if inside != "": ui.toast("Go outside first."); return
	if player.ride: ui.toast("You are already on a vehicle.") ; return
	var p := player.position + Vector3(1.8, .1, 0).rotated(Vector3.UP, player.yaw); var r := Sim.cmd("vehicle_rescue", {"vehicle": id, "x": p.x, "z": p.z, "yaw": player.yaw}); ui.say_result(r)
	if r.ok: cars[id].position = p; cars[id].rotation.y = player.yaw; ui.shut()
func motors() -> void:
	hold(); var l := []; var g: Dictionary = city.data.places.motors
	var at := func() -> Dictionary: var side := Vector3(g.fz, 0, -g.fx); var q: Vector3 = city.door("motors") + Vector3(g.fx, 0, g.fz) * .6 - side * (cars.size() * 4.6 - 4); return {"place": "motors", "x": q.x, "z": q.z, "yaw": atan2(-side.x, -side.z)}
	var run := func(c: String, a: Dictionary) -> void: var r := Sim.cmd(c, a.merged(at.call())) ; ui.say_result(r); sync_cars(); motors()
	for s in Sim.snap.vehicles:
		var id := int(s.id); if cars[id].position.distance_to(city.door("motors")) > 28: continue
		l.append(["Fill up the %s (%.1f of %d litres)" % [s.name, s.fuel, s.tank], func(): run.call("vehicle_refuel", {"vehicle": id})]); if s.rented_until == null: l.append(["Repair the %s (condition %d)" % [s.name, s.condition], func(): run.call("vehicle_repair", {"vehicle": id}), s.condition <= 95]); l.append(["Sell the " + s.name, func(): ui.choose("Sell the %s?" % s.name, [["Yes, sell it", func(): run.call("vehicle_sell", {"vehicle": id})]])])
	for t in Sim.content.vehicles:
		if t.rent > 0: l.append(["Rent for a day: %s, %s" % [t.name, UI.rs(t.rent)], func(): run.call("vehicle_rent", {"type": t.id})])
		l.append(["Buy: %s, %s" % [t.name, UI.rs(t.price)], func(): run.call("vehicle_buy", {"type": t.id})])
	ui.choose("Gumti Motors", l, "Petrol is %s a litre. Bank %s, cash %s." % [UI.rs(Sim.content.petrol), UI.rs(Sim.snap.player.bank), UI.rs(Sim.snap.player.cash)])
func unit(id: String) -> void:
	if Sim.snap.business != null: ui.toast("You already run a cafe."); return
	var u: Dictionary = Sim.content.units.filter(func(x): return x.id == id)[0]; hold()
	ui.ask("Open your own cafe", "%s. Rent %s a week. To start you pay %s: equipment plus two weeks' deposit. You also need money for stock." % [u.name, UI.rs(u.rent), UI.rs(12000 + 2 * u.rent)], "Name of your cafe", "Sign and open", func(n: String): var r := Sim.cmd("biz_start", {"unit": id, "name": n}); ui.say_result(r); if r.ok: city.refresh_units(); ui.shut())
func begin(place: String, pos: Vector3) -> void:
	people.leave(); people.who.clear(); people.sync(true); player.human.setup(Sim.snap.player.look); player.set_first(player.first_person); player.set_physics_process(true); player.cam.make_current(); ui.hud.visible = true; Sim.running = true
	for v in cars.values(): v.queue_free()
	cars.clear(); sync_cars(); city.refresh_units()
	inside = ""; if place != "" and rooms.rooms.has(place): out_pos = pos; put_in(place)
	else: player.position = pos + Vector3.UP * .1; sky.indoor = false
	resume()
func resume() -> void: people.focus = -1; if Sim.snap.started and Sim.running: player.active = true; Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
func hold() -> void: player.active = false; Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
func save(slot: String) -> void:
	if not Sim.snap.started: return
	if player.ride: player.ride.report(); Sim.cmd("vehicle_park", {"vehicle": player.ride.id, "x": player.ride.position.x, "z": player.ride.position.z, "yaw": player.ride.rotation.y})
	var p := outside_pos(); var e := Sim.save_game(slot, {"inside": inside, "pos": [p.x, p.y, p.z], "yaw": player.yaw}); ui.toast(e if e != "" else "Game saved.") if slot != "auto" or e != "" else null
func put_in(place: String) -> void: inside = place; player.position = rooms.rooms[place].spawn; player.velocity = Vector3.ZERO; player.yaw = 0; sky.indoor = true; people.enter(place)
func enter(place: String) -> void:
	if place != "home" and not Sim.is_open(place): var p := Sim.place(place); ui.toast("%s is closed. Open %d:00 to %d:00." % [p.name, p.open, p.close]); return
	busy = true; hold(); Sfx.play("door", -8); await ui.black(.25); out_pos = city.door(place); put_in(place); await ui.clear(.3); busy = false; resume()
func leave() -> void:
	busy = true; hold(); Sfx.play("door", -8); await ui.black(.25); var f: Dictionary = city.data.places[inside]; var d := city.door(inside); inside = ""; people.leave(); player.position = d + Vector3.UP * .1; player.yaw = atan2(-f.fx, -f.fz); sky.indoor = false; await ui.clear(.3); busy = false; resume()
func leave_to(p: Vector3) -> void: inside = ""; people.leave(); player.position = p + Vector3.UP * .1; sky.indoor = false
func ride(place: String) -> void:
	if player.ride:
		player.ride.speed = 0; get_out()
	var r := Sim.cmd("travel", {"place": place, "metres": outside_pos().distance_to(city.door(place))}); if not r.ok: ui.toast(r.msg); return
	busy = true; ui.shut(false); await ui.black(); Sfx.play("horn", -14); inside = ""; people.leave(); sky.indoor = false; Sim.refresh_npcs(); people.sync(true); player.position = city.door(place) + Vector3.UP * .1; ui.say_result(r); await ui.clear(); busy = false; resume()
func _process(dt: float) -> void:
	_t += dt; sky.step(dt, player.global_position if Sim.running else city.door("temple"))
	traffic.set_night(sky.night)
	if ui.kind in ["menu", "creator", "slots", "settings", "controls"] and not ui.hud.visible: var c := Vector3(-514, 0, 104); menu_cam.position = c + Vector3(cos(_t * .04 + .9) * 75, 21 + sin(_t * .1) * 3, sin(_t * .04 + .9) * 75); menu_cam.look_at(c + Vector3.UP * 15)
	if not Sim.running: return
	if Engine.get_process_frames() % 30 == 0: people.sync(); if cars.size() != Sim.snap.vehicles.size(): sync_cars(); if Engine.get_process_frames() % 120 == 0: city.refresh_units()
	if inside == "mycafe" and Sim.snap.business == null and not busy: ui.toast("The landlord has taken the unit back."); leave_to(city.door("cafe"))
	ui.dash.visible = player.ride != null
	if player.ride: ui.dash.text = player.ride.dash()
	_auto += dt; if _auto > 180: _auto = 0; save("auto")
	Sim.set_process(not ui.kind in ["pause", "slots", "settings", "controls"])
	city.visible = inside == ""; traffic.visible = city.visible
	if inside != "" and player.position.y < 590: player.position = rooms.rooms[inside].spawn
	if inside == "" and player.position.y < -5: player.position = city.door("home") + Vector3.UP
	if player.active and not busy: _look()
	else: ui.set_prompt("")
func _look() -> void:
	if player.ride:
		var near := player.position.distance_to(city.door("motors")) < 12
		target = {"kind": "motors", "text": "Petrol and repairs"} if near and absf(player.ride.speed) < 1 and not player.ride.fresh else {"kind": "out"}; ui.set_prompt("E   Petrol and repairs    X   Get out" if target.kind == "motors" else ("E   Get out" if absf(player.ride.speed) < 1 else "")); return
	target = {}; var p := player.global_position; var w := people.nearest(p)
	if not w.is_empty(): target = {"kind": "npc", "w": w, "text": "Talk to %s, %s" % [w.name if _met(w.id) else "this " + ("woman" if w.female else "man"), w.job]}
	var bd := 1.7 if w.is_empty() else minf(1.7, w.node.global_position.distance_to(p))
	if inside != "":
		for q in rooms.rooms[inside].points: var d := Vector2(q.pos.x - p.x, q.pos.z - p.z).length(); if d < bd: bd = d; target = {"kind": "point", "act": q.act, "text": q.text}
	else:
		for id in Interiors.LIST: if (id != "mycafe" or Sim.snap.business != null) and city.door(id).distance_to(p) < 2.6: target = {"kind": "door", "id": id, "text": "Enter " + (Sim.snap.business.name if id == "mycafe" else Sim.place(id).name)}
		if target.is_empty():
			for v in cars.values(): if v.position.distance_to(p) < (2.6 if v.kind == "car" else 1.8): target = {"kind": "car", "v": v, "text": ("Drive the " if v.kind == "car" else "Ride the ") + v.title}
		if target.is_empty() and city.door("motors").distance_to(p) < 7: target = {"kind": "motors", "text": "Gumti Motors: petrol, repairs, vehicles"}
		if target.is_empty(): for id in ["unit_lake", "unit_gumti", "unit_lane"]: if city.door(id).distance_to(p) < 2.8 and Sim.snap.business == null: target = {"kind": "unit", "id": id, "text": "Rent this unit and open a cafe"}
		if target.is_empty(): for id in ["park", "temple", "metro"]: if city.door(id).distance_to(p) < 6: target = {"kind": "spot", "id": id, "text": {"park": "Exercise in the park, or work", "temple": "Ring the temple bell", "metro": "Metro: trains are only scenery for now"}[id]}
	ui.set_prompt("E   " + target.text if not target.is_empty() else "")
func _met(id: int) -> bool: return Sim.snap.contacts.any(func(c): return int(c.id) == id)
func _unhandled_key_input(e: InputEvent) -> void:
	if not e.pressed or e.echo or busy or not Sim.running: return
	match e.physical_keycode:
		KEY_ESCAPE:
			if ui.screen: _close()
			else:
				hold()
				ui.pause()
		KEY_TAB:
			if ui.kind == "phone": ui.shut()
			elif ui.screen == null:
				hold()
				ui.phone()
		KEY_M:
			if ui.kind == "map": ui.shut()
			elif ui.screen == null:
				hold()
				ui.map()
		KEY_E:
			if player.active and not target.is_empty(): use(target)
		KEY_X:
			if player.active and player.ride: get_out()
		KEY_H:
			if player.ride: Sfx.play_at("horn", player.ride, -4)
	get_viewport().set_input_as_handled()
func _close() -> void:
	if ui.kind == "interview": ui.say_result(Sim.cmd("interview", {"action": "leave"}))
	ui.shut()
func use(t: Dictionary) -> void:
	match t.kind:
		"npc": talk(t.w)
		"door": enter(t.id)
		"car": player.board(t.v); sync_cars()
		"out": get_out()
		"motors": motors()
		"unit": unit(t.id)
		"spot":
			if t.id == "park": hold(); ui.choose("Moti Jheel park", [["Run and stretch (45 min)", act.bind("exercise", {"place": "park"})], ["Work your shift here", act.bind("work", {"place": "park"})]])
			elif t.id == "temple": Sfx.play("bell", -4)
		"point": point(t.act)
func act(c: String, a: Dictionary) -> void:
	ui.shut(false); busy = true; await ui.black(); var r := Sim.cmd(c, a); Sim.refresh_npcs(); people.sync(true); ui.say_result(r); if inside != "": people.leave(); people.enter(inside)
	player.human.setup(Sim.snap.player.look); if r.ok and c in ["sleep", "work"]: save("auto")
	await ui.clear(); busy = false; resume()
func point(a: String) -> void:
	match a:
		"exit": leave()
		"sleep": hold(); ui.choose("Sleep", [2, 4, 6, 8, 10].map(func(h): return ["%d hours" % h, act.bind("sleep", {"place": "home", "hours": h})]))
		"bathe", "water": act(a, {"place": "home"})
		"study": hold(); ui.choose("Study for two hours", Sim.content.skills.keys().map(func(k): return ["%s (%d)" % [Sim.content.skills[k], Sim.snap.player.skills[k]], act.bind("study", {"place": inside, "skill": k})]), "The reading room teaches faster than your desk at home.")
		"work": act("work", {"place": inside})
		"serve": act("biz_serve", {"place": "mycafe"})
		"biz": hold(); ui.phone("Business")
		"buy": hold(); shop()
		"atm": hold(); atm()
		"interview": interview()
func shop() -> void: ui.choose(Sim.place(inside).name, Sim.content.items.filter(func(i): return i.id in Sim.place(inside).sells).map(func(i): return ["%s, %s" % [i.name, UI.rs(i.price)], func(): var r := Sim.cmd("buy", {"place": inside, "item": i.id}); ui.say_result(r); player.human.setup(Sim.snap.player.look); shop()]), "Paid from your bank by phone, or in cash if the bank is empty.")
func atm() -> void:
	var l := []; for n in [500, 2000, 5000]: l.append(["Withdraw " + UI.rs(n), func(): ui.say_result(Sim.cmd("withdraw", {"amount": n})); atm()]); l.append(["Deposit " + UI.rs(n), func(): ui.say_result(Sim.cmd("deposit", {"amount": n})); atm()])
	ui.choose("ATM", l, "Bank %s, cash %s" % [UI.rs(Sim.snap.player.bank), UI.rs(Sim.snap.player.cash)])
func talk(w: Dictionary) -> void:
	var r := Sim.cmd("talk_start", {"id": w.id}); if not r.ok: ui.toast(r.msg); return
	hold(); people.focus = w.id; people.face(w, player.global_position); if w.human: w.human.talking = true
	var hist := [{"who": "npc", "text": r.say}]
	ui.talk(r.name, "%s, %s%s" % [r.job, r.doing, "" if AI.ready_ai else "   (built-in dialogue; AI service is off)"], r.say, func(t: String, put: Callable):
		var a: Dictionary = await AI.talk(w.id, t, hist); var o: Dictionary
		if not a.is_empty(): o = Sim.cmd("apply_ai", {"id": w.id, "text": t, "say": a.say, "tone": a.get("tone", 0), "memory": a.get("memory", ""), "action": a.get("action", {})})
		if a.is_empty() or not o.ok: o = Sim.cmd("say", {"id": w.id, "text": t})
		if not o.ok: put.call("", o.msg, UI.DIM); return
		hist.append({"who": "player", "text": t}); hist.append({"who": "npc", "text": o.say}); put.call(r.name.get_slice(" ", 0), o.say, UI.PALE)
		if o.has("action"): put.call("", o.action.msg, UI.AMBER if o.action.ok else UI.DIM))
	ui.closed.connect(func(): if is_instance_valid(w.human): w.human.talking = false, CONNECT_ONE_SHOT)
func interview() -> void:
	var r := Sim.cmd("interview", {"place": inside, "action": "start"}); if not r.ok: ui.toast(r.msg); return
	var boss := Human.new(); rooms.add_child(boss); boss.setup(Human.random_look(hash(r.recruiter), r.recruiter != "Devendra Bajpai")); boss.sitting = true; boss.talking = true
	boss.position = rooms.rooms.office.spawn + Vector3(5, -.1, -9.4); boss.rotation.y = PI
	ui.closed.connect(boss.queue_free, CONNECT_ONE_SHOT)
	hold(); ui.talk(r.recruiter, "Interview. Give full answers with a real example.", r.msg + " " + r.question, func(t: String, put: Callable):
		var o := Sim.cmd("interview", {"action": "answer", "text": t}); put.call(r.recruiter.get_slice(" ", 0), o.msg + " " + o.get("question", ""), UI.PALE)
		if o.get("done", false): put.call("", ("You got an offer! Open Jobs on your phone to answer it." if o.has("offer") else "They chose someone else this time.") + " Score: %d of 100." % o.score, UI.AMBER); ui.kind = "done", "interview")
	ui.closed.connect(func(): if Sim.snap.interview != null: Sim.cmd("interview", {"action": "leave"}), CONNECT_ONE_SHOT)
