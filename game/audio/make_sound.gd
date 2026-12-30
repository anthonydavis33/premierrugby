extends SceneTree
## Makes every sound in this folder. Run it with tools\make_art.ps1.
## Replace any WAV with a recording of the same name and the game uses that instead.

const RATE: int = 22050

var _rng := RandomNumberGenerator.new()


func _initialize() -> void:
	_rng.seed = 5
	_save("pass", _mix([_noise(0.16, 1500, 0.9, 0.05, 0.1)]), 0.6)
	_save("dive", _mix([_noise(0.22, 700, 0.8, 0.06, 0.14)]), 0.6)
	_save("catch", _mix([_noise(0.07, 1900, 0.7, 0.002, 0.05), _tone(0.09, 260, 130, 0.002, 0.07)]), 0.7)
	_save("kick", _mix([_tone(0.2, 190, 55, 0.002, 0.16), _noise(0.06, 2400, 0.7, 0.001, 0.05)]), 0.9)
	_save("bounce", _mix([_tone(0.13, 170, 90, 0.002, 0.1), _noise(0.04, 900, 0.8, 0.001, 0.03)]), 0.6)
	_save("tackle", _mix([_tone(0.24, 130, 45, 0.002, 0.2), _noise(0.16, 600, 0.6, 0.002, 0.13)]), 0.9)
	_save("big_hit", _mix([_tone(0.45, 120, 32, 0.002, 0.4), _noise(0.3, 420, 0.5, 0.002, 0.25), _noise(0.05, 3000, 0.6, 0.001, 0.04)]), 1.0)
	_save("good", _join([_tone(0.05, 700, 700, 0.003, 0.03), _tone(0.12, 1050, 1050, 0.003, 0.1)]), 0.5)
	_save("bad", _tone(0.12, 190, 150, 0.003, 0.09), 0.5)
	_save("won", _join([_tone(0.08, 520, 520, 0.004, 0.05), _tone(0.08, 660, 660, 0.004, 0.05), _tone(0.18, 880, 880, 0.004, 0.15)]), 0.5)
	_save("lost", _join([_tone(0.1, 420, 420, 0.004, 0.07), _tone(0.2, 300, 280, 0.004, 0.17)]), 0.5)
	_save("move", _tone(0.04, 520, 520, 0.002, 0.03), 0.35)
	_save("press", _join([_tone(0.04, 520, 520, 0.002, 0.02), _tone(0.08, 780, 780, 0.002, 0.06)]), 0.4)
	_save("whistle", _whistle(0.42), 0.6)
	_save("whistle_long", _join([_whistle(0.3), _silence(0.1), _whistle(0.3), _silence(0.1), _whistle(1.0)]), 0.6)
	_save("horn", _horn(1.3), 0.7)
	_save("crowd", _crowd(6.0), 0.8)
	_save("cheer", _voices(2.8, 900, 1500, 0.25, 1.8), 0.9)
	_save("groan", _voices(1.4, 620, 330, 0.12, 1.0), 0.8)
	quit()


func _silence(seconds: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(roundi(seconds * RATE))
	return out


## Rises over attack seconds, then fades over release seconds at the end.
static func _shape(t: float, seconds: float, attack: float, release: float) -> float:
	return minf(1.0, t / attack) * clampf((seconds - t) / release, 0.0, 1.0) ** 1.6


## A sine that slides from one pitch to another, with a little of the octave above.
func _tone(seconds: float, from_hz: float, to_hz: float, attack: float, release: float) -> PackedFloat32Array:
	var out := _silence(seconds)
	var phase := 0.0
	for i in out.size():
		var t := float(i) / RATE
		phase += TAU * from_hz * pow(to_hz / from_hz, t / seconds) / RATE
		out[i] = (sin(phase) + 0.25 * sin(phase * 2.0)) * _shape(t, seconds, attack, release)
	return out


## Noise around one pitch. A higher spread lets more of the rest through.
func _noise(seconds: float, hz: float, spread: float, attack: float, release: float) -> PackedFloat32Array:
	var out := _silence(seconds)
	for i in out.size():
		out[i] = _rng.randf_range(-1.0, 1.0)
	out = _band(out, hz, hz, spread)
	for i in out.size():
		out[i] *= _shape(float(i) / RATE, seconds, attack, release) * 2.0
	return out


## A band-pass filter whose middle can slide.
static func _band(data: PackedFloat32Array, from_hz: float, to_hz: float, spread: float) -> PackedFloat32Array:
	var out := data.duplicate()
	var low := 0.0
	var band := 0.0
	for i in data.size():
		var f := 2.0 * sin(PI * lerpf(from_hz, to_hz, float(i) / data.size()) / RATE)
		low += f * band
		band += f * (data[i] - low - spread * band)
		out[i] = band
	return out


## Two close notes, fluttering like the pea in a referee's whistle.
func _whistle(seconds: float) -> PackedFloat32Array:
	var out := _silence(seconds)
	for i in out.size():
		var t := float(i) / RATE
		var flutter := 0.7 + 0.3 * sin(TAU * 38.0 * t)
		var bend := sin(TAU * 38.0 * t) * 0.35
		out[i] = (sin(TAU * 2150.0 * t + bend) + 0.8 * sin(TAU * 2560.0 * t + bend) + _rng.randf_range(-0.15, 0.15)) \
				* flutter * _shape(t, seconds, 0.015, 0.05)
	return out


func _horn(seconds: float) -> PackedFloat32Array:
	var out := _silence(seconds)
	for i in out.size():
		var t := float(i) / RATE
		var sum := 0.0
		for hz: float in [220.0, 277.0, 330.0]:
			for n in range(1, 6):
				sum += sin(TAU * hz * n * t) / n
		out[i] = sum * _shape(t, seconds, 0.03, 0.25)
	return out


## Many people talking: noise at voice pitches that swells unevenly. The end is blended into the start so it loops.
func _crowd(seconds: float) -> PackedFloat32Array:
	var over := roundi(0.8 * RATE)
	var raw := _silence(seconds + 0.8)
	for hz: float in [260.0, 480.0, 850.0]:
		var layer := _silence(seconds + 0.8)
		for i in layer.size():
			layer[i] = _rng.randf_range(-1.0, 1.0)
		layer = _band(layer, hz, hz, 0.45)
		var swell := _rng.randf() * TAU
		for i in layer.size():
			var t := float(i) / RATE
			raw[i] += layer[i] * (0.75 + 0.25 * sin(t * (2.1 + hz * 0.003) + swell)) * 260.0 / hz
	var out := raw.slice(0, raw.size() - over)
	for i in over:
		var t := float(i) / over
		out[i] = raw[i] * sqrt(t) + raw[out.size() + i] * sqrt(1.0 - t)
	return out


## A crowd shouting one vowel that slides in pitch.
func _voices(seconds: float, from_hz: float, to_hz: float, attack: float, release: float) -> PackedFloat32Array:
	var out := _silence(seconds)
	for part: Vector2 in [Vector2(1.0, 1.0), Vector2(0.5, 0.8), Vector2(1.7, 0.4)]:
		var layer := _silence(seconds)
		for i in layer.size():
			layer[i] = _rng.randf_range(-1.0, 1.0)
		layer = _band(layer, from_hz * part.x, to_hz * part.x, 0.3)
		for i in layer.size():
			out[i] += layer[i] * part.y
	for i in out.size():
		var t := float(i) / RATE
		out[i] *= _shape(t, seconds, attack, release) * (0.85 + 0.15 * sin(t * 23.0))
	return out


func _mix(parts: Array) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for part: PackedFloat32Array in parts:
		if part.size() > out.size():
			out.resize(part.size())
		for i in part.size():
			out[i] += part[i]
	return out


func _join(parts: Array) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for part: PackedFloat32Array in parts:
		out.append_array(part)
	return out


## peak is the loudest point, 0 to 1.
func _save(file: String, data: PackedFloat32Array, peak: float) -> void:
	var loudest := 0.001
	for v in data:
		loudest = maxf(loudest, absf(v))
	var bytes := PackedByteArray()
	bytes.resize(data.size() * 2)
	for i in data.size():
		bytes.encode_s16(i * 2, roundi(data[i] / loudest * peak * 32000.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.data = bytes
	wav.save_to_wav("res://audio/%s.wav" % file)
