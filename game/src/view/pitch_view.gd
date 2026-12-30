class_name PitchView
extends Node2D
## Draws the pitch from its config. Placeholder art until M9.

const LINE := Color(1, 1, 1, 0.85)
const FAINT := Color(1, 1, 1, 0.45)
const GRASS: Array[Color] = [Color("3f8f46"), Color("44984b")]
const IN_GOAL := Color("37803e")
const SURROUND := Color("2c6433")

var _pitch: PitchConfig


func setup(pitch: PitchConfig) -> void:
	_pitch = pitch
	queue_redraw()


func _draw() -> void:
	if _pitch == null:
		return
	var s := ViewScale.PX_PER_M
	var hx := _pitch.width * 0.5
	var hy := _pitch.length * 0.5
	var goal := _pitch.in_goal_depth
	var outer := _pitch.half_extents_with_runoff() + Vector2(20, 20)
	var whole := Rect2(Vector2(-hx, -hy - goal) * s, Vector2(hx * 2.0, (hy + goal) * 2.0) * s)
	draw_rect(Rect2(-outer * s, outer * 2.0 * s), SURROUND)
	draw_rect(whole, IN_GOAL)
	var stripes := roundi(_pitch.length / 5.0)
	var stripe_h := _pitch.length / stripes
	for i in stripes:
		draw_rect(Rect2(Vector2(-hx, -hy + i * stripe_h) * s, Vector2(hx * 2.0, stripe_h) * s), GRASS[i % 2])

	# Solid: touch, dead ball, try, 22 and halfway. Dashed: 10 m and the 5 m tramlines.
	draw_rect(whole, LINE, false, 3.0)
	for y: float in [-hy, hy]:
		_line(Vector2(-hx, y), Vector2(hx, y), LINE, 4.0)
	for y: float in [-hy + 22.0, 0.0, hy - 22.0]:
		_line(Vector2(-hx, y), Vector2(hx, y), LINE, 2.0)
	for y: float in [-10.0, 10.0]:
		_dash(Vector2(-hx, y), Vector2(hx, y))
	for x: float in [-hx + 5.0, hx - 5.0]:
		_dash(Vector2(x, -hy), Vector2(x, hy))
	# Goalposts, 5.6 m apart.
	for y: float in [-hy, hy]:
		_line(Vector2(-2.8, y), Vector2(2.8, y), Color("f4e04d"), 4.0)
		for x: float in [-2.8, 2.8]:
			draw_circle(Vector2(x, y) * s, 5.0, Color("f4e04d"))


func _line(a: Vector2, b: Vector2, color: Color, width: float) -> void:
	draw_line(a * ViewScale.PX_PER_M, b * ViewScale.PX_PER_M, color, width)


func _dash(a: Vector2, b: Vector2) -> void:
	draw_dashed_line(a * ViewScale.PX_PER_M, b * ViewScale.PX_PER_M, FAINT, 2.0, 24.0)
