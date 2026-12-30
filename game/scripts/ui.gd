class_name UI
extends CanvasLayer
## All 2D screens. Every button here calls a real command.
signal new_game(character: Dictionary)
signal load_slot(slot: String)
signal save_slot(slot: String)
signal to_menu
signal travel(place: String)
signal rescue(vehicle: int)
signal closed
const INK := Color(.05, .075, .12, .96); const AMBER := Color(.96, .65, .16); const PALE := Color(.92, .93, .9); const DIM := Color(.62, .67, .72)
static var _font: Font
var root := Control.new()
var hud := Control.new()
var screen: Control                # The open screen, if any.
var kind := ""
var prompt := Label.new(); var clock := Label.new(); var money := Label.new(); var doing := Label.new(); var tip := Label.new(); var dash := Label.new()
var bars := {}
var toasts := VBoxContainer.new()
var mini := MiniMap.new()
var fade := ColorRect.new()
var world: Node                    # main.gd
var way := Label.new(); var stars := Control.new(); var ring := PanelContainer.new(); var ring_name := Label.new(); var aim := Label.new(); var _red := ColorRect.new(); var _ring_t := 0.0

static func font() -> Font:
	if _font == null:
		# Bundled, because a browser has no system fonts.
		var a: FontFile = load("res://fonts/NotoSans-Regular.ttf"); var b: FontFile = load("res://fonts/NotoSansDevanagari-Regular.ttf")
		a.fallbacks = [b]; _font = a
	return _font
static func sb(c: Color, r := 8, pad := 12, border := Color.TRANSPARENT) -> StyleBoxFlat:
	var s := StyleBoxFlat.new(); s.bg_color = c; s.set_corner_radius_all(r); s.set_content_margin_all(pad)
	if border.a > 0: s.set_border_width_all(1); s.border_color = border
	return s
func _ready() -> void:
	var t := Theme.new(); t.default_font = font(); t.default_font_size = 16
	t.set_stylebox("normal", "Button", sb(Color(.13, .18, .26), 6, 10)); t.set_stylebox("hover", "Button", sb(Color(.2, .27, .38), 6, 10)); t.set_stylebox("pressed", "Button", sb(AMBER.darkened(.3), 6, 10)); t.set_stylebox("focus", "Button", sb(Color(0, 0, 0, 0), 6, 10, AMBER)); t.set_stylebox("disabled", "Button", sb(Color(.1, .12, .16), 6, 10))
	t.set_stylebox("panel", "PanelContainer", sb(INK, 12, 20)); t.set_stylebox("normal", "LineEdit", sb(Color(.09, .12, .18), 6, 10, Color(.3, .36, .45))); t.set_stylebox("focus", "LineEdit", sb(Color(.09, .12, .18), 6, 10, AMBER))
	t.set_color("font_color", "Label", PALE); t.set_constant("separation", "VBoxContainer", 8); t.set_constant("separation", "HBoxContainer", 10)
	root.theme = t; root.set_anchors_preset(Control.PRESET_FULL_RECT); root.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(root)
	_hud()
	fade.color = Color(0, 0, 0, 0); fade.set_anchors_preset(Control.PRESET_FULL_RECT); fade.mouse_filter = Control.MOUSE_FILTER_IGNORE; root.add_child(fade)
	Sim.refreshed.connect(_update); Sim.event.connect(func(e): if e.type != "call": toast(e.text, e.type))
# --- small builders ---
func lab(p: Node, t: String, size := 16, c := PALE, wrap := false) -> Label:
	var l := Label.new(); l.text = t; l.add_theme_font_size_override("font_size", size); l.add_theme_color_override("font_color", c)
	if wrap: l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.add_child(l); return l
func btn(p: Node, t: String, f: Callable, on := true) -> Button:
	var b := Button.new(); b.text = t; b.disabled = not on; b.pressed.connect(func(): Sfx.play("click", -14); f.call()); p.add_child(b); return b
func opt(p: Node, items: Array, sel := 0) -> OptionButton:
	var o := OptionButton.new(); for i in items: o.add_item(str(i))
	o.select(sel); p.add_child(o); return o
func open(k: String, title: String, size := Vector2(760, 560), right := false) -> VBoxContainer:
	shut(false); kind = k
	screen = Control.new(); screen.set_anchors_preset(Control.PRESET_FULL_RECT); root.add_child(screen); root.move_child(fade, -1)
	var pc := PanelContainer.new(); pc.custom_minimum_size = size; screen.add_child(pc)
	pc.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT if right else Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE, 24 if right else 0)
	pc.grow_vertical = Control.GROW_DIRECTION_BOTH; pc.grow_horizontal = Control.GROW_DIRECTION_BEGIN if right else Control.GROW_DIRECTION_BOTH
	toasts.offset_left = -838 if right else -358; toasts.offset_right = -498 if right else -18   # Keep messages beside the phone.
	var v := VBoxContainer.new(); pc.add_child(v)
	if title != "": lab(v, title, 26, AMBER)
	if Sim.running: hud.modulate.a = 0.0 if k in ["map", "pause", "slots", "settings", "controls"] else 1.0
	return v
func scroll(p: Node) -> VBoxContainer:
	var s := ScrollContainer.new(); s.size_flags_vertical = Control.SIZE_EXPAND_FILL; s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; p.add_child(s)
	var v := VBoxContainer.new(); v.size_flags_horizontal = Control.SIZE_EXPAND_FILL; s.add_child(v); return v
func shut(tell := true) -> void:
	if screen: screen.queue_free(); screen = null
	kind = ""; hud.modulate.a = 1.0; toasts.offset_left = -358; toasts.offset_right = -18
	if tell: closed.emit()
func black(t := .35) -> void: var w := create_tween(); w.tween_property(fade, "color:a", 1.0, t); await w.finished
func clear(t := .5) -> void: var w := create_tween(); w.tween_property(fade, "color:a", 0.0, t); await w.finished
func toast(t: String, type := "info") -> void:
	var p := PanelContainer.new(); p.add_theme_stylebox_override("panel", sb(INK, 8, 10, {"bank": Color(.4, .75, .5), "job": AMBER, "message": Color(.4, .65, .95), "social": Color(.9, .5, .6), "police": Color(1, .25, .2)}.get(type, Color(.4, .45, .5)))); p.custom_minimum_size.x = 340
	lab(p, t, 15, PALE, true); toasts.add_child(p)
	if toasts.get_child_count() > 5: toasts.get_child(0).queue_free()
	if type != "info": Sfx.play("coin" if type == "bank" else "notify", -12)
	var w := create_tween(); w.tween_interval(6.0); w.tween_property(p, "modulate:a", 0.0, .6); w.tween_callback(p.queue_free)
func say_result(r: Dictionary) -> void: if r.get("msg", "") != "": toast(r.msg, "info")
# --- HUD ---
func _hud() -> void:
	hud.set_anchors_preset(Control.PRESET_FULL_RECT); hud.mouse_filter = Control.MOUSE_FILTER_IGNORE; root.add_child(hud); hud.visible = false
	var tl := PanelContainer.new(); tl.add_theme_stylebox_override("panel", sb(INK, 10, 12)); tl.position = Vector2(18, 18); hud.add_child(tl)
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 3); tl.add_child(v)
	for l in [clock, money, doing]: v.add_child(l)
	clock.add_theme_font_size_override("font_size", 18); clock.add_theme_color_override("font_color", AMBER); doing.add_theme_color_override("font_color", DIM); doing.add_theme_font_size_override("font_size", 14)
	var bl := PanelContainer.new(); bl.add_theme_stylebox_override("panel", sb(INK, 10, 12)); hud.add_child(bl); bl.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_MINSIZE, 18); bl.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var g := GridContainer.new(); g.columns = 2; bl.add_child(g)
	for k in [["health", Color(.85, .3, .3)], ["energy", Color(.95, .75, .25)], ["hunger", Color(.9, .5, .25)], ["thirst", Color(.35, .65, .95)], ["happiness", Color(.85, .5, .75)], ["hygiene", Color(.4, .8, .7)]]:
		lab(g, k[0].capitalize(), 13, DIM); var b := ProgressBar.new(); b.custom_minimum_size = Vector2(130, 9); b.show_percentage = false; b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		b.add_theme_stylebox_override("background", sb(Color(1, 1, 1, .1), 4, 0)); b.add_theme_stylebox_override("fill", sb(k[1], 4, 0)); g.add_child(b); bars[k[0]] = b
	mini.custom_minimum_size = Vector2(190, 190); hud.add_child(mini); mini.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 18)
	toasts.custom_minimum_size.x = 340; hud.add_child(toasts); toasts.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 18); toasts.offset_top = 222; toasts.offset_bottom = 222; toasts.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	hud.add_child(prompt); prompt.add_theme_font_size_override("font_size", 20); prompt.add_theme_stylebox_override("normal", sb(INK, 8, 12)); prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM); prompt.grow_horizontal = Control.GROW_DIRECTION_BOTH; prompt.offset_top = -120; prompt.offset_bottom = -80
	hud.add_child(tip); tip.add_theme_font_size_override("font_size", 15); tip.add_theme_color_override("font_outline_color", Color.BLACK); tip.add_theme_constant_override("outline_size", 5); tip.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM); tip.grow_horizontal = Control.GROW_DIRECTION_BOTH; tip.offset_top = -46
	hud.add_child(dash); dash.add_theme_font_size_override("font_size", 22); dash.add_theme_stylebox_override("normal", sb(INK, 10, 14)); dash.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; dash.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 18); dash.grow_horizontal = Control.GROW_DIRECTION_BEGIN; dash.grow_vertical = Control.GROW_DIRECTION_BEGIN; dash.visible = false
	# The way to go, how wanted you are, and an incoming call.
	hud.add_child(way); way.add_theme_font_size_override("font_size", 19); way.add_theme_stylebox_override("normal", sb(INK, 8, 10)); way.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP); way.grow_horizontal = Control.GROW_DIRECTION_BOTH; way.offset_top = 18; way.visible = false
	hud.add_child(stars); stars.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP); stars.position.y += 74; stars.visible = false; stars.draw.connect(func():
		var n := int(Sim.snap.get("stars", 0)); var on := fmod(Time.get_ticks_msec() / 1000.0, .8) < .5
		for i in 3:
			var p := PackedVector2Array(); for k in 10: p.append(Vector2((i - 1) * 40, 18) + Vector2.UP.rotated(k * PI / 5) * (17.0 if k % 2 == 0 else 7.0))
			stars.draw_colored_polygon(p, (Color(1, .8, .2) if on else Color(1, .35, .25)) if i < n else Color(0, 0, 0, .45)))
	hud.add_child(ring); ring.add_theme_stylebox_override("panel", sb(INK, 14, 16, Color(.4, .85, .5))); ring.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT, Control.PRESET_MODE_MINSIZE, 18); ring.offset_top -= 60; ring.visible = false
	var rv := VBoxContainer.new(); ring.add_child(rv); lab(rv, "Incoming call", 14, DIM); rv.add_child(ring_name); ring_name.add_theme_font_size_override("font_size", 24); lab(rv, "P   Answer      O   Decline", 17, Color(.5, .95, .6))
	hud.add_child(aim); aim.add_theme_stylebox_override("normal", sb(INK, 6, 8, AMBER)); aim.visible = false
	_red.color = Color(.7, 0, 0, 0); _red.set_anchors_preset(Control.PRESET_FULL_RECT); _red.mouse_filter = Control.MOUSE_FILTER_IGNORE; hud.add_child(_red)
	set_prompt("")
func flash() -> void: _red.color.a = .32; create_tween().tween_property(_red, "color:a", 0.0, .45)
func _process(dt: float) -> void:
	if not hud.visible or not Sim.snap.started: return
	stars.visible = Sim.snap.get("stars", 0) > 0; if stars.visible: stars.queue_redraw()
	var g: Guide = world.nav; way.visible = g.on and screen == null; if g.on: way.text = "%s   %s" % [g.title, Guide.far(g.left)]
	var c: Variant = Sim.snap.get("call"); ring.visible = c != null; _ring_t -= dt
	if c != null:
		ring_name.text = c.name; ring.rotation = sin(Time.get_ticks_msec() * .04) * .008
		if _ring_t < 0: _ring_t = 2.4; Sfx.play("ring", -13)
func set_prompt(t: String) -> void: prompt.text = t; prompt.visible = t != "" and screen == null
static func rs(n: Variant) -> String:
	var s := str(absi(int(n))); var out := s.right(3); s = s.left(-3)
	while s.length() > 0: out = s.right(2) + "," + out; s = s.left(-2) if s.length() > 2 else ""
	return ("-" if int(n) < 0 else "") + "₹" + out
func date() -> String:
	var u := Time.get_unix_time_from_datetime_string("2027-01-04") + int(Sim.snap.day) * 86400; var d := Time.get_datetime_dict_from_unix_time(u)
	return "%s %d %s" % [["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"][d.weekday], d.day, ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"][d.month - 1]]
func _update() -> void:
	var s: Dictionary = Sim.snap
	if not s.started: return
	clock.text = "%02d:%02d   %s   %s" % [int(s.tod) / 60, int(s.tod) % 60, date(), s.weather.capitalize()]
	money.text = "Cash %s    Bank %s" % [rs(s.player.cash), rs(s.player.bank)]
	doing.text = s.player.job.title + ", " + s.player.job.company if s.player.job != null else "No job"
	for k in bars: bars[k].value = s.player.needs[k]
	tip.text = ("Idea: " + s.suggestions[0].text) if s.suggestions.size() > 0 else ""
# --- menus ---
func main_menu() -> void:
	hud.visible = false; var v := open("menu", "", Vector2(380, 0))
	lab(v, "KS-1", 64, AMBER).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; lab(v, "Kanpur Life: Beyond Imagination", 17, PALE).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(HSeparator.new())
	btn(v, "New game", creator)
	var best := ""; var t := 0
	for s in ["auto", "1", "2", "3"]: if FileAccess.file_exists(Sim.slot_path(s)) and FileAccess.get_modified_time(Sim.slot_path(s)) >= t: t = FileAccess.get_modified_time(Sim.slot_path(s)); best = s
	btn(v, "Continue", func(): load_slot.emit(best), best != ""); btn(v, "Load game", func(): slots(false, main_menu)); btn(v, "Settings", func(): settings(main_menu)); btn(v, "Controls", func(): controls(main_menu))
	if not OS.has_feature("web"): btn(v, "Exit", func(): get_tree().quit())
	lab(v, "Map data © OpenStreetMap contributors (ODbL).\nAll people and interiors are fictional.", 12, DIM).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
func pause() -> void:
	var v := open("pause", "Paused", Vector2(340, 0))
	btn(v, "Resume", shut); btn(v, "Save game", func(): slots(true, pause)); btn(v, "Load game", func(): slots(false, pause)); btn(v, "Settings", func(): settings(pause)); btn(v, "Controls", func(): controls(pause)); btn(v, "Main menu (saves first)", func(): to_menu.emit())
	if not OS.has_feature("web"): btn(v, "Exit game (saves first)", func(): save_slot.emit("auto"); get_tree().quit())
func slots(saving: bool, back: Callable) -> void:
	var v := open("slots", "Save game" if saving else "Load game", Vector2(560, 0))
	for s in ["1", "2", "3"] if saving else ["auto", "1", "2", "3"]:
		var i := Sim.slot_info(s); var t: String = ("Autosave" if s == "auto" else "Slot " + s) + ":  " + ("empty" if i.is_empty() else "%s, %s" % [i.name, i.stamp])
		btn(v, t, func(): (save_slot if saving else load_slot).emit(s); if saving: slots(true, back), saving or not i.is_empty())
	btn(v, "Back", back)
func controls(back: Callable) -> void:
	var v := open("controls", "Controls", Vector2(560, 0)); v.add_theme_constant_override("separation", 3)
	for k in [["W A S D", "Walk"], ["Shift", "Run"], ["Space", "Jump"], ["Mouse, wheel", "Look, zoom"], ["E", "Talk, use, enter, get in or out"], ["Left click or Q", "Punch"], ["F", "Kick"], ["Right click or C", "Block"], ["G", "Take someone's bike or scooter"], ["Z", "Show the mouse arrow and click on things"], ["M", "Map: click where you want to go"], ["T, N", "Auto-rickshaw there, clear the route"], ["P, O", "Answer a call, decline it"], ["Tab", "Phone"], ["B", "Say namaste"], ["W A S D, Space", "Drive, handbrake"], ["H, L, X", "Horn, headlight, get off"], ["V", "First or third person"], ["Esc", "Pause, close"]]: var h := HBoxContainer.new(); v.add_child(h); lab(h, k[0], 15, AMBER).custom_minimum_size.x = 180; lab(h, k[1], 15)
	btn(v, "Back", back)
func settings(back: Callable) -> void:
	var v := open("settings", "Settings", Vector2(460, 0)); var ks := Settings.PRESETS.keys()
	lab(v, "Graphics quality"); var q := opt(v, ks.map(func(k): return k.capitalize()), ks.find(Settings.quality)); q.item_selected.connect(func(i): Settings.quality = ks[i]; Settings.store())
	lab(v, "Sound volume"); var s := HSlider.new(); s.max_value = 1; s.step = .05; s.value = Settings.volume; v.add_child(s); s.value_changed.connect(func(x): Settings.volume = x; Settings.store())
	lab(v, "Mouse sensitivity"); var m := HSlider.new(); m.min_value = .05; m.max_value = .8; m.step = .05; m.value = Settings.sensitivity; v.add_child(m); m.value_changed.connect(func(x): Settings.sensitivity = x; Settings.store())
	var c := CheckBox.new(); c.text = "Full screen"; c.button_pressed = Settings.fullscreen; v.add_child(c); c.toggled.connect(func(x): Settings.fullscreen = x; Settings.store())
	var mb := CheckBox.new(); mb.text = "Motion blur"; mb.button_pressed = Settings.motion_blur; v.add_child(mb); mb.toggled.connect(func(x): Settings.motion_blur = x; Settings.store()); btn(v, "Back", back)
func creator() -> void:
	var v := open("creator", "Create your character", Vector2(860, 600)); var h := HBoxContainer.new(); h.size_flags_vertical = Control.SIZE_EXPAND_FILL; v.add_child(h)
	var vc := SubViewportContainer.new(); vc.stretch = true; vc.custom_minimum_size = Vector2(300, 440); h.add_child(vc); var vp := SubViewport.new(); vp.own_world_3d = true; vp.msaa_3d = Viewport.MSAA_4X; vc.add_child(vp)
	var hu := Human.new(); hu.rotation.y = PI + .25; vp.add_child(hu); var cam := Camera3D.new(); cam.position = Vector3(0, 1.1, 2.9); cam.fov = 42; cam.rotation.x = -.05; vp.add_child(cam); var li := DirectionalLight3D.new(); li.rotation = Vector3(-.6, .5, 0); vp.add_child(li)
	var e := WorldEnvironment.new(); e.environment = Environment.new(); e.environment.background_mode = Environment.BG_COLOR; e.environment.background_color = Color(.16, .22, .3); e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.environment.ambient_light_color = Color.WHITE; e.environment.ambient_light_energy = .5; vp.add_child(e)
	var s := scroll(h); s.get_parent().size_flags_horizontal = Control.SIZE_EXPAND_FILL; var g := GridContainer.new(); g.columns = 2; g.size_flags_horizontal = Control.SIZE_EXPAND_FILL; s.add_child(g)
	lab(g, "Name"); var nm := LineEdit.new(); nm.max_length = 40; nm.placeholder_text = "Your name"; nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL; g.add_child(nm)
	lab(g, "Age"); var ag := SpinBox.new(); ag.min_value = 18; ag.max_value = 70; ag.value = 23; g.add_child(ag)
	var L := {}; for r in [["body", "Body", ["Man", "Woman"]], ["skin", "Skin tone", [1, 2, 3, 4, 5]], ["style", "Hairstyle", [1, 2, 3]], ["hair", "Hair colour", ["Black", "Dark brown", "Brown", "Grey"]], ["beard", "Facial hair", ["None", "Moustache", "Beard"]], ["outfit", "Clothes", ["Shirt", "Kurta", "T-shirt", "Saree", "Salwar suit"]], ["top", "Main colour", ["Red", "Blue", "Marigold", "Green", "White", "Purple", "Charcoal", "Pink", "Sky", "Khaki"]], ["bottom", "Second colour", ["Red", "Blue", "Marigold", "Green", "White", "Purple", "Charcoal", "Pink", "Sky", "Khaki"]], ["build", "Build", ["Slim", "Average", "Broad"]], ["height", "Height", ["Short", "Average", "Tall"]]]:
		lab(g, r[1]); L[r[0]] = opt(g, r[2], {"skin": 2, "bottom": 6, "top": 1, "build": 1, "height": 1}.get(r[0], 0))
	var ks: Array = Sim.content.education.keys(); lab(g, "Education"); var ed := opt(g, ks.map(func(k): return Sim.content.education[k].name), 2)
	lab(g, "Background"); var bg := opt(g, Sim.content.backgrounds.map(func(b): return b.name)); lab(g, "Personality"); var pers := ["calm", "outgoing", "ambitious", "curious"]; var pe := opt(g, pers.map(func(x): return x.capitalize()))
	lab(g, "Interests"); var it := GridContainer.new(); it.columns = 2; g.add_child(it); var boxes := []; for x in Sim.content.interests: var c := CheckBox.new(); c.text = x.capitalize(); c.set_meta("v", x); it.add_child(c); boxes.append(c)
	var info := lab(s, "", 14, DIM, true)
	var look := func() -> Dictionary: return {"female": L.body.selected == 1, "skin": L.skin.selected, "style": L.style.selected, "hair": L.hair.selected, "beard": L.beard.selected, "outfit": Human.OUTFITS[L.outfit.selected], "top": L.top.selected, "bottom": L.bottom.selected, "build": [.9, 1.0, 1.14][L.build.selected], "height": [.93, 1.0, 1.06][L.height.selected]}
	var up := func(_i = 0) -> void: hu.setup(look.call()); var b: Dictionary = Sim.content.backgrounds[bg.selected]; info.text = "%s Starts with %s cash and %s in the bank." % [b.desc, rs(b.cash), rs(b.bank)]
	for o in L.values() + [bg]: o.item_selected.connect(up)
	up.call(); var err := lab(v, "", 15, Color(1, .5, .4)); var f := HBoxContainer.new(); v.add_child(f); btn(f, "Back", main_menu)
	btn(f, "Start your life", func():
		var c := {"name": nm.text.strip_edges(), "age": int(ag.value), "look": look.call(), "education": ks[ed.selected], "background": Sim.content.backgrounds[bg.selected].id, "personality": pers[pe.selected], "interests": boxes.filter(func(b): return b.button_pressed).map(func(b): return b.get_meta("v"))}
		if c.name == "": err.text = "Enter a name first."; nm.grab_focus(); return
		new_game.emit(c))
	nm.grab_focus()
func choose(title: String, items: Array, note := "") -> void:   # items: [text, callable, enabled]
	var v := open("choose", title, Vector2(460, 0)); if note != "": lab(v, note, 14, DIM, true)
	var s := v
	if items.size() > 9: s = scroll(v); s.get_parent().custom_minimum_size.y = 420
	for i in items: btn(s, i[0], i[1], i[2] if i.size() > 2 else true)
	btn(v, "Close", shut)
# --- conversation, also used for interviews ---
func talk(name: String, sub: String, first: String, send: Callable, mode := "talk", extra := []) -> void:
	var v := open(mode, name, Vector2(720, 330)); var pc: Control = v.get_parent(); pc.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 20); pc.grow_vertical = Control.GROW_DIRECTION_BEGIN
	lab(v, sub, 14, DIM); var log := scroll(v); log.get_parent().custom_minimum_size.y = 170; var sc: ScrollContainer = log.get_parent()
	var put := func(who: String, t: String, c: Color) -> void:
		lab(log, (who + ": " if who != "" else "") + t, 17, c, true); await get_tree().process_frame; await get_tree().process_frame
		if is_instance_valid(sc): sc.scroll_vertical = 99999
	put.call(name.get_slice(" ", 0), first, PALE); var h := HBoxContainer.new(); v.add_child(h)
	if extra.size() > 0:
		var hx := HBoxContainer.new(); v.add_child(hx); v.move_child(hx, -2); for x in extra: btn(hx, x[0], x[1])
	var ed := LineEdit.new(); ed.placeholder_text = "Type in English, Hindi or Hinglish, then press Enter"; ed.max_length = 300; ed.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(ed)
	var busy := [false]
	var go := func(_t = "") -> void:
		var t := ed.text.strip_edges(); if t == "" or busy[0]: return
		busy[0] = true; ed.text = ""; put.call("You", t, Color(.65, .82, 1)); await send.call(t, put); busy[0] = false; if is_instance_valid(ed): ed.grab_focus()
	ed.text_submitted.connect(go); ed.keep_editing_on_text_submit = true; btn(h, "Say", go); btn(h, "Leave", shut); ed.grab_focus.call_deferred()
# --- phone ---
func phone(app := "") -> void:
	var v := open("phone", {"": "Phone"}.get(app, app), Vector2(430, 640), true); var s: Dictionary = Sim.snap; var p: Dictionary = s.player; var b := scroll(v)
	match app:
		"":
			for a in ["Jobs", "Bank", "Contacts", "Messages", "Plans", "Vehicles", "Business", "Me", "News", "Notes"]:
				var n := {"Messages": s.messages.size(), "Plans": s.invites.filter(func(i): return i.status == "pending").size()}.get(a, 0) as int; btn(b, a + ("  (%d)" % n if n > 0 else ""), func(): phone(a)).alignment = HORIZONTAL_ALIGNMENT_LEFT
			btn(b, "Map: choose where to go", map).alignment = HORIZONTAL_ALIGNMENT_LEFT
		"Jobs":
			if p.job != null:
				lab(b, "%s at %s" % [p.job.title, p.job.company], 18, AMBER); lab(b, "%s a month. Starts %d:00, %d hours, Monday to Saturday.\nPerformance %d of 100. Missed days: %d." % [rs(p.job.salary), p.job.start, p.job.hours, p.job.performance, p.job.missed], 14, DIM, true)
				btn(b, "Resign", func(): choose("Resign from this job?", [["Yes, resign", func(): say_result(Sim.cmd("resign")); phone("Jobs")]]))
			for a in p.applications:
				if a.status == "interview": lab(b, "Interview: %s, %s" % [a.title, a.when], 15, AMBER, true)
				if a.status == "offer":
					lab(b, "Offer: %s at %s, %s a month" % [a.title, a.company, rs(a.salary)], 16, Color(.5, .9, .6), true); var h := HBoxContainer.new(); b.add_child(h); var c: String = a.career
					btn(h, "Accept", func(): say_result(Sim.cmd("offer", {"career": c, "action": "accept"})); phone("Jobs")); btn(h, "Decline", func(): say_result(Sim.cmd("offer", {"career": c, "action": "decline"})); phone("Jobs"))
					var ask := SpinBox.new(); ask.max_value = 500000; ask.step = 500; ask.value = a.salary * 1.08; h.add_child(ask); btn(h, "Ask for this", func(): say_result(Sim.cmd("offer", {"career": c, "action": "negotiate", "amount": int(ask.value)})); phone("Jobs"), not a.negotiated)
			var f := LineEdit.new(); f.placeholder_text = "Search jobs"; b.add_child(f); var list := VBoxContainer.new(); b.add_child(list); var all: Array = Sim.cmd("jobs").jobs
			var show := func(q := "") -> void:
				for x in list.get_children(): x.queue_free()
				for j in all:
					if q != "" and not (j.name + j.company + j.levels[0]).to_lower().contains(q.to_lower()): continue
					list.add_child(HSeparator.new()); lab(list, "%s, %s" % [j.levels[0], j.company], 17, PALE, true); lab(list, "%s a month. Needs %s, %s. Your skill match: %d%%" % [rs(j.salary), Sim.content.education[j.education].name, ", ".join(j.skills.keys().map(func(k): return "%s %d" % [Sim.content.skills[k].to_lower(), j.skills[k]])), j.fit], 13, DIM, true)
					btn(list, "Apply", func(): say_result(Sim.cmd("apply", {"career": j.id})); phone("Jobs"))
			f.text_changed.connect(show); show.call()
		"Bank":
			lab(b, rs(p.bank), 34, AMBER); lab(b, "Cash in hand: %s. Use the ATM at the bank to move cash." % rs(p.cash), 14, DIM, true); lab(b, "Rent and bills: %s every Monday." % rs(p.rent), 14, DIM)
			if p.rent_due > 0: lab(b, "Overdue rent: " + rs(p.rent_due), 16, Color(1, .5, .4)); btn(b, "Pay overdue rent", func(): say_result(Sim.cmd("pay_rent")); phone("Bank"))
			var inc := 0
			var ex := 0
			for t in s.transactions:
				if t.why.begins_with("Cash "): continue
				if t.amount > 0: inc += int(t.amount)
				else: ex -= int(t.amount)
			lab(b, "Money in %s, money out %s" % [rs(inc), rs(ex)], 15); var ts: Array = s.transactions.duplicate(); ts.reverse()
			for t in ts.slice(0, 40): lab(b, "%s   %s\n%s, %s" % [rs(t.amount), t.why, t.at, t.account], 14, Color(.55, .9, .65) if t.amount > 0 else PALE, true)
		"Contacts":
			if s.contacts.is_empty(): lab(b, "You haven't met anyone yet. Walk up to someone and press E.", 15, DIM, true)
			for c in s.contacts:
				lab(b, "%s, %s" % [c.name, c.job], 17, AMBER if c.contact else PALE, true); lab(b, "Trust %d   Friendship %d   Respect %d%s" % [c.trust, c.friendship, c.respect, "" if c.contact else "   (no number yet)"], 14, DIM)
				if c.get("bond", "") != "": lab(b, c.bond + ".", 13, Color(.95, .7, .75), true)
				if c.contact:
					var h := HBoxContainer.new(); b.add_child(h); var cid := int(c.id); btn(h, "Call", func(): world.call_up(cid)); var w: Dictionary = world.whereabouts(cid)
					if w.where != "": btn(h, "Go to them", func(): world.nav.to_place(w.where); shut()); lab(b, w.text, 13, DIM, true)
				if c.memories.size() > 0: lab(b, "Remembers: " + "; ".join(c.memories.slice(-3).map(func(m): return m.text)), 13, DIM, true)
		"Messages":
			var ms: Array = s.messages.duplicate(); ms.reverse(); if ms.is_empty(): lab(b, "No messages. People write once you have their number and they like you.", 15, DIM, true)
			for m in ms: lab(b, m.from + ", " + m.at, 13, AMBER); lab(b, m.text, 16, PALE, true)
			if s.invites.any(func(i): return i.status == "pending"): btn(b, "Answer invitations", func(): phone("Plans"))
		"Plans":
			var iv: Array = s.invites.duplicate(); iv.reverse(); if iv.is_empty(): lab(b, "Nothing planned. Ask someone you know to meet for chai.", 15, DIM, true)
			for i in iv:
				lab(b, "%s: %s\n%s (%s)" % [i.who, Sim.place(i.place).name, i.when, i.status], 16, PALE, true)
				if i.status == "pending": var h := HBoxContainer.new(); b.add_child(h); btn(h, "Accept", func(): say_result(Sim.cmd("invite_reply", {"invite": i.id, "accept": true})); phone("Plans")); btn(h, "Decline", func(): say_result(Sim.cmd("invite_reply", {"invite": i.id, "accept": false})); phone("Plans"))
		"Vehicles":
			if s.vehicles.is_empty(): lab(b, "You have no vehicle. Gumti Motors sells and rents them.", 15, DIM, true)
			for x in s.vehicles:
				lab(b, x.name + (" (rented)" if x.rented_until != null else ""), 18, AMBER); lab(b, "Petrol %.1f of %d litres. Condition %d of 100. %.1f km driven.%s" % [x.fuel, x.tank, x.condition, x.km, " Parked on a main road!" if x.on_road else ""], 14, DIM, true)
				if x.get("stolen", false): lab(b, "This is not yours.", 14, Color(1, .5, .4)); btn(b, "Give it back to its owner", func(): world.give_back(int(x.id)); phone("Vehicles"))
				else: btn(b, "Bring it here with a litre of petrol, ₹300", func(): rescue.emit(int(x.id)))
				btn(b, "Show the way to it", func(): world.nav.to_point(Vector3(x.x, 0, x.z), x.name); shut())
		"Business": business(b, s.business)
		"Me":
			lab(b, "%s, %d" % [p.name, p.age], 20, AMBER); lab(b, "%s. Reputation %d, confidence %d." % [Sim.content.education[p.education].name, p.reputation, p.confidence], 14, DIM, true)
			for k in p.skills: var h := HBoxContainer.new(); b.add_child(h); lab(h, Sim.content.skills[k], 15).custom_minimum_size.x = 170; var pb := ProgressBar.new(); pb.value = p.skills[k]; pb.custom_minimum_size = Vector2(170, 16); h.add_child(pb)
			for c in p.career_log: lab(b, "%s at %s, %s %s" % [c.title, c.company, c.why, c.end], 13, DIM, true)
		"News": var l: Array = s.log.duplicate(); l.reverse(); for x in l: lab(b, x.at, 12, DIM); lab(b, x.text, 15, PALE, true)
		"Notes":
			var e := LineEdit.new(); e.placeholder_text = "Write a note"; e.max_length = 400; b.add_child(e); var ok := func(_t = "") -> void: say_result(Sim.cmd("note", {"text": e.text})); phone("Notes")
			e.text_submitted.connect(ok); btn(b, "Save note", ok); var n: Array = s.notes.duplicate(); n.reverse(); for x in n: lab(b, x.at, 12, DIM); lab(b, x.text, 15, PALE, true)
	var h := HBoxContainer.new(); v.add_child(h); if app != "": btn(h, "Back", phone)
	btn(h, "Close (Tab)", shut)
func num(p: Node, t: String, lo: int, hi: int, val: int, step := 1) -> SpinBox:
	var h := HBoxContainer.new(); p.add_child(h); lab(h, t, 15).custom_minimum_size.x = 150; var x := SpinBox.new(); x.min_value = lo; x.max_value = hi; x.step = step; x.value = val; h.add_child(x); return x
func business(b: Node, z: Variant) -> void:
	if z == null: lab(b, "You don't run a business. Look for a green TO LET sign: by Moti Jheel, in Gumti market, in the coaching lane, or by the IIT gate.", 15, DIM, true); return
	var run := func(c: String, a := {}) -> void: say_result(Sim.cmd(c, a)); phone("Business")
	lab(b, z.name, 20, AMBER); lab(b, "Till %s.  Stock %d servings.  Customers %d%% happy." % [rs(z.till), z.stock, z.satisfaction], 15, PALE, true)
	lab(b, "Today: %d served, %d turned away, %s sales." % [z.today.served, z.today.lost, rs(z.today.sales)], 14, DIM, true)
	if z.staff.is_empty(): lab(b, "Nobody is serving. Hire someone, or serve at the counter yourself.", 14, Color(1, .6, .4), true)
	var q := num(b, "Buy servings, ₹14", 20, 600, 100, 20); btn(b, "Buy stock", func(): run.call("biz_stock", {"units": int(q.value)}))
	var pr := num(b, "Price of a serving", 10, 100, z.price); var o := num(b, "Opens at", 5, 22, z.open); var k := num(b, "Closes at", 7, 24, z.close); var on := CheckBox.new(); on.text = "Open for business"; on.button_pressed = z.trading; b.add_child(on)
	btn(b, "Save price and hours", func(): run.call("biz_set", {"price": int(pr.value), "open": int(o.value), "close": int(k.value), "trading": on.button_pressed}))
	var m := num(b, "Money", 100, 500000, maxi(100, int(z.till)), 100); var h := HBoxContainer.new(); b.add_child(h); btn(h, "Take from till", func(): run.call("biz_take", {"amount": int(m.value)}), z.till > 0); btn(h, "Put into till", func(): run.call("biz_add", {"amount": int(m.value)}))
	btn(b, "Put up posters, ₹600 for 3 days", func(): run.call("biz_ad"), z.ad_until <= Sim.snap.minute)
	lab(b, "Staff, ₹450 a day each", 17, AMBER); for w in z.staff: btn(b, "Let %s go" % w.name, func(): choose("Let %s go?" % w.name, [["Yes, let them go", func(): run.call("biz_fire", {"id": int(w.id)})]]))
	if z.staff.size() < 3: for c in Sim.cmd("biz_candidates").people: btn(b, "Hire %s, %s, %s" % [c.name, c.job, c.style], func(): run.call("biz_hire", {"id": int(c.id)}))
	lab(b, "Last days", 17, AMBER); var hs: Array = z.history.duplicate(); hs.reverse(); for d in hs.slice(0, 7): lab(b, "Day %d: %s sales, %s %s" % [d.day, rs(d.sales), "loss" if d.profit < 0 else "profit", rs(absi(int(d.profit)))], 14, DIM)
	btn(b, "Close the cafe for good", func(): choose("Close the cafe for good?", [["Yes, close it", func(): run.call("biz_close")]], "You get the till money back, but not the deposit."))
func ask(title: String, note: String, hint: String, ok_text: String, cb: Callable) -> void:
	var v := open("ask", title, Vector2(480, 0)); lab(v, note, 15, DIM, true); var e := LineEdit.new(); e.max_length = 24; e.placeholder_text = hint; v.add_child(e); var go := func(_t = "") -> void: if e.text.strip_edges() != "": cb.call(e.text.strip_edges())
	e.text_submitted.connect(go); btn(v, ok_text, go); btn(v, "Close", shut); e.grab_focus()
func fare(id: String) -> int: return maxi(20, int(20 + world.outside_pos().distance_to(mini.city.door(id)) / 1000 * 14))
func map() -> void:
	var v := open("map", Sim.content.districts[mini.city.here].name, Vector2(1080, 640)); var h := HBoxContainer.new(); h.size_flags_vertical = Control.SIZE_EXPAND_FILL; v.add_child(h)
	var m := MiniMap.new(); m.city = mini.city; m.player = mini.player; m.big = true; m.world = world; m.home = mini.home; m.custom_minimum_size = Vector2(700, 540); m.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(m)
	var s := VBoxContainer.new(); s.custom_minimum_size.x = 310; h.add_child(s); lab(s, "Where to?", 18, AMBER)
	var note := lab(s, "Click a place, or any spot on the map. Wheel zooms, right drag moves.", 14, DIM, true); var row := HBoxContainer.new(); s.add_child(row); var g: Guide = world.nav
	var show := func() -> void:
		for x in row.get_children(): x.queue_free()
		if not g.on: note.text = "Click a place, or any spot on the map. Wheel zooms, right drag moves."; return
		note.text = "%s\n%s by road, about %d min on foot." % [g.title, Guide.far(g.left), ceili(g.left / 5.6 / 60.0)]
		btn(row, "Go", shut); if g.id != "": var i := g.id; btn(row, "Auto, " + rs(fare(i)), func(): travel.emit(i))
		btn(row, "Clear", func(): g.clear(); map())
	var pick := func(id: String, at: Vector3) -> void:
		if id != "": g.to_place(id)
		else: g.to_point(at)
		Sfx.play("click", -10); show.call()
	m.picked.connect(pick); show.call()
	var l := scroll(s); s.size_flags_vertical = Control.SIZE_EXPAND_FILL; var areas: Array = Sim.content.districts.keys(); areas.erase(mini.city.here); areas.push_front(mini.city.here)
	for a in areas:
		if a != mini.city.here: lab(l, Sim.content.districts[a].name, 15, DIM, true)
		for id in MiniMap.places(mini.city, a): btn(l, "%s, %s%s" % [Sim.place(id).name, Guide.far(g.metres(id)), "" if Sim.is_open(id) else " (closed)"], func(): pick.call(id, Vector3.ZERO)).add_theme_font_size_override("font_size", 14)
	# Links only: the game world itself is built from OpenStreetMap.
	var h2 := HBoxContainer.new(); s.add_child(h2); var here: Vector3 = world.outside_pos(); var o: Array = mini.city.data.origin
	var at := "%.6f,%.6f" % [o[0] - here.z / 110574.0, o[1] + here.x / (111320.0 * cos(deg_to_rad(o[0])))]
	btn(h2, "Google Maps", func(): OS.shell_open("https://www.google.com/maps/search/?api=1&query=" + at.uri_encode())); btn(h2, "Street View", func(): OS.shell_open("https://www.google.com/maps/@?api=1&map_action=pano&viewpoint=" + at.uri_encode()))
	btn(s, "Close (M)", shut)
