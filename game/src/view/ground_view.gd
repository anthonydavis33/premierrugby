class_name GroundView
extends Node2D
## Flat on the grass, under everyone: shadows, and the ring and arrow of the player you control.

const SHADOW := Color(0.04, 0.09, 0.1, 0.34)
## Circles on the ground look half as tall from this camera.
const FLAT := Vector2(1.0, SpriteRig.TILT_GROUND)
const RING: float = 17.0

var _frame: ViewFrame
var _views: Array[PlayerView] = []


func setup(views: Array[PlayerView]) -> void:
	_views = views


func show_state(f: ViewFrame) -> void:
	_frame = f
	queue_redraw()


func _draw() -> void:
	if _frame == null:
		return
	for i in _views.size():
		var low := _frame.actions[i] in [PlayerState.Action.DOWN, PlayerState.Action.LUNGE, PlayerState.Action.GROUNDING]
		_circle(_views[i].shown_m, 15.0 if low else 11.0 * (1.0 - 0.3 * _frame.lifts[i]), SHADOW)
	if _frame.ball_holder == BallState.NOBODY:
		_circle(_frame.ball_pos, 6.5, Color(SHADOW, maxf(0.15, 0.45 - _frame.ball_height * 0.03)))
	var mine := _frame.controlled
	draw_set_transform(_views[mine].shown_m * ViewScale.PX_PER_M, 0.0, FLAT)
	draw_arc(Vector2.ZERO, RING, 0.0, TAU, 40, Color.WHITE, 2.6)
	var way := Vector2.from_angle(_frame.facings[mine])
	draw_colored_polygon([way * (RING + 11.0), way * (RING + 3.0) + way.orthogonal() * 7.0,
			way * (RING + 3.0) - way.orthogonal() * 7.0], Color.WHITE)
	draw_set_transform(Vector2.ZERO)


func _circle(at_m: Vector2, radius: float, color: Color) -> void:
	draw_set_transform(at_m * ViewScale.PX_PER_M, 0.0, FLAT)
	draw_circle(Vector2.ZERO, radius, color)
