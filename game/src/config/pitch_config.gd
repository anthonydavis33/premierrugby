class_name PitchConfig
extends Resource
## Pitch dimensions in metres. The origin is the centre spot, y runs try line to try line (down the screen).

@export var length: float = 100.0
@export var width: float = 50.0
@export var in_goal_depth: float = 10.0
## Grass outside the lines that players can still run on.
@export var runoff: float = 3.0


func half_extents_with_runoff() -> Vector2:
	return Vector2(width * 0.5 + runoff, length * 0.5 + in_goal_depth + runoff)
