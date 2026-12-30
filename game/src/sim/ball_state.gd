class_name BallState
extends RefCounted

enum Mode { LOOSE, CARRIED, PASS }

const NOBODY: int = -1
## carried_ticks value meaning "not a fresh catch".
const SECURE: int = 255

var mode: Mode = Mode.LOOSE
var pos: Vector2 = Vector2.ZERO
var vel: Vector2 = Vector2.ZERO
var holder: int = NOBODY
## The last team to have it, or NOBODY at the very start.
var last_team: int = NOBODY
## Ticks since it was caught from a pass.
var carried_ticks: int = SECURE

# Only meaningful during a pass.
var receiver: int = NOBODY
var target: Vector2 = Vector2.ZERO
var flight_ticks: int = 0
var flight_total: int = 1


func copy_from(o: BallState) -> void:
	mode = o.mode
	pos = o.pos
	vel = o.vel
	holder = o.holder
	last_team = o.last_team
	carried_ticks = o.carried_ticks
	receiver = o.receiver
	target = o.target
	flight_ticks = o.flight_ticks
	flight_total = o.flight_total


## Height for drawing only, in metres.
func height() -> float:
	if mode != Mode.PASS:
		return 0.0
	var t := clampf(float(flight_ticks) / flight_total, 0.0, 1.0)
	return 0.8 + sin(t * PI) * flight_total * 0.03
