class_name Traffic
extends Node3D
## Vehicles follow the real road graph, keep left, and brake for people.
var city: City
var player: Player
var out := {}                    # node -> [[next, width], ...]
var cars: Array = []
var trains: Array = []
var night := 0.0
var parked: Array = []           # The player's vehicles; traffic waits behind them.
static var _mesh := {}
func setup(c: City, p: Player) -> void:
	city = c; player = p
	for e in c.road_edges:
		for q in [[e[0], e[1]], [e[1], e[0]]]:
			if not out.has(q[0]): out[q[0]] = []
			out[q[0]].append([q[1], e[2]])
	for path in c.rail_paths:
		var t := Node3D.new(); add_child(t); var cv := Curve3D.new()
		for q in path: cv.add_point(q)
		var coaches := []
		for i in 3:
			var n := Node3D.new(); add_child(n)
			for b in [[Vector3(2.8, 2.9, 15), Vector3(0, 1.8, 0), Color(.82, .84, .86)], [Vector3(2.84, .9, 13.6), Vector3(0, 2.2, 0), Color(.07, .1, .13)], [Vector3(2.85, .35, 15.02), Vector3(0, .9, 0), Color(.93, .45, .1)]]:
				var m := City._box(b[0], City.mat(b[2], .35, .2)); m.position = b[1]; n.add_child(m)
			coaches.append(n)
		trains.append({"curve": cv, "n": coaches, "d": randf() * cv.get_baked_length(), "dir": 1.0 if trains.size() % 2 == 0 else -1.0})
func body(kind: String, own := false) -> Node3D:
	var r := Node3D.new(); var glass := City.mat(Color(.06, .08, .1), .1, .3)
	if own: glass = City.mat(Color(.35, .45, .5, .3), .08, .2); glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var tyre := City.mat(Color(.05, .05, .05))
	var b := func(s: Vector3, p: Vector3, m: Material) -> void: var x := City._box(s, m); x.position = p; r.add_child(x)
	var wheel := func(x: float, z: float, rad: float) -> void:
		var m := MeshInstance3D.new(); var c := CylinderMesh.new(); c.top_radius = rad; c.bottom_radius = rad; c.height = .18; c.radial_segments = 14; m.mesh = c; m.material_override = tyre; m.rotation.z = PI / 2; m.position = Vector3(x, rad, z); r.add_child(m)
	var L := 4.0
	match kind:
		"auto":
			L = 2.7; var g := City.mat(Color(.1, .45, .2), .4); var y := City.mat(Color(.95, .75, .1), .5)
			b.call(Vector3(1.3, .75, 2.5), Vector3(0, .65, 0), g); b.call(Vector3(1.34, .1, 2.1), Vector3(0, 1.72, .15), y); b.call(Vector3(1.3, .7, .08), Vector3(0, 1.35, 1.15), y)
			b.call(Vector3(1.15, .62, .05), Vector3(0, 1.36, -.88), glass)
			for s in [-1, 1]: b.call(Vector3(.05, .7, .05), Vector3(s * .6, 1.35, -.86), y); wheel.call(s * .58, .8, .22)
			wheel.call(0, -1.05, .22)
		"bus":
			L = 9.5; b.call(Vector3(2.4, 2.4, 9.4), Vector3(0, 1.7, 0), City.mat([Color(.8, .2, .15), Color(.2, .4, .7)].pick_random(), .5)); b.call(Vector3(2.44, .85, 8.6), Vector3(0, 2.15, .1), glass); b.call(Vector3(2.1, 1.0, .06), Vector3(0, 2.1, -4.71), glass)
			for s in [-1, 1]: wheel.call(s * 1.1, -3, .48); wheel.call(s * 1.1, 3, .48)
		"scooter":
			L = 1.8; var c := City.mat(Human.CLOTH.pick_random(), .35)
			b.call(Vector3(.3, .35, .9), Vector3(0, .6, .35), c); b.call(Vector3(.36, .7, .1), Vector3(0, .65, -.45), c); b.call(Vector3(.6, .05, .05), Vector3(0, 1.05, -.42), tyre); wheel.call(0, -.62, .24); wheel.call(0, .65, .24)
			if not own:
				var h := Human.new(); r.add_child(h); h.setup(Human.random_look(randi(), randf() < .4)); h.sitting = true; h.position = Vector3(0, .28, .25)
		_:
			var c := City.mat([Color(.85, .85, .86), Color(.75, .1, .1), Color(.2, .22, .26), Color(.6, .63, .66), Color(.12, .25, .5)].pick_random(), .25, .35)
			b.call(Vector3(1.62, .62, 3.9), Vector3(0, .62, 0), c); b.call(Vector3(1.45, .52, 2.1), Vector3(0, 1.18, .2), glass); b.call(Vector3(1.4, .07, 1.8), Vector3(0, 1.46, .22), c)
			for s in [-1, 1]: wheel.call(s * .74, -1.2, .31); wheel.call(s * .74, 1.2, .31)
			if own:   # Clear glass needs visible pillars to hold the roof up.
				for s in [-1, 1]:
					for z in [-.66, .3, 1.1]: b.call(Vector3(.05, .54, .07), Vector3(s * .68, 1.18, z), c)
	var w := .5 if kind in ["car", "bus"] else .0
	for s in ([-1, 1] if w > 0 else [0]):
		var hl := City._box(Vector3(.22, .14, .05), head_mat()); hl.position = Vector3(s * w * (1.9 if kind == "bus" else 1.1), .72, -L / 2 + (.02 if kind != "scooter" else .3)); r.add_child(hl)
		var tl := City._box(Vector3(.2, .1, .05), tail_mat()); tl.position = Vector3(s * w * 1.2, .7, L / 2); r.add_child(tl)
	r.set_meta("len", L)
	return r
static func head_mat() -> StandardMaterial3D:
	if not _mesh.has("h"): var m := City.mat(Color(.9, .9, .85)); m.emission_enabled = true; m.emission = Color(1, .95, .8); m.emission_energy_multiplier = 0; _mesh["h"] = m
	return _mesh["h"]
static func tail_mat() -> StandardMaterial3D:
	if not _mesh.has("t"): var m := City.mat(Color(.5, .05, .05)); m.emission_enabled = true; m.emission = Color(1, .1, .05); m.emission_energy_multiplier = .2; _mesh["t"] = m
	return _mesh["t"]
func set_night(n: float) -> void:
	night = n; head_mat().emission_energy_multiplier = n * 4; tail_mat().emission_energy_multiplier = .2 + n * 1.5
func _spawn() -> void:
	for _i in 20:
		var e: Array = city.road_edges.pick_random()
		var a := city.graph.get_point_position(e[0])
		var d := a.distance_to(player.global_position)
		if d < 70 or d > 190: continue
		var kind: String = "scooter" if e[2] < 8 else ["car", "car", "auto", "auto", "auto", "scooter", "scooter", "bus" if e[2] > 11 else "auto"].pick_random()
		var n := body(kind); add_child(n)
		var body := AnimatableBody3D.new(); body.sync_to_physics = false; var cs := CollisionShape3D.new(); var s := BoxShape3D.new(); s.size = Vector3(1.6 if kind != "scooter" else .7, 1.6, n.get_meta("len")); cs.shape = s; cs.position.y = .9; body.add_child(cs); n.add_child(body)
		cars.append({"n": n, "a": e[0], "b": e[1], "w": e[2], "t": 0.0, "v": 0.0, "max": {"bus": 7.0, "auto": 7.5, "scooter": 9.0}.get(kind, 9.5) * (1.0 if e[2] > 8 else .6), "len": n.get_meta("len"), "horn": 0.0})
		n.position = a + Vector3.UP * .08
		return
func _process(dt: float) -> void:
	if city == null: return
	for t in trains:
		var L: float = t.curve.get_baked_length(); t.d += t.dir * 13 * dt
		if t.d > L + 60: t.d = -60.0
		if t.d < -60: t.d = L + 60
		for i in 3:
			var o: float = clampf(t.d - i * 15.6 * t.dir, 0, L - .1); var p: Vector3 = t.curve.sample_baked(o); var q: Vector3 = t.curve.sample_baked(clampf(o + 1, 0, L)); t.n[i].visible = t.d > 40 and t.d < L - 5
			t.n[i].position = p
			if q.distance_to(p) > .1: t.n[i].look_at(q)
	if cars.size() < Settings.preset().cars and randf() < dt * 4: _spawn()
	var pp := player.global_position
	for c in cars.duplicate():
		var n: Node3D = c.n
		if n.position.distance_to(pp) > 220: n.queue_free(); cars.erase(c); continue
		var a := city.graph.get_point_position(c.a); var b := city.graph.get_point_position(c.b); var dir := (b - a).normalized(); var L := a.distance_to(b)
		var fwd := -n.global_basis.z; var want: float = c.max
		if L < 12: want *= .7
		var ahead := func(q: Vector3, r: float) -> bool: var d := q - n.position; d.y = 0; var f := d.dot(fwd); return f > 0 and f < r and absf(d.dot(fwd.cross(Vector3.UP))) < 1.5
		var stop: bool = ahead.call(pp, c.len / 2 + 5)
		if stop:
			c.horn -= dt
			if c.horn <= 0: c.horn = randf_range(3, 7); Sfx.play_at("horn", n, -6)
		for o in cars: if o != c and ahead.call(o.n.position, (c.len + o.len) / 2 + 2.5) and fwd.dot(-o.n.global_basis.z) > .2: stop = true
		for o in parked: if ahead.call(o.position, c.len / 2 + 5): stop = true
		if stop: want = 0
		c.v = move_toward(c.v, want, dt * (9 if want < c.v else 3))
		c.t += c.v * dt
		if c.t >= L:
			c.t = minf(c.t - L, 1.0)
			var opts: Array = out[c.b].filter(func(o): return o[0] != c.a and o[1] >= minf(c.w, 9))
			if opts.is_empty(): opts = out[c.b].filter(func(o): return o[0] != c.a)
			if opts.is_empty(): opts = out[c.b]
			var nx: Array = opts.pick_random(); c.a = c.b; c.b = nx[0]; c.w = nx[1]
			continue
		var left: Vector3 = -dir.cross(Vector3.UP) * c.w * .23   # India drives on the left.
		n.position = n.position.lerp(a + dir * c.t + left + Vector3.UP * .08, 1 - exp(-dt * 6))
		if c.v > .2: n.rotation.y = lerp_angle(n.rotation.y, atan2(-dir.x, -dir.z), 1 - exp(-dt * 5))
