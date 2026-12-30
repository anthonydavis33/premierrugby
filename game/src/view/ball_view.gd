class_name BallView
extends Node2D
## Placeholder ball: an oval with a shadow that separates as it rises.

var _height: float = 0.0
var _angle: float = 0.0


func show_state(pos_m: Vector2, height_m: float, carried: bool, delta: float) -> void:
	var before := position
	position = pos_m * ViewScale.PX_PER_M
	_height = height_m * ViewScale.PX_PER_M * 0.6
	if carried:
		_angle = 0.4
	else:
		_angle += minf(before.distance_to(position) * 0.06, delta * 25.0)
	queue_redraw()


func _draw() -> void:
	if _height > 1.0:
		_oval(Vector2(0, 3), Color(0, 0, 0, 0.3), 1.0)
	_oval(Vector2(0, -_height), Color("3a2413"), 1.35)
	_oval(Vector2(0, -_height), Color("f3e3c0"), 1.0)


func _oval(at: Vector2, color: Color, size: float) -> void:
	draw_set_transform(at, _angle, Vector2(1.55, 1.0) * size)
	draw_circle(Vector2.ZERO, 5.0, color)
	draw_set_transform(Vector2.ZERO)
