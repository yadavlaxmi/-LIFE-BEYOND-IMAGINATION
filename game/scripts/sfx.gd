extends Node
## All sounds are original, synthesised by data/make_audio.py.
var loops := {}
func _ready() -> void:
	for n in ["traffic", "birds", "rain", "crickets", "room"]:
		var p := AudioStreamPlayer.new()
		var s := _wav(n)
		if s == null: continue
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_end = int(s.get_length() * s.mix_rate)
		p.stream = s
		p.volume_db = -80
		add_child(p)
		loops[n] = p
func _wav(n: String) -> AudioStreamWAV:
	var path := "res://audio/%s.wav" % n
	return load(path) if ResourceLoader.exists(path) else null
func engine(node: Node3D) -> AudioStreamPlayer3D:
	var s := _wav("engine"); s.loop_mode = AudioStreamWAV.LOOP_FORWARD; s.loop_end = int(s.get_length() * s.mix_rate)
	var p := AudioStreamPlayer3D.new(); p.stream = s; p.volume_db = -16; p.max_distance = 60; node.add_child(p); return p
func start() -> void: for p in loops.values(): if not p.playing: p.play()
func mix(n: String, level: float, dt: float) -> void:
	if loops.has(n): loops[n].volume_db = move_toward(loops[n].volume_db, linear_to_db(maxf(level, 0.0001)), dt * 40.0)
func play(n: String, db := 0.0, pitch := 1.0) -> void:
	var s := _wav(n)
	if s == null: return
	var p := AudioStreamPlayer.new()
	p.stream = s
	p.volume_db = db
	p.pitch_scale = pitch
	p.finished.connect(p.queue_free)
	add_child(p)
	p.play()
func play_at(n: String, node: Node3D, db := 0.0) -> void:
	var s := _wav(n)
	if s == null: return
	var p := AudioStreamPlayer3D.new()
	p.stream = s
	p.volume_db = db
	p.max_distance = 70
	p.pitch_scale = randf_range(0.9, 1.1)
	p.finished.connect(p.queue_free)
	node.add_child(p)
	p.play()
