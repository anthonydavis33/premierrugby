class_name OffsideState
extends RefCounted
## Why some players are offside in open play. Who is offside is stored on the players.

enum Kind { NONE, RUCK, KICK }

var kind: Kind = Kind.NONE
## The team that has players offside.
var team: int = 0
## Ruck only: the y of the line they have to get back behind.
var line: float = 0.0
## Where the other team got the ball, and who did. NOBODY until they have it.
var from: Vector2 = Vector2.ZERO
var holder: int = BallState.NOBODY


func copy_from(o: OffsideState) -> void:
	kind = o.kind
	team = o.team
	line = o.line
	from = o.from
	holder = o.holder
