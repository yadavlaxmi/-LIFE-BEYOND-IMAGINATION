class_name Bodywork
extends RefCounted
## Shapes vehicle bodies from cross-sections. Each vehicle becomes one mesh, and
## equal vehicles share it, so detail costs little. Front is -Z.
static var _done := {}
var _st := {}                    # Material -> SurfaceTool
func _tool(m: Material) -> SurfaceTool:
	if not _st.has(m): var s := SurfaceTool.new(); s.begin(Mesh.PRIMITIVE_TRIANGLES); s.set_smooth_group(-1); _st[m] = s
	return _st[m]
func _tri(s: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, out: Vector3) -> void:
	if (b - a).cross(c - a).dot(out) > 0: var k := b; b = c; c = k
	s.add_vertex(a); s.add_vertex(b); s.add_vertex(c)
# Sections run front to back: [z, half width at the bottom, half width at the top, bottom, top].
func loft(secs: Array, m: Material, r := .06, x := 0.0) -> void:
	var s := _tool(m); var rings := []
	for q in secs:
		var e := minf(r, minf(q[2], (q[4] - q[3]) / 2) * .9); var R := []
		for p in [[-q[1] + e, q[3]], [q[1] - e, q[3]], [q[1], q[3] + e], [q[2], q[4] - e], [q[2] - e, q[4]], [-q[2] + e, q[4]], [-q[2], q[4] - e], [-q[1], q[3] + e]]: R.append(Vector3(x + p[0], p[1], q[0]))
		rings.append(R)
	for i in range(rings.size() - 1):
		var c := Vector3(x, (secs[i][3] + secs[i][4] + secs[i + 1][3] + secs[i + 1][4]) / 4, (secs[i][0] + secs[i + 1][0]) / 2)
		for j in 8:
			var a: Vector3 = rings[i][j]; var b: Vector3 = rings[i][(j + 1) % 8]; var d: Vector3 = rings[i + 1][j]; var e: Vector3 = rings[i + 1][(j + 1) % 8]; var out := (a + b + d + e) / 4 - c
			_tri(s, a, b, e, out); _tri(s, a, e, d, out)
	for k in [[rings[0], Vector3.FORWARD], [rings[-1], Vector3.BACK]]: for j in range(1, 7): _tri(s, k[0][0], k[0][j], k[0][j + 1], k[1])
func box(s: Vector3, p: Vector3, m: Material, r := .015) -> void: loft([[p.z - s.z / 2, s.x / 2, s.x / 2, p.y - s.y / 2, p.y + s.y / 2], [p.z + s.z / 2, s.x / 2, s.x / 2, p.y - s.y / 2, p.y + s.y / 2]], m, r, p.x)
func bar(a: Vector3, b: Vector3, t: float, m: Material) -> void:   # A square rod between two points.
	var s := _tool(m); var d := (b - a).normalized(); var u := d.cross(Vector3.RIGHT if absf(d.x) < .8 else Vector3.UP).normalized() * t / 2; var v := d.cross(u).normalized() * t / 2
	for q in [[u, v], [v, -u], [-u, -v], [-v, u]]: var o: Vector3 = q[0]; var w: Vector3 = q[1]; _tri(s, a + o + w, a + o - w, b + o - w, o); _tri(s, a + o + w, b + o - w, b + o + w, o)
func disc(p: Vector3, rad: float, w: float, m: Material, n := 16) -> void:   # A wheel shape, axis along X.
	var s := _tool(m)
	for i in n:
		var a := Vector3(0, cos(i * TAU / n), sin(i * TAU / n)) * rad; var b := Vector3(0, cos((i + 1) * TAU / n), sin((i + 1) * TAU / n)) * rad; var h := Vector3(w / 2, 0, 0)
		_tri(s, p + a - h, p + b - h, p + b + h, a + b); _tri(s, p + a - h, p + b + h, p + a + h, a + b)
		for k in [-1, 1]: _tri(s, p + h * k, p + a + h * k, p + b + h * k, Vector3(k, 0, 0))
var _loose := false; var _at := []   # Wheels left out of the body so they can turn: [x, z, radius, width].
static var axles := {}            # Kind -> those wheels.
func wheel(x: float, z: float, r: float, w := .17) -> void:
	_at.append([x, z, r, w])
	if _loose: return
	disc(Vector3(x, r, z), r, w, TYRE); disc(Vector3(x, r, z), r * .62, w + .012, STEEL, 12); disc(Vector3(x, r, z), r * .2, w + .03, DARK, 8)
func done() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	for m in _st: var s: SurfaceTool = _st[m]; s.generate_normals(); s.commit(mesh); mesh.surface_set_material(mesh.get_surface_count() - 1, m)
	return mesh
static var TYRE := City.mat(Color(.045, .045, .05), .95); static var STEEL := City.mat(Color(.6, .61, .63), .35, .7); static var DARK := City.mat(Color(.06, .06, .065), .7); static var GLASS := City.mat(Color(.05, .07, .09), .06, .4)
static var SEAT := City.mat(Color(.23, .1, .08), .8); static var PLATE := City.mat(Color(.93, .92, .86), .5); static var TAXI := City.mat(Color(.95, .78, .1), .5); static var CLEAR: StandardMaterial3D
static func clear_glass() -> Material:
	if CLEAR == null: CLEAR = City.mat(Color(.35, .45, .5, .3), .08, .2); CLEAR.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return CLEAR
const PAINT := {"car": [Color(.88, .88, .88), Color(.62, .08, .08), Color(.16, .18, .21), Color(.55, .58, .61), Color(.08, .17, .38), Color(.45, .36, .26)], "bus": [Color(.72, .16, .1), Color(.12, .32, .6), Color(.85, .45, .1)], "scooter": [Color(.62, .1, .1), Color(.15, .2, .4), Color(.75, .75, .73), Color(.1, .1, .11), Color(.2, .42, .5)], "bike": [Color(.05, .05, .06), Color(.55, .05, .05), Color(.08, .14, .34), Color(.24, .25, .27)], "auto": [Color(.05, .33, .14)], "police": [Color(.85, .85, .84)]}
static func loose_wheel(r: float, w: float) -> ArrayMesh:   # Centred on its axle, with spokes so you can see it roll.
	var k := "w%.2f%.2f" % [r, w]
	if not _done.has(k):
		var b := Bodywork.new(); b.disc(Vector3.ZERO, r, w, TYRE, 24); b.disc(Vector3.ZERO, r * .64, w + .01, DARK, 18); b.disc(Vector3.ZERO, r * .17, w + .04, STEEL, 10)
		for s in [-1, 1]:
			for i in 5: var a := i * TAU / 5; var d := Vector3(0, cos(a), sin(a)); b.bar(Vector3(s * (w / 2 + .006), 0, 0) + d * r * .1, Vector3(s * (w / 2 + .006), 0, 0) + d * r * .64, r * .16, STEEL)
		_done[k] = b.done()
	return _done[k]
static func make(kind: String, own := false, i := -1) -> ArrayMesh:
	if i < 0: i = randi()
	i %= PAINT[kind].size()
	var key := "%s%d%s" % [kind, i, own]
	if not _done.has(key): var b := Bodywork.new(); b._loose = own; var paint := City.mat(PAINT[kind][i], .3, .15); _done[key] = b._make("bike" if kind == "police" else kind, paint, clear_glass() if own else GLASS, own); axles[kind] = b._at
	return _done[key]
func _make(kind: String, c: Material, glass: Material, own: bool) -> ArrayMesh:
	var hl := Traffic.head_mat(); var tl := Traffic.tail_mat(); var L := func(a: Vector3, b: Vector3, t: float, m: Material) -> void: for s in [-1, 1]: bar(Vector3(a.x * s, a.y, a.z), Vector3(b.x * s, b.y, b.z), t, m)
	var B := func(s: Vector3, p: Vector3, m: Material) -> void: for k in [-1, 1]: box(s, Vector3(p.x * k, p.y, p.z), m)
	match kind:
		"car":   # A small Indian hatchback.
			loft([[-1.86, .6, .56, .4, .66], [-1.76, .74, .69, .3, .74], [-1.35, .79, .73, .24, .83], [-.8, .8, .74, .22, .93], [1.05, .8, .74, .22, .97], [1.66, .78, .71, .26, .97], [1.86, .68, .64, .36, .88]], c, .09)
			loft([[-.86, .7, .68, .9, .92], [-.12, .72, .57, .92, 1.42], [1.0, .72, .57, .94, 1.44], [1.7, .68, .6, .94, .99]], glass, .05)
			loft([[-.2, .56, .52, 1.4, 1.44], [.3, .6, .55, 1.41, 1.5], [1.02, .59, .54, 1.41, 1.49], [1.2, .55, .5, 1.36, 1.42]], c, .035)
			L.call(Vector3(.71, .92, -.84), Vector3(.57, 1.43, -.14), .06, c); L.call(Vector3(.74, .94, .36), Vector3(.59, 1.43, .34), .07, DARK); L.call(Vector3(.72, .95, 1.66), Vector3(.58, 1.43, 1.06), .1, c)
			box(Vector3(1.4, .13, .12), Vector3(0, .37, -1.83), DARK); box(Vector3(1.44, .14, .12), Vector3(0, .38, 1.84), DARK); box(Vector3(.62, .1, .05), Vector3(0, .6, -1.85), DARK); box(Vector3(.2, .03, .06), Vector3(0, .66, -1.86), STEEL)
			for z in [-1.18, 1.18]: for s in [-1, 1]: disc(Vector3(s * .745, .31, z), .36, .125, DARK); wheel(s * .74, z, .29, .15)
			B.call(Vector3(.26, .13, .1), Vector3(.52, .64, -1.79), hl); B.call(Vector3(.12, .24, .08), Vector3(.62, .78, 1.8), tl); B.call(Vector3(.16, .1, .08), Vector3(.84, 1.0, -.62), c); B.call(Vector3(.02, .025, .16), Vector3(.785, .82, .1), STEEL)
			for z in [-.72, .36, 1.12]: L.call(Vector3(.795, .34, z), Vector3(.765, .9, z), .012, DARK)
			box(Vector3(.46, .1, .02), Vector3(0, .48, -1.9), PLATE); box(Vector3(.46, .1, .02), Vector3(0, .62, 1.89), PLATE)
		"bus":
			var cream := City.mat(Color(.88, .84, .74), .4)
			loft([[-4.72, 1.08, 1.02, .5, 2.7], [-4.55, 1.2, 1.14, .38, 2.92], [4.6, 1.2, 1.14, .38, 2.92], [4.72, 1.14, 1.08, .45, 2.8]], cream, .13)
			loft([[-4.6, 1.215, 1.215, .42, 1.18], [4.62, 1.215, 1.215, .42, 1.18]], c, .03); B.call(Vector3(.02, .1, 9.1), Vector3(1.2, 1.32, 0), c)
			for i in 8: B.call(Vector3(.03, .74, .92), Vector3(1.165, 2.02, -3.55 + i * 1.06), GLASS)
			loft([[-4.79, .96, .92, 1.35, 2.42], [-4.6, 1.02, .98, 1.32, 2.44]], GLASS, .05); box(Vector3(1.5, .26, .06), Vector3(0, 2.62, -4.7), DARK); box(Vector3(1.2, .13, .06), Vector3(0, 2.62, -4.72), hl); box(Vector3(1.8, .8, .04), Vector3(0, 2.1, 4.72), GLASS)
			box(Vector3(.03, 1.9, .8), Vector3(-1.2, 1.45, -4.05), DARK); box(Vector3(2.3, .2, .14), Vector3(0, .5, -4.72), DARK); box(Vector3(2.3, .2, .12), Vector3(0, .5, 4.72), DARK); box(Vector3(1.4, .06, 3.4), Vector3(0, 2.98, 1), STEEL)
			for z in [-3.0, 2.9]: for s in [-1, 1]: disc(Vector3(s * 1.14, .5, z), .58, .17, DARK); wheel(s * 1.1, z, .47, .26)
			B.call(Vector3(.26, .16, .06), Vector3(.86, .82, -4.74), hl); B.call(Vector3(.16, .3, .05), Vector3(1.0, .85, 4.72), tl); L.call(Vector3(1.1, 2.4, -4.6), Vector3(1.38, 2.2, -4.85), .04, DARK); B.call(Vector3(.05, .34, .16), Vector3(1.38, 2.0, -4.85), DARK); box(Vector3(.6, .14, .02), Vector3(0, .72, -4.76), TAXI)
		"auto":   # The CNG three-wheeler: green body, yellow hood, open sides.
			var y := City.mat(Color(.93, .7, .07), .6)
			loft([[-1.3, .13, .11, .58, .84], [-1.22, .27, .22, .46, .99], [-1.0, .46, .4, .38, 1.04], [-.72, .6, .57, .34, 1.02], [-.62, .61, .58, .34, .98]], c, .09)
			loft([[-.66, .6, .6, .3, .38], [.34, .62, .62, .3, .38]], c, .02); loft([[.28, .62, .63, .34, .86], [1.05, .64, .65, .34, .98], [1.26, .6, .6, .42, .94]], c, .07)
			loft([[-.74, .52, .44, 1.66, 1.74], [-.45, .63, .5, 1.62, 1.83], [.85, .64, .52, 1.6, 1.86], [1.2, .6, .46, 1.5, 1.74]], y, .07)
			for s in [-1, 1]: loft([[.66, .02, .02, .9, 1.68], [1.2, .02, .02, .94, 1.6]], y, .01, s * .6)
			loft([[1.14, .59, .5, .92, 1.66], [1.24, .58, .48, .92, 1.6]], y, .04); box(Vector3(.62, .26, .03), Vector3(0, 1.36, 1.235), GLASS)
			loft([[-.86, .5, .5, 1.0, 1.03], [-.72, .47, .47, 1.62, 1.68]], c, .01); loft([[-.9, .47, .47, 1.05, 1.08], [-.755, .43, .43, 1.6, 1.64]], glass, .01)
			L.call(Vector3(.53, 1.0, -.8), Vector3(.48, 1.7, -.66), .045, c); L.call(Vector3(.62, .38, .32), Vector3(.6, 1.66, .3), .04, DARK); L.call(Vector3(.61, 1.0, .3), Vector3(.61, 1.0, .9), .03, STEEL)
			box(Vector3(1.12, .14, .46), Vector3(0, .66, .78), SEAT, .04); box(Vector3(1.12, .5, .1), Vector3(0, .98, 1.06), SEAT, .03); box(Vector3(.62, .12, .34), Vector3(0, .64, -.08), SEAT, .04); box(Vector3(.5, .3, .28), Vector3(0, .48, -.08), DARK)
			bar(Vector3(-.3, 1.06, -.56), Vector3(.3, 1.06, -.56), .035, DARK); bar(Vector3(0, .5, -.95), Vector3(0, 1.06, -.56), .05, DARK); box(Vector3(.12, .1, .09), Vector3(.3, 1.14, -.66), DARK)
			loft([[-1.42, .07, .06, .36, .42], [-1.2, .1, .08, .46, .56], [-.92, .08, .07, .4, .48]], c, .02); wheel(0, -1.14, .22, .11); for s in [-1, 1]: disc(Vector3(s * .575, .3, .86), .29, .12, DARK); wheel(s * .57, .86, .22, .12)
			box(Vector3(.2, .2, .08), Vector3(0, .8, -1.3), hl, .06); B.call(Vector3(.08, .06, .05), Vector3(.36, .82, -1.17), TAXI); B.call(Vector3(.09, .17, .04), Vector3(.5, .68, 1.25), tl); box(Vector3(.4, .1, .02), Vector3(0, .54, 1.26), TAXI); box(Vector3(.34, .09, .02), Vector3(0, .5, -1.255), TAXI)
			L.call(Vector3(.5, 1.2, -.78), Vector3(.7, 1.24, -.84), .02, DARK); B.call(Vector3(.09, .15, .03), Vector3(.72, 1.25, -.85), DARK)
		"scooter":
			loft([[-.62, .05, .1, .52, .95], [-.52, .15, .17, .3, 1.0], [-.42, .16, .15, .28, .98]], c, .05); loft([[-.44, .15, .15, .27, .33], [.08, .16, .16, .27, .33]], DARK, .02)
			loft([[.02, .13, .12, .3, .66], [.25, .19, .16, .34, .74], [.68, .17, .13, .42, .76], [.95, .07, .06, .58, .74]], c, .06); loft([[.0, .12, .11, .72, .79], [.4, .15, .14, .74, .82], [.82, .12, .1, .76, .84]], SEAT if not own else DARK, .03)
			loft([[-.6, .08, .06, .94, 1.06], [-.44, .13, .1, .95, 1.1]], c, .03); bar(Vector3(-.32, 1.05, -.42), Vector3(.32, 1.05, -.42), .035, DARK); bar(Vector3(0, .3, -.66), Vector3(0, .95, -.5), .05, STEEL); loft([[-.88, .05, .04, .4, .44], [-.64, .07, .06, .48, .54], [-.42, .06, .05, .4, .46]], c, .02)
			for s in [-1, 1]: bar(Vector3(s * .22, 1.05, -.42), Vector3(s * .27, 1.24, -.46), .014, DARK); box(Vector3(.1, .07, .02), Vector3(s * .28, 1.27, -.46), DARK)
			wheel(0, -.64, .23, .1); wheel(0, .64, .23, .1); box(Vector3(.07, .08, .42), Vector3(.17, .32, .62), STEEL, .03); box(Vector3(.14, .1, .04), Vector3(0, 1.01, -.61), hl, .03); box(Vector3(.13, .07, .04), Vector3(0, .68, .95), tl); box(Vector3(.2, .12, .02), Vector3(0, .5, .93), PLATE)
		"bike":   # A 100 cc commuter motorcycle, the kind every lane is full of.
			loft([[-.36, .07, .06, .74, .9], [-.24, .14, .11, .7, .97], [.02, .13, .1, .7, .95], [.14, .08, .07, .72, .86]], c, .05); loft([[.1, .1, .09, .76, .84], [.34, .13, .12, .75, .83], [.62, .13, .12, .78, .87], [.84, .08, .07, .82, .89]], SEAT if not own else DARK, .03)
			loft([[.3, .1, .09, .58, .76], [.56, .11, .1, .62, .78], [.86, .06, .05, .7, .8]], c, .03); loft([[-.2, .1, .1, .3, .56], [.1, .12, .11, .28, .6], [.24, .1, .09, .3, .54]], STEEL, .03)
			for i in 4: box(Vector3(.2, .012, .2), Vector3(0, .5 + i * .035, -.1), DARK)
			for s in [-1, 1]:
				bar(Vector3(s * .07, .3, -.68), Vector3(s * .07, .98, -.42), .035, STEEL); bar(Vector3(s * .09, .3, .62), Vector3(s * .11, .74, .5), .035, STEEL); bar(Vector3(s * .06, .3, .62), Vector3(s * .1, .36, .1), .04, DARK); bar(Vector3(s * .02, 1.0, -.42), Vector3(s * .33, 1.06, -.34), .026, STEEL)
				box(Vector3(.12, .04, .04), Vector3(s * .33, 1.06, -.33), DARK); bar(Vector3(s * .24, 1.07, -.38), Vector3(s * .3, 1.24, -.4), .013, DARK); box(Vector3(.11, .07, .02), Vector3(s * .31, 1.27, -.4), DARK); box(Vector3(.05, .04, .04), Vector3(s * .15, .92, -.5), TAXI); box(Vector3(.05, .04, .04), Vector3(s * .12, .72, .88), TAXI); box(Vector3(.12, .025, .04), Vector3(s * .2, .34, .05), DARK)
			bar(Vector3(0, .62, .1), Vector3(0, .95, -.36), .06, DARK); loft([[-.94, .05, .04, .5, .54], [-.7, .06, .05, .63, .67], [-.46, .05, .04, .54, .58]], c, .02); loft([[.5, .06, .05, .64, .68], [.78, .07, .06, .6, .65], [.98, .06, .05, .44, .48]], DARK, .02)
			box(Vector3(.17, .17, .1), Vector3(0, .93, -.52), c, .05); box(Vector3(.13, .13, .03), Vector3(0, .93, -.575), hl, .05); box(Vector3(.13, .06, .04), Vector3(0, .77, .9), tl); box(Vector3(.2, .12, .02), Vector3(0, .58, .95), PLATE); box(Vector3(.17, .05, .02), Vector3(0, 1.05, -.45), DARK)
			loft([[.0, .025, .025, .27, .32], [.3, .035, .035, .27, .34], [.86, .04, .04, .33, .41]], STEEL, .02, .16); wheel(0, -.68, .29, .085); wheel(0, .62, .29, .09)
	return done()
