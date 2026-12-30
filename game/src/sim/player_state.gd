class_name PlayerState
extends RefCounted

var pos: Vector2 = Vector2.ZERO
var vel: Vector2 = Vector2.ZERO
var facing: float = 0.0
var stamina: float = 1.0
## Ran out of stamina and has not recovered enough to sprint yet.
var exhausted: bool = false


func copy_from(o: PlayerState) -> void:
	pos = o.pos
	vel = o.vel
	facing = o.facing
	stamina = o.stamina
	exhausted = o.exhausted
