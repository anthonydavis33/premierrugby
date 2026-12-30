class_name Soundboard
extends Node
## Plays the game's sounds. A few voices take turns, so sounds overlap instead of cutting each other off.

const VOICES: int = 10

var _voices: Array[AudioStreamPlayer] = []
var _next: int = 0
var _crowd: AudioStreamPlayer
var _crowd_level: float = 0.0
var _crowd_wanted: float = 0.0


func _ready() -> void:
	for i in VOICES:
		var voice := AudioStreamPlayer.new()
		add_child(voice)
		_voices.append(voice)


## Named after the file in res://audio. pitch varies a little each time so repeats do not grate.
func play(sound: String, volume: float = 1.0, pitch: float = 1.0) -> void:
	var voice := _voices[_next]
	_next = (_next + 1) % VOICES
	voice.stream = load("res://audio/%s.wav" % sound)
	voice.volume_linear = volume
	voice.pitch_scale = pitch * randf_range(0.95, 1.05)
	voice.play()


func start_crowd() -> void:
	_crowd = AudioStreamPlayer.new()
	var loop: AudioStreamWAV = load("res://audio/crowd.wav").duplicate()
	loop.loop_mode = AudioStreamWAV.LOOP_FORWARD
	loop.loop_end = roundi(loop.get_length() * loop.mix_rate)
	_crowd.stream = loop
	_crowd.volume_linear = 0.0
	add_child(_crowd)
	_crowd.play()


## 0 to 1.
func set_crowd(level: float) -> void:
	_crowd_wanted = level


func _process(delta: float) -> void:
	if _crowd != null:
		_crowd_level = lerpf(_crowd_level, _crowd_wanted, 1.0 - exp(-1.5 * delta))
		_crowd.volume_linear = _crowd_level
