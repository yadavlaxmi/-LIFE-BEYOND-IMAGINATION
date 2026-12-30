class_name Tracks
extends Node3D
## Soft ground: feet and tyres press into soil and grass near the player.
## A small height map moves with the player; the ground shader lowers the
## surface by it, and a fine mesh gives it enough points to bend.
const N := 512; const SIZE := 25.6; const CELL := SIZE / N
static var one: Tracks
var img := Image.create(N, N, false, Image.FORMAT_L8)
var tex := ImageTexture.create_from_image(img)
var pad := MeshInstance3D.new()
var city: City
var _c := Vector2i(1 << 20, 0)    # Middle of the map, in cells.
var _dirty := false
var _mat: ShaderMaterial
func _ready() -> void:
	one = self; add_child(pad)
	var q := 144; var v := PackedVector3Array(); var c := PackedColorArray(); var nr := PackedVector3Array(); var ix := PackedInt32Array()
	for j in q + 1:
		for i in q + 1:
			v.append(Vector3((float(i) / q - .5) * 20, 0, (float(j) / q - .5) * 20)); c.append(Color.BLACK); nr.append(Vector3.UP)
			if i < q and j < q: var k := j * (q + 1) + i; ix.append_array([k, k + 1, k + q + 2, k, k + q + 2, k + q + 1])
	var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_COLOR] = c; a[Mesh.ARRAY_NORMAL] = nr; a[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); pad.mesh = m; pad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
## Call every frame with the point the map should follow.
func step(p: Vector3, on: bool) -> void:
	visible = on
	if city == null or not on: return
	if _mat == null or _mat.shader != city.ground.shader or not city.ground.has_meta("tracks"):   # A new district has a new ground.
		city.ground.set_meta("tracks", true); city.ground.set_shader_parameter("tracks", tex)
		_mat = city.ground.duplicate(); _mat.set_shader_parameter("patch", true); pad.material_override = _mat; _c = Vector2i(1 << 20, 0)
	var c := Vector2i(floori(p.x / CELL / 4) * 4, floori(p.z / CELL / 4) * 4)
	if c != _c:
		var d := c - _c
		if absi(d.x) >= N or absi(d.y) >= N: img.fill(Color.BLACK)
		else: _wipe(d.x, _c.x, true); _wipe(d.y, _c.y, false)
		_c = c; _dirty = true
		var at := Vector2(c) * CELL; pad.position = Vector3(at.x, 0, at.y)
		city.ground.set_shader_parameter("tracks_at", at); _mat.set_shader_parameter("tracks_at", at)
	if _dirty: tex.update(img); _dirty = false
# The map wraps round, so ground coming into range must first lose the old marks stored there.
func _wipe(d: int, from: int, x: bool) -> void:
	if d == 0: return
	var a := from + N / 2 if d > 0 else from - N / 2 + d
	for i in absi(d): var k := posmod(a + i, N); img.fill_rect(Rect2i(k, 0, 1, N) if x else Rect2i(0, k, N, 1), Color.BLACK)
func _press(x: int, y: int, depth: float) -> void:
	if absi(x - _c.x) >= N / 2 or absi(y - _c.y) >= N / 2: return
	x = posmod(x, N); y = posmod(y, N)
	if img.get_pixel(x, y).r < depth: img.set_pixel(x, y, Color(depth, depth, depth)); _dirty = true
## Depth at a point, 0..1.
func depth_at(p: Vector3) -> float: return img.get_pixel(posmod(floori(p.x / CELL), N), posmod(floori(p.z / CELL), N)).r
func _oval(p: Vector3, f: Vector3, along: float, wide: float, depth: float) -> void:
	var r := ceili(along / CELL) + 1; var cx := floori(p.x / CELL); var cy := floori(p.z / CELL)
	for j in range(-r, r + 1):
		for i in range(-r, r + 1):
			var q := Vector2((cx + i + .5) * CELL - p.x, (cy + j + .5) * CELL - p.z); var u := q.x * f.x + q.y * f.z; var v := q.x * f.z - q.y * f.x
			var e := (u / along) ** 2 + (v / wide) ** 2
			if e < 1.0: _press(cx + i, cy + j, depth * minf(1.0, (1.0 - e) * 2.5))
func foot(p: Vector3, f: Vector3, soft := 0.0) -> void: _oval(p + f * .05, f, .115, .066, .8 + soft * .2); _oval(p - f * .09, f, .07, .056, .9 + soft * .1)
func tyre(a: Vector3, b: Vector3, w: float, soft := 0.0) -> void:
	var d := b - a; d.y = 0; var l := d.length()
	if l < .01 or l > 3.0: return
	var f := d / l; var s := Vector3(f.z, 0, -f.x); var n := ceili(l / CELL * 1.5); var m := maxi(1, ceili(w / CELL * .75))
	for i in n:
		var c := a + d * (float(i) / n)
		for j in range(-m, m + 1):
			var o := float(j) / m; var q := c + s * o * w * .5
			_press(floori(q.x / CELL), floori(q.z / CELL), (.62 + soft * .35) * (1.0 - .5 * absf(o) ** 3))
