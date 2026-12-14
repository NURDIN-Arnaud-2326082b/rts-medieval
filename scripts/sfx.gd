extends Node
## Effets sonores synthétisés à la volée (aucun fichier audio externe).

const RATE := 22050

var streams := {}
var pool: Array = []
var last_play := {}
var volume_db := -6.0


func _ready() -> void:
	streams["click"] = _make(0.06, func(t): return sin(TAU * 900.0 * t) * exp(-t * 60.0) * 0.5)
	streams["select"] = _make(0.12, func(t): return _tri(t * (520.0 if t < 0.05 else 700.0)) * exp(-t * 18.0) * 0.45)
	streams["order"] = _make(0.14, func(t): return _tri(t * (640.0 if t < 0.06 else 480.0)) * exp(-t * 16.0) * 0.4)
	streams["place"] = _make(0.25, func(t): return (randf() * 2.0 - 1.0) * exp(-t * 30.0) * 0.5 + sin(TAU * 180.0 * t) * exp(-t * 20.0) * 0.4)
	streams["error"] = _make(0.18, func(t): return _sq(t * 150.0) * 0.18 * (1.0 - t / 0.18))
	streams["hit"] = _make(0.14, func(t): return ((randf() * 2.0 - 1.0) * 0.5 + sin(TAU * 1800.0 * t) * 0.4 + sin(TAU * 2650.0 * t) * 0.25) * exp(-t * 35.0) * 0.45)
	streams["arrow"] = _make(0.16, func(t): return (randf() * 2.0 - 1.0) * sin(PI * t / 0.16) * 0.12)
	streams["throw"] = _make(0.3, func(t): return (randf() * 2.0 - 1.0) * exp(-t * 8.0) * 0.25 + sin(TAU * 90.0 * t) * exp(-t * 10.0) * 0.4)
	streams["death"] = _make(0.3, func(t): return ((randf() * 2.0 - 1.0) * 0.4 + sin(TAU * (140.0 - t * 200.0) * t) * 0.5) * exp(-t * 12.0) * 0.45)
	streams["collapse"] = _make(1.0, func(t): return (randf() * 2.0 - 1.0) * exp(-t * 3.5) * 0.45 * (0.6 + 0.4 * sin(TAU * 7.0 * t)))
	streams["built"] = _make(0.6, func(t): return _knock(t, 0.0) + _knock(t, 0.12) + _knock(t, 0.24) + sin(TAU * 880.0 * t) * _env(t, 0.36, 0.2) * 0.3 + sin(TAU * 1320.0 * t) * _env(t, 0.4, 0.2) * 0.2)
	streams["trained"] = _make(0.5, func(t): return _tri(t * (392.0 if t < 0.18 else 523.0)) * _env(t, 0.0, 0.5) * 0.35)
	streams["alert"] = _make(1.3, func(t): return _saw(t * (220.0 + sin(TAU * 5.0 * t) * 4.0)) * (_env(t, 0.0, 0.55) + _env(t, 0.7, 0.55)) * 0.28)
	streams["age"] = _make(1.4, func(t): return _fanfare(t))
	for i in 10:
		var p := AudioStreamPlayer.new()
		p.volume_db = volume_db
		add_child(p)
		pool.append(p)


static func _tri(ph: float) -> float:
	var f := fmod(ph, 1.0)
	return 4.0 * absf(f - 0.5) - 1.0


static func _sq(ph: float) -> float:
	return 1.0 if fmod(ph, 1.0) < 0.5 else -1.0


static func _saw(ph: float) -> float:
	return fmod(ph, 1.0) * 2.0 - 1.0


static func _env(t: float, start: float, dur: float) -> float:
	if t < start or t > start + dur:
		return 0.0
	var x := (t - start) / dur
	return minf(1.0, x * 20.0) * (1.0 - x)


static func _knock(t: float, at: float) -> float:
	if t < at:
		return 0.0
	var x := t - at
	return (sin(TAU * 220.0 * x) * 0.5 + (randf() * 2.0 - 1.0) * 0.3) * exp(-x * 45.0) * 0.6


static func _fanfare(t: float) -> float:
	var notes := [392.0, 523.25, 659.25, 783.99]
	var v := 0.0
	for i in notes.size():
		var st := i * 0.16
		var dur := 0.5 if i < 3 else 0.8
		v += (_tri(t * notes[i]) * 0.6 + _sq(t * notes[i]) * 0.15) * _env(t, st, dur)
	return v * 0.3


func _make(dur: float, fn: Callable) -> AudioStreamWAV:
	var count := int(dur * RATE)
	var data := PackedByteArray()
	data.resize(count * 2)
	for i in count:
		var v: float = fn.call(float(i) / RATE)
		data.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = data
	return w


func play(sound: String) -> void:
	if not streams.has(sound):
		return
	var now := Time.get_ticks_msec()
	var min_gap := 70 if sound in ["hit", "arrow", "death"] else 30
	if now - int(last_play.get(sound, -1000)) < min_gap:
		return
	last_play[sound] = now
	for p in pool:
		if not p.playing:
			p.stream = streams[sound]
			p.play()
			return
