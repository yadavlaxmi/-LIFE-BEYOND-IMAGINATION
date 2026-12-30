class_name People
extends Node3D
## Streams the persistent population. Everyone in the core has a position;
## only those near the player get a body.
var city: City
var player: Player
var inside := ""                 # Place the player is in, or "".
var interiors: Interiors
var who := {}                    # id -> {pos, place, path, goal, node, ...}
var focus := -1
var _t := 0.0

func sync(first := false) -> void:
	for s in Sim.npcs:
		var id := int(s.id)
		if not who.has(id): who[id] = {"id": id, "name": s.name, "female": s.female, "look": int(s.look), "job": s.job, "place": s.place, "doing": s.doing, "pos": _spot(s.place, id), "path": PackedVector3Array(), "i": 0, "node": null, "wait": randf() * 6}
		var w: Dictionary = who[id]
		w.doing = s.doing
		if w.place != s.place:
			if first: w.pos = _spot(s.place, id); w.path = PackedVector3Array(); w["moving"] = false
			else: _walk(w, w.pos, _spot(s.place, id))
			w.place = s.place
func _spot(place: String, id: int) -> Vector3:
	if place in ["park", "temple", "metro"] or place.begins_with("home_zone"):
		var p: Dictionary = city.data.places[place]
		var r := 26.0 if place == "park" else 14.0
		var q := Vector3(p.x, 0, p.z) + Vector3(cos(id * 2.4), 0, sin(id * 2.4)) * r * sqrt(fmod(id * 0.618, 1.0))
		if place == "park": return q
		return city.graph.get_closest_position_in_segment(q)
	return city.door(place)
func outdoors(w: Dictionary) -> bool:
	if w.path.size() > 0: return true
	if w.doing in ["sleeping", "at home"]: return false
	return w.place in ["park", "temple", "metro"] or w.place.begins_with("home_zone") or (w.doing == "waiting for you" and w.place == "park")
func _walk(w: Dictionary, a: Vector3, b: Vector3) -> void:
	var g := city.graph
	var p := g.get_point_path(g.get_closest_point(a), g.get_closest_point(b))
	var side := 1.0 if int(w.id) % 2 else -1.0
	var out := PackedVector3Array([a])
	for i in p.size():
		var d := (p[mini(i + 1, p.size() - 1)] - p[maxi(i - 1, 0)]).normalized()
		out.append(p[i] + d.cross(Vector3.UP) * side * (2.6 + fmod(w.id * 0.37, 1.2)))
	out.append(b)
	w.path = out; w.i = 0
func _process(dt: float) -> void:
	if city == null: return
	_t += dt
	var pp := player.global_position
	var shown := 0
	var cap: int = Settings.preset().npcs
	var near := []
	for w in who.values():
		var d: float = w.pos.distance_to(pp)
		if w.path.size() > 0 and w.id != focus:
			# Far from the player people move fast, as if by auto.
			var sp := (1.35 + fmod(w.id * 0.13, 0.3)) if d < 90 else 14.0
			var left := sp * dt
			while left > 0 and w.i < w.path.size():
				var to: Vector3 = w.path[w.i] - w.pos
				if to.length() <= left: w.pos = w.path[w.i]; left -= to.length(); w.i += 1
				else: w.pos += to.normalized() * left; w.dir = to; left = 0
			w.moving = true
			if w.i >= w.path.size(): w.path = PackedVector3Array(); w.moving = false
		elif w.id != focus and w.doing != "waiting for you" and outdoors(w):
			w.wait -= dt
			if w.wait < 0:
				w.wait = randf_range(8, 25)
				if w.place == "park" or randf() < 0.75:
					var q := _spot(w.place, w.id + randi() % 40)
					if w.place == "park": w.path = PackedVector3Array([w.pos, q]); w.i = 0
					elif q.distance_to(w.pos) > 3: _walk(w, w.pos, q)
		if inside == "" and outdoors(w) and d < 85: near.append([d, w])
		elif w.node and inside == "": _drop(w)
	if inside != "": return
	near.sort_custom(func(a, b): return a[0] < b[0])
	for n in near:
		var w: Dictionary = n[1]
		shown += 1
		if shown > cap: _drop(w); continue
		if w.node == null: _body(w, self)
		w.node.position = w.pos
		w.human.speed = 1.4 if w.get("moving", false) and w.id != focus else 0.0
		if w.get("moving", false) and w.has("dir") and w.id != focus: w.node.rotation.y = lerp_angle(w.node.rotation.y, atan2(-w.dir.x, -w.dir.z), 1 - exp(-dt * 7))
func _body(w: Dictionary, parent: Node3D) -> void:
	var b := AnimatableBody3D.new(); b.sync_to_physics = false
	var cs := CollisionShape3D.new(); var c := CapsuleShape3D.new(); c.radius = 0.25; c.height = 1.7; cs.shape = c; cs.position.y = 0.85; b.add_child(cs)
	var h := Human.new(); b.add_child(h); h.setup(Human.random_look(w.look, w.female))
	parent.add_child(b); b.position = w.pos; w.node = b; w.human = h
func _drop(w: Dictionary) -> void:
	if w.node: w.node.queue_free(); w.node = null; w.human = null
func enter(place: String) -> void:
	for w in who.values(): _drop(w)
	inside = place
	var spots: Array = interiors.rooms[place].stand
	var i := 0
	for w in who.values():
		if i >= spots.size(): break
		if w.place != place or w.path.size() > 0 or w.doing in ["sleeping", "at home"]: continue
		var keep: Vector3 = w.pos
		w.pos = spots[i][0]; _body(w, interiors); w.pos = keep
		w.node.rotation.y = spots[i][1]; w.human.sitting = spots[i][2]
		i += 1
	# Anyone waiting for the player must be in the room.
	for w in who.values():
		if w.place == place and w.doing == "waiting for you" and w.node == null and w.path.is_empty() and spots.size() > 0:
			for o in who.values(): if o.node and o.node.position == spots[0][0]: _drop(o)
			var keep: Vector3 = w.pos; w.pos = spots[0][0]; _body(w, interiors); w.pos = keep
func leave() -> void:
	for w in who.values(): _drop(w)
	inside = ""
func nearest(p: Vector3, r := 2.4) -> Dictionary:
	var best := {}; var bd := r
	for w in who.values():
		if w.node and w.node.global_position.distance_to(p) < bd: bd = w.node.global_position.distance_to(p); best = w
	return best
func face(w: Dictionary, p: Vector3) -> void:
	if w.node and not w.human.sitting: var d: Vector3 = p - w.node.global_position; w.node.global_rotation.y = atan2(-d.x, -d.z)
