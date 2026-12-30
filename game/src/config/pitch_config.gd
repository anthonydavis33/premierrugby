class_name PitchConfig
extends Resource
## Pitch dimensions in metres. The origin is the centre spot, y runs try line to try line (down the screen).

@export var length: float = 100.0
@export var width: float = 50.0
## The 22, measured from the try line.
@export var kick_line: float = 22.0
@export var in_goal_depth: float = 10.0
## Grass outside the lines that players can still run on.
@export var runoff: float = 3.0


## Between the touchlines and the dead ball lines.
func in_play(pos: Vector2) -> bool:
	return absf(pos.x) <= width * 0.5 and absf(pos.y) <= length * 0.5 + in_goal_depth


## Over the try line that a team attacking towards dir wants to reach.
func in_goal_for(pos: Vector2, dir: Vector2) -> bool:
	return in_play(pos) and pos.dot(dir) >= length * 0.5


func half_extents_with_runoff() -> Vector2:
	return Vector2(width * 0.5 + runoff, length * 0.5 + in_goal_depth + runoff)
