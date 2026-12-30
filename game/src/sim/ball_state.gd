class_name BallState
extends RefCounted

enum Mode { LOOSE, CARRIED, PASS, KICK }
enum Kick { NONE, PUNT, GRUBBER, DROP, KICKOFF, PENALTY }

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

# Only meaningful after a kick, until someone picks it up. flight_ticks counts from the kick.
var kind: Kick = Kick.NONE
## Height and upward speed.
var z: float = 0.0
var up: float = 0.0
var bounces: int = 0
var kicker: int = NOBODY
var kicked_from: Vector2 = Vector2.ZERO
var kick_seed: int = 0

## Which team brought it into the in-goal it is lying in, or NOBODY in the field of play.
var in_goal_by: int = NOBODY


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
	kind = o.kind
	z = o.z
	up = o.up
	bounces = o.bounces
	kicker = o.kicker
	kicked_from = o.kicked_from
	kick_seed = o.kick_seed
	in_goal_by = o.in_goal_by


## Height for drawing only, in metres.
func height() -> float:
	if mode == Mode.KICK or mode == Mode.LOOSE:
		return z
	if mode != Mode.PASS:
		return 0.0
	var t := clampf(float(flight_ticks) / flight_total, 0.0, 1.0)
	return 0.8 + sin(t * PI) * flight_total * 0.03
