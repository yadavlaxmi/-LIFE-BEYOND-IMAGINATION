extends Node
## Graphics, audio and control settings, kept in user://settings.cfg.
signal changed
const PATH := "user://settings.cfg"
const PRESETS := {
	"low": {"scale": 0.7, "shadows": false, "msaa": 0, "view": 260.0, "npcs": 14, "fx": 0, "cars": 6},
	"medium": {"scale": 0.85, "shadows": true, "msaa": 0, "view": 420.0, "npcs": 24, "fx": 1, "cars": 10},
	"high": {"scale": 1.0, "shadows": true, "msaa": 1, "view": 650.0, "npcs": 34, "fx": 2, "cars": 14},
	"ultra": {"scale": 1.0, "shadows": true, "msaa": 2, "view": 1200.0, "npcs": 48, "fx": 3, "cars": 20},
}
var quality := "medium"
var volume := 0.7
var sensitivity := 0.25
var fullscreen := false
var motion_blur := true

func _ready() -> void:
	var c := ConfigFile.new()
	if c.load(PATH) == OK:
		quality = c.get_value("s", "quality", quality)
		volume = c.get_value("s", "volume", volume)
		sensitivity = c.get_value("s", "sensitivity", sensitivity)
		fullscreen = c.get_value("s", "fullscreen", fullscreen)
		motion_blur = c.get_value("s", "motion_blur", motion_blur)
	if not PRESETS.has(quality): quality = "medium"
	apply()

func preset() -> Dictionary: return PRESETS[quality]

func apply() -> void:
	var p := preset()
	var v := get_viewport()
	v.scaling_3d_scale = p.scale
	v.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][p.msaa]
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(volume, 0.0001)))
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)
	changed.emit()

func store() -> void:
	var c := ConfigFile.new()
	for k in ["quality", "volume", "sensitivity", "fullscreen", "motion_blur"]: c.set_value("s", k, get(k))
	c.save(PATH)
	apply()
