class_name Human
extends Node3D
## Procedural person: a sculpted head with eyes that blink and look around, hands
## with fingers, folded cloth, and walk, run, idle, sit and talk poses. Original work: no third-party character assets.
const SKIN: Array[Color] = [Color(.45,.29,.2), Color(.56,.38,.26), Color(.66,.46,.32), Color(.76,.56,.41), Color(.85,.66,.5)]
const HAIR: Array[Color] = [Color(.03,.025,.02), Color(.08,.05,.03), Color(.16,.09,.05), Color(.55,.54,.52)]
const CLOTH: Array[Color] = [Color(.5,.14,.13), Color(.15,.26,.42), Color(.7,.48,.16), Color(.14,.32,.26), Color(.7,.69,.65), Color(.34,.16,.31), Color(.17,.185,.22), Color(.66,.37,.4), Color(.33,.43,.56), Color(.46,.37,.25)]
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
var foot: Array[Node3D] = []; var _eyes: Array[Node3D] = []; var _lids: Array[Node3D] = []; var _blink := randf() * 4.0; var _gaze := Vector2.ZERO; var _look_t := 0.0; var _lean := 0.0; var _was := 1.0
static var _skulls := {}
var look := {}                   # What setup() was given.
var riding := false              # Sitting astride, hands on the bars.
var phone := false; var greeting := false; var pouring := false; var blocking := false; var down := false
var prop := ""                   # What the right hand holds: "kulhad", "phone" or "lathi".
var _hands: Array[MeshInstance3D] = []   # Open and closed, left then right.
var _prop: Node3D; var _act := ""; var _act_t := 0.0; var _side := 1; var _guard := 0.0; var _fall := 0.0; var _hold_w := 0.0

static func random_look(seed: int, female: bool) -> Dictionary:
	var r := RandomNumberGenerator.new(); r.seed = seed
	return {"female": female, "skin": r.randi() % 5, "hair": r.randi() % 3 if r.randf() < 0.85 else 3, "style": r.randi() % 3, "beard": 0 if female else r.randi() % 3,
		"outfit": ["saree", "salwar", "tshirt", "kurta"][r.randi() % 4] if female else ["shirt", "kurta", "tshirt", "shirt"][r.randi() % 4], "top": r.randi() % 10, "bottom": [6, 4, 9, 6][r.randi() % 4], "height": r.randf_range(0.94, 1.05), "build": r.randf_range(0.9, 1.15)}

static func _m(c: Color, rough: float, tex := "", bump := 1.0) -> StandardMaterial3D:
	var k := c.to_html() + str(rough) + tex
	if not _mats.has(k):
		var m := City.mat(c, rough); m.rim_enabled = true; m.rim = 0.12; m.vertex_color_use_as_albedo = true; _mats[k] = m
		if tex != "":   # One image: normal in red and green, roughness in blue, occlusion in alpha.
			var t: Texture2D = load("res://textures/%s.png" % tex)
			m.normal_enabled = true; m.normal_texture = t; m.normal_scale = bump; m.roughness_texture = t; m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE; m.roughness = 1.0
			m.ao_enabled = true; m.ao_texture = t; m.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_ALPHA; m.ao_light_affect = .4
			# The same features everywhere, so that all people need only one shader.
			m.backlight_enabled = true; m.backlight = Color.BLACK
		if tex == "skin": m.rim = .22; m.backlight = Color(.16, .05, .03)   # Light passes through thin skin.
		if tex == "hair": m.rim = .3
	return _mats[k]

# Turns a profile of (radius, height) points into a closed, smooth shape. fold makes cloth hang in soft pleats.
static func _lathe(k: String, prof: Array, sq := 1.0, fold := 0.0) -> Mesh:
	if _meshes.has(k): return _meshes[k]
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); st.set_smooth_group(0)
	prof = prof.duplicate()
	if prof[-1].y < prof[0].y: prof.reverse()   # Bottom to top keeps the faces outward.
	var fine := []
	for i in range(prof.size() - 1):
		var a: Vector2 = prof[i]; var b: Vector2 = prof[i + 1]; var cut := clampi(ceili(absf(b.y - a.y) / .035), 1, 6)
		var pa: Vector2 = prof[maxi(i - 1, 0)]; var pb: Vector2 = prof[mini(i + 2, prof.size() - 1)]
		if pa.distance_to(a) < .012: pa = a
		if pb.distance_to(b) < .012: pb = b
		for c in cut: var t := float(c) / cut; fine.append(Vector2(maxf(0, a.cubic_interpolate(b, pa, pb, t).x), lerpf(a.y, b.y, t)))
	fine.append(prof[-1])
	var n := 24; var top: float = prof[-1].y; var long := maxf(.05, top - prof[0].y)
	for i in range(fine.size() - 1):
		for j in n:
			var q := []; var uv := []
			for v in [[i, j], [i, j + 1], [i + 1, j + 1], [i + 1, j]]:
				var a: float = v[1] % n * TAU / n; var p: Vector2 = fine[v[0]]; var d := (top - p.y) / long
				var x := p.x * (1.0 + fold * d * (sin(a * 7.0 + p.y * 9.0) * .6 + sin(a * 4.0 - p.y * 23.0) * .5))
				q.append(Vector3(cos(a) * x, p.y, sin(a) * x * sq)); uv.append(Vector2(v[1] * 3.0 / n, -p.y * 4.0))
			for t in [[0, 1, 2], [0, 2, 3]]:
				if (q[t[1]] - q[t[0]]).cross(q[t[2]] - q[t[0]]).length() > 1e-9: for x in t: st.set_uv(uv[x]); st.add_vertex(q[x])
	st.index(); st.generate_normals(); st.generate_tangents()
	_meshes[k] = st.commit()
	return _meshes[k]

static func _ball(k: String, r: Vector3) -> Mesh:
	if not _meshes.has(k):
		var s := SphereMesh.new(); s.radius = 1; s.height = 2; s.radial_segments = 18; s.rings = 10
		var a := s.get_mesh_arrays(); var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var nr: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		for i in v.size(): v[i] *= r; nr[i] = (nr[i] / r).normalized()
		a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_NORMAL] = nr
		var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); _meshes[k] = m
	return _meshes[k]

static func _g(x: float, y: float) -> float: return exp(-x * x - y * y)
# The shape of the head: an egg, pushed and pulled into brow, sockets, nose, cheeks, lips and jaw. The face looks along -Z.
static func _face(d: Vector3, f: bool) -> Vector3:
	var p := Vector3(d.x * .079, .1 + d.y * .122, d.z * .1); var y := p.y; var ax := absf(p.x)
	var low := smoothstep(.09, -.02, y); p.x *= 1.0 - (.34 if f else .24) * low
	if d.z > 0: p.z *= 1.06 - .42 * smoothstep(.07, -.01, y)       # Round at the back, narrowing to the neck.
	var front := smoothstep(.1, -.45, d.z)
	if front <= 0: return p
	ax = absf(p.x); var z := 0.0
	z += .013 * _g((ax - .032) / .017, (y - .112) / .013)            # Eye sockets.
	z -= (.002 if f else .005) * _g(ax / .05, (y - .136) / .011)     # Brow.
	z -= .0055 * _g((ax - .044) / .02, (y - .076) / .022)            # Cheekbones.
	z += .004 * _g((ax - .05) / .014, (y - .035) / .02)              # Hollow of the cheek.
	var nz := .88 if f else 1.0
	z -= .011 * nz * _g(ax / .0085, (y - .1) / .024) + .02 * nz * _g(ax / .0105, (y - .077) / .013) + .009 * _g((ax - .0115) / .0065, (y - .071) / .0075)   # Nose.
	z += .005 * _g((ax - .006) / .004, (y - .0635) / .004)           # Nostrils.
	var full := 1.25 if f else 1.0; y -= ax * .09   # The corners of the mouth turn up a little.
	z -= .0065 * full * _g(ax / .02, (y - .0475) / .006) + .0075 * full * _g(ax / .0165, (y - .0345) / .007); z += .0055 * _g(ax / .023, (y - .041) / .0026)   # Lips.
	y = p.y; z += .003 * _g(ax / .02, (y - .022) / .006); z -= .009 * _g(ax / (.018 if f else .025), (y - .005) / .016)   # Chin.
	p.z += z * front
	return p
# A grid over the head, finest at the face. Kept so hair and beard can grow out of it.
static func _skull(f: bool, near: bool) -> Dictionary:
	var k := [f, near]
	if _skulls.has(k): return _skulls[k]
	var nu := 72 if near else 26; var nv := 54 if near else 20; var pos := PackedVector3Array(); var uv := PackedVector2Array()
	for i in nv + 1:
		var t := float(i) / nv; var th := t / .16 * 1.15 if t < .16 else (1.15 + (t - .16) / .7 * 1.2 if t < .86 else 2.35 + (t - .86) / .14 * (PI - 2.35))
		for j in nu + 1:
			var a := float(j) / nu * 2.0 - 1.0; var ph := signf(a) * pow(absf(a), 1.45) * PI
			pos.append(_face(Vector3(sin(th) * sin(ph), cos(th), -sin(th) * cos(ph)), f)); uv.append(Vector2(ph / PI * 4.0, th * 1.2))
	var ix := PackedInt32Array()
	for i in nv:
		for j in nu: var a := i * (nu + 1) + j; ix.append_array([a, a + nu + 2, a + 1, a, a + nu + 1, a + nu + 2])
	var nr := PackedVector3Array(); nr.resize(pos.size())
	for i in range(0, ix.size(), 3):
		var n := (pos[ix[i + 2]] - pos[ix[i]]).cross(pos[ix[i + 1]] - pos[ix[i]])
		for q in 3: nr[ix[i + q]] += n
	for i in nv + 1: var a := i * (nu + 1); var n := nr[a] + nr[a + nu]; nr[a] = n; nr[a + nu] = n   # Join at the back.
	for i in nr.size(): nr[i] = nr[i].normalized() if nr[i].length() > 0 else Vector3.UP * signf(pos[i].y)
	_skulls[k] = {"pos": pos, "nor": nr, "uv": uv, "ix": ix}
	return _skulls[k]
# How thick something grows at a point of the head: "skin", "beard", "tash" or a hairstyle.
static func _grow(what: String, p: Vector3) -> float:
	var ax := absf(p.x)
	if what == "beard":
		var top := .036 + .07 * smoothstep(.046, .068, ax); var lips := exp(-pow((ax / .023) ** 2 + ((p.y - .041) / .012) ** 2, 2))
		return smoothstep(top + .01, top - .012, p.y) * smoothstep(.03, .005, p.z) * smoothstep(-.024, -.01, p.y + .02) * (1.0 - lips)
	if what == "tash": return exp(-pow(ax / .029, 4) - ((p.y - .0565 + ax * .12) / .006) ** 2) * float(p.z < -.05)
	var ph := atan2(ax, -p.z)       # 0 at the front, PI at the back.
	var line := lerpf(.176, .158, smoothstep(.0, .75, ph)); line = lerpf(line, .1, smoothstep(.85, 1.2, ph)); line = lerpf(line, .042, smoothstep(1.55, 1.95, ph))
	return smoothstep(line - .003, line + .014, p.y)
static func _shell(what: String, f: bool, near: bool, style := 0) -> Mesh:
	var k := "%s%s%s%d" % [what, f, near, style]
	if _meshes.has(k): return _meshes[k]
	var s := _skull(f, near); var pos: PackedVector3Array = s.pos.duplicate(); var col := PackedColorArray(); col.resize(pos.size()); var w := PackedFloat32Array(); w.resize(pos.size())
	for i in pos.size():
		var p := pos[i]; var ax := absf(p.x); var c := Color.WHITE
		if what == "skin":
			w[i] = 1.0; var fr := float(p.z < -.03)
			var lip := (_g(ax / .021, (p.y - ax * .09 - .0475) / .0062) + _g(ax / .018, (p.y - ax * .09 - .0345) / .0075)) * fr; c = c.lerp(Color(.8, .5, .48) if f else Color(.84, .64, .6), clampf(lip * 1.5 - .5, 0, 1) * (.8 if f else .5))
			c = c.lerp(Color(.35, .18, .15), _g(ax / .022, (p.y - ax * .09 - .041) / .0018) * fr * .8)
			c = c.lerp(Color(.74, .62, .6), _g((ax - .032) / .02, (p.y - .108) / .014) * fr * .6)
			c = c.lerp(Color(1, .88, .85), _g((ax - .045) / .022, (p.y - .07) / .022) * fr * .5 + _g(ax / .014, (p.y - .076) / .012) * fr * .5)
			if not f: c = c.lerp(Color(.72, .7, .7), _grow("beard", p) * .4)   # Shaved, but it shows.
			c = c.lerp(Color(.62, .52, .5), smoothstep(.012, -.02, p.y) * .7)
		else:
			w[i] = _grow(what, p); var t := w[i]; var o := .0055
			if what == "beard": o = lerpf(.0065, .004, smoothstep(.03, .09, p.y))
			elif what == "tash": o = .0042
			elif f: o = .0095 + .004 * smoothstep(.15, .21, p.y) - .008 * exp(-(p.x / .0035) ** 2) * float(p.y > .15 and p.z < .06)   # Parted in the middle.
			else:
				o = [.0085, .012, .0145][style] + [.004, .009, .006][style] * smoothstep(.17, .215, p.y)
				if style == 1: o += .017 * smoothstep(.0, -.075, p.z) * smoothstep(.165, .19, p.y)   # Swept up at the front.
				if style == 2: o -= .009 * exp(-((p.x - .035) / .004) ** 2) * float(p.y > .16 and p.z < .04)   # Side parting.
				o *= lerpf(.45, 1.0, smoothstep(.06, .15, p.y))                                        # Short at the sides.
			pos[i] = p + s.nor[i] * lerpf(-.004, o + sin(p.x * 900.0 + p.y * 160.0) * .0006, t); c = Color.WHITE * lerpf(.75, 1.0, t); c.a = 1
		col[i] = c
	var ix := PackedInt32Array(); var from: PackedInt32Array = s.ix
	for i in range(0, from.size(), 3):
		if w[from[i]] + w[from[i + 1]] + w[from[i + 2]] > .02: ix.append_array([from[i], from[i + 1], from[i + 2]])
	var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = pos; a[Mesh.ARRAY_NORMAL] = s.nor; a[Mesh.ARRAY_COLOR] = col; a[Mesh.ARRAY_TEX_UV] = s.uv; a[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	var st := SurfaceTool.new(); st.create_from(m, 0)
	if what != "skin": st.generate_normals()
	st.generate_tangents(); _meshes[k] = st.commit(); return _meshes[k]
# Part of a small sphere: an eyeball painted ring by ring, or an eyelid. The pole points along axis.
static func _cap(k: String, r: float, rings: Array, axis: Vector3) -> Mesh:   # rings: [angle, colour]
	if _meshes.has(k): return _meshes[k]
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var u := axis.cross(Vector3.RIGHT).normalized(); var v := axis.cross(u); var n := 18
	for i in range(rings.size() - 1):
		for j in n:
			for q in [[i, j], [i, j + 1], [i + 1, j + 1], [i, j], [i + 1, j + 1], [i + 1, j]]:
				var a: float = rings[q[0]][0]; var b: float = q[1] % n * TAU / n; var d := (axis * cos(a) + (u * cos(b) + v * sin(b)) * sin(a)).normalized()
				st.set_color(rings[q[0]][1]); st.set_normal(d); st.add_vertex(d * r)
	_meshes[k] = st.commit(); return _meshes[k]
# Several simple meshes welded into one.
static func _weld(k: String, bits: Array) -> Mesh:
	if not _meshes.has(k):
		var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for b in bits: st.append_from(b[0], 0, b[1])
		_meshes[k] = st.commit()
	return _meshes[k]
static func _finger(a: Vector3, b: Vector3, r: float) -> Array:
	var c := CapsuleMesh.new(); c.radius = r; c.height = a.distance_to(b) + r * 2; c.radial_segments = 8; c.rings = 3
	var y := (a - b).normalized(); var x := y.cross(Vector3.BACK).normalized(); return [c, Transform3D(Basis(x, y, x.cross(y)), (a + b) / 2)]
static func _fist(side: int, f: bool) -> Mesh:
	var bits := [[_ball("palm", Vector3(.0155, .043, .036)), Transform3D(Basis(), Vector3(0, -.043, 0))]]; var i := -side * 1.0; var r := .0078 if f else .0092
	for n in 4:   # Each finger folds in at the knuckle and back towards the wrist.
		var z := -.0255 + n * .0168; var a := Vector3(-i * .002, -.076, z); var b := Vector3(i * .026, -.083, z); var c := Vector3(i * .03, -.054, z); bits.append(_finger(a, b, r)); bits.append(_finger(b, c, r)); bits.append(_finger(c, Vector3(i * .015, -.05, z), r * .9))
	var t := Vector3(i * .006, -.03, -.032); bits.append(_finger(t, Vector3(i * .032, -.05, -.038), r * 1.1)); bits.append(_finger(Vector3(i * .032, -.05, -.038), Vector3(i * .043, -.06, -.008), r))
	return _weld("fist%d%s" % [side, f], bits)
static func _hand(side: int, f: bool) -> Mesh:
	var bits := [[_ball("palm", Vector3(.0155, .043, .036)), Transform3D(Basis(), Vector3(0, -.043, 0))]]; var i := 0; var in_ := -side * 1.0; var r := .0068 if f else .0078
	for l in [.036, .042, .04, .031]:   # Index to little finger, gently curled.
		var z := -.0255 + i * .0168; var a := Vector3(0, -.072 + absf(i - 1.3) * .003, z); var b := a + Vector3(in_ * .005, -l, 0); var c := b + Vector3(in_ * (.014 + i * .002), -l * .72, 0)
		bits.append(_finger(a, b, r)); bits.append(_finger(b, c, r * .88)); i += 1
	var t := Vector3(in_ * .006, -.03, -.03); bits.append(_finger(t, t + Vector3(in_ * .012, -.028, -.016), r * 1.15)); bits.append(_finger(t + Vector3(in_ * .012, -.028, -.016), t + Vector3(in_ * .017, -.055, -.014), r))
	return _weld("hand%d%s" % [side, f], bits)
static func _shoe(open: bool) -> Mesh:
	var sole := BoxMesh.new(); sole.size = Vector3(.05, .018, .17)
	var bits := [[_ball("sole", Vector3(.046, .016, .132)), Transform3D(Basis(), Vector3(0, -.064, -.052))], [_ball("heel", Vector3(.036, .02, .038)), Transform3D(Basis(), Vector3(0, -.058, .035))]]
	if not open: bits.append_array([[_ball("upper_", Vector3(.041, .036, .112)), Transform3D(Basis(), Vector3(0, -.045, -.058))], [_ball("collar_", Vector3(.043, .05, .06)), Transform3D(Basis(), Vector3(0, -.025, .005))]])
	else: bits.append([_ball("strap", Vector3(.043, .018, .016)), Transform3D(Basis(Vector3.RIGHT, .3), Vector3(0, -.036, -.09))])
	return _weld("shoe%s" % open, bits)

func _part(parent: Node3D, mesh: Mesh, m: Material, p := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); mi.mesh = mesh; mi.material_override = m; mi.position = p; parent.add_child(mi)
	if mesh is ArrayMesh and mesh.get_aabb().size.length() < .12:   # Small details: near only, no shadow.
		mi.visibility_range_end = 14; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi
func _joint(parent: Node3D, p: Vector3) -> Node3D:
	var n := Node3D.new(); n.position = p; parent.add_child(n); return n

func setup(new_look: Dictionary) -> void:
	look = new_look; prop = ""; _prop = null
	if _body: _body.queue_free()
	for a in [arm, fore, leg, shin, foot, _eyes, _lids, _hands]: a.clear()
	_body = Node3D.new(); add_child(_body)
	var f: bool = look.get("female", false)
	var tone := SKIN[int(look.get("skin", 2)) % 5]; var skin := _m(tone, 0.55, "skin", .5)
	var hair := _m(HAIR[int(look.get("hair", 0)) % 4], 0.5, "hair", .8)
	var outfit: String = look.get("outfit", "shirt")
	var top := _m(CLOTH[int(look.get("top", 1)) % 10], 0.9, "cloth", .2)
	var bottom := _m(CLOTH[int(look.get("bottom", 6)) % 10], 0.9, "cloth", .2)
	var shoe := _m(Color(.12, .09, .07), 0.5)
	hips = _joint(_body, Vector3(0, 0.94, 0))
	chest = _joint(hips, Vector3(0, 0.1, 0))
	var g := "f" if f else "m"
	var torso := [Vector2(.0, -.1), Vector2(.155, -.1), Vector2(.15, .05), Vector2(.165, .2), Vector2(.18, .34), Vector2(.15, .43), Vector2(.06, .485), Vector2(.0, .49)] if f else [Vector2(.0, -.1), Vector2(.155, -.1), Vector2(.16, .05), Vector2(.185, .22), Vector2(.205, .36), Vector2(.17, .45), Vector2(.065, .5), Vector2(.0, .505)]
	_part(chest, _lathe("torso" + g, torso, 0.66, .012), top)
	_part(chest, _lathe("neck" + g, [Vector2(.066, .455), Vector2(.05, .49), Vector2(.045, .53), Vector2(.047, .585)] if f else [Vector2(.07, .455), Vector2(.057, .49), Vector2(.053, .53), Vector2(.055, .585)]), skin)
	head = _joint(chest, Vector3(0, .535 if f else .54, 0))
	var st := int(look.get("style", 0)); var beard := int(look.get("beard", 0)) if not f else 0
	# Close up the full sculpt; from further away a light one.
	for near in [true, false]:
		var bits := [[_shell("skin", f, near), skin], [_shell("hair", f, near, st), hair]]
		if beard > 0: bits.append([_shell("tash", f, near), hair])
		if beard == 2: bits.append([_shell("beard", f, near), hair])
		for b in bits:
			var mi := _part(head, b[0], b[1])
			if near: mi.visibility_range_end = 9; mi.visibility_range_end_margin = .5
			else: mi.visibility_range_begin = 9; mi.visibility_range_begin_margin = .5
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if near else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	var ink := Color(.01, .008, .006); var brown := Color(.13, .06, .03); var white := Color(.78, .74, .7)
	var eye := _cap("eye", .0125, [[0.0, ink], [.2, ink], [.22, brown], [.42, brown * 1.5], [.5, Color(.03, .02, .015)], [.56, white], [1.0, white], [1.7, Color(.6, .4, .36)]], Vector3.FORWARD)
	var lid := _cap("lid", .0139, [[0.0, Color.WHITE], [.9, Color.WHITE], [1.42, Color(.8, .7, .68)], [1.5, Color(.16, .1, .08)], [1.6, Color(.05, .03, .02)]], Vector3.UP)
	var under := _cap("under", .0137, [[0.0, Color.WHITE], [1.35, Color(.85, .74, .7)], [1.55, Color(.5, .34, .3)]], Vector3.DOWN)
	var wet := _m(Color.WHITE, .07)
	for s in [-1, 1]:
		var at := Vector3(s * .032, .112, -.0725); var e := _joint(head, at); _eyes.append(e); _part(e, eye, wet)
		var l := _joint(head, at); l.rotation.z = -s * .08; _lids.append(l); _part(l, lid, skin); l.scale.x = 1.12
		var u := _joint(head, at); u.rotation.x = -.42; u.scale.x = 1.1; _part(u, under, skin)
		var brow := _part(head, _ball("brow" + g, Vector3(.0175, .0022, .004) if f else Vector3(.019, .0036, .005)), hair, Vector3(s * .0325, .1325, -.0885)); brow.rotation = Vector3(0, s * -.32, s * .07)
		var ear := _part(head, _weld("ear", [[_ball("ear_", Vector3(.007, .029, .018)), Transform3D()], [_ball("lobe", Vector3(.006, .01, .009)), Transform3D(Basis(), Vector3(0, -.024, -.005))]]), skin, Vector3(s * .0775, .094, .008)); ear.rotation = Vector3(-.15, s * .35, s * .1)
	if f:
		if st == 0: _part(head, _ball("bun", Vector3(.044, .042, .036)), hair, Vector3(0, .115, .12))
		else: _part(head, _lathe("long%d" % st, [Vector2(.02, -.26), Vector2(.05, -.2), Vector2(.068, -.08), Vector2(.075, .06), Vector2(.05, .14)] if st == 1 else [Vector2(.012, -.4), Vector2(.02, -.33), Vector2(.026, -.15), Vector2(.036, .0), Vector2(.05, .08), Vector2(.03, .12)], .45 if st == 1 else .8, .05), hair, Vector3(0, .0, .07 if st == 1 else .085))
		_part(head, _ball("bindi", Vector3(.0042, .0042, .002)), _m(Color(.6, .03, .05), .4), Vector3(0, .1455, -.0965))
		for s in [-1, 1]: _part(head, _ball("ring", Vector3(.004, .009, .004)), _m(Color(.9, .65, .2), .25), Vector3(s * .081, .06, .001))
	for s in [-1, 1]:
		var a := _joint(chest, Vector3(s * (.15 if f else .174), .38, 0)); a.rotation.z = s * 0.1; arm.append(a)
		_part(a, _ball("shoulder" + g, Vector3(.047, .05, .05) if f else Vector3(.054, .058, .057)), top)
		_part(a, _lathe("upper" + g + str(outfit == "tshirt"), [Vector2(.047, .02), Vector2(.05, -.06), Vector2(.043, -.16), Vector2(.036, -.28)] if f else ([Vector2(.053, .02), Vector2(.06, -.06), Vector2(.058, -.15), Vector2(.054, -.2), Vector2(.05, -.2)] if outfit == "tshirt" else [Vector2(.053, .02), Vector2(.057, -.07), Vector2(.05, -.16), Vector2(.042, -.28)]), 1.0, .035), top if outfit != "saree" else skin)
		if outfit == "saree": _part(a, _lathe("blouse", [Vector2(.042, .0), Vector2(.0525, -.045), Vector2(.052, -.13), Vector2(.048, -.13)]), top)
		var fo := _joint(a, Vector3(0, -.27, 0)); fore.append(fo)
		var bare := outfit in ["saree", "tshirt"]; var arm_m := skin if bare else top
		if outfit == "tshirt": _part(a, _lathe("bicep" + g, [Vector2(.04, -.12), Vector2(.041, -.18), Vector2(.036, -.27)]), skin)
		_part(fo, _ball("elbow" + g + str(bare), Vector3(.035, .035, .035) if bare or f else Vector3(.042, .042, .042)), arm_m)
		_part(fo, _lathe("forearm" + g, [Vector2(.034, .01), Vector2(.038, -.05), Vector2(.033, -.13), Vector2(.024, -.21), Vector2(.022, -.25)] if f else [Vector2(.037, .01), Vector2(.042, -.05), Vector2(.036, -.13), Vector2(.027, -.21), Vector2(.025, -.25)], .9), skin)
		if not bare: _part(fo, _lathe("sleeve" + g, [Vector2(.036, .01), Vector2(.043, -.06), Vector2(.039, -.15), Vector2(.034, -.205), Vector2(.036, -.21), Vector2(.036, -.235), Vector2(.03, -.235)] if f else [Vector2(.042, .01), Vector2(.048, -.06), Vector2(.043, -.15), Vector2(.036, -.195), Vector2(.039, -.2), Vector2(.039, -.235), Vector2(.033, -.235)], 1.0, .03), top)
		for k in [_hand(s, f), _fist(s, f)]: var hm := _part(fo, k, skin, Vector3(0, -.235, -.002)); hm.visibility_range_end = 40; hm.visible = _hands.size() % 2 == 0; _hands.append(hm)
		if f: _part(fo, _lathe("bangle", [Vector2(.024, -.222), Vector2(.0285, -.218), Vector2(.0285, -.206), Vector2(.024, -.202)]), _m(Color(.85, .6, .2), .25))
	var long_skirt := outfit == "saree"
	for s in [-1, 1]:
		var l := _joint(hips, Vector3(s * .085, -.04, 0)); leg.append(l)
		_part(l, _lathe("thigh" + g, [Vector2(.086, .07), Vector2(.09, -.06), Vector2(.08, -.2), Vector2(.066, -.34), Vector2(.062, -.43)], 1.06, .03), bottom)
		var sh := _joint(l, Vector3(0, -.42, 0)); shin.append(sh)
		_part(sh, _ball("knee", Vector3(.06, .06, .06)), bottom)
		_part(sh, _lathe("shin" + g, [Vector2(.061, .02), Vector2(.064, -.1), Vector2(.056, -.24), Vector2(.053, -.36), Vector2(.06, -.43), Vector2(.052, -.43)] if not f else [Vector2(.06, .02), Vector2(.06, -.1), Vector2(.05, -.25), Vector2(.044, -.4), Vector2(.038, -.4)], 1.05, .045), bottom)
		var ft := _joint(sh, Vector3(0, -.4, 0)); foot.append(ft); _part(ft, _shoe(f), shoe)
		if f: _part(ft, _weld("bare", [[_ball("sole_", Vector3(.034, .024, .108)), Transform3D(Basis(), Vector3(0, -.045, -.052))], [_ball("ankle", Vector3(.032, .05, .038)), Transform3D(Basis(), Vector3(0, -.025, .01))]]), skin)
	match outfit:
		"kurta": _part(hips, _lathe("kurta", [Vector2(.158, .1), Vector2(.17, -.1), Vector2(.2, -.42), Vector2(.195, -.42)], .74, .05), top); _part(chest, _lathe("band", [Vector2(.09, .445), Vector2(.071, .47), Vector2(.063, .5), Vector2(.059, .5), Vector2(.064, .46)], .92), top); for i in 3: _part(chest, _ball("button", Vector3(.0048, .0048, .0025)), _m(Color(.85, .83, .78), .3), Vector3(0, .43 - i * .06, -[.121, .132, .134][i]))
		"salwar":
			_part(hips, _lathe("salwar", [Vector2(.15, .1), Vector2(.19, -.12), Vector2(.25, -.5), Vector2(.24, -.5)], .8, .07), top)
			_part(chest, _lathe("dupatta", [Vector2(.12, .47), Vector2(.2, .4), Vector2(.21, .3), Vector2(.2, .29)], .75, .06), bottom)
		"saree":
			_part(hips, _lathe("saree", [Vector2(.155, .08), Vector2(.18, -.1), Vector2(.2, -.45), Vector2(.25, -.87), Vector2(.24, -.87)], .8, .06), top)
			var pallu := _part(chest, _ball("pallu", Vector3(.2, .3, .03)), top, Vector3(.03, .18, .14)); pallu.rotation.z = 0.35
		"shirt":
			_part(chest, _lathe("collar", [Vector2(.09, .445), Vector2(.074, .47), Vector2(.066, .505), Vector2(.061, .505), Vector2(.066, .46)], .92), top)
			for s in [-1, 1]: var fl := _part(chest, _ball("flap", Vector3(.026, .005, .03)), top, Vector3(s * .034, .464, -.078)); fl.rotation = Vector3(-.75, s * -.45, s * -.12)
			for i in 6: _part(chest, _ball("button", Vector3(.0048, .0048, .0025)), _m(Color(.85, .83, .78), .3), Vector3(0, .43 - i * .083, -[.121, .1335, .131, .1215, .112, .107][i]))
			_part(hips, _ball("buckle", Vector3(.02, .014, .006)), _m(Color(.7, .68, .62), .3), Vector3(0, .02, -.112))
			_part(hips, _lathe("belt", [Vector2(.163, .06), Vector2(.165, .0), Vector2(.16, -.02)], .68), shoe)
		"tshirt": _part(chest, _lathe("crew" + g, [Vector2(.092, .445), Vector2(.078, .467), Vector2(.068, .474), Vector2(.062, .465)], .92), top)
	if long_skirt: for l in leg: l.scale = Vector3(.8, 1, .8)
	var h: float = look.get("height", 1.0); var bw: float = look.get("build", 1.0)
	_body.scale = Vector3(h * bw, h, h * bw)

func _process(dt: float) -> void:
	if hips == null or not is_visible_in_tree(): return
	_walk_pose(dt); _acting(dt)
# --- fighting and holding things, laid over the walk ---
func strike(kind: String) -> void:   # "punch" or "kick"
	_act = kind; _act_t = 0.0; _side = 1 - _side if kind == "punch" else 1; _guard = 2.6
func hurt() -> void: _act = "hurt"; _act_t = 0.0; _guard = 2.0
func acting() -> bool: return _act != ""
func hold(what: String) -> void:
	if what == prop: return
	if _prop: _prop.queue_free(); _prop = null
	prop = what
	if what == "" or fore.is_empty(): return
	_prop = _joint(fore[1], Vector3(-.012, -.315, -.02))
	match what:
		"kulhad": _part(_prop, _lathe("kulhad", [Vector2(0, -.03), Vector2(.022, -.03), Vector2(.026, 0), Vector2(.034, .042), Vector2(.03, .042), Vector2(.026, .03), Vector2(0, .03)]), _m(Color(.62, .3, .17), .9)); _prop.rotation.x = -1.5
		"phone": var b := City._box(Vector3(.012, .15, .072), _m(Color(.03, .03, .035), .15)); _prop.add_child(b); _prop.rotation.x = .25
		"lathi": var c := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = .014; cm.bottom_radius = .017; cm.height = 1.15; c.mesh = cm; c.material_override = _m(Color(.45, .28, .14), .6); c.position = Vector3(0, -.1, -.35); c.rotation.x = 1.25; _prop.add_child(c)
func police_cap() -> void:
	var k := _m(Color(.38, .29, .17), .8); _part(head, _lathe("cap", [Vector2(.098, .165), Vector2(.1, .2), Vector2(.125, .225), Vector2(.12, .245), Vector2(0, .255)], 1.12), k, Vector3(0, 0, .005))
	var v := City._box(Vector3(.15, .008, .07), _m(Color(.02, .02, .02), .3)); v.position = Vector3(0, .17, -.12); v.rotation.x = .25; head.add_child(v); var b := City._box(Vector3(.03, .03, .01), _m(Color(.9, .7, .25), .25)); b.position = Vector3(0, .2, -.118); head.add_child(b)
func _acting(dt: float) -> void:
	var k := 1.0 - exp(-dt * 14.0); var az := [-.1, .1]; var fz := [0.0, 0.0]
	_guard = maxf(0.0, _guard - dt); _fall = move_toward(_fall, 1.0 if down else 0.0, dt * (2.4 if down else 1.1))
	if riding and sitting:
		for i in 2: arm[i].rotation.x = .98; fore[i].rotation.x = .3; leg[i].rotation.x = 1.12; shin[i].rotation.x = -1.2; az[i] = .16 * (i * 2 - 1)
	var g := 1.0 if blocking else smoothstep(0.0, .5, _guard)
	if _hands.size() == 4 and _hands[1].visible != (g > .3):
		for i in 4: _hands[i].visible = (i % 2 == 1) == (g > .3)
	if g > 0 and not sitting:
		for i in 2:
			arm[i].rotation.x = lerpf(arm[i].rotation.x, 1.15 if blocking else .72 + .12 * i, g); fore[i].rotation.x = lerpf(fore[i].rotation.x, 2.05 if blocking else 1.85, g); az[i] = (1 - i * 2) * (.28 if blocking else .12) * g + az[i] * (1 - g)
		hips.position.y = minf(hips.position.y, .97 - .06 * g)   # Knees a little bent.
	if _act != "":
		_act_t += dt; var p: float = _act_t / {"punch": .36, "kick": .62, "hurt": .4}[_act]
		if p >= 1.0: _act = ""
		else:
			match _act:
				"punch":
					var e := smoothstep(.0, .34, p) * (1.0 - smoothstep(.45, 1.0, p)); var tw := 1.0 - _side * 2.0   # The left shoulder comes forward for a left punch.
					arm[_side].rotation.x = lerpf(arm[_side].rotation.x, 1.52, e); fore[_side].rotation.x = lerpf(fore[_side].rotation.x, .04, e); chest.rotation.y = lerpf(chest.rotation.y, -tw * .55, e); chest.rotation.x -= .14 * e; az[_side] = tw * .16 * e; arm[_side].rotation.z = az[_side]
				"kick":
					var up := smoothstep(.0, .35, p) * (1.0 - smoothstep(.62, 1.0, p)); var out := smoothstep(.28, .48, p) * (1.0 - smoothstep(.56, .8, p))
					leg[1].rotation.x = lerpf(leg[1].rotation.x, 1.5, up); shin[1].rotation.x = lerpf(shin[1].rotation.x, -1.6 * (1.0 - out), up); foot[1].rotation.x = -.1 * out; chest.rotation.x += .3 * up; shin[0].rotation.x = minf(shin[0].rotation.x, -.18 * up)
				"hurt":
					var e := sin(p * PI); chest.rotation.x += .42 * e; head.rotation.x += .35 * e; hips.position.y = minf(hips.position.y, .96 - .06 * e)
	# Something in the hand: hold it up, and drink now and then.
	var held := prop == "kulhad" or prop == "phone" or phone
	_hold_w = move_toward(_hold_w, float(held and _act == "" and _fall == 0), dt * 3.5)
	if _hold_w > 0:
		var sip := smoothstep(.55, .75, sin(_t * .9)) if prop == "kulhad" else 0.0
		var a := .5 + sip * .42; var f := 1.25 + sip * .95
		if phone or prop == "phone": a = .62; f = 2.42; az[1] = .22; fz[1] = -.1
		else: az[1] = -.12 * sip; head.rotation.x += .12 * sip
		arm[1].rotation.x = lerpf(arm[1].rotation.x, a, _hold_w); fore[1].rotation.x = lerpf(fore[1].rotation.x, f, _hold_w)
	if greeting:
		for i in 2: arm[i].rotation.x = lerpf(arm[i].rotation.x, .62, .5); fore[i].rotation.x = lerpf(fore[i].rotation.x, 1.75, .5); az[i] = .1 * (1 - i * 2); fz[i] = .52 * (1 - i * 2)
		chest.rotation.x -= .1; head.rotation.x -= .16
	if pouring:   # Pulling chai from one vessel to the other.
		var h := .5 + .5 * sin(_t * 1.6)
		arm[1].rotation.x = 1.15 + h * .75; fore[1].rotation.x = .75; arm[0].rotation.x = .55 - h * .1; fore[0].rotation.x = .95; az[0] = .14; az[1] = -.14; head.rotation.x = -.22
	if _fall > 0:
		var e := smoothstep(0.0, 1.0, _fall); hips.rotation.x = e * 1.5; hips.position.y = lerpf(hips.position.y, .15, e); chest.rotation *= 1.0 - e
		for i in 2: leg[i].rotation.x = lerpf(leg[i].rotation.x, .12 + .3 * i, e); shin[i].rotation.x = lerpf(shin[i].rotation.x, -.3 - .5 * i, e); arm[i].rotation.x = lerpf(arm[i].rotation.x, -.1, e); fore[i].rotation.x = lerpf(fore[i].rotation.x, .4, e); az[i] = lerpf(az[i], .75 * (i * 2 - 1), e)
	else: hips.rotation.x = 0.0
	for i in 2: arm[i].rotation.z = lerp_angle(arm[i].rotation.z, az[i], k); fore[i].rotation.z = lerp_angle(fore[i].rotation.z, fz[i], k)
func _walk_pose(dt: float) -> void:
	_t += dt
	var k := 1.0 - exp(-dt * 12.0)
	var run := clampf((speed - 2.2) / 3.0, 0.0, 1.0)
	var amt := clampf(speed / 1.3, 0.0, 1.0)
	_step += dt * lerpf(5.6, 9.5, run) * (1.0 if speed > 0.1 else 0.0) * clampf(speed / 1.4, 0.7, 1.15)
	var s := sin(_step)
	if speed > 0.3 and signf(cos(_step)) != signf(_was) and Tracks.one and not sitting:   # A heel lands when the leg is furthest forward.
		var ft := foot[0 if s > 0 else 1].global_position; var fwd := -global_basis.z; ft.y = 0; Tracks.one.foot(ft + fwd * .05, fwd)
		if steps_sound and run > .5: get_tree().call_group("effects", "kick", ft)
	_was = cos(_step); _eyes_and_lids(dt)
	if steps_sound and speed > 0.3 and signf(s) != signf(sin(_step - dt * 8.0)): Sfx.play("step", -20 + run * 5, randf_range(0.85, 1.15))
	if sitting:
		for i in 2:
			leg[i].rotation.x = lerpf(leg[i].rotation.x, 1.5, k); shin[i].rotation.x = lerpf(shin[i].rotation.x, -1.45, k); arm[i].rotation.x = lerpf(arm[i].rotation.x, 0.5, k); fore[i].rotation.x = lerpf(fore[i].rotation.x, 0.7, k)
		hips.position.y = lerpf(hips.position.y, 0.52, k)
		return
	# Standing people shift their weight from leg to leg.
	_lean = lerpf(_lean, sin(_t * .37) * .035 * (1.0 - amt), k * .3); hips.position.x = _lean; hips.rotation.z = -_lean * 1.1
	for i in 2:
		var d := s if i == 0 else -s
		leg[i].rotation.x = lerpf(leg[i].rotation.x, d * lerpf(0.42, 0.85, run) * amt, k)
		shin[i].rotation.x = lerpf(shin[i].rotation.x, -maxf(0.0, cos(_step + (0.0 if i == 0 else PI)) ) * lerpf(0.75, 1.5, run) * amt - 0.03, k)
		foot[i].rotation.x = lerpf(foot[i].rotation.x, (-leg[i].rotation.x - shin[i].rotation.x) * .55 + maxf(0.0, -d) * -.35 * amt, k); leg[i].rotation.z = -hips.rotation.z + (.03 if i == 1 else -.03)
		var sway := -d * lerpf(0.36, 0.8, run) * amt
		if talking: sway = 0.35 + sin(_t * 2.6 + i * 1.7) * 0.22
		arm[i].rotation.x = lerpf(arm[i].rotation.x, sway, k)
		fore[i].rotation.x = lerpf(fore[i].rotation.x, (0.9 + sin(_t * 3.1 + i) * 0.25) if talking else lerpf(0.18, 1.4, run) * maxf(amt, 0.5), k)
	hips.position.y = lerpf(hips.position.y, 0.94 + absf(cos(_step)) * 0.028 * amt - 0.02 * amt, k)
	hips.rotation.y = s * 0.1 * amt
	chest.rotation = Vector3(-0.05 * amt - run * 0.12, -s * 0.16 * amt, _lean * 1.4 + s * .02 * amt)
	chest.scale.z = 1.0 + sin(_t * 1.7) * 0.012
	head.rotation = Vector3(sin(_t * 0.7) * 0.03 + (sin(_t * 4.0) * 0.05 if talking else 0.0), sin(_t * 0.43) * 0.13 * (1.0 - amt), 0)

# Blinks, small darting glances, and lids that follow the eyes.
func _eyes_and_lids(dt: float) -> void:
	_blink -= dt; _look_t -= dt
	if _blink < -.16: _blink = randf_range(1.8, 5.5)
	if _look_t < 0: _look_t = randf_range(.6, 2.8); _gaze = Vector2(randf_range(-.06, .05), randf_range(-.2, .2)) if randf() < .6 else Vector2.ZERO
	var shut := 1.0 - absf(_blink + .08) / .08 if _blink < 0 else 0.0
	for i in 2:
		_eyes[i].rotation.x = lerpf(_eyes[i].rotation.x, _gaze.x, 1 - exp(-dt * 25)); _eyes[i].rotation.y = lerpf(_eyes[i].rotation.y, _gaze.y, 1 - exp(-dt * 25))
		_lids[i].rotation.x = lerpf(.2 + _eyes[i].rotation.x * .6, -.4, maxf(shut, 0.0))
