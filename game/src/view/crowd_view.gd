class_name CrowdView
extends Node2D
## Spectators down both sides, behind a low wall. They get up and wave when something happens.

const CROWD: Texture2D = preload("res://art/crowd.png")
const WALL := Color("d8d4c6")
const WALL_SHADE := Color("8f8b86")
## Metres from the touchline to the wall.
const BACK: float = 1.6

var _pitch: PitchConfig
var _excited: float = 0.0
var _time: float = 0.0
var _up: bool = false


func setup(pitch: PitchConfig) -> void:
	_pitch = pitch
	scale = Vector2.ONE * ViewScale.ART
	# Dim, so the players stand out.
	modulate = Color(0.68, 0.68, 0.74)
	queue_redraw()


func cheer(seconds: float) -> void:
	_excited = maxf(_excited, seconds)


func _process(delta: float) -> void:
	_excited = maxf(0.0, _excited - delta)
	_time += delta
	var up := _excited > 0.0 and int(_time * 6.0) % 2 == 0
	if up != _up:
		_up = up
		queue_redraw()


func _draw() -> void:
	if _pitch == null:
		return
	var s := ViewScale.ART_PX_PER_M
	var long := roundf((_pitch.half_extents_with_runoff().y + 12.0) * s)
	var inner := roundf((_pitch.width * 0.5 + BACK) * s)
	for side: int in [-1, 1]:
		var from := inner if side > 0 else -inner - 128.0
		PitchView.tile_area(self, CROWD, Rect2(from, -long, 128, long * 2.0), 1 if _up else 0)
		var wall := inner - 5.0 if side > 0 else -inner
		draw_rect(Rect2(wall, -long, 5, long * 2.0), WALL)
		draw_rect(Rect2(wall + (0.0 if side > 0 else 4.0), -long, 1, long * 2.0), WALL_SHADE)
