class_name MiniMap
extends Control
const PLACES := ["home", "cafe", "shop", "office", "bank", "library", "school", "hospital", "park", "temple", "metro", "motors"]
static func places() -> Array: return PLACES + (["mycafe"] if Sim.snap.get("business") != null else [])
var city: City
var player: Player
var big := false
var home := func() -> Vector3: return Vector3.ZERO
func _ready() -> void: clip_contents = true; mouse_filter = Control.MOUSE_FILTER_IGNORE
func _process(_d: float) -> void: if is_visible_in_tree() and (not big or Engine.get_process_frames() % 30 == 0) and Engine.get_process_frames() % 3 == 0: queue_redraw()
func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(.09, .12, .16, .95))
	if city == null: return
	var c: Vector3 = home.call(); var sc := size.x / 230.0
	if big: sc = minf(size.x / 1800.0, size.y / 1450.0); c = Vector3(0, 0, -75)
	var f := func(x: float, z: float) -> Vector2: return size / 2 + Vector2(x - c.x, z - c.z) * sc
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
	for id in places():
		var d := city.door(id); var q: Vector2 = f.call(d.x, d.z); if not big: q = q.clamp(Vector2(7, 7), size - Vector2(7, 7))
		if not big and Vector2(d.x - c.x, d.z - c.z).length() > 400: continue
		draw_circle(q, 6 if big else 4, UI.AMBER); if big: draw_string_outline(UI.font(), q + Vector2(9, 5), Sim.place(id).name, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 5, Color.BLACK); draw_string(UI.font(), q + Vector2(9, 5), Sim.place(id).name, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, UI.PALE)
	var h: Vector3 = home.call(); var p: Vector2 = f.call(h.x, h.z); var y: float = player.yaw if player else 0.0; var d := Vector2(-sin(y), -cos(y)); var s := d.orthogonal()
	draw_colored_polygon(PackedVector2Array([p + d * 9, p - d * 6 + s * 5, p - d * 6 - s * 5]), Color.WHITE); draw_rect(Rect2(Vector2.ZERO, size), Color(1, 1, 1, .2), false, 2)
