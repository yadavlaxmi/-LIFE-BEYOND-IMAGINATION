extends Node
## Bridge to the C++ core. Game rules are never decided in GDScript.
signal event(e: Dictionary)
signal refreshed
const SAVES := "user://saves"
const GAME_MINUTES_PER_SECOND := 1.0
var core: Object
var content: Dictionary
var snap: Dictionary = {"started": false}
var npcs: Array = []
var running := false
var _acc := 0.0
var _npc_acc := 0.0

func _ready() -> void:
	var text := FileAccess.get_file_as_string("res://data/content.json")
	content = JSON.parse_string(text)
	if OS.has_feature("web"): core = WebCore.new()
	elif ClassDB.class_exists("Ks1Sim"): core = ClassDB.instantiate("Ks1Sim")
	else:
		push_error("libks1.so is missing. Run: make bridge")
		return
	var r: Dictionary = JSON.parse_string(core.setup(text, randi() % 100000 + 1))
	if not r.ok: push_error(r.msg)
	DirAccess.make_dir_recursive_absolute(SAVES)

func _process(dt: float) -> void:
	if not running or not snap.started: return
	_acc += dt
	_npc_acc += dt
	if _acc >= 0.5:
		var m := _acc * GAME_MINUTES_PER_SECOND
		_acc = 0.0
		_drain(m)
		refresh()
	if _npc_acc >= 2.0: refresh_npcs()

func _drain(m: float) -> void:
	for e in JSON.parse_string(core.advance(m)): event.emit(e)

func cmd(c: String, args: Dictionary = {}) -> Dictionary:
	args["cmd"] = c
	var r: Dictionary = JSON.parse_string(core.execute(JSON.stringify(args)))
	_drain(0.0)
	refresh()
	return r

func refresh() -> void:
	snap = JSON.parse_string(core.snapshot())
	refreshed.emit()

func refresh_npcs() -> void:
	_npc_acc = 0.0
	npcs = JSON.parse_string(core.npc_states())

func npc_context(id: int) -> Dictionary:
	var c: Variant = JSON.parse_string(core.npc_context(id))
	return c if c is Dictionary else {}

func place(id: String) -> Dictionary:
	for p in content.places: if p.id == id: return p
	return {}

func is_open(id: String) -> bool:
	var p := place(id)
	if p.is_empty(): return true
	if p.get("closed_sunday", false) and snap.weekend: return false
	return snap.tod >= p.open * 60 and snap.tod < p.close * 60

# --- saving: write to a temp file, keep the last good save as .bak ---
func slot_path(slot: String) -> String: return "%s/%s.json" % [SAVES, slot]

func save_game(slot: String, world: Dictionary) -> String:
	var body: String = core.save_text()
	if body.is_empty(): return "Nothing to save."
	var data := JSON.stringify({"world": world, "name": snap.player.name, "stamp": snap.stamp, "core": body})
	var path := slot_path(slot)
	var f := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if f == null: return "Could not write the save file (%s)." % error_string(FileAccess.get_open_error())
	f.store_string(data)
	f.flush()
	var bad := f.get_error() != OK
	f.close()
	if bad: return "The disk may be full. Your old save is unchanged."
	if FileAccess.file_exists(path): DirAccess.rename_absolute(path, path + ".bak")
	if DirAccess.rename_absolute(path + ".tmp", path) != OK: return "Could not finish the save."
	return ""

func slot_info(slot: String) -> Dictionary:
	for p in [slot_path(slot), slot_path(slot) + ".bak"]:
		if not FileAccess.file_exists(p): continue
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(p))
		if d is Dictionary and d.has("core"): return d
	return {}

func load_game(slot: String) -> Dictionary:
	var d := slot_info(slot)
	if d.is_empty(): return {"ok": false, "msg": "That slot is empty or damaged."}
	var r: Dictionary = JSON.parse_string(core.load_text(d.core))
	if r.ok:
		refresh()
		refresh_npcs()
		r["world"] = d.get("world", {})
	return r
