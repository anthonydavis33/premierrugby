class_name PlayerState
extends RefCounted

enum Action {
	NONE,
	LUNGE,  ## Diving into a tackle.
	RECOVER,  ## Missed, getting balance back.
	DOWN,  ## On the ground.
	GROUNDING,  ## Diving to score.
}

var pos: Vector2 = Vector2.ZERO
var vel: Vector2 = Vector2.ZERO
var facing: float = 0.0
var stamina: float = 1.0
## Ran out of stamina and has not recovered enough to sprint yet.
var exhausted: bool = false
var action: Action = Action.NONE
var action_ticks: int = 0


func start_action(what: Action, ticks: int) -> void:
	action = what
	action_ticks = ticks


func is_free() -> bool:
	return action == Action.NONE


## Can catch or pick up the ball.
func can_handle() -> bool:
	return action == Action.NONE or action == Action.LUNGE


func copy_from(o: PlayerState) -> void:
	pos = o.pos
	vel = o.vel
	facing = o.facing
	stamina = o.stamina
	exhausted = o.exhausted
	action = o.action
	action_ticks = o.action_ticks
