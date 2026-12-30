class_name City
extends Node3D
## Builds one district at a time from its map file: roads, buildings, water,
## trees, metro viaduct and landmarks. Geometry is merged into 200 m chunks.
## All districts share one coordinate system, so places never overlap.
const FILES := {"swaroop": "res://data/district.json", "kalyanpur": "res://data/district_kalyanpur.json"}
const CHUNK := 200.0
const WALLS: Array[Color] = [Color(.8,.72,.56), Color(.76,.57,.42), Color(.68,.68,.64), Color(.84,.8,.71), Color(.55,.64,.64), Color(.75,.6,.56), Color(.74,.65,.4), Color(.63,.54,.46), Color(.58,.64,.52), Color(.82,.81,.78)]
const SHOPS := ["शर्मा किराना स्टोर", "Gupta Medical Store", "श्री बालाजी मिष्ठान", "Verma Mobile Point", "कानपुर चाट भंडार", "New Fashion Tailors", "अवध बुक डिपो", "Star Electricals", "गंगा वस्त्र भंडार", "City Hair Salon", "Royal Footwear", "जनता हार्डवेयर", "Om Digital Studio", "अन्नपूर्णा भोजनालय", "Singh Auto Parts", "Laxmi Jewellers"]
var data: Dictionary
var here := ""                   # The district that is built now.
var places := {}                 # Places of every district, by id.
var _maps := {}
var graph := AStar3D.new()        # Walkable and drivable road graph.
var road_edges: Array = []        # [node_a, node_b, width] for traffic.
var lamps: PackedVector3Array = []
var rail_paths: Array = []
var facade: ShaderMaterial
var ground: ShaderMaterial
var lamp_glow: StandardMaterial3D
var chunks: Array[MeshInstance3D] = []
var _nodes := {}

func build(area := "swaroop") -> bool:   # False if that district is already standing.
	if area == here: return false
	if _maps.is_empty():
		for k in FILES: _maps[k] = JSON.parse_string(FileAccess.get_file_as_string(FILES[k])); _maps[k].places.merge(Tapri.places(k)); places.merge(_maps[k].places)
		Settings.changed.connect(_view_range)
	for c in get_children(): remove_child(c); c.queue_free()
	graph = AStar3D.new(); road_edges = []; lamps = PackedVector3Array(); rail_paths = []; chunks = []; _nodes = {}
	here = area; data = _maps[area]
	facade = _shader("facade"); ground = _shader("ground")
	_ground(); _roads(); _areas(); _buildings(); _trees(); _lamps(); _wires(); _metro(); _temple(); _campus(); _tracks(); _labels(); garage(); to_let()
	for id in Tapri.AT[area]: var a: Array = Tapri.AT[area][id]; var t := Tapri.new(); t.name = id; t.position = Vector3(a[0], .04, a[1]); t.rotation.y = atan2(a[2], a[3]); add_child(t)
	_view_range()
	return true
func area_of(id: String) -> String:
	if id == "mycafe": id = _unit()
	if id.begins_with("home_zone_k"): return "kalyanpur"
	return Sim.place(id).get("area", "swaroop") if not id.begins_with("unit_") else ("kalyanpur" if _maps.kalyanpur.places.has(id) else "swaroop")
func area_at(p: Vector3) -> String:
	var best := "swaroop"; var bd := INF
	for k in _maps:
		var b: Array = _maps[k].bounds; var d := Vector2(p.x, p.z).distance_to(Vector2(clampf(p.x, b[0], b[1]), clampf(p.z, b[2], b[3])))
		if d < bd: bd = d; best = k
	return best
func garage_id() -> String: return Sim.content.districts[here].garage

func _shader(n: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/%s.gdshader" % n)
	m.set_shader_parameter("noise", load("res://textures/noise.png"))
	for t in {"facade": ["plaster"], "ground": ["asphalt", "soil"]}.get(n, []): m.set_shader_parameter(t + ("" if n == "facade" else "_map"), load("res://textures/%s.png" % t))
	return m

static func mat(c: Color, rough := 0.85, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c; m.roughness = rough; m.metallic = metal
	return m

func _view_range() -> void:
	var v: float = Settings.preset().view
	for c in chunks: c.visibility_range_end = v + CHUNK * 0.7

func _add(st: SurfaceTool, m: Material, ranged := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = m
	add_child(mi)
	if ranged: chunks.append(mi)
	return mi

func _ground() -> void:
	var b: Array = data.bounds
	var mid := Vector3((b[0] + b[1]) / 2, 0, (b[2] + b[3]) / 2); var hx: float = (b[1] - b[0]) / 2; var hz: float = (b[3] - b[2]) / 2
	var X := Vector3(hx + 700, 0, 0); var Z := Vector3(0, 0, hz + 875)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for v in [-X - Z, X - Z, X + Z, -X - Z, X + Z, -X + Z]:
		st.set_color(Color.BLACK); st.set_normal(Vector3.UP); st.add_vertex(mid + v)
	_add(st, ground, false)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	cs.shape = WorldBoundaryShape3D.new()
	cs.position = mid   # Jolt's ground plane has a limited size, so keep it under this district.
	body.add_child(cs)
	add_child(body)
	# Invisible walls at the edge of the built district.
	for w in [[Vector3(b[0], 20, mid.z), Vector3(1, 40, hz * 2)], [Vector3(b[1], 20, mid.z), Vector3(1, 40, hz * 2)], [Vector3(mid.x, 20, b[2]), Vector3(hx * 2, 40, 1)], [Vector3(mid.x, 20, b[3]), Vector3(hx * 2, 40, 1)]]:
		var c := CollisionShape3D.new()
		var s := BoxShape3D.new()
		s.size = w[1]; c.shape = s; c.position = w[0]
		body.add_child(c)

func _node(p: Array) -> int:
	var k := "%d_%d" % [roundi(p[0] * 2), roundi(p[1] * 2)]
	if not _nodes.has(k):
		_nodes[k] = _nodes.size()
		graph.add_point(_nodes[k], Vector3(p[0], 0, p[1]))
	return _nodes[k]

func _roads() -> void:
	var tools := {}
	for r in data.roads:
		var w: float = r.w
		var y: float = 0.04 + w * 0.003
		var along := 0.0
		for i in range(r.pts.size() - 1):
			var a := Vector3(r.pts[i][0], y, r.pts[i][1])
			var b := Vector3(r.pts[i + 1][0], y, r.pts[i + 1][1])
			var len := a.distance_to(b)
			if len < 0.1: continue
			var na := _node(r.pts[i]); var nb := _node(r.pts[i + 1])
			graph.connect_points(na, nb)
			if w >= 6.0: road_edges.append([na, nb, w])
			var side := (b - a).normalized().cross(Vector3.UP)
			var st := _chunk_tool(tools, (a + b) / 2)
			if w >= 6.0: _strip(st, a + Vector3.DOWN * 0.03, b + Vector3.DOWN * 0.03, side * (w / 2 + 1.7), 0.7, w, along, len)
			_strip(st, a, b, side * w / 2, 1.0, w, along, len)
			for end in [[a, i == 0], [b, false]]: _disc(st, end[0], w / 2)
			along += len
	for st in tools.values(): _add(st, ground)

func _chunk_tool(tools: Dictionary, p: Vector3) -> SurfaceTool:
	var k := Vector2i(floori(p.x / CHUNK), floori(p.z / CHUNK))
	if not tools.has(k):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		tools[k] = st
	return tools[k]

func _strip(st: SurfaceTool, a: Vector3, b: Vector3, s: Vector3, kind: float, w: float, u0: float, len: float) -> void:
	for v in [[a - s, -1, 0.0], [b - s, -1, len], [b + s, 1, len], [a - s, -1, 0.0], [b + s, 1, len], [a + s, 1, 0.0]]:
		st.set_color(Color(kind, 0, 0)); st.set_uv(Vector2(v[1], u0 + v[2])); st.set_uv2(Vector2(w, 0)); st.set_normal(Vector3.UP); st.add_vertex(v[0])

func _disc(st: SurfaceTool, c: Vector3, r: float) -> void:
	for i in 10:
		for v in [Vector3.ZERO, Vector3(cos(i * TAU / 10), 0, sin(i * TAU / 10)) * r, Vector3(cos((i + 1) * TAU / 10), 0, sin((i + 1) * TAU / 10)) * r]:
			st.set_color(Color(1, 0, 0)); st.set_uv(Vector2(0.3, 0)); st.set_uv2(Vector2(4, 0)); st.set_normal(Vector3.UP); st.add_vertex(c + v + Vector3.DOWN * 0.004)

func _poly(st: SurfaceTool, pts: Array, y: float, col: Color) -> void:
	var p := PackedVector2Array()
	for q in pts: p.append(Vector2(q[0], q[1]))
	for i in Geometry2D.triangulate_polygon(p):
		st.set_color(col); st.set_normal(Vector3.UP); st.set_uv(p[i]); st.add_vertex(Vector3(p[i].x, y, p[i].y))

func _areas() -> void:
	var g := SurfaceTool.new(); g.begin(Mesh.PRIMITIVE_TRIANGLES)
	for p in data.parks: _poly(g, p.pts, 0.02, Color(0.5, 0, 0))
	g.index()
	var gm := _add(g, _both(ground), false)
	gm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var w := SurfaceTool.new(); w.begin(Mesh.PRIMITIVE_TRIANGLES)
	for p in data.water: _poly(w, p.pts, 0.03, Color.WHITE)
	var wm := _shader("water")
	wm.shader = wm.shader.duplicate()
	wm.shader.code = wm.shader.code.replace("shader_type spatial;", "shader_type spatial;\nrender_mode cull_disabled;")
	_add(w, wm, false)
	# Stone edge and a wall you can't walk through around each lake.
	var body := StaticBody3D.new(); add_child(body)
	for p in data.water:
		for i in p.pts.size():
			var a := Vector3(p.pts[i][0], 0.25, p.pts[i][1]); var q: Array = p.pts[(i + 1) % p.pts.size()]
			var b := Vector3(q[0], 0.25, q[1])
			if a.distance_to(b) < 0.3: continue
			var m := _box(Vector3(0.5, 0.5, a.distance_to(b) + 0.4), mat(Color(.62, .55, .47)))
			m.position = (a + b) / 2; add_child(m); m.look_at(b + Vector3(0.001, 0, 0))
			var cs := CollisionShape3D.new(); var s := BoxShape3D.new()
			s.size = Vector3(0.5, 3, a.distance_to(b)); cs.shape = s; body.add_child(cs); cs.global_transform = m.global_transform

func _both(m: ShaderMaterial) -> ShaderMaterial: return m

static func _box(s: Vector3, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); var b := BoxMesh.new()
	b.size = s; mi.mesh = b; mi.material_override = m
	return mi

func _wall(st: SurfaceTool, a: Vector3, b: Vector3, h: float, col: Color, seed: float, shop: float, faces: PackedVector3Array) -> void:
	var n := (b - a).cross(Vector3.UP).normalized() * -1.0
	var l := a.distance_to(b)
	var up := Vector3.UP * h
	for v in [[a, 0.0, 0.0], [b, l, 0.0], [b + up, l, h], [a, 0.0, 0.0], [b + up, l, h], [a + up, 0.0, h]]:
		st.set_color(col); st.set_normal(n); st.set_uv(Vector2(v[1], v[2])); st.set_uv2(Vector2(seed, shop)); st.add_vertex(v[0]); faces.append(v[0])

func _buildings() -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = 1857
	var walls := {}; var roofs := {}; var faces := {}
	var tanks: Array[Transform3D] = []; var plinths := {}
	var plain := mat(Color.WHITE, 0.95); plain.vertex_color_use_as_albedo = true
	for b in data.buildings:
		if b.get("name", "") == "JK Temple" or b.kind == "train_station": continue
		var pts := []; var c := Vector3.ZERO
		for p in b.pts: pts.append(Vector3(p[0], 0, p[1])); c += pts[-1]
		c /= pts.size()
		var col: Color = WALLS[rng.randi() % WALLS.size()].lerp(Color.WHITE, rng.randf() * 0.25)
		var seed := rng.randf(); var h: float = b.h
		var k := Vector2i(floori(c.x / CHUNK), floori(c.z / CHUNK))
		if not faces.has(k): faces[k] = PackedVector3Array()
		var f: PackedVector3Array = faces[k]
		var st := _chunk_tool(walls, c); var rt := _chunk_tool(roofs, c)
		var face := Vector3(b.face[0], 0, b.face[1]) if b.has("face") else Vector3.ZERO
		for i in pts.size():
			var a: Vector3 = pts[i]; var d: Vector3 = pts[(i + 1) % pts.size()]
			var out := (d - a).cross(Vector3.UP).normalized() * -1.0
			var front := face != Vector3.ZERO and out.dot(face) > 0.7
			_wall(st, a, d, h + 0.8, col, seed, 1.0 if front and b.kind == "shop" else (0.0 if front or face == Vector3.ZERO else -1.0), f)
			if front and b.kind == "shop" and not b.has("place") and rng.randf() < .75: _shop_sign((a + d) / 2 + face * .08, a.distance_to(d), face)
			if front and h > 5 and rng.randf() < 0.75:   # Balconies on the street side.
				for fl in range(1, int(h / 3.2)):
					if rng.randf() < 0.3: continue
					var m := (a + d) / 2 + face * 0.55 + Vector3.UP * (fl * 3.2)
					_vbox(rt, m, Vector3(a.distance_to(d) * 0.75, 0.14, 1.1), face, col * 0.75)
					_vbox(rt, m + face * 0.52 + Vector3.UP * 0.5, Vector3(a.distance_to(d) * 0.75, 0.9, 0.06), face, col.lerp(Color(.35, .3, .28), 0.5))
		faces[k] = f
		_poly(rt, b.pts, h, Color(.55, .5, .45) * rng.randf_range(0.8, 1.15))
		if rng.randf() < 0.6: tanks.append(Transform3D(Basis(), Vector3(c.x + rng.randf_range(-1.5, 1.5), h + 0.75, c.z + rng.randf_range(-1.5, 1.5))))
		if b.has("gen") and rng.randf() < 0.45: _vbox(rt, c + Vector3(0, h + 1.2, 0), Vector3(2.8, 2.4, 3.0), Vector3(0, 0, 1), col * 0.9)
	for st in walls.values(): _add(st, facade)
	for st in roofs.values(): _add(st, plain)
	var body := StaticBody3D.new(); add_child(body)
	for f in faces.values():
		var cs := CollisionShape3D.new(); var s := ConcavePolygonShape3D.new()
		s.backface_collision = true; s.set_faces(f); cs.shape = s; body.add_child(cs)
	var tm := CylinderMesh.new(); tm.top_radius = 0.6; tm.bottom_radius = 0.65; tm.height = 1.4; tm.radial_segments = 10; tm.rings = 1
	_multi(tm, mat(Color(.05, .05, .055), 0.5), tanks)

# A painted board over the shop. Names are made up.
func _shop_sign(p: Vector3, w: float, face: Vector3) -> void:
	var l := Label3D.new(); l.text = SHOPS[hash(p.snapped(Vector3.ONE)) % SHOPS.size()]; l.font = UI.font(); l.font_size = 64; l.outline_size = 10; l.pixel_size = minf(.0075, (w - .6) / 720.0); l.modulate = Color(1, .96, .85); l.outline_modulate = Color(.12, .05, .04)
	l.position = p + Vector3.UP * 2.77; l.basis = Basis.looking_at(-face); l.visibility_range_end = 60; l.double_sided = false; add_child(l)
# Concrete electricity poles along the lanes, with sagging wires.
func _wires() -> void:
	var poles: Array[Transform3D] = []; var arms: Array[Transform3D] = []; var tools := {}; var doors: Array = data.places.keys().filter(func(k): return not k.begins_with("home_zone")).map(func(k): return Vector3(data.places[k].x, 0, data.places[k].z))
	for r in data.roads:
		if r.w < 5 or r.w > 9 or r.bridge or (r.kind == "service"): continue
		var next := 8.0; var along := 0.0; var last := Vector3.INF
		for i in range(r.pts.size() - 1):
			var a := Vector3(r.pts[i][0], 0, r.pts[i][1]); var b := Vector3(r.pts[i + 1][0], 0, r.pts[i + 1][1]); var l := a.distance_to(b)
			while l > .1 and next < along + l:
				var dir := (b - a) / l; var side := dir.cross(Vector3.UP); var p: Vector3 = a + dir * (next - along) - side * (r.w / 2 + .9)
				if doors.any(func(q): return q.distance_to(p) < 5.0): next += 6.0; continue   # Never in front of a door.
				poles.append(Transform3D(Basis(), p + Vector3.UP * 3.9)); arms.append(Transform3D(Basis.looking_at(dir), p + Vector3.UP * 7.3))
				if last != Vector3.INF:
					var st := _chunk_tool(tools, p)
					for o in [-.55, 0.0, .55]:
						for k in 6:   # Thin upright ribbons that hang in a curve.
							var u := k / 6.0; var v := (k + 1) / 6.0; var q: Vector3 = last.lerp(p, u) + side * o + Vector3.UP * (7.38 - 2.4 * u * (1 - u)); var w: Vector3 = last.lerp(p, v) + side * o + Vector3.UP * (7.38 - 2.4 * v * (1 - v)); var t := Vector3.UP * .045
							for x in [q, w, w + t, q, w + t, q + t]: st.set_normal(Vector3.UP); st.add_vertex(x)
				last = p; next += 30.0
			along += l
	var black := mat(Color(.03, .03, .03)); black.cull_mode = BaseMaterial3D.CULL_DISABLED
	for st in tools.values(): _add(st, black).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var pm := CylinderMesh.new(); pm.top_radius = .09; pm.bottom_radius = .15; pm.height = 7.8; pm.radial_segments = 6; pm.rings = 1; _multi(pm, mat(Color(.52, .5, .47)), poles)
	var am := BoxMesh.new(); am.size = Vector3(1.35, .08, .08); _multi(am, mat(Color(.3, .29, .28)), arms)
func _vbox(st: SurfaceTool, c: Vector3, s: Vector3, fwd: Vector3, col: Color) -> void:
	var r := fwd.cross(Vector3.UP).normalized() * s.x / 2; var u := Vector3.UP * s.y / 2; var f := fwd.normalized() * s.z / 2
	for q in [[f, r, u], [-f, -r, u], [r, -f, u], [-r, f, u], [u, r, -f], [-u, r, f]]:
		var n: Vector3 = q[0].normalized()
		var p := [c + q[0] - q[1] - q[2], c + q[0] + q[1] - q[2], c + q[0] + q[1] + q[2], c + q[0] - q[1] + q[2]]
		var order := [0, 1, 2, 0, 2, 3]
		if (p[1] - p[0]).cross(p[2] - p[0]).dot(n) > 0: order = [0, 2, 1, 0, 3, 2]
		for i in order: st.set_color(col); st.set_normal(n); st.set_uv(Vector2.ZERO); st.add_vertex(p[i])

func _multi(mesh: Mesh, m: Material, xf: Array[Transform3D], cols: Array = []) -> MultiMeshInstance3D:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = not cols.is_empty()
	mm.mesh = mesh; mm.instance_count = xf.size()
	for i in xf.size():
		mm.set_instance_transform(i, xf[i])
		if mm.use_colors: mm.set_instance_color(i, cols[i])
	var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.material_override = m; add_child(mi)
	return mi

static func blob(seed: int, r: float) -> ArrayMesh:
	var s := SphereMesh.new(); s.radius = r; s.height = r * 1.6; s.radial_segments = 14; s.rings = 8
	var n := FastNoiseLite.new(); n.seed = seed; n.frequency = 0.9
	var arr := s.get_mesh_arrays(); var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	for i in v.size(): v[i] *= 1.0 + n.get_noise_3dv(v[i]) * 0.55
	arr[Mesh.ARRAY_VERTEX] = v
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var st := SurfaceTool.new(); st.create_from(m, 0); st.generate_normals(); return st.commit()

func _trees() -> void:
	var trunks: Array[Transform3D] = []; var leaves: Array[Transform3D] = []; var cols := []
	var rng := RandomNumberGenerator.new(); rng.seed = 5
	for t in data.trees:
		var p := Vector3(t[0], 0, t[1]); var s: float = t[2]
		trunks.append(Transform3D(Basis().scaled(Vector3(s, s, s)), p + Vector3.UP * 1.6 * s))
		for i in 4:
			var o := Vector3(rng.randf_range(-1.2, 1.2), rng.randf_range(3.4, 5.4), rng.randf_range(-1.2, 1.2)) * s
			leaves.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s * rng.randf_range(0.8, 1.2)), p + o))
			cols.append(Color(.17, .3, .09).lerp(Color(.33, .4, .13), rng.randf()))
	var tm := CylinderMesh.new(); tm.top_radius = 0.13; tm.bottom_radius = 0.25; tm.height = 3.4; tm.radial_segments = 7
	_multi(tm, mat(Color(.3, .22, .15)), trunks)
	var lm := mat(Color.WHITE, 0.9); lm.vertex_color_use_as_albedo = true
	_multi(blob(3, 1.5), lm, leaves, cols)

func _lamps() -> void:
	var poles: Array[Transform3D] = []; var heads: Array[Transform3D] = []
	for r in data.roads:
		if r.w < 8: continue
		var next := 12.0; var along := 0.0
		for i in range(r.pts.size() - 1):
			var a := Vector3(r.pts[i][0], 0, r.pts[i][1]); var b := Vector3(r.pts[i + 1][0], 0, r.pts[i + 1][1]); var l := a.distance_to(b)
			while l > 0.1 and next < along + l:
				var dir := (b - a) / l; var side := dir.cross(Vector3.UP)
				var p: Vector3 = a + dir * (next - along) + side * (r.w / 2 + 0.7)
				poles.append(Transform3D(Basis(), p + Vector3.UP * 3.2))
				var hp: Vector3 = p - side * 0.9 + Vector3.UP * 6.4
				heads.append(Transform3D(Basis.looking_at(side), hp)); lamps.append(hp)
				next += 36.0
			along += l
	var pm := CylinderMesh.new(); pm.top_radius = 0.06; pm.bottom_radius = 0.1; pm.height = 6.5; pm.radial_segments = 6
	_multi(pm, mat(Color(.3, .32, .34), 0.5, 0.6), poles)
	var hm := BoxMesh.new(); hm.size = Vector3(0.25, 0.12, 1.9)
	lamp_glow = mat(Color(.6, .6, .55)); lamp_glow.emission_enabled = true; lamp_glow.emission = Color(1, .8, .5); lamp_glow.emission_energy_multiplier = 0
	_multi(hm, lamp_glow, heads)

func _metro() -> void:
	var conc := mat(Color(.66, .65, .62)); var pillars: Array[Transform3D] = []
	for r in data.rail:
		if r.tunnel: continue
		var path := PackedVector3Array(); var along := 0.0; var next := 5.0
		for p in r.pts: path.append(Vector3(p[0], 11.0 + rail_paths.size() * 0.03, p[1]))
		for i in range(path.size() - 1):
			var a := path[i]; var b := path[i + 1]; var l := a.distance_to(b)
			if l < 0.2: continue
			var deck := _box(Vector3(4.6, 0.9, l + 0.3), conc); deck.position = (a + b) / 2 - Vector3.UP * 0.5; add_child(deck); deck.look_at(b - Vector3.UP * 0.5)
			while next < along + l:
				var q := a.lerp(b, (next - along) / l); pillars.append(Transform3D(Basis(), Vector3(q.x, 5.0, q.z))); next += 28.0
			along += l
		if along > 60: rail_paths.append(path)
	var pm := CylinderMesh.new(); pm.top_radius = 0.9; pm.bottom_radius = 0.9; pm.height = 10; pm.radial_segments = 12
	_multi(pm, conc, pillars)
	for b in data.buildings:
		if b.kind != "train_station": continue
		# A box turned to the station's longest wall.
		var dir := Vector3.RIGHT; var most := 0.0
		for i in b.pts.size():
			var p: Array = b.pts[i]; var q: Array = b.pts[(i + 1) % b.pts.size()]; var e := Vector3(q[0] - p[0], 0, q[1] - p[1])
			if e.length() > most: most = e.length(); dir = e.normalized()
		var turn := Basis(Vector3.UP, atan2(-dir.z, dir.x)); var lo := Vector3(1e9, 0, 1e9); var hi := -lo
		for p in b.pts: var v := turn.inverse() * Vector3(p[0], 0, p[1]); lo = lo.min(v); hi = hi.max(v)
		var c := turn * ((lo + hi) / 2); var s := hi - lo
		for lv in [[6.0, 0.7, Color(.75, .76, .78)], [10.2, 0.5, Color(.7, .7, .72)], [16.0, 0.5, Color(.86, .45, .12)]]:
			var m := _box(Vector3(s.x, lv[1], maxf(s.z, 14)), mat(lv[2], 0.6)); m.position = Vector3(c.x, lv[0], c.z); m.basis = turn; add_child(m)
		_sign(b.name if "Metro" in b.name else b.name + " Metro", Vector3(c.x, 18, c.z), 90, Color(1, .8, .5))

func _lathe(profile: Array, seg: int, m: Material) -> MeshInstance3D:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(profile.size() - 1):
		for j in seg:
			var q := []
			for v in [[i, j], [i, j + 1], [i + 1, j + 1], [i + 1, j]]:
				var an: float = v[1] * TAU / seg; var pr: Vector2 = profile[v[0]]
				var rib := 1.0 + 0.07 * cos(an * 8.0)
				q.append(Vector3(cos(an) * pr.x * rib, pr.y, sin(an) * pr.x * rib))
			for k in [0, 1, 2, 0, 2, 3]: st.add_vertex(q[k])
	st.generate_normals()
	var mi := MeshInstance3D.new(); mi.mesh = st.commit(); mi.material_override = m
	return mi

func _temple() -> void:
	# Original stylised model on the temple's real footprint: five white spires.
	for b in data.buildings:
		if b.get("name", "") != "JK Temple": continue
		var c := Vector3.ZERO
		for p in b.pts: c += Vector3(p[0], 0, p[1])
		c /= b.pts.size()
		var white := mat(Color(.8, .77, .72), 0.5); white.cull_mode = BaseMaterial3D.CULL_DISABLED
		var red := mat(Color(.62, .3, .22), 0.7); var gold := mat(Color(1, .75, .3), 0.25, 0.9)
		var root := Node3D.new(); root.position = c; add_child(root)
		var body := StaticBody3D.new(); root.add_child(body)
		for s in [[Vector3(44, 1.0, 50), 0.5, red], [Vector3(38, 1.0, 44), 1.4, white], [Vector3(30, 8.0, 34), 5.9, white], [Vector3(33, 0.6, 37), 10.0, red]]:
			var m := _box(s[0], s[2]); m.position.y = s[1]; root.add_child(m)
			var cs := CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = s[0]; cs.shape = bs; cs.position.y = s[1]; body.add_child(cs)
		for i in 9:
			for sx in [-1, 1]:
				var col := _lathe([Vector2(.55, 0), Vector2(.4, .5), Vector2(.4, 7), Vector2(.65, 7.8)], 12, white); col.position = Vector3(sx * 16.2, 1.9, -17 + i * 4.25); root.add_child(col)
		for s in [[Vector3(0, 10.3, -4), 1.0], [Vector3(-10, 10.3, -12), .62], [Vector3(10, 10.3, -12), .62], [Vector3(-10, 10.3, 11), .55], [Vector3(10, 10.3, 11), .55]]:
			var prof := []
			for i in 13: var t := i / 12.0; prof.append(Vector2(5.4 * (1 - pow(t, 2.1)) + 0.25, 24 * t) * s[1])
			var sp := _lathe(prof, 32, white); sp.position = s[0]; root.add_child(sp)
			var k := _lathe([Vector2(.1, 0), Vector2(.8, .6), Vector2(.3, 1.3), Vector2(.5, 1.7), Vector2(0, 3)], 12, gold); k.position = s[0] + Vector3.UP * 24 * s[1]; root.add_child(k)
		for i in 3:
			var l := OmniLight3D.new(); l.position = Vector3(-14 + i * 14, 13, 24); l.omni_range = 34; l.light_color = Color(1, .85, .6); l.light_energy = 0; l.add_to_group("night_lights"); root.add_child(l)
		_sign("JK Temple", c + Vector3.UP * 42, 120, Color(1, .9, .7))

func _sign(t: String, p: Vector3, size: int, col: Color) -> Label3D:
	var l := Label3D.new(); l.text = t; l.position = p; l.font_size = size; l.outline_size = 14; l.modulate = col; l.pixel_size = 0.02 if size >= 90 else 0.01
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED; l.visibility_range_end = 220; l.font = UI.font(); add_child(l)
	return l

func _long(a: Array, b: Array, w: float, h: float, y: float, m: Material) -> MeshInstance3D:   # A box from one map point to another.
	var p := Vector3(a[0], y, a[1]); var q := Vector3(b[0], y, b[1]); var x := _box(Vector3(w, h, p.distance_to(q)), m)
	x.position = (p + q) / 2; x.basis = Basis.looking_at((q - p).normalized()); add_child(x); return x
func _solid(body: StaticBody3D, x: MeshInstance3D) -> void:
	var cs := CollisionShape3D.new(); var s := BoxShape3D.new(); s.size = (x.mesh as BoxMesh).size; cs.shape = s; cs.transform = x.transform; body.add_child(cs)
func _campus() -> void:
	# IIT's boundary wall, open at every mapped road, and its main gate.
	if data.get("gate") == null: return
	var body := StaticBody3D.new(); add_child(body); var brick := mat(Color(.6, .3, .2)); var cap := mat(Color(.8, .76, .7))
	for w in data.walls: _solid(body, _long(w[0], w[1], .3, 2.2, 1.1, brick)); _long(w[0], w[1], .42, .12, 2.26, cap)
	var g: Dictionary = data.gate; var at := Vector3(g.x, 0, g.z); var dir := Vector3(g.dx, 0, g.dz).normalized(); var turn := Basis.looking_at(dir); var half: float = g.w / 2 + 1.6
	for b in [[Vector3(1.4, 6.4, 1.4), Vector3(-half, 3.2, 0)], [Vector3(1.4, 6.4, 1.4), Vector3(half, 3.2, 0)], [Vector3(half * 2 + 2.6, 1.3, 1.6), Vector3(0, 6.6, 0)]]:
		var m := _box(b[0], brick if b[1].y < 5 else cap); m.position = at + turn * b[1]; m.basis = turn; add_child(m); _solid(body, m)
	_sign("IIT Kanpur", at + Vector3.UP * 8.4, 110, Color(1, .9, .7))
	for b in data.buildings:
		if not b.has("campus") or b.get("name", "") == "": continue
		var c := Vector3.ZERO
		for p in b.pts: c += Vector3(p[0], 0, p[1])
		_sign(b.name, c / b.pts.size() + Vector3.UP * (b.h + 3), 48, Color(.85, .93, 1)).visibility_range_end = 110
func _tracks() -> void:   # The main line, on the ground. No trains yet.
	var stone := mat(Color(.36, .33, .3)); var steel := mat(Color(.5, .48, .46), .4, .7)
	for t in data.get("tracks", []):
		for i in range(t.size() - 1):
			var a: Array = t[i]; var b: Array = t[i + 1]; var n := Vector2(b[0] - a[0], b[1] - a[1]); if n.length() < .5: continue
			n = n.normalized().orthogonal() * .84; _long(a, b, 3.4, .08, .04, stone)
			for s in [-1, 1]: _long([a[0] + n.x * s, a[1] + n.y * s], [b[0] + n.x * s, b[1] + n.y * s], .08, .14, .13, steel)

func _labels() -> void:
	for s in data.spots:
		var l := _sign(s.name, Vector3(s.x, 7.5, s.z), 48, Color(.85, .93, 1)); l.visibility_range_end = 70
	for id in data.places:
		if id.begins_with("home_zone") or id.begins_with("unit_") or id.begins_with("metro") or id == "temple": continue
		var p: Dictionary = data.places[id]
		var road: bool = id.begins_with("road_")
		_sign(Sim.place(id).name, Vector3(p.x + p.fx * 0.6, 7.0 if road else 4.6, p.z + p.fz * 0.6), 90 if road else 60, Color(1, .75, .25))

func garage() -> void:
	# Open forecourt: canopy, two pumps, kiosk and a repair bay.
	var p: Dictionary = data.places[garage_id()]; var root := Node3D.new(); root.position = Vector3(p.cx, 0, p.cz); root.rotation.y = atan2(p.fx, p.fz); add_child(root)
	var body := StaticBody3D.new(); root.add_child(body); var red := mat(Color(.75, .16, .12), .5); var white := mat(Color(.85, .85, .83), .6)
	for b in [[Vector3(15, .04, 13), Vector3(0, .02, 0), mat(Color(.5, .49, .47)), false], [Vector3(9, .45, 5), Vector3(0, 4.4, 2.6), red, false], [Vector3(9.04, .16, 5.04), Vector3(0, 4.4, 2.6), white, false], [Vector3(.3, 4.2, .3), Vector3(-3.6, 2.1, 2.6), white, true], [Vector3(.3, 4.2, .3), Vector3(3.6, 2.1, 2.6), white, true],
		[Vector3(.7, 1.5, .45), Vector3(-1.6, .75, 2.6), red, true], [Vector3(.7, 1.5, .45), Vector3(1.6, .75, 2.6), red, true], [Vector3(.5, .3, .47), Vector3(-1.6, 1.15, 2.6), mat(Color(.05, .06, .07), .2), false], [Vector3(.5, .3, .47), Vector3(1.6, 1.15, 2.6), mat(Color(.05, .06, .07), .2), false],
		[Vector3(6, 3.2, 3.6), Vector3(-3.6, 1.6, -4.4), white, true], [Vector3(2.4, 1.2, .06), Vector3(-3.6, 1.7, -2.57), mat(Color(.1, .15, .2), .1), false], [Vector3(6.2, .25, 5), Vector3(3.8, 3.2, -3.8), red, false], [Vector3(6.2, 3.1, .2), Vector3(3.8, 1.55, -6.2), white, true]]:
		var m := _box(b[0], b[2]); m.position = b[1]; root.add_child(m)
		if b[3]: var cs := CollisionShape3D.new(); var s := BoxShape3D.new(); s.size = b[0]; cs.shape = s; cs.position = b[1]; body.add_child(cs)
	var l := OmniLight3D.new(); l.position = Vector3(0, 3.8, 2.6); l.omni_range = 14; l.light_energy = 0; l.add_to_group("night_lights"); root.add_child(l)
func units() -> Array: return Sim.content.units.map(func(u): return u.id).filter(func(i): return data.places.has(i))   # In this district.
func to_let() -> void:
	for id in units():
		var p: Dictionary = data.places[id]; var l := _sign("TO LET", Vector3(p.x + p.fx * .6, 3.9, p.z + p.fz * .6), 60, Color(.6, 1, .7)); l.set_meta("unit", id); l.add_to_group("units"); l.visibility_range_end = 90
func refresh_units() -> void:
	var b: Variant = Sim.snap.get("business")
	for l in get_tree().get_nodes_in_group("units"): l.text = b.name if b != null and b.unit == l.get_meta("unit") else "TO LET"
func on_soil(p: Vector3) -> bool:   # Off every road that carries traffic.
	for e in road_edges:
		var a := graph.get_point_position(e[0]); var b := graph.get_point_position(e[1]); var q := Vector3(p.x, 0, p.z)
		if Geometry3D.get_closest_point_to_segment(q, a, b).distance_squared_to(q) < (e[2] / 2) ** 2: return false
	return true
func on_main_road(p: Vector3) -> bool:
	for e in road_edges:
		if e[2] >= 9: var a := graph.get_point_position(e[0]); var b := graph.get_point_position(e[1]); var q := Geometry3D.get_closest_point_to_segment(Vector3(p.x, 0, p.z), a, b); if q.distance_to(Vector3(p.x, 0, p.z)) < e[2] / 2: return true
	return false
func _unit() -> String: return Sim.snap.business.unit if Sim.snap.get("business") != null else "unit_lake"
func spot(id: String) -> Dictionary: return places[_unit() if id == "mycafe" else id]
func door(id: String) -> Vector3:
	var p := spot(id)
	return Vector3(p.x + p.fx * 1.1, 0.1, p.z + p.fz * 1.1)
