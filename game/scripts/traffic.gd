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
	for n in get_children(): remove_child(n); n.queue_free()   # Left over from another district.
	out = {}; cars = []; trains = []; stands = {}; _taken = {}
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
var stands := {}                 # Two-wheelers somebody parked: road edge -> {n, kind, paint}.
var _look_t := 0.0
func body(kind: String, own := false, paint := -1, rider := true) -> Node3D:
	if paint < 0: paint = randi() % 60
	var r := Node3D.new(); var m := MeshInstance3D.new(); m.mesh = Bodywork.make(kind, own, paint); r.add_child(m); r.set_meta("paint", paint)
	if not own and rider and kind in ["scooter", "auto", "bike"]:
		var h := Human.new(); r.add_child(h); h.setup(Human.random_look(randi(), kind == "scooter" and randf() < .4)); h.sitting = true; h.riding = kind != "auto"; h.position = Vector3(0, .16, -.08) if kind == "auto" else Vector3(0, .28, .25); r.set_meta("rider", h)
	r.set_meta("len", {"auto": 2.7, "bus": 9.5, "scooter": 1.8, "bike": 2.0, "police": 2.0}.get(kind, 3.9))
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
		var kind: String = ["scooter", "bike"].pick_random() if e[2] < 8 else ["car", "car", "auto", "auto", "auto", "scooter", "bike", "bike", "bus" if e[2] > 11 else "auto"].pick_random()
		var n := body(kind); add_child(n)
		var body := AnimatableBody3D.new(); body.sync_to_physics = false; var cs := CollisionShape3D.new(); var s := BoxShape3D.new(); s.size = Vector3(.7 if kind in ["scooter", "bike"] else 1.6, 1.6, n.get_meta("len")); cs.shape = s; cs.position.y = .9; body.add_child(cs); n.add_child(body)
		cars.append({"n": n, "kind": kind, "a": e[0], "b": e[1], "w": e[2], "t": 0.0, "v": 0.0, "max": {"bus": 7.0, "auto": 7.5, "scooter": 9.0, "bike": 10.0}.get(kind, 9.5) * (1.0 if e[2] > 8 else .6), "len": n.get_meta("len"), "horn": 0.0, "dip": 0.0, "dipv": 0.0})
		n.position = a + Vector3.UP * .08
		return
var _taken := {}
# Scooters and motorcycles left at the roadside. The same ones stand in the same places.
func _stands() -> void:
	var pp := player.global_position
	for k in stands.keys():
		if stands[k].n.position.distance_to(pp) > 120: stands[k].n.queue_free(); stands.erase(k)
	for i in city.road_edges.size():
		var e: Array = city.road_edges[i]; var h := hash(i * 7919)
		if h % 4 or e[2] < 4 or e[2] > 13 or stands.has(i) or _taken.has(i) or stands.size() >= 9: continue
		var a := city.graph.get_point_position(e[0]); var b := city.graph.get_point_position(e[1])
		if a.distance_to(b) < 14 or a.distance_to(pp) > 130: continue
		var d := (b - a).normalized(); var s := d.cross(Vector3.UP) * (1.0 if h % 8 else -1.0); var p: Vector3 = a.lerp(b, .35 + (h % 30) * .01) + s * (e[2] / 2 - .45)
		if p.distance_to(pp) > 95 or p.distance_to(pp) < 4 or city.data.places.values().any(func(q): return Vector2(q.x - p.x, q.z - p.z).length() < 6): continue
		var kind: String = "bike" if h % 3 else "scooter"; var n := body(kind, false, h % 60, false); add_child(n); n.position = p + Vector3.UP * .08; n.basis = Basis(Vector3.UP, atan2(-d.x, -d.z) + .5) * Basis(Vector3.BACK, .12)
		var sb := StaticBody3D.new(); var cs := CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = Vector3(.5, 1.1, 1.8); cs.shape = bs; cs.position.y = .55; sb.add_child(cs); n.add_child(sb); stands[i] = {"n": n, "kind": kind}
## The nearest two-wheeler within reach that someone else owns, or {}.
func loose(p: Vector3) -> Dictionary:
	var best := {}; var bd := 2.5
	for k in stands: var d: float = stands[k].n.position.distance_to(p); if d < bd: bd = d; best = {"n": stands[k].n, "kind": stands[k].kind, "key": k, "rider": false}
	for c in cars: if c.kind in ["scooter", "bike"] and c.v < 2.5: var d: float = c.n.position.distance_to(p); if d < bd: bd = d; best = {"n": c.n, "kind": c.kind, "key": c, "rider": true}
	return best
func take(s: Dictionary) -> void:
	if s.rider: cars.erase(s.key)
	else: stands.erase(s.key); _taken[s.key] = true
	s.n.queue_free()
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
	_look_t -= dt
	if _look_t < 0: _look_t = 1.0; _stands()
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
		# Nose dives under braking and lifts when pulling away.
		c.dipv += ((want - c.v if absf(want - c.v) < 1 else (3.0 if want > c.v else -9.0)) * .3 * float(c.v > .05) - 88.0 * c.dip - 6.0 * c.dipv) * minf(dt, .033); c.dip = clampf(c.dip + c.dipv * minf(dt, .033), -.05, .05); n.rotation.x = c.dip * (.5 if c.len > 6 else 1.0)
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
