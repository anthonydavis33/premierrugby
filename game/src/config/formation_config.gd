class_name FormationConfig
extends Resource
## Starting spots in metres for the team attacking up the screen (-y). The other team is rotated 180 degrees.

@export var roles: PackedStringArray
@export var spots: PackedVector2Array


func spot_for(index: int, team: int) -> Vector2:
	return spots[index] if team == 0 else -spots[index]
