class_name Brawl
extends Node3D
## Fists, falls, angry owners and the police on the street. What a blow costs,
## who fights back and how much the police care is decided by the C++ core.
const CRY := {"flee": ["Bachao! Bachao!", "Koi police ko bulao!", "Pagal ho gaya hai kya?!"], "fight": ["Ruk, abhi batata hoon!", "Himmat kaise hui teri?", "Aa ja, dekh lete hain!"], "owner": ["Chor! Chor! Meri gaadi!", "Pakdo use! Meri bike le gaya!", "Oye! Ruk ja!"], "police": ["Ruko! Police!", "Haath upar!", "Bhaagne ka koi fayda nahi!"], "down": ["Aah...", "Bas, bas karo!"]}
var m: Node3D
var foes: Array = []             # {kind, node, human, w, state, t, hit, path, i, tag, bike}
var _cool := 0.0; var _spawn := 0.0; var _seen := 0.0; var _hold := 0.0; var _n := 0; var _gone := {}; var _lamps := []
func say(node: Node3D, text: String) -> void:
	var old := node.get_node_or_null("Say"); if old: old.name = "Old"; old.queue_free()
	var l := Label3D.new(); l.name = "Say"; l.text = text; l.font = UI.font(); l.font_size = 40; l.pixel_size = .0045; l.outline_size = 10; l.billboard = BaseMaterial3D.BILLBOARD_ENABLED; l.position.y = 2.05; node.add_child(l)
	var t := l.create_tween(); t.tween_interval(2.4); t.tween_property(l, "modulate:a", 0.0, .4); t.tween_callback(l.queue_free)
func seen_by(p: Vector3, but := -1) -> int:   # Witnesses close enough to matter.
	var c := 0
	for w in m.people.who.values(): if w.node and w.id != but and w.node.global_position.distance_to(p) < 22: c += 1
	return c
func clear() -> void:
	for f in foes: _remove(f)
	foes.clear()
	for w in m.people.who.values(): w.erase("mood")
func _remove(f: Dictionary) -> void:
	if f.kind != "npc" and is_instance_valid(f.node): f.node.queue_free()
	if f.get("bike"): f.bike.queue_free(); f.bike = null
	if f.kind == "npc": f.w.erase("mood")
func _person(kind: String, look: Dictionary, p: Vector3) -> Dictionary:
	var b := AnimatableBody3D.new(); b.sync_to_physics = false; var cs := CollisionShape3D.new(); var c := CapsuleShape3D.new(); c.radius = .25; c.height = 1.7; cs.shape = c; cs.position.y = .85; b.add_child(cs)
	var h := Human.new(); b.add_child(h); h.setup(look); add_child(b); b.global_position = Vector3(p.x, .08, p.z); _n += 1
	var f := {"kind": kind, "node": b, "human": h, "w": {}, "state": "chase", "t": 0.0, "hit": 1.0, "path": PackedVector3Array(), "i": 0, "re": 0.0, "tag": str(_n), "bike": null, "low": 0.0}; foes.append(f); return f
# --- the player's blows ---
func strike(kind: String) -> void:
	if _cool > 0 or m.player.ride or m.player.resting or not m.player.active: return
	var h: Human = m.player.human; if h.prop == "phone": return
	_cool = .34 if kind == "punch" else .66; h.hold(""); var t := _near(2.5, -2.0)
	if t.node: var d: Vector3 = t.node.global_position - m.player.global_position; h.rotation.y = atan2(-d.x, -d.z)
	else: h.rotation.y = m.player.yaw
	h.strike(kind); Sfx.play("whoosh", -16, 1.25 if kind == "punch" else .9)
	await get_tree().create_timer(.12 if kind == "punch" else .25).timeout
	if m.inside != "" or m.busy: return
	t = _near(1.75 if kind == "punch" else 2.05, .2)
	if t.node: land(t, kind)
func _near(r: float, cone: float) -> Dictionary:   # The closest person in front: {node, w, f}
	var best := {"node": null, "w": {}, "f": {}}; var p: Vector3 = m.player.global_position; var fwd: Vector3 = -m.player.human.global_basis.z
	var look := func(n: Node3D, w: Dictionary, f: Dictionary) -> void:
		var d := n.global_position - p; d.y = 0
		if d.length() < r and d.normalized().dot(fwd) > cone and (best.node == null or d.length() < best.node.global_position.distance_to(p)): best.node = n; best.w = w; best.f = f
	if m.inside == "":
		for w in m.people.who.values(): if w.node and w.get("mood", "") != "down": look.call(w.node, w, {})
		for f in foes: if f.kind != "npc" and f.state != "down" and is_instance_valid(f.node) and f.bike == null: look.call(f.node, {}, f)
	return best
func land(t: Dictionary, kind: String) -> void:
	var npc: bool = not t.w.is_empty(); var who: String = "npc" if npc else t.f.kind; var p: Vector3 = t.node.global_position
	var r := Sim.cmd("hit", {"id": int(t.w.id) if npc else -1, "who": who, "tag": "" if npc else t.f.tag, "kind": kind, "seen": seen_by(p, int(t.w.id) if npc else -1)})
	if not r.ok: m.ui.toast(r.msg); return
	Sfx.play_at("punch", t.node, 2 if kind == "kick" else -2); m.player.shake = .5; get_tree().call_group("effects", "kick", p)
	var away: Vector3 = p - m.player.global_position; away.y = 0; away = away.normalized(); var h: Human = t.w.human if npc else t.f.human; h.hurt()
	var f: Dictionary = t.f
	if npc:
		t.w.pos = p + away * .22; f = {}
		for x in foes: if x.kind == "npc" and x.w == t.w: f = x
		if f.is_empty(): f = {"kind": "npc", "node": t.node, "human": h, "w": t.w, "state": "", "t": 0.0, "hit": .8, "path": PackedVector3Array(), "i": 0, "re": 0.0, "tag": "", "bike": null, "low": 0.0}; foes.append(f)
	else: t.node.global_position += away * .22
	t.node.global_rotation.y = atan2(away.x, away.z); h.sitting = false
	if r.does != f.state or r.does == "down": say(t.node, CRY[r.does if r.does != "fight" or npc else who].pick_random())
	if r.does == "down": Sfx.play_at("fall", t.node, 2); h.down = true
	_be(f, r.does)
	# Bystanders move away.
	for w in m.people.who.values():
		if w.node and w != t.w and w.get("mood", "") == "" and w.doing != "waiting for you" and w.node.global_position.distance_to(p) < 9 and randf() < .5: _flee(w)
func _be(f: Dictionary, state: String) -> void:
	f.state = state; f.t = 0.0
	if f.kind == "npc":
		f.w.mood = state
		if state == "flee": _flee(f.w)
func _corners(lo: float, hi: float) -> Array:   # Road corners this far from the player.
	var out := []; var p: Vector3 = m.player.global_position
	for e in m.city.road_edges: var q: Vector3 = m.city.graph.get_point_position(e[0]); var d := q.distance_to(p); if d > lo and d < hi: out.append(q)
	return out
func _flee(w: Dictionary) -> void:
	if w.human == null: return
	w.mood = "flee"; w.human.sitting = false; w.human.hold(""); var to := _corners(60, 160); if to.size() > 0: m.people._walk(w, w.pos, to.pick_random())
	_gone[w.id] = 14.0
# --- taking a two-wheeler ---
func steal(s: Dictionary) -> void:
	var n: Node3D = s.n; var p := n.global_position; var yaw := n.global_rotation.y; var paint: int = n.get_meta("paint"); var look: Dictionary = n.get_meta("rider").look if s.rider else {}
	var r := Sim.cmd("vehicle_steal", {"kind": s.kind, "paint": paint, "rider": s.rider, "seen": seen_by(p), "x": p.x, "z": p.z, "yaw": yaw}); if not r.ok: m.ui.toast(r.msg); return
	m.traffic.take(s); m.sync_cars(); m.ui.say_result(r); var v: Vehicle = m.cars[int(r.vehicle)]
	if s.rider:
		m.player.human.strike("punch"); Sfx.play("punch", -6)
		var f := _person("owner", look, p + v.global_basis.x * -1.3); f.human.down = true; f.state = "down"; f.t = 3.6; say(f.node, CRY.owner.pick_random())
	m.player.board(v); m.sync_cars()
# --- everyone who is after the player ---
func _process(dt: float) -> void:
	_cool -= dt
	if not Sim.running or m.busy: return
	for id in _gone.keys():
		_gone[id] -= dt
		if _gone[id] <= 0: _gone.erase(id); if m.people.who.has(id) and m.people.who[id].get("mood", "") == "flee": m.people.who[id].erase("mood")
	var stars := int(Sim.snap.get("stars", 0)); _police(dt, stars)
	for f in foes.duplicate():
		if not is_instance_valid(f.node) or (f.kind == "npc" and f.w.node != f.node): foes.erase(f); _remove(f); continue
		_foe(f, dt, stars)
func _foe(f: Dictionary, dt: float, stars: int) -> void:
	var p: Vector3 = m.player.global_position; var n: Node3D = f.node; var h: Human = f.human; var to := p - n.global_position; to.y = 0; var d := to.length(); f.t += dt; f.hit -= dt
	if f.state == "down":
		h.down = f.t < 5.0; h.speed = 0
		if f.t > 6.0: _be(f, "flee" if f.kind == "npc" else "chase")
		return
	if f.kind == "npc" and f.state == "flee":
		if f.t > 14 or f.w.path.is_empty(): _remove(f); foes.erase(f)
		return
	var stop := false
	match f.kind:
		"npc": stop = f.t > 30 or d > 24
		"owner": stop = f.t > 40 or d > 60
		"police": stop = stars == 0
	if m.inside != "" and f.kind != "police": stop = true
	if stop:
		if f.kind == "npc": _remove(f); foes.erase(f); return
		if f.t < 900: f.t = 1000; h.hold("")   # Lose interest and walk off.
		_go(f, n.global_position + (n.global_position - p).normalized() * 30, 1.5, dt, h)
		if d > 45 or f.t > 1012: _remove(f); foes.erase(f)
		return
	if m.inside != "": h.speed = 0; return   # Waiting outside.
	if f.kind == "police" and _ride(f, d, dt): return
	var near := 1.15 if f.kind != "police" else .95
	if d > near and not (h.acting() and d < 1.6): _go(f, p, 3.4 if f.kind == "npc" else (4.3 if f.kind == "owner" else 5.0), dt, h)
	else: h.speed = 0; n.global_rotation.y = lerp_angle(n.global_rotation.y, atan2(-to.x, -to.z), 1 - exp(-dt * 10))
	if f.kind == "npc": f.w.pos = n.global_position
	if f.kind == "police":
		if d < 1.5 and (m.player.ride == null or absf(m.player.ride.speed) < 1.5): _hold += dt; if _hold > .9: _hold = 0; m.arrested()
		return
	if d < 1.7 and f.hit <= 0 and m.player.ride and absf(m.player.ride.speed) < 2: f.hit = 1.2; h.strike("punch"); m.get_out(); say(n, CRY.owner[2]); return
	if d < 1.6 and f.hit <= 0 and m.player.ride == null: _blow(f, h, n)
func _blow(f: Dictionary, h: Human, n: Node3D) -> void:
	var kind := "kick" if randf() < .25 else "punch"; f.hit = randf_range(1.0, 1.9); h.strike(kind); await get_tree().create_timer(.16 if kind == "punch" else .28).timeout
	if m.busy or m.inside != "" or not is_instance_valid(n) or f.state == "down" or m.player.ride or n.global_position.distance_to(m.player.global_position) > 1.95: return
	var b: bool = m.player.human.blocking; var r := Sim.cmd("hurt", {"kind": kind, "blocked": b}); Sfx.play_at("punch", m.player, -8 if b else 0); m.player.shake = .25 if b else .9
	if not b: m.player.human.hurt(); m.ui.flash()
	if r.get("down", false): m.knocked_out(r.msg)
func _go(f: Dictionary, goal: Vector3, speed: float, dt: float, h: Human) -> void:   # Straight there when close, by road when not.
	var n: Node3D = f.node; var to := goal - n.global_position; to.y = 0; f.re -= dt
	if to.length() > 14:
		if f.re < 0: f.re = 1.2; f.path = m.nav.way(n.global_position, goal)[0]; f.i = 1
		while f.i < f.path.size() - 1 and Vector2(f.path[f.i].x - n.global_position.x, f.path[f.i].z - n.global_position.z).length() < 1.2: f.i += 1
		if f.i < f.path.size(): to = f.path[f.i] - n.global_position; to.y = 0
	if to.length() < .05: h.speed = 0; return
	n.global_position += to.normalized() * minf(speed * dt, to.length()); h.speed = speed; n.global_rotation.y = lerp_angle(n.global_rotation.y, atan2(-to.x, -to.z), 1 - exp(-dt * 9))
# --- police ---
func officers() -> Array: return foes.filter(func(f): return f.kind == "police")
func _police(dt: float, stars: int) -> void:
	_spawn -= dt; _seen -= dt; var all := officers(); var close := INF
	for f in all: close = minf(close, f.node.global_position.distance_to(m.player.global_position))
	if close > 2.0: _hold = 0.0
	if stars == 0: return
	if close < 42 and _seen < 0 and m.inside == "": _seen = 3.0; Sim.cmd("spotted")
	if all.size() >= stars or _spawn > 0 or m.inside != "": return
	_spawn = 5.0; var from := _corners(55, 140)
	if from.size() > 0:
		var q: Vector3 = from.pick_random()
		var f := _person("police", {"female": randf() < .3, "skin": randi() % 4, "beard": 1, "outfit": "shirt", "top": 9, "bottom": 9, "build": 1.1, "height": 1.04}, q); f.human.police_cap(); _mount(f, true)
func _mount(f: Dictionary, on: bool) -> void:
	if on and f.bike == null:
		var b: Node3D = m.traffic.body("police", false, 0, false); f.node.add_child(b); f.bike = b; f.human.hold(""); f.human.sitting = true; f.human.riding = true; f.human.position = Vector3(0, .28, .25); f.human.speed = 0
		for s in [-1, 1]: var x := MeshInstance3D.new(); var bm := SphereMesh.new(); bm.radius = .06; bm.height = .12; x.mesh = bm; x.position = Vector3(s * .12, 1.12, -.5); x.material_override = Guide.glow(Color.RED if s < 0 else Color.BLUE); b.add_child(x); x.set_meta("s", s)
		var l := OmniLight3D.new(); l.position = Vector3(0, 1.4, -.5); l.omni_range = 9; l.light_energy = .9; b.add_child(l); b.set_meta("lamp", l)
		var snd := AudioStreamPlayer3D.new(); var w: AudioStreamWAV = load("res://audio/siren.wav").duplicate(); w.loop_mode = AudioStreamWAV.LOOP_FORWARD; w.loop_end = int(w.get_length() * w.mix_rate); snd.stream = w; snd.volume_db = -6; snd.max_distance = 140; b.add_child(snd); snd.play()
	elif not on and f.bike:
		# The motorcycle is left standing where the officer got off.
		var b: Node3D = f.bike; f.bike = null; var at := b.global_transform; f.node.remove_child(b); add_child(b); b.global_transform = at
		for c in b.get_children(): if c is AudioStreamPlayer3D: c.stop()
		get_tree().create_timer(25.0).timeout.connect(func(): if is_instance_valid(b): b.queue_free())
		f.human.sitting = false; f.human.riding = false; f.human.position = Vector3.ZERO; f.human.hold("lathi"); f.node.global_position += f.node.global_basis.x * .8; say(f.node, CRY.police.pick_random())
func _ride(f: Dictionary, d: float, dt: float) -> bool:   # True while on the motorcycle.
	if f.bike == null:
		if d > 34: _mount(f, true)
		return f.bike != null
	var blink := fmod(f.t, .5) < .25; f.bike.get_meta("lamp").light_color = Color.RED if blink else Color(.2, .3, 1)
	for c in f.bike.get_children(): if c.has_meta("s"): c.visible = (c.get_meta("s") < 0) == blink
	var fast := 0.0 if m.player.ride == null else absf(m.player.ride.speed)
	if d < 8 and fast < 3: _mount(f, false); return false
	if d > 6: _go(f, m.player.global_position, minf(13.5, maxf(8.5, fast + 1.0)), dt, f.human)
	f.human.speed = 0; return true
