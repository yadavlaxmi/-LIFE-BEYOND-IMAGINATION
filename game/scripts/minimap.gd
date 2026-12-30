class_name MiniMap
extends Control
static func places(c: City, area := "") -> Array:   # Places in one district, by default the one that is built.
	if area == "": area = c.here
	return Sim.content.places.map(func(p): return p.id).filter(func(i): return c.area_of(i) == area and not i.begins_with("road_") and (i != "mycafe" or Sim.snap.get("business") != null))
var city: City
var player: Player
var big := false
var world: Node                  # main.gd, for the route, friends and police.
var zoom := 1.0; var centre := Vector2.ZERO; var _f := Callable(); var _sc := 1.0
signal picked(id: String, at: Vector3)   # A click on the big map: a place, or "" and a point.
func _gui_input(e: InputEvent) -> void:
	if not big or not _f.is_valid(): return
	if e is InputEventMouseMotion and e.button_mask & (MOUSE_BUTTON_MASK_RIGHT | MOUSE_BUTTON_MASK_MIDDLE): centre -= e.relative / _sc; queue_redraw()
	if not (e is InputEventMouseButton and e.pressed): return
	if e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		var k := zoom; zoom = clampf(zoom * (1.25 if e.button_index == MOUSE_BUTTON_WHEEL_UP else .8), 1, 8); centre += (e.position - size / 2) / _sc * (1 - k / zoom); queue_redraw()
	if e.button_index == MOUSE_BUTTON_LEFT:
		var best := ""; var bd := 16.0
		for id in places(city): var d := city.door(id); var l: float = _f.call(d.x, d.z).distance_to(e.position); if l < bd: bd = l; best = id
		var o: Vector2 = _f.call(0, 0); var w: Vector2 = (e.position - o) / _sc; picked.emit(best, city.door(best) if best != "" else Vector3(w.x, 0, w.y)); queue_redraw()
var home := func() -> Vector3: return Vector3.ZERO
func _ready() -> void: clip_contents = true; mouse_filter = Control.MOUSE_FILTER_STOP if big else Control.MOUSE_FILTER_IGNORE; mouse_default_cursor_shape = Control.CURSOR_CROSS if big else Control.CURSOR_ARROW
func _process(_d: float) -> void: if is_visible_in_tree() and (not big or Engine.get_process_frames() % 30 == 0) and Engine.get_process_frames() % 3 == 0: queue_redraw()
func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(.09, .12, .16, .95))
	if city == null: return
	var c: Vector3 = home.call(); var sc := size.x / 230.0
	if big: var b: Array = city.data.bounds; sc = minf(size.x / (b[1] - b[0]), size.y / (b[3] - b[2])) * zoom; c = Vector3((b[0] + b[1]) / 2 + centre.x, 0, (b[2] + b[3]) / 2 + centre.y)
	var f := func(x: float, z: float) -> Vector2: return size / 2 + Vector2(x - c.x, z - c.z) * sc
	_f = f; _sc = sc
	var R := size.x / sc * .75
	for g in [[city.data.parks, Color(.18, .36, .2)], [city.data.water, Color(.2, .42, .6)]]:
		for p in g[0]:
			if not big and Vector2(p.pts[0][0] - c.x, p.pts[0][1] - c.z).length() > R + 300: continue
			var a := PackedVector2Array(); for q in p.pts: a.append(f.call(q[0], q[1]))
			if Geometry2D.triangulate_polygon(a).size() > 0: draw_colored_polygon(a, g[1])
	for r in city.data.roads:
		if r.w < 4 or (not big and not r.pts.any(func(q): return absf(q[0] - c.x) < R and absf(q[1] - c.z) < R)): continue
		var a := PackedVector2Array(); for q in r.pts: a.append(f.call(q[0], q[1]))
		draw_polyline(a, Color(.75, .68, .5) if r.w > 8 else Color(.45, .5, .56), maxf(1.0, r.w * sc * .8), true)
	if world and world.nav.on and world.nav.route.size() > 1:
		var a := PackedVector2Array(); for q in world.nav.route: a.append(f.call(q.x, q.z))
		draw_polyline(a, Color(.1, .06, 0, .8), 6 if big else 5, true); draw_polyline(a, Guide.GOLD, 3.5 if big else 3.0, true)
	var used: Array[Rect2] = []
	for id in places(city):
		var d := city.door(id); var q: Vector2 = f.call(d.x, d.z); if not big: q = q.clamp(Vector2(7, 7), size - Vector2(7, 7))
		if not big and Vector2(d.x - c.x, d.z - c.z).length() > 400: continue
		draw_circle(q, 6 if big else 4, UI.AMBER); if not big: continue
		var t: String = Sim.place(id).name; var wide := UI.font().get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		for o in [Vector2(9, 5), Vector2(-wide - 9, 5), Vector2(-wide / 2, 21), Vector2(-wide / 2, -10), Vector2(9, 21), Vector2(9, -10)]:   # The first free side.
			var r := Rect2(q + o - Vector2(0, 12), Vector2(wide, 15)); if r.position.x < 2 or r.end.x > size.x - 2 or used.any(func(u): return u.intersects(r)): continue
			used.append(r); draw_string_outline(UI.font(), q + o, t, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 5, Color.BLACK); draw_string(UI.font(), q + o, t, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, UI.PALE); break
	if world:
		if world.nav.on:
			var g: Vector2 = f.call(world.nav._leg.x, world.nav._leg.z); if not big: g = g.clamp(Vector2(9, 9), size - Vector2(9, 9))
			draw_circle(g, 9, Color.BLACK); draw_circle(g, 7.5, Guide.GOLD); draw_circle(g, 3, Color.BLACK)
		for w in world.people.who.values(): if w.doing == "waiting for you" and w.here: var g: Vector2 = f.call(w.pos.x, w.pos.z); if not big: g = g.clamp(Vector2(8, 8), size - Vector2(8, 8)); draw_circle(g, 6, Color(1, .45, .65))
		for o in world.brawl.foes: if is_instance_valid(o.node) and o.kind == "police" and world.inside == "": var g: Vector2 = f.call(o.node.global_position.x, o.node.global_position.z).clamp(Vector2(7, 7), size - Vector2(7, 7)); draw_circle(g, 6, Color.RED if fmod(Time.get_ticks_msec() / 1000.0, .5) < .25 else Color(.25, .4, 1))
	var h: Vector3 = home.call(); var p: Vector2 = f.call(h.x, h.z); var y: float = player.yaw if player else 0.0; var d := Vector2(-sin(y), -cos(y)); var s := d.orthogonal()
	draw_colored_polygon(PackedVector2Array([p + d * 9, p - d * 6 + s * 5, p - d * 6 - s * 5]), Color.WHITE); draw_rect(Rect2(Vector2.ZERO, size), Color(1, 1, 1, .2), false, 2)
