class_name Human
extends Node3D
## Procedural person built from smooth shapes, with walk, run, idle, sit and
## talk poses. Original work: no third-party character assets.
const SKIN: Array[Color] = [Color(.45,.29,.2), Color(.56,.38,.26), Color(.66,.46,.32), Color(.76,.56,.41), Color(.85,.66,.5)]
const HAIR: Array[Color] = [Color(.03,.025,.02), Color(.08,.05,.03), Color(.16,.09,.05), Color(.55,.54,.52)]
const CLOTH: Array[Color] = [Color(.72,.16,.14), Color(.12,.3,.55), Color(.9,.62,.14), Color(.1,.42,.33), Color(.85,.84,.8), Color(.45,.16,.4), Color(.2,.22,.27), Color(.86,.45,.5), Color(.35,.5,.7), Color(.55,.42,.25)]
const OUTFITS := ["shirt", "kurta", "tshirt", "saree", "salwar"]
static var _mats := {}
static var _meshes := {}
var hips: Node3D; var chest: Node3D; var head: Node3D
var arm: Array[Node3D] = []; var fore: Array[Node3D] = []; var leg: Array[Node3D] = []; var shin: Array[Node3D] = []
var speed := 0.0
var sitting := false
var talking := false
var _t := randf() * 10.0
var _body: Node3D
var _step := 0.0
var steps_sound := false

static func random_look(seed: int, female: bool) -> Dictionary:
	var r := RandomNumberGenerator.new(); r.seed = seed
	return {"female": female, "skin": r.randi() % 5, "hair": r.randi() % 3 if r.randf() < 0.85 else 3, "style": r.randi() % 3, "beard": 0 if female else r.randi() % 3,
		"outfit": ["saree", "salwar", "tshirt", "kurta"][r.randi() % 4] if female else ["shirt", "kurta", "tshirt", "shirt"][r.randi() % 4], "top": r.randi() % 10, "bottom": [6, 4, 9, 6][r.randi() % 4], "height": r.randf_range(0.94, 1.05), "build": r.randf_range(0.9, 1.15)}

static func _m(c: Color, rough: float) -> StandardMaterial3D:
	var k := c.to_html() + str(rough)
	if not _mats.has(k):
		var m := City.mat(c, rough); m.rim_enabled = true; m.rim = 0.12; _mats[k] = m
	return _mats[k]

static func _lathe(k: String, prof: Array, sq := 1.0) -> Mesh:
	if _meshes.has(k): return _meshes[k]
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); st.set_smooth_group(0)
	if prof[-1].y < prof[0].y:
		prof = prof.duplicate()
		prof.reverse()   # Bottom to top keeps the faces outward.
	var n := 14
	for i in range(prof.size() - 1):
		for j in n:
			var q := []
			for v in [[i, j], [i, j + 1], [i + 1, j + 1], [i + 1, j]]:
				var a: float = v[1] % n * TAU / n; var p: Vector2 = prof[v[0]]
				q.append(Vector3(cos(a) * p.x, p.y, sin(a) * p.x * sq))
			for t in [[0, 1, 2], [0, 2, 3]]:
				if (q[t[1]] - q[t[0]]).cross(q[t[2]] - q[t[0]]).length() > 1e-9: for x in t: st.add_vertex(q[x])
	st.index(); st.generate_normals()
	_meshes[k] = st.commit()
	return _meshes[k]

static func _ball(k: String, r: Vector3) -> Mesh:
	if not _meshes.has(k):
		var s := SphereMesh.new(); s.radius = 1; s.height = 2; s.radial_segments = 18; s.rings = 10
		var a := s.get_mesh_arrays(); var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		for i in v.size(): v[i] *= r
		a[Mesh.ARRAY_VERTEX] = v
		var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); _meshes[k] = m
	return _meshes[k]

func _part(parent: Node3D, mesh: Mesh, m: Material, p := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); mi.mesh = mesh; mi.material_override = m; mi.position = p; parent.add_child(mi)
	if mesh is ArrayMesh and mesh.get_aabb().size.length() < .12:   # Small details: near only, no shadow.
		mi.visibility_range_end = 16; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi
func _joint(parent: Node3D, p: Vector3) -> Node3D:
	var n := Node3D.new(); n.position = p; parent.add_child(n); return n

func setup(look: Dictionary) -> void:
	if _body: _body.queue_free()
	arm.clear(); fore.clear(); leg.clear(); shin.clear()
	_body = Node3D.new(); add_child(_body)
	var f: bool = look.get("female", false)
	var skin := _m(SKIN[int(look.get("skin", 2)) % 5], 0.55)
	var hair := _m(HAIR[int(look.get("hair", 0)) % 4], 0.5)
	var outfit: String = look.get("outfit", "shirt")
	var top := _m(CLOTH[int(look.get("top", 1)) % 10], 0.9)
	var bottom := _m(CLOTH[int(look.get("bottom", 6)) % 10], 0.9)
	var shoe := _m(Color(.12, .09, .07), 0.5)
	hips = _joint(_body, Vector3(0, 0.94, 0))
	chest = _joint(hips, Vector3(0, 0.1, 0))
	var g := "f" if f else "m"
	var torso := [Vector2(.0, -.1), Vector2(.155, -.1), Vector2(.15, .05), Vector2(.165, .2), Vector2(.18, .34), Vector2(.15, .43), Vector2(.06, .485), Vector2(.0, .49)] if f else [Vector2(.0, -.1), Vector2(.155, -.1), Vector2(.16, .05), Vector2(.185, .22), Vector2(.205, .36), Vector2(.17, .45), Vector2(.065, .5), Vector2(.0, .505)]
	_part(chest, _lathe("torso" + g, torso, 0.66), top)
	_part(chest, _lathe("neck", [Vector2(.055, .44), Vector2(.05, .6)]), skin)
	head = _joint(chest, Vector3(0, .58, 0))
	_part(head, _ball("head", Vector3(.088, .122, .102)), skin, Vector3(0, .1, 0))
	_part(head, _ball("jaw", Vector3(.066, .06, .075)), skin, Vector3(0, .025, -.018))
	_part(head, _ball("nose", Vector3(.014, .025, .02)), skin, Vector3(0, .085, -.1))
	var white := _m(Color(.95, .94, .92), 0.3); var dark := _m(Color(.05, .03, .02), 0.2)
	for s in [-1, 1]:
		_part(head, _ball("eye", Vector3(.016, .011, .009)), white, Vector3(s * .034, .112, -.091))
		_part(head, _ball("iris", Vector3(.0075, .0085, .005)), dark, Vector3(s * .034, .112, -.0985))
		_part(head, _ball("brow", Vector3(.02, .004, .006)), hair, Vector3(s * .034, .137, -.092))
		_part(head, _ball("ear", Vector3(.012, .026, .016)), skin, Vector3(s * .09, .095, .005))
	_part(head, _ball("lips", Vector3(.022, .0065, .008)), _m(Color(.55, .25, .22), .5), Vector3(0, .042, -.09))
	_part(head, _ball("cap", Vector3(.097, .1, .105)), hair, Vector3(0, .145, .018))
	var st := int(look.get("style", 0))
	if f:
		if st == 0: _part(head, _ball("bun", Vector3(.05, .05, .045)), hair, Vector3(0, .12, .13))
		else: _part(head, _ball("long", Vector3(.085, .2 if st == 1 else .13, .045)), hair, Vector3(0, .0, .085))
		_part(head, _ball("bindi", Vector3(.005, .005, .003)), _m(Color(.7, .05, .08), .4), Vector3(0, .15, -.098))
	elif st == 1: _part(head, _ball("quiff", Vector3(.075, .035, .05)), hair, Vector3(0, .22, -.05))
	var beard := int(look.get("beard", 0))
	if beard > 0 and not f:
		_part(head, _ball("tash", Vector3(.028, .007, .008)), hair, Vector3(0, .055, -.094))
		if beard == 2: _part(head, _ball("beard", Vector3(.068, .05, .07)), hair, Vector3(0, .008, -.022))
	var sleeve := top if outfit != "tshirt" else skin
	for s in [-1, 1]:
		var a := _joint(chest, Vector3(s * (.158 if f else .183), .385, 0)); a.rotation.z = s * 0.1; arm.append(a)
		_part(a, _ball("shoulder" + g, Vector3(.05, .055, .052) if f else Vector3(.057, .062, .058)), top)
		_part(a, _lathe("upper", [Vector2(.05, .0), Vector2(.046, -.15), Vector2(.038, -.28)]), top if outfit != "saree" else skin)
		var fo := _joint(a, Vector3(0, -.27, 0)); fore.append(fo)
		_part(fo, _ball("elbow", Vector3(.039, .039, .039)), sleeve)
		_part(fo, _lathe("fore", [Vector2(.039, .0), Vector2(.036, -.1), Vector2(.027, -.23)]), sleeve if outfit != "saree" else skin)
		_part(fo, _ball("hand", Vector3(.026, .055, .036)), skin, Vector3(0, -.27, -.005))
	var long_skirt := outfit == "saree"
	for s in [-1, 1]:
		var l := _joint(hips, Vector3(s * .085, -.04, 0)); leg.append(l)
		_part(l, _lathe("thigh", [Vector2(.084, .06), Vector2(.082, -.1), Vector2(.06, -.42)]), bottom)
		var sh := _joint(l, Vector3(0, -.42, 0)); shin.append(sh)
		_part(sh, _ball("knee", Vector3(.06, .06, .06)), bottom)
		_part(sh, _lathe("shin", [Vector2(.06, .0), Vector2(.058, -.12), Vector2(.045, -.41)]), bottom)
		_part(sh, _ball("foot", Vector3(.043, .035, .12)), shoe, Vector3(0, -.445, -.05))
	match outfit:
		"kurta": _part(hips, _lathe("kurta", [Vector2(.158, .1), Vector2(.17, -.1), Vector2(.2, -.42), Vector2(.195, -.42)], .74), top)
		"salwar":
			_part(hips, _lathe("salwar", [Vector2(.15, .1), Vector2(.19, -.12), Vector2(.25, -.5), Vector2(.24, -.5)], .8), top)
			_part(chest, _lathe("dupatta", [Vector2(.12, .47), Vector2(.2, .4), Vector2(.21, .3), Vector2(.2, .29)], .75), bottom)
		"saree":
			_part(hips, _lathe("saree", [Vector2(.155, .08), Vector2(.18, -.1), Vector2(.2, -.45), Vector2(.25, -.87), Vector2(.24, -.87)], .8), top)
			var pallu := _part(chest, _ball("pallu", Vector3(.2, .3, .03)), top, Vector3(.03, .18, .14)); pallu.rotation.z = 0.35
		"shirt": _part(hips, _lathe("belt", [Vector2(.163, .06), Vector2(.165, .0), Vector2(.16, -.02)], .68), shoe)
	if long_skirt: for l in leg: l.scale = Vector3(.8, 1, .8)
	var h: float = look.get("height", 1.0); var bw: float = look.get("build", 1.0)
	_body.scale = Vector3(h * bw, h, h * bw)

func _process(dt: float) -> void:
	if hips == null or not is_visible_in_tree(): return
	_t += dt
	var k := 1.0 - exp(-dt * 12.0)
	var run := clampf((speed - 2.2) / 3.0, 0.0, 1.0)
	var amt := clampf(speed / 1.3, 0.0, 1.0)
	_step += dt * lerpf(5.6, 9.5, run) * (1.0 if speed > 0.1 else 0.0) * clampf(speed / 1.4, 0.7, 1.15)
	var s := sin(_step)
	if steps_sound and speed > 0.3 and signf(s) != signf(sin(_step - dt * 8.0)): Sfx.play("step", -20 + run * 5, randf_range(0.85, 1.15))
	if sitting:
		for i in 2:
			leg[i].rotation.x = lerpf(leg[i].rotation.x, 1.5, k); shin[i].rotation.x = lerpf(shin[i].rotation.x, -1.45, k); arm[i].rotation.x = lerpf(arm[i].rotation.x, 0.5, k); fore[i].rotation.x = lerpf(fore[i].rotation.x, 0.7, k)
		hips.position.y = lerpf(hips.position.y, 0.52, k)
		return
	for i in 2:
		var d := s if i == 0 else -s
		leg[i].rotation.x = lerpf(leg[i].rotation.x, d * lerpf(0.42, 0.85, run) * amt, k)
		shin[i].rotation.x = lerpf(shin[i].rotation.x, -maxf(0.0, cos(_step + (0.0 if i == 0 else PI)) ) * lerpf(0.75, 1.5, run) * amt - 0.03, k)
		var sway := -d * lerpf(0.36, 0.8, run) * amt
		if talking: sway = 0.35 + sin(_t * 2.6 + i * 1.7) * 0.22
		arm[i].rotation.x = lerpf(arm[i].rotation.x, sway, k)
		fore[i].rotation.x = lerpf(fore[i].rotation.x, (0.9 + sin(_t * 3.1 + i) * 0.25) if talking else lerpf(0.18, 1.4, run) * maxf(amt, 0.5), k)
	hips.position.y = lerpf(hips.position.y, 0.94 + absf(cos(_step)) * 0.028 * amt - 0.02 * amt, k)
	hips.rotation.y = s * 0.1 * amt
	chest.rotation = Vector3(-0.05 * amt - run * 0.12, -s * 0.16 * amt, 0)
	chest.scale.z = 1.0 + sin(_t * 1.7) * 0.012
	head.rotation = Vector3(sin(_t * 0.7) * 0.03 + (sin(_t * 4.0) * 0.05 if talking else 0.0), sin(_t * 0.43) * 0.13 * (1.0 - amt), 0)
