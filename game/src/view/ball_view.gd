class_name BallView
extends Node2D
## The ball while nobody is carrying it. Carried, it is part of the player's sprite.

## Turns per metre travelled.
const SPIN: float = 0.16

var _turn: float = 0.0
var _last_m: Vector2

@onready var _sprite: Sprite2D = $Sprite


func _ready() -> void:
	_sprite.scale = Vector2.ONE * ViewScale.ART


func show_state(f: ViewFrame, delta: float) -> void:
	position = f.ball_pos * ViewScale.PX_PER_M
	# The tick after a throw it is still in their hands.
	visible = f.ball_holder == BallState.NOBODY
	var moved := f.ball_pos.distance_to(_last_m)
	_last_m = f.ball_pos
	if moved < 2.0 and delta > 0.0:
		_turn += minf(moved * SPIN, delta * 5.0)
	_sprite.frame = int(fposmod(_turn * 2.0, 1.0) * 8.0) % 8
	_sprite.offset = Vector2(0, -4.0 - f.ball_height * ViewScale.UP_ART_PX)
	# High balls pass over everyone. Low ones are sorted with the players.
	z_index = 4 if f.ball_height > 1.8 else 0
