extends Node
# Sonidos generados por código (sin archivos).

var cache := {}

func _tone(f0: float, f1: float, secs: float) -> AudioStreamWAV:
	var rate := 22050
	var n := int(rate * secs)
	var data := PackedByteArray()
	data.resize(n * 2)
	var phase := 0.0
	for i in n:
		var k := float(i) / n
		phase += TAU * lerpf(f0, f1, k) / rate
		data.encode_s16(i * 2, int(sin(phase) * (1.0 - k) * 9000))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.data = data
	return w

func play(sound: String) -> void:
	if cache.is_empty():
		cache = {"jump": _tone(250, 600, 0.18), "grab": _tone(180, 90, 0.09),
			"button": _tone(500, 900, 0.25), "win": _tone(400, 1200, 0.7)}
	var p := AudioStreamPlayer.new()
	p.stream = cache[sound]
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play()
