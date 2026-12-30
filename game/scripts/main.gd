extends Node3D
const SPOTS := {"park": "Exercise in the park, or work", "iit_ground": "Exercise on the ground", "temple": "Ring the temple bell", "tapri": "Chai and snacks", "tapri_lane": "Chai and snacks", "tapri_gate": "Chai and snacks", "metro": "Take the metro", "metro_iit": "Take the metro", "metro_kalyanpur": "Take the metro", "road_kalyanpur": "GT Road to Kalyanpur: come back on a scooter or in a car", "road_city": "GT Road to Swaroop Nagar: come back on a scooter or in a car"}
## Joins the world, the UI and the simulation core.
var city := City.new(); var player := Player.new(); var people := People.new(); var traffic := Traffic.new(); var sky := DaySky.new(); var rooms := Interiors.new(); var ui := UI.new(); var fx := Effects.new(); var tracks := Tracks.new(); var nav := Guide.new(); var brawl := Brawl.new(); var pointing := false; var _aim := {}; var _cup := 0.0
var inside := ""; var out_pos := Vector3.ZERO; var target := {}; var menu_cam := Camera3D.new(); var busy := false; var _auto := 0.0; var _t := 0.0; var cars := {}
func _ready() -> void:
	add_child(sky); add_child(city); city.build(); add_child(rooms); rooms.build(); add_child(player); add_child(people); add_child(traffic); add_child(ui); add_child(menu_cam); fx.sky = sky; add_child(fx); add_child(tracks); tracks.city = city; nav.city = city; nav.player = player; brawl.m = self; ui.mini.world = self; add_child(nav); add_child(brawl); nav.arrived.connect(func(t): ui.toast("You have arrived: " + t); Sfx.play("notify", -10))
	menu_cam.far = 2500; menu_cam.fov = 55; sky.city = city; ui.world = self; people.city = city; people.player = player; people.interiors = rooms; traffic.setup(city, player); ui.mini.city = city; ui.mini.player = player; ui.mini.home = outside_pos
	player.human.setup({}); player.position = city.door("temple") + Vector3.UP; player.set_physics_process(false); Sfx.start()
	ui.new_game.connect(_new); ui.load_slot.connect(_load); ui.save_slot.connect(save); ui.to_menu.connect(func(): save("auto"); menu()); ui.closed.connect(resume); ui.travel.connect(ride); ui.rescue.connect(rescue)
	menu()
	if "--autotest" in OS.get_cmdline_user_args(): add_child(load("res://scripts/autotest.gd").new())
func outside_pos() -> Vector3: return out_pos if inside != "" else player.global_position
# Builds another district. Takes a moment, so call it while the screen is black.
func go(area: String) -> void:
	brawl.clear()
	if not city.build(area): return
	traffic.setup(city, player); people.leave(); people.who.clear(); people.seats.clear()
	if Sim.snap.started: Sim.refresh_npcs(); people.sync(true); city.refresh_units()
func menu() -> void: nav.clear(); Sim.running = false; go("swaroop"); player.active = false; player.human.visible = false; menu_cam.make_current(); Input.mouse_mode = Input.MOUSE_MODE_VISIBLE; sky.indoor = false; city.visible = true; traffic.visible = true; ui.main_menu()
func _new(c: Dictionary) -> void:
	var r := Sim.cmd("new_game", {"character": c}); if not r.ok: ui.toast(r.msg); return
	Sim.refresh_npcs(); await ui.black(); ui.shut(false); nav.clear(); begin("home", city.door("home")); await ui.clear(1.0); ui.toast("You wake up in your rented room. Your phone is on Tab.")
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
	v.flip = false
	if absf(v.speed) > 2.5: ui.toast("Slow down first."); return
	v.speed = 0; v.report(); player.alight(v.exit_spot()); park(v); sync_cars()
func park(v: Vehicle) -> void: ui.say_result(Sim.cmd("vehicle_park", {"vehicle": v.id, "x": v.position.x, "z": v.position.z, "yaw": v.rotation.y, "on_road": city.on_main_road(v.position)}))
func rescue(id: int) -> void:
	if inside != "": ui.toast("Go outside first."); return
	if player.ride: ui.toast("You are already on a vehicle.") ; return
	var p := player.position + Vector3(1.8, .1, 0).rotated(Vector3.UP, player.yaw); var r := Sim.cmd("vehicle_rescue", {"vehicle": id, "x": p.x, "z": p.z, "yaw": player.yaw}); ui.say_result(r)
	if r.ok: cars[id].position = p; cars[id].rotation.y = player.yaw; ui.shut()
func motors() -> void:
	hold(); var l := []; var gid := city.garage_id(); var g: Dictionary = city.places[gid]
	var at := func() -> Dictionary: var side := Vector3(g.fz, 0, -g.fx); var q: Vector3 = city.door(city.garage_id()) + Vector3(g.fx, 0, g.fz) * .6 - side * (cars.size() * 4.6 - 4); return {"place": gid, "x": q.x, "z": q.z, "yaw": atan2(-side.x, -side.z)}
	var run := func(c: String, a: Dictionary) -> void: var r := Sim.cmd(c, a.merged(at.call())) ; ui.say_result(r); sync_cars(); motors()
	for s in Sim.snap.vehicles:
		var id := int(s.id); if cars[id].position.distance_to(city.door(city.garage_id())) > 28: continue
		l.append(["Fill up the %s (%.1f of %d litres)" % [s.name, s.fuel, s.tank], func(): run.call("vehicle_refuel", {"vehicle": id})]); if s.rented_until == null: l.append(["Repair the %s (condition %d)" % [s.name, s.condition], func(): run.call("vehicle_repair", {"vehicle": id}), s.condition <= 95]); l.append(["Sell the " + s.name, func(): ui.choose("Sell the %s?" % s.name, [["Yes, sell it", func(): run.call("vehicle_sell", {"vehicle": id})]])])
	for t in Sim.content.vehicles:
		if t.rent > 0: l.append(["Rent for a day: %s, %s" % [t.name, UI.rs(t.rent)], func(): run.call("vehicle_rent", {"type": t.id})])
		l.append(["Buy: %s, %s" % [t.name, UI.rs(t.price)], func(): run.call("vehicle_buy", {"type": t.id})])
	ui.choose(Sim.place(gid).name, l, "Petrol is %s a litre. Bank %s, cash %s." % [UI.rs(Sim.content.petrol), UI.rs(Sim.snap.player.bank), UI.rs(Sim.snap.player.cash)])
func unit(id: String) -> void:
	if Sim.snap.business != null: ui.toast("You already run a cafe."); return
	var u: Dictionary = Sim.content.units.filter(func(x): return x.id == id)[0]; hold()
	ui.ask("Open your own cafe", "%s. Rent %s a week. To start you pay %s: equipment plus two weeks' deposit. You also need money for stock." % [u.name, UI.rs(u.rent), UI.rs(12000 + 2 * u.rent)], "Name of your cafe", "Sign and open", func(n: String): var r := Sim.cmd("biz_start", {"unit": id, "name": n}); ui.say_result(r); if r.ok: city.refresh_units(); ui.shut())
func begin(place: String, pos: Vector3) -> void:
	go(city.area_at(pos))
	people.leave(); people.who.clear(); people.seats.clear(); people.sync(true); player.human.setup(Sim.snap.player.look); player.set_first(player.first_person); player.set_physics_process(true); player.cam.make_current(); ui.hud.visible = true; Sim.running = true
	for v in cars.values(): v.queue_free()
	cars.clear(); sync_cars(); city.refresh_units()
	inside = ""; if place != "" and rooms.rooms.has(place): out_pos = pos; put_in(place)
	else: player.position = pos + Vector3.UP * .1; sky.indoor = false
	resume()
func resume() -> void: people.focus = -1; pointing = false; if Sim.snap.started and Sim.running: player.active = true; if _may_hold(): Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
func hold() -> void:
	if pointing: point_mode(false)
	player.active = false; Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
func save(slot: String) -> void:
	if not Sim.snap.started: return
	if player.ride: player.ride.report(); Sim.cmd("vehicle_park", {"vehicle": player.ride.id, "x": player.ride.position.x, "z": player.ride.position.z, "yaw": player.ride.rotation.y})
	var p := outside_pos(); var e := Sim.save_game(slot, {"inside": inside, "pos": [p.x, p.y, p.z], "yaw": player.yaw}); ui.toast(e if e != "" else "Game saved.") if slot != "auto" or e != "" else null
func put_in(place: String) -> void: inside = place; player.position = rooms.rooms[place].spawn; player.velocity = Vector3.ZERO; player.yaw = 0; sky.indoor = true; people.enter(place)
func enter(place: String) -> void:
	if place != "home" and not Sim.is_open(place): var p := Sim.place(place); ui.toast("%s is closed. Open %d:00 to %d:00." % [p.name, p.open, p.close]); return
	busy = true; hold(); Sfx.play("door", -8); await ui.black(.25); out_pos = city.door(place); put_in(place); await ui.clear(.3); busy = false; resume()
func leave() -> void:
	busy = true; hold(); Sfx.play("door", -8); await ui.black(.25); var f := city.spot(inside); var d := city.door(inside); inside = ""; people.leave(); player.position = d + Vector3.UP * .1; player.yaw = atan2(-f.fx, -f.fz); sky.indoor = false; await ui.clear(.3); busy = false; resume()
func leave_to(p: Vector3) -> void: inside = ""; people.leave(); player.position = p + Vector3.UP * .1; sky.indoor = false
func ride(place: String) -> void:
	if player.ride:
		player.ride.speed = 0; get_out()
	var r := Sim.cmd("travel", {"place": place, "metres": outside_pos().distance_to(city.door(place))}); if not r.ok: ui.toast(r.msg); return
	busy = true; ui.shut(false); await ui.black(); Sfx.play("horn", -14); inside = ""; people.leave(); sky.indoor = false; arrive(place, r)
func arrive(place: String, r: Dictionary) -> void:
	go(city.area_of(place)); Sim.refresh_npcs(); people.sync(true); player.position = city.door(place) + Vector3.UP * .1; ui.say_result(r); await ui.clear(); busy = false; resume()
func metro(from: String) -> void:
	var r := Sim.cmd("metro", {"from": from}); if not r.ok: ui.toast(r.msg); return
	hold(); ui.choose(Sim.place(from).name, r.trains.map(func(t): return ["%s, %s, %d min" % [t.name, UI.rs(t.fare), t.minutes], train.bind(from, t.id)]), "Trains run from 6:00 to 22:00.")
func train(from: String, to: String) -> void:
	var r := Sim.cmd("metro", {"from": from, "to": to}); if not r.ok: ui.toast(r.msg); return
	busy = true; ui.shut(false); await ui.black(); arrive(to, r)
func road(from: String) -> void:   # Drive along GT Road to the next district.
	var v := player.ride; var id := v.id; v.speed = 0; v.report(); var r := Sim.cmd("vehicle_trip", {"vehicle": id, "from": from}); if not r.ok: ui.toast(r.msg); return
	busy = true; hold(); await ui.black(); go(city.area_of(r.to)); sync_cars()
	var g := city.spot(r.to); var f := Vector3(g.fx, 0, g.fz); var p := Vector3(g.x, .12, g.z) + f * 8 - f.cross(Vector3.UP) * 3; player.yaw = atan2(-f.x, -f.z); player.position = p
	if cars.has(id): v = cars[id]; v.position = p; v.rotation.y = player.yaw; v.fresh = true; Sim.cmd("vehicle_park", {"vehicle": id, "x": p.x, "z": p.z, "yaw": player.yaw})
	ui.say_result(r); await ui.clear(); busy = false; resume()
# Browsers free the mouse on Esc without telling the game, and give it back only after a click.
var _web := OS.has_feature("web"); var _held := false
func _may_hold() -> bool: return not _web or JavaScriptBridge.eval("!!(navigator.userActivation && navigator.userActivation.isActive)", true)   # Chrome refuses without a recent click or key.
func _notification(what: int) -> void:   # People close browser tabs without a goodbye.
	if _web and what == NOTIFICATION_WM_WINDOW_FOCUS_OUT and Sim.running and not busy: save("auto")
func _browser_mouse() -> void:
	var on := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	if pointing: _held = false; return
	if _held and not on and player.active and not busy and ui.screen == null: hold(); ui.pause()
	_held = on
func _input(e: InputEvent) -> void:
	if _web and e is InputEventMouseButton and e.pressed and player.active and ui.screen == null and not _held and not pointing: Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
func _process(dt: float) -> void:
	if _web: _browser_mouse()
	_t += dt; sky.step(dt, player.global_position if Sim.running else city.door("temple"))
	traffic.set_night(sky.night); tracks.step(player.global_position if Sim.running else menu_cam.position, not sky.indoor)
	if ui.kind in ["menu", "creator", "slots", "settings", "controls"] and not ui.hud.visible: var c := Vector3(-514, 0, 104); menu_cam.position = c + Vector3(cos(_t * .04 + .9) * 75, 21 + sin(_t * .1) * 3, sin(_t * .04 + .9) * 75); menu_cam.look_at(c + Vector3.UP * 15)
	if not Sim.running: nav.step(dt, Vector3.INF, false); return
	nav.step(dt, spot_of(target) if player.active and not player.ride else Vector3.INF, inside == "")
	if _cup > 0: _cup -= dt; if _cup <= 0 and player.human.prop == "kulhad": player.human.hold("")
	if Engine.get_process_frames() % 30 == 0: people.sync(); if cars.size() != Sim.snap.vehicles.size(): sync_cars(); if Engine.get_process_frames() % 120 == 0: city.refresh_units()
	if inside == "mycafe" and Sim.snap.business == null and not busy: ui.toast("The landlord has taken the unit back."); leave_to(out_pos)
	ui.dash.visible = player.ride != null
	if player.ride: ui.dash.text = player.ride.dash()
	_auto += dt; if _auto > 180: _auto = 0; save("auto")
	Sim.set_process(not ui.kind in ["pause", "slots", "settings", "controls"])
	brawl.visible = inside == ""; city.visible = inside == ""; traffic.visible = city.visible
	if inside != "" and player.position.y < 590: player.position = rooms.rooms[inside].spawn
	if inside == "" and player.position.y < -5: player.position = city.door(Sim.content.districts[city.here].arrive) + Vector3.UP
	if player.active and not busy:
		_look()
		if pointing: _point()
		elif _web and not _held and target.is_empty(): ui.set_prompt("Click to look around")
	else: ui.set_prompt("")
func _look() -> void:
	if player.ride:
		var near := player.position.distance_to(city.door(city.garage_id())) < 12
		target = {"kind": "motors", "text": "Petrol and repairs"} if near and absf(player.ride.speed) < 1 and not player.ride.fresh else {"kind": "out"}
		for id in Sim.content.roads: if city.door(id).distance_to(player.position) < 14 and absf(player.ride.speed) < 1 and not player.ride.fresh: target = {"kind": "road", "id": id}; ui.set_prompt("E   Drive along %s, %.1f km    X   Get out" % [Sim.place(id).name, Sim.content.roads[id].km]); return
		ui.set_prompt("E   Petrol and repairs    X   Get out" if target.kind == "motors" else ("E   Get out" if absf(player.ride.speed) < 1 else "")); return
	target = {}; var p := player.global_position; var w := people.nearest(p)
	if not w.is_empty(): target = {"kind": "npc", "w": w, "text": "Talk to %s, %s" % [w.name if _met(w.id) else "this " + ("woman" if w.female else "man"), w.job]}
	var bd := 1.7 if w.is_empty() else minf(1.7, w.node.global_position.distance_to(p))
	if inside != "":
		for q in rooms.rooms[inside].points: var d := Vector2(q.pos.x - p.x, q.pos.z - p.z).length(); if d < bd: bd = d; target = {"kind": "point", "act": q.act, "text": q.text, "at": q.pos}
	else:
		for id in Interiors.LIST: if (id != "mycafe" or Sim.snap.business != null) and city.door(id).distance_to(p) < 2.6: target = {"kind": "door", "id": id, "text": "Enter " + (Sim.snap.business.name if id == "mycafe" else Sim.place(id).name)}
		if target.is_empty():
			for v in cars.values(): if v.position.distance_to(p) < (2.6 if v.kind == "car" else 1.8): target = {"kind": "car", "v": v, "text": ("Drive the " if v.kind == "car" else "Ride the ") + v.title}
		if target.is_empty() and city.door(city.garage_id()).distance_to(p) < 7: target = {"kind": "motors", "text": Sim.place(city.garage_id()).name + ": repairs, vehicles"}
		if target.is_empty(): for id in city.units(): if city.door(id).distance_to(p) < 2.8 and Sim.snap.business == null: target = {"kind": "unit", "id": id, "text": "Rent this unit and open a cafe"}
		# In a crowd, the station or bell wins when it is nearer than the person.
		var crowd: float = INF if target.is_empty() else (w.node.global_position.distance_to(p) if target.kind == "npc" else 0.0)
		for id in SPOTS: if city.door(id).distance_to(p) < minf(6, crowd): target = {"kind": "spot", "id": id, "text": SPOTS[id]}
		_loose = traffic.loose(p) if not player.resting else {}
		if target.is_empty() and not _loose.is_empty(): target = {"kind": "steal", "s": _loose, "text": ""}
	var g := "G   Take this " + ("motorcycle" if _loose.get("kind", "") == "bike" else "scooter") if inside == "" and not _loose.is_empty() else ""
	ui.set_prompt(("E   " + target.text if target.get("text", "") != "" else "") + ("    " if target.get("text", "") != "" and g != "" else "") + g)
var _loose := {}
func _met(id: int) -> bool: return Sim.snap.contacts.any(func(c): return int(c.id) == id)
func _unhandled_key_input(e: InputEvent) -> void:
	if not e.pressed or e.echo or busy or not Sim.running: return
	match e.physical_keycode:
		KEY_ESCAPE:
			if ui.screen: _close()
			elif pointing: point_mode(false)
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
			if player.active and not target.is_empty() and target.kind != "steal": use(target)
		KEY_X:
			if player.active and player.ride: get_out()
		KEY_Q:
			if player.active: brawl.strike("punch")
		KEY_F:
			if player.active: brawl.strike("kick")
		KEY_G:
			if player.active and inside == "" and player.ride == null and not player.resting:
				_loose = traffic.loose(player.global_position)
				if not _loose.is_empty(): brawl.steal(_loose)
		KEY_Z:
			if player.active: point_mode(not pointing)
		KEY_N:
			if ui.screen == null: nav.clear()
		KEY_T:
			if player.active and nav.on:
				if nav.id == "": ui.toast("Autos go to named places. Pick one on the map.")
				else: ride(nav.id)
		KEY_P:
			if Sim.snap.get("call") != null and ui.kind in ["", "phone", "map", "choose"]:
				if ui.screen: ui.shut(false)
				answer()
		KEY_O:
			if Sim.snap.get("call") != null: decline()
		KEY_L:
			if player.ride: player.ride.flip = not player.ride.flip
		KEY_B:
			if player.active and player.ride == null: namaste()
		KEY_H:
			if player.ride: Sfx.play_at("horn", player.ride, -4)
	get_viewport().set_input_as_handled()
func _close() -> void:
	if ui.kind == "interview": ui.say_result(Sim.cmd("interview", {"action": "leave"}))
	ui.shut()
func namaste() -> void:
	var w := people.nearest(player.global_position, 4.0); player.human.greeting = true; if w.has("human") and w.human and not w.human.sitting: people.face(w, player.global_position); w.human.greeting = true
	await get_tree().create_timer(1.6).timeout; player.human.greeting = false; if w.has("human") and is_instance_valid(w.human): w.human.greeting = false
func use(t: Dictionary) -> void:
	match t.kind:
		"steal": brawl.steal(t.s)
		"npc": talk(t.w)
		"door": enter(t.id)
		"car": player.board(t.v); sync_cars()
		"out": get_out()
		"motors": motors()
		"road": road(t.id)
		"unit": unit(t.id)
		"spot":
			if t.id == "park": hold(); ui.choose("Moti Jheel park", [["Run and stretch (45 min)", act.bind("exercise", {"place": "park"})], ["Work your shift here", act.bind("work", {"place": "park"})]])
			elif t.id == "iit_ground": hold(); ui.choose(Sim.place(t.id).name, [["Run and stretch (45 min)", act.bind("exercise", {"place": t.id})]])
			elif t.id.begins_with("metro"): metro(t.id)
			elif t.id.begins_with("tapri"): tapri(t.id)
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
func _reply(id: int, name: String, hist: Array) -> Callable:   # Answers one line of the player's, face to face or by phone.
	return func(t: String, put: Callable):
		var a: Dictionary = await AI.talk(id, t, hist); var o: Dictionary
		if not a.is_empty(): o = Sim.cmd("apply_ai", {"id": id, "text": t, "say": a.say, "tone": a.get("tone", 0), "memory": a.get("memory", ""), "action": a.get("action", {})})
		if a.is_empty() or not o.ok: o = Sim.cmd("say", {"id": id, "text": t})
		if not o.ok: put.call("", o.msg, UI.DIM); return
		hist.append({"who": "player", "text": t}); hist.append({"who": "npc", "text": o.say}); put.call(name.get_slice(" ", 0), o.say, UI.PALE)
		if o.has("action"): put.call("", o.action.msg, UI.AMBER if o.action.ok else UI.DIM)
# --- phone calls ---
func whereabouts(id: int) -> Dictionary:
	for n in Sim.npcs:
		if int(n.id) == id:
			if n.place.begins_with("home_zone") or n.doing in ["sleeping", "at home"]: return {"where": "", "text": "Now %s." % n.doing}
			return {"where": n.place, "text": "Now %s, %s." % [n.doing, Sim.place(n.place).name]}
	return {"where": "", "text": ""}
func _on_phone(name: String, job: String, say: String, id: int, extra := []) -> void:
	if inside == "" and player.ride: player.ride.speed = 0
	hold(); player.human.hold("phone"); player.human.talking = false
	ui.talk(name, job + ", on the phone", say, _reply(id, name, [{"who": "npc", "text": say}]), "talk", extra)
	ui.closed.connect(func(): player.human.hold(""), CONNECT_ONE_SHOT)
func answer() -> void:
	var r := Sim.cmd("call", {"accept": true}); if not r.ok: return
	var x := []
	if r.invite != null:
		var i: Dictionary = r.invite; var at := "%s, %s" % [Sim.place(i.place).name, str(i.when).right(5)]
		x = [["Yes, I'm coming (%s)" % at, func(): ui.say_result(Sim.cmd("invite_reply", {"invite": i.id, "accept": true})); nav.to_place(i.place); ui.shut()], ["Not today", func(): ui.say_result(Sim.cmd("invite_reply", {"invite": i.id, "accept": false})); ui.shut()]]
	_on_phone(r.name, r.job, r.say, int(r.id), x)
func decline() -> void: ui.say_result(Sim.cmd("call", {"accept": false}))
func call_up(id: int) -> void:
	var r := Sim.cmd("talk_start", {"id": id, "phone": true}); if not r.ok: ui.toast(r.msg); return
	_on_phone(r.name, r.job, r.say, id)
func give_back(id: int) -> void: ui.say_result(Sim.cmd("vehicle_return", {"vehicle": id})); sync_cars()
# --- trouble ---
func arrested() -> void:
	if busy: return
	busy = true; hold(); if player.ride: player.ride.speed = 0
	await ui.black(.6); var r := Sim.cmd("arrest"); brawl.clear(); sync_cars(); if player.ride: player.ride.speed = 0
	Sim.refresh_npcs(); people.sync(true); ui.say_result(r); await ui.clear(1.0); busy = false; resume()
func knocked_out(msg: String) -> void:
	if busy: return
	busy = true; hold(); player.human.down = true; Sfx.play("fall"); await get_tree().create_timer(.8).timeout; await ui.black(.8)
	player.human.down = false; brawl.clear(); go("swaroop"); Sim.refresh_npcs(); people.sync(true); player.position = city.door("hospital") + Vector3.UP * .1; ui.toast(msg); save("auto"); await ui.clear(1.2); busy = false; resume()
# --- the tapri ---
func tapri(id: String) -> void:
	if not Sim.is_open(id): ui.toast("The tapri is closed now."); return
	hold(); var l: Array = Sim.content.items.filter(func(i): return i.id in Sim.place(id).sells).map(func(i): return ["%s, %s" % [i.name, UI.rs(i.price)], func():
		var r := Sim.cmd("buy", {"place": id, "item": i.id}); ui.say_result(r); if not r.ok: return
		Sfx.play("coin", -14); if i.id in ["chai", "cutting"]: player.human.hold("kulhad"); _cup = 45.0
		tapri(id)])
	l.append(["Sit on the bench", func(): ui.shut(); sit_down(id)]); ui.choose(Sim.place(id).name, l, "Fresh chai, boiled with ginger and elaichi.")
func sit_down(id: String) -> void:
	var s := Tapri.seat(city.places[id], Tapri.MINE); player.shape.disabled = true; player.velocity = Vector3.ZERO; player.position = s[0] + Vector3.UP * .05; player.human.rotation.y = s[1] - player.rotation.y; player.human.sitting = true; player.resting = true
# --- the mouse arrow ---
func point_mode(v: bool) -> void:
	pointing = v; ui.aim.visible = false
	if v: Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif _may_hold(): Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if v: Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND)
	else: Input.set_default_cursor_shape(Input.CURSOR_ARROW); _aim = {}
func _things() -> Array:   # What a click can mean: [position, name, place or "", target]
	var out := []; var p := player.global_position
	for w in people.who.values(): if w.node: out.append([w.node.global_position + Vector3.UP * 1.2, w.name if _met(w.id) else w.job.capitalize(), "", {"kind": "npc", "w": w}])
	if inside != "": for q in rooms.rooms[inside].points: out.append([q.pos + Vector3.UP, q.text, "", {"kind": "point", "act": q.act}])
	else:
		for id in MiniMap.places(city): out.append([city.door(id) + Vector3.UP * 1.6, Sim.place(id).name if id != "mycafe" else Sim.snap.business.name, id, {"kind": "door" if id in Interiors.LIST else ("motors" if id == city.garage_id() else "spot"), "id": id}])
		for v in cars.values(): out.append([v.position + Vector3.UP * .8, v.title, "", {"kind": "car", "v": v}])
		var s := traffic.loose(p); if not s.is_empty(): out.append([s.n.global_position + Vector3.UP * .8, "Someone's " + ("motorcycle" if s.kind == "bike" else "scooter"), "", {"kind": "steal", "s": s}])
	return out.filter(func(x): return x[0].distance_to(p) < (140 if x[2] != "" else 35))
func _point() -> void:
	var at := get_viewport().get_mouse_position(); var bd := 70.0; _aim = {}
	for x in _things():
		if player.cam.is_position_behind(x[0]): continue
		var d := player.cam.unproject_position(x[0]).distance_to(at); if d < bd: bd = d; _aim = {"pos": x[0], "name": x[1], "id": x[2], "t": x[3], "d": Vector2(x[0].x - player.position.x, x[0].z - player.position.z).length()}
	ui.aim.visible = true; ui.aim.position = at + Vector2(18, 14); ui.aim.text = ("%s, %s\nClick to %s" % [_aim.name, Guide.far(_aim.d), "use" if _aim.d < 2.8 else "go there"]) if not _aim.is_empty() else "Click on a person, place or vehicle"
func point_click() -> void:
	var a := _aim; if a.is_empty(): return
	point_mode(false)
	if a.d < 2.8: use(a.t)
	elif inside != "": ui.toast("Walk closer to it.")
	elif a.id != "": nav.to_place(a.id)
	else: nav.to_point(a.pos, a.name)
func spot_of(t: Dictionary) -> Vector3:   # Where the arrow over a target goes.
	match t.get("kind", ""):
		"npc": return t.w.node.global_position + Vector3.UP * (1.5 if t.w.human.sitting else 1.95) if t.w.node else Vector3.INF
		"door", "unit", "spot": return city.door(t.id) + Vector3.UP * 2.75
		"motors": return city.door(city.garage_id()) + Vector3.UP * 2.6
		"car": return t.v.position + Vector3.UP * 1.7 if is_instance_valid(t.v) else Vector3.INF
		"steal": return t.s.n.global_position + Vector3.UP * (2.0 if t.s.rider else 1.5) if is_instance_valid(t.s.n) else Vector3.INF
		"point": return t.at + Vector3.UP * 1.75
	return Vector3.INF
func _unhandled_input(e: InputEvent) -> void:
	if not (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT) or not player.active or busy: return
	if pointing: point_click()
	elif Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and (_held or not _web): brawl.strike("punch")
func talk(w: Dictionary) -> void:
	var r := Sim.cmd("talk_start", {"id": w.id}); if not r.ok: ui.toast(r.msg); return
	if w.get("mood", "") != "": return
	hold(); people.focus = w.id; people.face(w, player.global_position); if w.human: w.human.talking = true
	var hist := [{"who": "npc", "text": r.say}]
	ui.talk(r.name, "%s, %s%s" % [r.job, r.doing, "" if AI.ready_ai else "   (built-in dialogue; AI service is off)"], r.say, _reply(w.id, r.name, hist))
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
