class_name PlayerView
extends Node2D
## One placeholder player: a disc with a number, facing notch, and a ring when you control it.

const RADIUS: float = 12.0

var _color: Color
var _is_mine: bool = false
var _facing: float = 0.0
var _stamina: float = 1.0
var _exhausted: bool = false
var _action: PlayerState.Action = PlayerState.Action.NONE

@onready var _number: Label = $Number


func setup(number: int, color: Color) -> void:
	_color = color
	_number.text = str(number)


func show_state(pos_m: Vector2, facing: float, stamina: float, is_exhausted: bool, mine: bool,
		action: PlayerState.Action, lift: float) -> void:
	position = pos_m * ViewScale.PX_PER_M
	# Bigger is closer to the camera.
	scale = Vector2.ONE * (1.0 + 0.45 * lift)
	_facing = facing
	_stamina = stamina
	_exhausted = is_exhausted
	_is_mine = mine
	_action = action
	z_index = 1 if mine else 0
	queue_redraw()


func _draw() -> void:
	draw_circle(Vector2(0, 4), RADIUS, Color(0, 0, 0, 0.25))
	if _action == PlayerState.Action.DOWN:
		_body(Vector2(1.45, 0.7), _color.darkened(0.35))
	elif _action == PlayerState.Action.BIG_HIT:
		_body(Vector2(1.7, 0.85), _color.lightened(0.3))
	elif _action == PlayerState.Action.LUNGE or _action == PlayerState.Action.GROUNDING:
		_body(Vector2(1.5, 0.75), _color)
	else:
		_standing()
	if not _is_mine:
		return
	draw_arc(Vector2.ZERO, RADIUS + 6.0, 0.0, TAU, 32, Color.WHITE, 2.5)
	var bar := Rect2(-18, -32, 36, 5)
	draw_rect(bar.grow(1.0), Color(0, 0, 0, 0.6))
	bar.size.x *= _stamina
	draw_rect(bar, Color("e8563f") if _exhausted else Color("7de05a"))


## Stretched along the direction they are diving.
func _body(shape: Vector2, color: Color) -> void:
	draw_set_transform(Vector2.ZERO, _facing, shape)
	draw_circle(Vector2.ZERO, RADIUS, color)
	draw_set_transform(Vector2.ZERO)


func _standing() -> void:
	var nose := Vector2.from_angle(_facing)
	var side := nose.orthogonal() * 6.0
	draw_colored_polygon([nose * (RADIUS + 7.0), nose * 8.0 + side, nose * 8.0 - side], _color.lightened(0.35))
	draw_circle(Vector2.ZERO, RADIUS, _color)
