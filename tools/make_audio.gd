extends SceneTree
## Generates every sound in audio/. Run from the project folder:
##     godot --headless --path . -s tools/make_audio.gd
## then let the editor reimport (or run godot --headless --path . --import).

const RATE := 22050
const BPM := 140.0

var _rng := RandomNumberGenerator.new()


func _init() -> void:
	_rng.seed = 1993
	DirAccess.make_dir_recursive_absolute("res://audio")
	_save("tight", _arpeggio([76, 80, 83, 88], 0.055, 0.30))
	_save("good", _arpeggio([72, 76, 79], 0.055, 0.22))
	_save("wide", _arpeggio([67, 72], 0.06, 0.16))
	_save("gate", _arpeggio([84, 91], 0.05, 0.22))
	_save("click", _arpeggio([79], 0.05, 0.06))
	_save("level_up", _arpeggio([60, 64, 67, 72, 76, 79, 84], 0.07, 0.45))
	_save("high_score", _arpeggio([72, 72, 72, 76, 79, 76, 79, 84], 0.11, 0.7))
	_save("miss", _miss())
	_save("hit_it", _horn())
	_save("splash", _splash())
	_save("engine", _engine(), true)
	_save("spray", _spray_loop(), true)
	_save("music", _music(), true)
	print("audio written")
	quit()


static func _hz(note: float) -> float:
	return 440.0 * pow(2.0, (note - 69.0) / 12.0)


static func _square(phase: float, duty := 0.5) -> float:
	return 1.0 if fposmod(phase, 1.0) < duty else -1.0


static func _saw(phase: float) -> float:
	return fposmod(phase, 1.0) * 2.0 - 1.0


func _buffer(seconds: float) -> PackedFloat32Array:
	var buffer := PackedFloat32Array()
	buffer.resize(int(seconds * RATE))
	return buffer


## Notes in quick succession, the last one ringing on.
func _arpeggio(notes: Array, step: float, tail: float) -> PackedFloat32Array:
	var out := _buffer(step * notes.size() + tail)
	var phase := 0.0
	for i in out.size():
		var t := float(i) / RATE
		var index := mini(int(t / step), notes.size() - 1)
		var since := t - index * step
		var vibrato := 1.0 + 0.006 * sin(t * 40.0)
		phase += _hz(notes[index]) * vibrato / RATE
		var level := exp(-since * (3.0 / maxf(tail, 0.05) if index == notes.size() - 1 else 6.0))
		out[i] = (_square(phase, 0.25) * 0.5 + _square(phase * 2.0) * 0.18) * level * 0.7
	return out


func _miss() -> PackedFloat32Array:
	var out := _buffer(0.55)
	var phase := 0.0
	for i in out.size():
		var t := float(i) / RATE
		phase += lerpf(260.0, 70.0, t / 0.55) / RATE
		out[i] = (_saw(phase) + _square(phase * 1.01)) * 0.32 * (1.0 - t / 0.55)
	return out


## Two-note air horn.
func _horn() -> PackedFloat32Array:
	var out := _buffer(0.75)
	for i in out.size():
		var t := float(i) / RATE
		var level := minf(t * 40.0, 1.0) * clampf((0.75 - t) * 6.0, 0.0, 1.0)
		if t > 0.16 and t < 0.21:
			level *= 0.1
		var v := 0.0
		for note: float in [64.0, 68.0, 71.0]:
			v += _saw(t * _hz(note)) + _saw(t * _hz(note) * 1.006)
		out[i] = v / 6.0 * level * 0.9
	return out


func _splash() -> PackedFloat32Array:
	var out := _buffer(1.3)
	var low := 0.0
	for i in out.size():
		var t := float(i) / RATE
		low = lerpf(low, _rng.randf_range(-1.0, 1.0), lerpf(0.65, 0.06, minf(t / 1.0, 1.0)))
		out[i] = low * minf(t * 60.0, 1.0) * exp(-t * 3.2) * 1.4
	return out


## One second of inboard V8. Whole cycles per second, so it loops cleanly.
func _engine() -> PackedFloat32Array:
	var out := _buffer(1.0)
	for i in out.size():
		var t := float(i) / RATE
		var v := _saw(t * 55.0) * 0.5 + sin(TAU * 110.0 * t) * 0.35 + _square(t * 82.0, 0.3) * 0.16
		out[i] = v * (0.75 + 0.25 * sin(TAU * 14.0 * t)) * 0.7
	return out


func _spray_loop() -> PackedFloat32Array:
	const SECONDS := 1.5
	const FADE := 0.25
	var raw := _buffer(SECONDS + FADE)
	var low := 0.0
	for i in raw.size():
		var white := _rng.randf_range(-1.0, 1.0)
		low = lerpf(low, white, 0.35)
		raw[i] = (white - low) * 0.35 + low * 0.45
	# Blend the overrun into the start so the loop has no seam.
	var out := raw.slice(0, int(SECONDS * RATE))
	var fade := int(FADE * RATE)
	for i in fade:
		var t := float(i) / fade
		out[i] = raw[i] * sqrt(t) + raw[out.size() + i] * sqrt(1.0 - t)
	return out


## Sixteen bars: four-on-the-floor drums, octave bass, stabs and a square lead.
func _music() -> PackedFloat32Array:
	var step := 60.0 / BPM / 4.0
	var steps := 256
	var out := _buffer(step * steps)
	var roots := [45, 45, 41, 43, 45, 45, 41, 40, 45, 45, 41, 43, 38, 41, 43, 40]
	var minor := [true, true, false, false, true, true, false, false,
			true, true, false, false, true, false, false, false]
	# Lead notes per half-bar pair, in semitones above A4; -99 rests.
	var lead := [
		0, -99, 3, 0, -99, 7, -99, 5, 3, -99, 0, -99, -2, 0, -99, -99,
		-4, -99, 0, 3, -99, 8, -99, 7, 5, -99, 2, -99, -2, 2, 5, -99,
		12, -99, 10, 7, -99, 10, -99, 7, 5, -99, 3, -99, 5, 7, -99, -99,
		8, -99, 7, 3, -99, 0, -99, 3, 2, -99, -1, -99, 2, -1, -5, -99,
	]
	for s in steps:
		var bar := s / 16
		var beat := s % 16
		var at := s * step
		var root: int = roots[bar]
		if beat % 4 == 0:
			_mix_kick(out, at)
		if beat % 8 == 4:
			_mix_noise(out, at, 0.16, 0.34, 0.8)
		if beat % 4 == 2:
			_mix_noise(out, at, 0.06, 0.14, 1.0)
		elif beat % 2 == 1:
			_mix_noise(out, at, 0.025, 0.06, 1.0)
		if bar % 4 == 3 and beat >= 12:
			_mix_noise(out, at, 0.1, 0.12 + 0.06 * (beat - 12), 0.8)
		if beat % 2 == 0:
			_mix_note(out, at, step * 1.8, root - 12 + (12 if beat % 4 == 2 else 0), 0.26, 0)
		if beat in [0, 3, 6, 10, 14]:
			var third := 3 if minor[bar] else 4
			for interval: int in [12, 12 + third, 19]:
				_mix_note(out, at, step * 1.5, root + interval, 0.065, 1)
		# The lead rests for the first four bars of the loop, then comes in.
		if bar >= 4 and beat % 2 == 0:
			var note: int = lead[((bar - 4) * 8 + beat / 2) % lead.size()]
			if note > -99:
				_mix_note(out, at, step * 2.6, 69 + note, 0.13, 2)
	return out


func _mix_kick(out: PackedFloat32Array, at: float) -> void:
	var start := int(at * RATE)
	var phase := 0.0
	for i in int(0.16 * RATE):
		var t := float(i) / RATE
		phase += (45.0 + 130.0 * exp(-t * 34.0)) / RATE
		_add(out, start + i, sin(TAU * phase) * exp(-t * 14.0) * 0.6)


func _mix_noise(out: PackedFloat32Array, at: float, seconds: float, level: float, bright: float) -> void:
	var start := int(at * RATE)
	var low := 0.0
	for i in int(seconds * RATE):
		var white := _rng.randf_range(-1.0, 1.0)
		low = lerpf(low, white, 0.5)
		_add(out, start + i, (white - low * bright) * level * exp(-i / (seconds * RATE) * 4.0))


## voice: 0 bass, 1 chord stab, 2 lead.
func _mix_note(out: PackedFloat32Array, at: float, seconds: float, note: float, level: float, voice: int) -> void:
	var start := int(at * RATE)
	var hz := _hz(note)
	for i in int(seconds * RATE):
		var t := float(i) / RATE
		var v := 0.0
		match voice:
			0: v = _saw(t * hz) * 0.7 + _square(t * hz * 0.5) * 0.4
			1: v = _saw(t * hz) + _saw(t * hz * 1.008)
			2: v = _square(t * hz * (1.0 + 0.004 * sin(t * 38.0)), 0.3) + 0.3 * _square(t * hz * 1.005)
		var envelope := minf(t * 300.0, 1.0) * (1.0 - t / seconds)
		_add(out, start + i, v * envelope * level)


## Wraps past the end, so note tails carry over the loop point.
func _add(out: PackedFloat32Array, index: int, value: float) -> void:
	index = index % out.size()
	out[index] = out[index] + value


## 16-bit mono WAV. Looping files carry a "smpl" chunk, which Godot's importer
## reads as the loop points.
func _save(clip: String, samples: PackedFloat32Array, loop := false) -> void:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		data.encode_s16(i * 2, int(tanh(samples[i]) * 32000.0))
	var file := FileAccess.open("res://audio/%s.wav" % clip, FileAccess.WRITE)
	file.store_string("RIFF")
	file.store_32(36 + data.size() + (68 if loop else 0))
	file.store_string("WAVEfmt ")
	file.store_32(16)
	file.store_16(1)
	file.store_16(1)
	file.store_32(RATE)
	file.store_32(RATE * 2)
	file.store_16(2)
	file.store_16(16)
	if loop:
		file.store_string("smpl")
		file.store_32(60)
		for value: int in [0, 0, 1000000000 / RATE, 60, 0, 0, 0, 1, 0, 0, 0, 0, samples.size() - 1, 0, 0]:
			file.store_32(value)
	file.store_string("data")
	file.store_32(data.size())
	file.store_buffer(data)
	file.close()
