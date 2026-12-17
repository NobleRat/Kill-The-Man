extends Node
## Short original motifs. Build once, not during physics or from draw callbacks.

signal triggered(id: StringName)

const RATE := 22050
var _draining := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_voice("Beacon", [293.66, 440.0], 0.16, 0.74)
	_voice("Reward", [587.33, 739.99, 880.0], 0.085, 0.38)
	_voice("Arrival", [440.0, 293.66], 0.11, 0.32)
	_voice("Sealed", [110.0, 103.83], 0.085, 0.14)
	_voice("Steel", [233.08, 155.56], 0.055, 0.18)
	_voice("Spell", [349.23, 493.88, 698.46], 0.072, 0.22)
	_voice("Ignition", [196.0, 146.83, 98.0], 0.12, 0.46)


func play(id: StringName) -> void:
	if not can_process():
		return
	var voice := get_node(NodePath(id)) as AudioStreamPlayer
	# Fixed-fps headless runs can finish before the dummy mixer consumes its queue.
	if AudioServer.get_driver_name() != "Dummy":
		voice.play()
	triggered.emit(id)


func _stop(voice: AudioStreamPlayer) -> void:
	if voice.playing:
		voice.stop()
		_draining = true


func _exit_tree() -> void:
	# Autoload shutdown only: allow pending stops to leave the real mixer queue.
	if _draining:
		var period := AudioServer.get_time_since_last_mix() + AudioServer.get_time_to_next_mix()
		OS.delay_msec(clampi(ceili(period * 3000.0), 35, 80))


func _voice(id: String, notes: Array[float], spacing: float, decay: float) -> void:
	var voice := AudioStreamPlayer.new()
	voice.name = id
	var sample := AudioStreamWAV.new()
	sample.mix_rate = RATE
	sample.format = AudioStreamWAV.FORMAT_16_BITS
	var frames := ceili((spacing * (notes.size() - 1) + decay) * RATE)
	var pcm := PackedByteArray()
	pcm.resize(frames * 2)
	for i in frames:
		var value := 0.0
		for n in notes.size():
			var t := float(i) / RATE - n * spacing
			if t < 0.0 or t >= decay:
				continue
			var phase := TAU * notes[n] * t
			var tail := 1.0 - t / decay
			var envelope := minf(t * 200.0, 1.0) * tail * tail
			value += envelope * (sin(phase) + 0.35 * tail * sin(phase * 2.71))
		pcm.encode_s16(i * 2, int(value * 2200.0))
	sample.data = pcm
	voice.stream = sample
	# Stop before the player is detached; otherwise Godot pauses a live mixer voice.
	voice.tree_exiting.connect(_stop.bind(voice))
	add_child(voice)
