class_name Interiors
extends Node3D
## Original, fictional interiors. Each sits high above the city; doors move you.
const LIST := ["home", "cafe", "shop", "office", "bank", "library", "school", "hospital", "mycafe", "dhaba", "mart", "lab", "klib"]
const LIKE := {"dhaba": "cafe", "mart": "shop", "lab": "office", "klib": "library"}   # Same layout, other colours.
var rooms := {}                  # id -> {spawn, exit, points:[{pos,text,act}], stand:[[pos,yaw,sit]]}
var _wood := City.mat(Color(.42, .27, .16), .6)
var _white := City.mat(Color(.9, .89, .86))
var _steel := City.mat(Color(.6, .62, .65), .3, .7)
var _root: Node3D
func build() -> void: for i in LIST.size(): _room(LIST[i], Vector3(i * 60, 600, 0))
func _b(s: Vector3, p: Vector3, m: Material, solid := true) -> void:
	var x := City._box(s, m); x.position = p; _root.add_child(x)
	if solid: var sb := StaticBody3D.new(); var c := CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = s; c.shape = bs; sb.add_child(c); x.add_child(sb)
func _c(c: Color, r := .8) -> Material: return City.mat(c, r)
func _table(p: Vector3, s := Vector3(1.2, .06, .8), m: Material = null) -> void:
	_b(s, p + Vector3.UP * .75, m if m else _wood)
	for x in [-1, 1]: for z in [-1, 1]: _b(Vector3(.05, .74, .05), p + Vector3(x * (s.x / 2 - .06), .37, z * (s.z / 2 - .06)), _steel, false)
func _chair(p: Vector3, yaw: float, c := Color(.7, .25, .15)) -> void:
	var keep := _root; var n := Node3D.new(); n.position = p; n.rotation.y = yaw; _root.add_child(n); _root = n
	_b(Vector3(.44, .05, .44), Vector3(0, .45, 0), _c(c), false); _b(Vector3(.44, .5, .05), Vector3(0, .75, .21), _c(c), false)
	for x in [-1, 1]: for z in [-1, 1]: _b(Vector3(.04, .45, .04), Vector3(x * .19, .22, z * .19), _steel, false)
	_root = keep
func _screen(p: Vector3) -> void:
	_b(Vector3(.55, .34, .03), p + Vector3(0, .3, 0), _c(Color(.04, .04, .05)), false)
	var m := City.mat(Color(.1, .3, .5)); m.emission_enabled = true; m.emission = Color(.2, .5, .8); m.emission_energy_multiplier = .7
	_b(Vector3(.5, .29, .01), p + Vector3(0, .3, .02), m, false); _b(Vector3(.45, .02, .15), p + Vector3(0, .01, .25), _c(Color(.1, .1, .1)), false)
func _shelf(p: Vector3, w: float, books: bool, yaw := 0.0) -> void:
	var keep := _root; var n := Node3D.new(); n.position = p; n.rotation.y = yaw; _root.add_child(n); _root = n
	_b(Vector3(w, 2.1, .06), Vector3(0, 1.05, -.18), _wood)
	for y in 5:
		_b(Vector3(w, .04, .38), Vector3(0, .1 + y * .48, 0), _wood)
		if y == 4: continue
		var x := -w / 2 + .1
		while x < w / 2 - .1:
			var bw := randf_range(.03, .07) if books else randf_range(.1, .2); var bh := randf_range(.24, .36)
			_b(Vector3(bw, bh, .22), Vector3(x + bw / 2, .12 + y * .48 + bh / 2, 0), _c(Human.CLOTH.pick_random() * randf_range(.6, 1)), false); x += bw + (.004 if books else .03)
	_root = keep
func _room(id: String, o: Vector3) -> void:
	var plan: String = LIKE.get(id, id)
	seed(hash(id)); _root = Node3D.new(); _root.position = o; add_child(_root)
	var S: Vector3 = {"home": Vector3(6, 3, 5), "cafe": Vector3(11, 3.4, 9), "shop": Vector3(10, 3.3, 9), "office": Vector3(15, 3.2, 12), "bank": Vector3(11, 3.4, 9), "library": Vector3(14, 3.6, 11), "school": Vector3(12, 3.4, 10), "hospital": Vector3(15, 3.3, 11), "mycafe": Vector3(11, 3.4, 9)}[plan]
	var wall: Color = {"home": Color(.55, .7, .68), "cafe": Color(.85, .62, .36), "shop": Color(.85, .82, .7), "office": Color(.86, .87, .88), "bank": Color(.78, .83, .88), "library": Color(.82, .76, .62), "school": Color(.86, .82, .6), "hospital": Color(.8, .88, .86), "mycafe": Color(.35, .6, .58), "dhaba": Color(.8, .4, .28), "mart": Color(.7, .82, .72), "lab": Color(.75, .82, .9), "klib": Color(.88, .85, .78)}[id]
	var hx := S.x / 2; var hz := S.z / 2; var wm := _c(wall, .9)
	_b(Vector3(S.x, .2, S.z), Vector3(0, -.1, 0), _c(Color(.62, .56, .5) if plan in ["home", "cafe", "library"] else Color(.78, .77, .74), .35))
	_b(Vector3(S.x, .2, S.z), Vector3(0, S.y + .1, 0), _white)
	for x in [-1, 1]: _b(Vector3(.2, S.y, S.z), Vector3(x * (hx + .1), S.y / 2, 0), wm); _b(Vector3(.03, .12, S.z), Vector3(x * (hx - .01), .06, 0), _wood, false)
	for z in [-1, 1]: _b(Vector3(S.x + .4, S.y, .2), Vector3(0, S.y / 2, z * (hz + .1)), wm); _b(Vector3(S.x, .12, .03), Vector3(0, .06, z * (hz - .01)), _wood, false)
	_b(Vector3(1, 2.1, .06), Vector3(0, 1.05, hz - .02), _wood, false); _b(Vector3(.06, .06, .1), Vector3(.38, 1, hz - .08), _steel, false)
	for i in range(-1, 2, 2):
		var g := City.mat(Color(.7, .85, 1)); g.emission_enabled = true; g.emission = Color(.75, .85, 1); g.emission_energy_multiplier = .5
		_b(Vector3(1.4, 1.1, .04), Vector3(i * hx * .6, 1.7, hz - .03), g, false)
	for i in (1 if S.x < 8 else 2):
		var l := OmniLight3D.new(); l.position = Vector3(0 if S.x < 8 else (i * 2 - 1) * hx * .5, S.y - .5, 0); l.omni_range = S.x; l.light_energy = 1.3; l.light_color = Color(1, .9, .75) if plan in ["home", "cafe", "library"] else Color(.95, .97, 1); _root.add_child(l)
		_b(Vector3(1.2, .05, .1), l.position + Vector3.UP * .42, _glow(), false)
	var pts := []; var st := []
	var P := func(p: Vector3, t: String, a: String) -> void: pts.append({"pos": o + p, "text": t, "act": a})
	var N := func(p: Vector3, yaw: float, sit := false) -> void: st.append([o + p, yaw, sit])
	match plan:
		"home":
			_b(Vector3(1.3, .4, 2), Vector3(-2.2, .2, -1.4), _wood); _b(Vector3(1.25, .18, 1.95), Vector3(-2.2, .48, -1.4), _c(Color(.75, .3, .25))); _b(Vector3(.8, .12, .4), Vector3(-2.2, .62, -2.1), _white, false)
			_table(Vector3(.6, 0, -2)); _chair(Vector3(.6, 0, -1.35), 0); _shelf(Vector3(2.2, 0, -2.2), 1.2, true)
			_b(Vector3(.6, .9, 1.4), Vector3(2.65, .45, .2), _c(Color(.35, .35, .37))); _b(Vector3(.25, .34, .25), Vector3(2.6, 1.07, .4), _steel, false); _b(Vector3(.06, 2, .9), Vector3(-2.97, 1, 1), _c(Color(.3, .45, .55)), false)
			P.call(Vector3(-1.3, 0, -1.4), "Bed", "sleep"); P.call(Vector3(.6, 0, -1.1), "Study desk", "study"); P.call(Vector3(2, 0, .3), "Drink water", "water"); P.call(Vector3(-2.4, 0, 1), "Bathroom", "bathe")
		"cafe", "mycafe":
			_b(Vector3(5, 1.05, .7), Vector3(-1.5, .52, -2.6), _wood); _b(Vector3(5.1, .06, .8), Vector3(-1.5, 1.08, -2.6), _c(Color(.2, .15, .12), .3)); _shelf(Vector3(-2, 0, -4.2), 3, false)
			for i in 3: _b(Vector3(.3, .35, .3), Vector3(-3 + i * .6, 1.28, -2.6), _steel, false)
			for p in [Vector3(-3.5, 0, .3), Vector3(-1, 0, 1.4), Vector3(2.4, 0, -1), Vector3(3.8, 0, 1.6)]: _table(p, Vector3(.9, .05, .9)); _chair(p + Vector3(.75, 0, 0), PI / 2); _chair(p + Vector3(-.75, 0, 0), -PI / 2)
			if id != "mycafe": P.call(Vector3(-1.5, 0, -1.9), "Counter: food and drinks", "buy"); P.call(Vector3(3.6, 0, -3.4), "Kitchen: work", "work")
			else: P.call(Vector3(-1.5, 0, -1.9), "Counter: serve customers", "serve"); P.call(Vector3(3.6, 0, -3.4), "Office: manage the cafe", "biz")
			N.call(Vector3(-1.5, 0, -3.3), PI); N.call(Vector3(-2.75, 0, .3), PI / 2, true); N.call(Vector3(1.65, 0, -1), -PI / 2, true); N.call(Vector3(3.15, 0, -1), PI / 2, true); N.call(Vector3(-1.75, 0, 1.4), -PI / 2, true); N.call(Vector3(4, 0, -2.8), PI); N.call(Vector3(4.55, 0, 1.6), PI / 2, true)
		"shop":
			for x in [-3, 0, 3]: _shelf(Vector3(x, 0, -4.1), 2.7, false)
			_shelf(Vector3(-2, 0, -1), 3, false); _b(Vector3(2.4, 1, .7), Vector3(3, .5, 1), _wood); P.call(Vector3(3, 0, 1.8), "Counter: shop", "buy"); P.call(Vector3(-3.8, 0, -2.6), "Stock room: work", "work")
			N.call(Vector3(3, 0, .3), PI); N.call(Vector3(-1, 0, .6), .3); N.call(Vector3(1.2, 0, -2.6), .1); N.call(Vector3(-3.6, 0, 1), 2)
		"office":
			for r in 2: for c in 3: var p := Vector3(-5 + c * 2.4, 0, -4 + r * 2.8); _table(p, Vector3(1.6, .05, .8), _white); _screen(p + Vector3(0, .78, -.15)); _chair(p + Vector3(0, 0, .75), 0, Color(.15, .17, .2)); N.call(p + Vector3(0, 0, .72), 0, true)
			_b(Vector3(.1, S.y, 5), Vector3(2.8, S.y / 2, -3.5), _c(Color(.55, .7, .75), .15)); _table(Vector3(5, 0, -3.8), Vector3(2.2, .06, 1)); _chair(Vector3(5, 0, -4.7), PI, Color(.1, .1, .12)); _chair(Vector3(5, 0, -2.9), 0)
			_b(Vector3(2.6, 1.05, .7), Vector3(-3.5, .52, 3.2), _wood)
			if id == "office": P.call(Vector3(5, 0, -2.4), "Interview room", "interview")
			P.call(Vector3(-2.6, 0, 1), "Your desk: work", "work"); N.call(Vector3(-3.5, 0, 2.5), PI); N.call(Vector3(1.5, 0, 1), 1)
		"bank":
			_b(Vector3(8, 1.1, .7), Vector3(0, .55, -2.4), _wood); _b(Vector3(8, .9, .04), Vector3(0, 1.6, -2.4), _c(Color(.6, .75, .8), .1), false); _b(Vector3(.9, 1.7, .6), Vector3(4.6, .85, 1.5), _c(Color(.12, .25, .5), .4)); _screen(Vector3(4.6, 1.0, 1.85))
			P.call(Vector3(3.9, 0, 1.6), "ATM", "atm"); P.call(Vector3(-2, 0, -1.7), "Teller: work", "work")
			for i in 3: N.call(Vector3(-2.5 + i * 2.5, 0, -3.1), PI)
			for i in 3: _chair(Vector3(-4 + i * .7, 0, 2.6), 0); N.call(Vector3(-1 + i * 1.3, 0, -1), 0)
		"library":
			for i in 4: _shelf(Vector3(-5 + i * 3.3, 0, -5.1), 3, true)
			for x in [-4.5, 4.5]: _shelf(Vector3(x, 0, -2.2), 2.6, true)
			for x in [-2.6, 2.6]:
				_table(Vector3(x, 0, 1), Vector3(3, .06, 1.1))
				for i in 3: _chair(Vector3(x - 1 + i, 0, 1.8), 0); _chair(Vector3(x - 1 + i, 0, .2), PI); N.call(Vector3(x - 1 + i, 0, 1.78), 0, true)
			P.call(Vector3(0, 0, 1), "Reading table: study", "study")
		"school":
			_b(Vector3(5, 1.4, .06), Vector3(0, 1.7, -4.95), _c(Color(.08, .22, .15)), false); _table(Vector3(3.6, 0, -3.8))
			for r in 3: for c in 3: var p := Vector3(-3.4 + c * 3.2, 0, -1.4 + r * 1.7); _table(p, Vector3(1.8, .05, .5)); _chair(p + Vector3(0, 0, .55), 0, Color(.45, .3, .18)); N.call(p + Vector3(0, 0, .52), 0, true)
			st.push_front([o + Vector3(1, 0, -4), PI, false]); P.call(Vector3(-1.2, 0, -3.6), "Blackboard: work", "work")
		"hospital":
			_b(Vector3(4, 1.05, .8), Vector3(-3, .52, 2.4), _white); P.call(Vector3(5.8, 0, 1), "Nurses' station: work", "work"); _table(Vector3(6.4, 0, 2), Vector3(1.4, .06, .8), _white); _screen(Vector3(6.4, .78, 1.9))
			for i in 4: var x := -5.4 + i * 3.4; _b(Vector3(1, .55, 2), Vector3(x, .35, -4.2), _white); _b(Vector3(.95, .12, 1.4), Vector3(x, .68, -3.9), _c(Color(.45, .7, .75)), false); _b(Vector3(.03, 1.9, .03), Vector3(x + .75, .95, -5), _steel, false); N.call(Vector3(x + 1.1, 0, -3.4), 1.4)
			N.call(Vector3(-3, 0, 1.6), PI); N.call(Vector3(2, 0, 1), .5); N.call(Vector3(4.6, 0, 2), 2)
	P.call(Vector3(0, 0, hz - .6), "Go outside", "exit")
	rooms[id] = {"spawn": o + Vector3(0, .1, hz - 1.3), "points": pts, "stand": st}
	randomize()
var _g: StandardMaterial3D
func _glow() -> Material:
	if _g == null: _g = City.mat(Color.WHITE); _g.emission_enabled = true; _g.emission = Color(1, .97, .9); _g.emission_energy_multiplier = 2
	return _g
