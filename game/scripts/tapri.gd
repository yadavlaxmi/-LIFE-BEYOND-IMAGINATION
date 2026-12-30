class_name Tapri
extends Node3D
## A roadside chai stall: stove, kettle, clay cups, jars, benches, a bulb and
## the chaiwala pulling tea. Its middle is the counter; customers stand at +Z.
const AT := {
	"swaroop": {"tapri": [420.4, 26.9, .997, .072], "tapri_lane": [-118.2, 187.7, -.689, -.725]},
	"kalyanpur": {"tapri_gate": [-6235.8, -3769.1, .808, -.589]}}
# Where customers go: [side, front, yaw, sitting]. Yaw 0 looks at the counter.
const SEATS := [[-1.75, 1.35, -PI / 2, true], [.55, 1.3, .1, false], [1.75, 1.0, PI / 2, true], [-.6, 1.55, -.2, false], [-1.75, .75, -PI / 2, true], [1.75, 1.6, PI / 2, true], [1.15, 2.0, .7, false], [-1.2, 2.2, -.7, false]]
var man := Human.new(); var _stream: MeshInstance3D; var _flame: OmniLight3D; var _t := 0.0
const MINE := 5                   # This seat is kept for the player.
static func places(area: String) -> Dictionary:   # In the form of the map file's places.
	var r := {}
	for id in AT.get(area, {}): var a: Array = AT[area][id]; r[id] = {"x": a[0] + a[2] * .9, "z": a[1] + a[3] * .9, "fx": a[2], "fz": a[3]}
	return r
static func seat(p: Dictionary, i: int) -> Array:   # [position, yaw, sitting]
	var f := Vector3(p.fx, 0, p.fz); var yaw := atan2(f.x, f.z); var s: Array = SEATS[i % SEATS.size()]; var o := Vector3(p.x, 0, p.z) - f * .9
	if i >= SEATS.size(): s = [sin(i * 2.4) * 2.4, 2.6, .0, false]
	return [o + Vector3(s[0], 0, s[1]).rotated(Vector3.UP, yaw), yaw + s[2], s[3]]
func _box(s: Vector3, p: Vector3, m: Material, r := Vector3.ZERO) -> MeshInstance3D:
	var b := City._box(s, m); b.position = p; b.rotation = r; add_child(b); return b
func _pot(k: String, prof: Array, m: Material, p: Vector3) -> MeshInstance3D:
	var b := MeshInstance3D.new(); b.mesh = Human._lathe(k, prof); b.material_override = m; b.position = p; add_child(b); return b
func _ready() -> void:
	var rnd := RandomNumberGenerator.new(); rnd.seed = hash(name)
	var wood := City.mat(Color(.3, .19, .11), .9); var steel := City.mat(Color(.66, .67, .68), .32, .75); var alu := City.mat(Color(.55, .55, .54), .5, .6); var black := City.mat(Color(.05, .045, .04), .8); var clay := City.mat(Color(.6, .29, .17), .95)
	var tin := City.mat(Color(.42, .4, .38), .6, .4); var tarp := City.mat(Color(.1, .24, .5), .75); tarp.cull_mode = BaseMaterial3D.CULL_DISABLED; var chai := City.mat(Color(.55, .32, .16), .25); var bamboo := City.mat(Color(.55, .43, .24), .85)
	# Counter: a painted cart with a steel top.
	_box(Vector3(2.5, .78, .7), Vector3(0, .47, 0), City.mat(Color(.16, .38, .36), .75)); _box(Vector3(2.62, .035, .84), Vector3(0, .88, 0), steel); _box(Vector3(2.5, .09, .72), Vector3(0, .1, 0), wood)
	for i in 3: _box(Vector3(.035, .72, .02), Vector3(-1.2 + i * 1.2, .48, .36), wood)
	for x in [-.6, .6]: _box(Vector3(1.05, .5, .012), Vector3(x, .5, .353), City.mat(Color(.75, .52, .14), .8))
	var sign := Label3D.new(); sign.text = "गरम चाय"; sign.font = UI.font(); sign.font_size = 64; sign.pixel_size = .0045; sign.modulate = Color(.55, .06, .05); sign.outline_size = 0; sign.position = Vector3(-.6, .52, .362); sign.visibility_range_end = 40; add_child(sign)
	var menu := Label3D.new(); menu.text = "कटिंग ₹10  कुल्हड़ ₹15\nबन मस्का ₹25  मैगी ₹45"; menu.font = UI.font(); menu.font_size = 40; menu.pixel_size = .0027; menu.modulate = Color(.12, .1, .3); menu.outline_size = 0; menu.position = Vector3(.6, .52, .362); menu.visibility_range_end = 25; add_child(menu)
	# Bamboo poles, a tin roof and a sagging tarpaulin.
	for x in [-1.5, 1.5]:
		_box(Vector3(.06, 2.5, .06), Vector3(x, 1.25, -1.15), bamboo); _box(Vector3(.06, 2.25, .06), Vector3(x, 1.12, .95), bamboo)
	for i in 17: _box(Vector3(.1, .018, 2.5), Vector3(-1.6 + i * .2, 2.42 + (.012 if i % 2 else 0.0), -.15), tin, Vector3(.115, 0, .12 if i % 2 else -.12))
	_box(Vector3(3.3, 1.5, .02), Vector3(0, 1.65, -1.18), tarp, Vector3(.03, 0, 0))
	for i in 9: _box(Vector3(.37, .3 + .06 * (i % 2), .014), Vector3(-1.48 + i * .37, 2.14, 1.09), tarp if i % 2 else City.mat(Color(.8, .78, .7), .8), Vector3(-.1, 0, 0))
	# Stove, flame, milk pan and the old kettle.
	_box(Vector3(.44, .16, .4), Vector3(-.72, .98, 0), black); _pot("chaipan", [Vector2(0, 0), Vector2(.13, 0), Vector2(.17, .1), Vector2(.185, .13), Vector2(.165, .13), Vector2(.15, .1), Vector2(0, .1)], alu, Vector3(-.72, 1.1, 0)); _pot("chaitop", [Vector2(0, .098), Vector2(.15, .1), Vector2(0, .107)], chai, Vector3(-.72, 1.1, 0))
	var fire := City.mat(Color(.3, .5, 1)); fire.emission_enabled = true; fire.emission = Color(.35, .5, 1); fire.emission_energy_multiplier = 2.5
	for i in 8: _box(Vector3(.014, .045, .014), Vector3(-.72 + cos(i * TAU / 8) * .1, 1.085, sin(i * TAU / 8) * .1), fire)
	_pot("kettle", [Vector2(0, 0), Vector2(.115, 0), Vector2(.125, .05), Vector2(.105, .13), Vector2(.06, .165), Vector2(.055, .18), Vector2(.02, .195), Vector2(.018, .215), Vector2(0, .22)], alu, Vector3(-.28, .9, .05)); _box(Vector3(.025, .025, .15), Vector3(-.28, 1.03, .19), alu, Vector3(-.75, 0, 0)); _box(Vector3(.02, .02, .2), Vector3(-.28, 1.15, .05), black)
	# Stacks of kulhads, glasses in a wire tray, biscuit jars, buns under a cover.
	for i in 14: _pot("cup", [Vector2(0, 0), Vector2(.022, 0), Vector2(.026, .03), Vector2(.034, .072), Vector2(.03, .072), Vector2(0, .01)], clay, Vector3(.02 + (i % 4) * .075, .9 + (i / 8) * .055, -.24 + (i / 4 % 2) * .078))
	var glass := City.mat(Color(.8, .85, .85, .35), .05); glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for i in 6: _pot("glass", [Vector2(0, 0), Vector2(.024, 0), Vector2(.031, .09), Vector2(.028, .09), Vector2(0, .008)], glass, Vector3(.08 + (i % 3) * .08, .9, .16 + (i / 3) * .08)); _pot("glasschai", [Vector2(0, .008), Vector2(.022, .01), Vector2(.026, .07), Vector2(0, .07)], chai, Vector3(.08 + (i % 3) * .08, .9, .16 + (i / 3) * .08))
	for i in 4:
		var at := Vector3(.52 + i * .2, .9, -.1); _pot("jar", [Vector2(0, 0), Vector2(.075, 0), Vector2(.08, .02), Vector2(.08, .2), Vector2(.06, .23), Vector2(0, .23)], glass, at); _pot("lidj", [Vector2(0, .23), Vector2(.065, .23), Vector2(.065, .26), Vector2(0, .265)], City.mat([Color(.7, .1, .1), Color(.1, .35, .6), Color(.8, .6, .1), Color(.15, .45, .2)][i], .5), at)
		for j in 5: _box(Vector3(.09, .022, .06), at + Vector3(0, .025 + j * .034, 0), City.mat([Color(.72, .48, .24), Color(.5, .3, .16), Color(.8, .62, .35), Color(.62, .36, .15)][i], .9), Vector3(0, j * .7, 0))
	for i in 6: var b := MeshInstance3D.new(); b.mesh = Human._ball("bun", Vector3(.05, .032, .05)); b.material_override = City.mat(Color(.68, .4, .16), .55); b.position = Vector3(.62 + (i % 3) * .11, .925, .18 + (i / 3) * .11); add_child(b)
	for i in 7: _box(Vector3(.055, .15, .008), Vector3(-1.05 + i * .33, 2.0, .98), City.mat([Color(.75, .1, .1), Color(.1, .4, .2), Color(.85, .65, .1), Color(.15, .2, .55)][i % 4], .35), Vector3(0, 0, rnd.randf_range(-.08, .08)))   # Sachets on a string.
	_box(Vector3(2.9, .006, .006), Vector3(0, 2.085, .98), black)
	# Water drum, bin of used cups, benches.
	_pot("drum", [Vector2(0, 0), Vector2(.26, 0), Vector2(.27, .3), Vector2(.25, .32), Vector2(.27, .34), Vector2(.26, .74), Vector2(.2, .76), Vector2(0, .76)], City.mat(Color(.12, .25, .5), .6), Vector3(1.75, 0, -.75)); _pot("bin", [Vector2(0, 0), Vector2(.15, 0), Vector2(.19, .38), Vector2(.17, .38), Vector2(0, .3)], City.mat(Color(.2, .32, .2), .8), Vector3(-1.62, 0, -.2))
	for i in 6: _pot("cup", [], clay, Vector3(-1.62 + rnd.randf_range(-.08, .08), .3, -.2 + rnd.randf_range(-.08, .08))).rotation = Vector3(rnd.randf() * 3, 0, rnd.randf() * 3)
	var body := StaticBody3D.new(); add_child(body); var solid := func(s: Vector3, p: Vector3) -> void: var c := CollisionShape3D.new(); var b := BoxShape3D.new(); b.size = s; c.shape = b; c.position = p; body.add_child(c)
	solid.call(Vector3(2.6, .95, .8), Vector3(0, .47, 0)); solid.call(Vector3(3.3, 2.4, .08), Vector3(0, 1.2, -1.2))
	for x in [-1.75, 1.75]:
		_box(Vector3(.36, .045, 1.5), Vector3(x, .45, 1.15), wood); solid.call(Vector3(.36, .47, 1.5), Vector3(x, .235, 1.15))
		for z in [.5, 1.8]: _box(Vector3(.3, .43, .05), Vector3(x, .215, z), wood)
	# Steam, a bulb, and the chaiwala.
	var st := CPUParticles3D.new(); st.amount = 16; st.lifetime = 1.7; st.position = Vector3(-.72, 1.24, 0); st.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE; st.emission_sphere_radius = .09; st.direction = Vector3.UP; st.spread = 14; st.gravity = Vector3(.05, .12, 0); st.initial_velocity_min = .22; st.initial_velocity_max = .42; st.scale_amount_curve = Effects._grow(); st.color_ramp = Effects.fade(Color(.95, .95, .95, .2)); st.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; st.visibility_range_end = 30
	var q := QuadMesh.new(); q.size = Vector2(.15, .15); var sm := City.mat(Color.WHITE, 1); sm.vertex_color_use_as_albedo = true; sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; sm.albedo_texture = Effects.soft_dot(); sm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES; q.material = sm; st.mesh = q; add_child(st)
	_flame = OmniLight3D.new(); _flame.position = Vector3(0, 1.95, .1); _flame.omni_range = 6; _flame.light_color = Color(1, .78, .45); _flame.light_energy = 0; _flame.add_to_group("night_lights"); add_child(_flame)
	var bulb := City.mat(Color(1, .9, .7)); bulb.emission_enabled = true; bulb.emission = Color(1, .8, .5); bulb.emission_energy_multiplier = 1.6; _box(Vector3(.05, .08, .05), Vector3(0, 2.02, .1), bulb); _box(Vector3(.008, .35, .008), Vector3(0, 2.22, .1), black)
	add_child(man); man.setup({"female": false, "skin": 1, "hair": 3, "style": 1, "beard": 1, "outfit": "kurta", "top": 4, "bottom": 4, "build": 1.05, "height": .98}); man.position = Vector3(-.5, 0, -.68); man.rotation.y = PI; man.pouring = true
	var g := City._box(Vector3(.34, .05, .2), Human._m(Color(.65, .12, .1), .9)); g.position = Vector3(0, .43, 0); man.chest.add_child(g)   # A red gamcha on the shoulders.
	var cup := MeshInstance3D.new(); cup.mesh = Human._lathe("mug", [Vector2(0, -.05), Vector2(.045, -.05), Vector2(.05, .05), Vector2(.044, .05), Vector2(0, -.03)]); cup.material_override = steel; cup.position = Vector3(0, -.33, -.02); cup.rotation.x = -1.4; man.fore[1].add_child(cup)
	var cup2 := cup.duplicate(); cup2.rotation.x = -1.5; man.fore[0].add_child(cup2)
	_stream = City._box(Vector3(.012, 1, .012), chai); _stream.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _stream.top_level = true; add_child(_stream); _stream.set_meta("a", cup); _stream.set_meta("b", cup2)
func _process(dt: float) -> void:
	var cam := get_viewport().get_camera_3d(); var near := cam != null and cam.global_position.distance_squared_to(global_position) < 900.0
	man.visible = near or cam != null and cam.global_position.distance_squared_to(global_position) < 8000.0; _stream.visible = false
	if not near or not is_visible_in_tree(): return
	_t += dt
	if _t > 9.0: _t = 0.0; man.pouring = not man.pouring
	if man.pouring:
		var a: Vector3 = _stream.get_meta("a").global_position; var b: Vector3 = _stream.get_meta("b").global_position; var l := a.distance_to(b); _stream.visible = a.y > b.y + .12
		_stream.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, (a - b).normalized())) * Basis.from_scale(Vector3(1, l, 1)), (a + b) / 2)
