class_name Guide
extends Node3D
## The way to a chosen place: chevrons on the road, an arrow over the player, a
## beacon at the end, the distance by road, and arrows over things you can use.
var city: City; var player: Player; var on := false
var goal := Vector3.ZERO; var id := ""; var title := ""; var left := 0.0; var route := PackedVector3Array()
var _arrow := MeshInstance3D.new(); var _beam := MeshInstance3D.new(); var _pin := MeshInstance3D.new(); var _far := Label3D.new(); var _road := MultiMeshInstance3D.new(); var _mark := MeshInstance3D.new(); var _doors: Array[MeshInstance3D] = []
var _list := []; var _list_t := 0.0; var _t := 0.0; var _tick := 0.0; var _at := Vector3.INF; var _leg := Vector3.ZERO
signal arrived(title: String)
const GOLD := Color(1, .7, .12)
static func glow(c: Color, over := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.albedo_color = c; m.cull_mode = BaseMaterial3D.CULL_DISABLED; m.no_depth_test = over; m.disable_fog = true
	if c.a < 1: m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m
static func _shape(pts: Array, thick: float) -> ArrayMesh:   # A flat outline, drawn as a fan, given some thickness.
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(1, pts.size() - 1): for y in [0.0, thick]: for q in [pts[0], pts[i], pts[i + 1]]: st.add_vertex(Vector3(q.x, y, q.y))
	for i in pts.size(): var a: Vector2 = pts[i]; var b: Vector2 = pts[(i + 1) % pts.size()]; for v in [Vector3(a.x, 0, a.y), Vector3(b.x, 0, b.y), Vector3(b.x, thick, b.y), Vector3(a.x, 0, a.y), Vector3(b.x, thick, b.y), Vector3(a.x, thick, a.y)]: st.add_vertex(v)
	return st.commit()
func _cone(size: float, c: Color) -> MeshInstance3D:
	var m := MeshInstance3D.new(); var k := CylinderMesh.new(); k.top_radius = size * .55; k.bottom_radius = 0; k.height = size; k.radial_segments = 4; k.rings = 1; m.mesh = k; m.material_override = glow(c); m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; m.visible = false; add_child(m); return m
func _ready() -> void:
	var dart := [Vector2(0, -.5), Vector2(.36, .3), Vector2(0, .12), Vector2(-.36, .3)]
	_arrow.mesh = _shape(dart, .07); _arrow.material_override = glow(GOLD, true); add_child(_arrow)
	var cm := CylinderMesh.new(); cm.top_radius = 1.3; cm.bottom_radius = 1.3; cm.height = 60; cm.cap_top = false; cm.cap_bottom = false; _beam.mesh = cm; _beam.material_override = glow(Color(1, .7, .12, .16)); add_child(_beam)
	_pin = _cone(1.1, GOLD); _mark = _cone(.24, GOLD)
	for i in 6: _doors.append(_cone(.34, Color(.45, .85, 1)))
	_far.font = UI.font(); _far.font_size = 44; _far.fixed_size = true; _far.pixel_size = .0007; _far.billboard = BaseMaterial3D.BILLBOARD_ENABLED; _far.no_depth_test = true; _far.outline_size = 12; add_child(_far)
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = _shape([Vector2(0, -.45), Vector2(.5, .1), Vector2(.5, .4), Vector2(0, -.12), Vector2(-.5, .4), Vector2(-.5, .1)], .01); mm.instance_count = 16; _road.multimesh = mm; _road.material_override = glow(Color(1, .72, .15, .75)); _road.custom_aabb = AABB(Vector3.ONE * -5e4, Vector3.ONE * 1e5)
	for x in [_arrow, _beam, _far, _road]: x.visible = false
	for x in [_arrow, _beam, _road]: x.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_road)
func to_place(i: String) -> void: id = i; title = Sim.place(i).name if i != "mycafe" else Sim.snap.business.name; _begin(city.door(i))
func to_point(p: Vector3, name := "Marked place") -> void: id = ""; title = name; _begin(Vector3(p.x, 0, p.z))
func _begin(p: Vector3) -> void: goal = p; on = true; _at = Vector3.INF; _tick = 0.0; _update()
func clear() -> void: on = false; id = ""; route = PackedVector3Array(); _show(false)
func _show(v: bool) -> void:
	for x in [_arrow, _beam, _pin, _far, _road]: x.visible = v
## The way by road between two points: [points, metres].
func way(a: Vector3, b: Vector3) -> Array:
	a.y = 0; b.y = 0; var direct := [PackedVector3Array([a, b]), a.distance_to(b)]
	if city.graph.get_point_count() == 0 or direct[1] < 14: return direct
	var p := city.graph.get_point_path(city.graph.get_closest_point(a), city.graph.get_closest_point(b))
	if p.size() < 2: return direct
	var s := _on(p, a); var e := _on(p, b); var out := PackedVector3Array([a, s[1]])
	if e[0] < s[0] or (e[0] == s[0] and p[s[0]].distance_to(e[1]) < p[s[0]].distance_to(s[1])): return direct   # Both on one stretch of road.
	for i in range(s[0] + 1, e[0] + 1): out.append(p[i])
	out.append(e[1]); out.append(b); var l := 0.0
	for i in range(1, out.size()): l += out[i - 1].distance_to(out[i])
	return [out, l]
func _on(p: PackedVector3Array, q: Vector3) -> Array:   # Nearest place on a path: [segment, point].
	var best := INF; var r := [0, p[0]]
	for i in range(p.size() - 1):
		var c := Geometry3D.get_closest_point_to_segment(q, p[i], p[i + 1]); var d := c.distance_squared_to(q)
		if d < best: best = d; r = [i, c]
	return r
func metres(i: String) -> float:   # To a place, by road; as the crow flies beyond this district.
	var p: Vector3 = get_parent().outside_pos()
	return way(p, city.door(i))[1] if city.area_of(i) == city.here else p.distance_to(city.door(i))
static func far(d: float) -> String: return "%d m" % (roundi(d / 5) * 5 if d > 30 else roundi(d)) if d < 1000 else "%.1f km" % (d / 1000)
func _update() -> void:
	var p: Vector3 = get_parent().outside_pos(); var area := city.area_at(goal); _leg = goal; var more := 0.0
	if area != city.here:   # First to the road that leaves this district.
		for r in Sim.content.roads: if Sim.content.roads[r].to != "" and city.area_of(r) == city.here: _leg = city.door(r); more = Sim.content.roads[r].km * 1000 + city.door(Sim.content.roads[r].to).distance_to(goal)
	var w := way(p, _leg); route = w[0]; left = w[1] + more; _at = p
	if _leg == goal and p.distance_to(goal) < (7.0 if player.ride else 3.2): var t := title; clear(); arrived.emit(t)
func ahead(d: float) -> Vector3:   # A point this far along the route.
	for i in range(1, route.size()):
		var l := route[i - 1].distance_to(route[i])
		if d <= l: return route[i - 1].lerp(route[i], d / maxf(l, .001))
		d -= l
	return route[-1] if route.size() else goal
func step(dt: float, target: Vector3, outside: bool) -> void:
	_t += dt; var p := player.global_position; var bob := sin(_t * 4.0) * .07
	_mark.visible = target != Vector3.INF; if _mark.visible: _mark.position = target + Vector3.UP * (.22 + bob); _mark.rotation.y = _t * 2
	var n := 0
	if outside and not player.ride and player.active:
		_list_t -= dt
		if _list_t < 0: _list_t = 1.0; _list = MiniMap.places(city)
		for i in _list:
			var d := city.door(i); var far_ := Vector2(d.x - p.x, d.z - p.z).length()
			if n < 6 and far_ < 60 and far_ > 3 and (d + Vector3.UP * 2.75).distance_to(target) > 1: _doors[n].visible = true; _doors[n].position = d + Vector3.UP * (2.9 + bob); _doors[n].rotation.y = _t; n += 1
	for i in range(n, 6): _doors[i].visible = false
	if not on: return
	_tick -= dt
	if _tick < 0 or p.distance_to(_at) > 4: _tick = .5; _update()
	_show(on and outside and Sim.running)
	if not on or not outside: return
	var to := ahead(9.0) - Vector3(p.x, 0, p.z); var h := 2.35 if not player.ride else (2.5 if player.ride.kind == "car" else 2.3)
	_arrow.position = p + Vector3.UP * (h + bob) + (-player.cam.global_basis.z * 2.6 if player.first_person else Vector3.ZERO); if player.first_person: _arrow.position.y = player.cam.global_position.y + .75
	if to.length() > .3: _arrow.rotation = Vector3(0, atan2(-to.x, -to.z), 0)
	_beam.position = Vector3(_leg.x, 30, _leg.z); _pin.position = Vector3(_leg.x, 4.4 + bob * 3, _leg.z); _pin.rotation.y = _t * 1.4; _far.position = _pin.position + Vector3.UP * 1.3; _far.text = far(left)
	var total := 0.0; for i in range(1, route.size()): total += route[i - 1].distance_to(route[i])
	var mm := _road.multimesh
	for i in mm.instance_count:
		var d := 2.5 + i * 3.0; var a := ahead(d); var b := ahead(d + .6); var f := b - a
		if d > total - 1 or f.length() < .05: mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), a)); continue
		var pulse := .85 + .25 * maxf(0.0, sin(_t * 5.0 - i * .8)); mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, atan2(-f.x, -f.z)) * Basis.from_scale(Vector3(pulse, 1, pulse)), Vector3(a.x, .16, a.z)))
