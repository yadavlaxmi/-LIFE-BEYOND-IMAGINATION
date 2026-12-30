extends Node
## WebSocket link to service/. No keys are ever stored in the game.
## If the service is missing or slow, talk() returns {} and the game uses the
## built-in dialogue in the C++ core.
const URL := "ws://127.0.0.1:8791"
const WAIT := 12.0
signal _reply(id: int, data: Dictionary)
var ws := WebSocketPeer.new()
var ready_ai := false
var provider := ""
var _next := 1
var _retry := 0.0

func _ready() -> void: set_process(not OS.has_feature("web"))   # The service refuses web pages, so the browser version uses built-in dialogue.
func _process(dt: float) -> void:
	ws.poll()
	match ws.get_ready_state():
		WebSocketPeer.STATE_OPEN:
			while ws.get_available_packet_count() > 0:
				var d: Variant = JSON.parse_string(ws.get_packet().get_string_from_utf8())
				if not d is Dictionary: continue
				if d.get("type") == "status":
					ready_ai = d.get("ai", false)
					provider = d.get("provider", "")
				elif d.has("id"): _reply.emit(int(d.id), d)
		WebSocketPeer.STATE_CLOSED:
			ready_ai = false
			_retry -= dt
			if _retry <= 0.0:
				_retry = 6.0
				ws = WebSocketPeer.new()
				ws.connect_to_url(URL)

func talk(npc_id: int, text: String, history: Array) -> Dictionary:
	if not ready_ai: return {}
	var id := _next
	_next += 1
	ws.send_text(JSON.stringify({"type": "talk", "id": id, "text": text, "history": history.slice(-12), "context": Sim.npc_context(npc_id)}))
	var box := {}
	var on := func(i: int, d: Dictionary) -> void: if i == id: box["d"] = d
	_reply.connect(on)
	var left := WAIT
	while left > 0.0 and not box.has("d") and ready_ai:
		await get_tree().process_frame
		left -= get_process_delta_time()
	_reply.disconnect(on)
	var d: Dictionary = box.get("d", {})
	return d if d.get("ok", false) else {}
