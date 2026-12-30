class_name Stoppage
extends RefCounted
## The referee has blown. Everyone walks to their places, then play resumes as next says.
## BALL_IN_HAND gives restart_player the ball at the mark.

enum Call { NONE, START, TRY, FORWARD_PASS, KNOCK_ON, INTO_TOUCH, DEAD_BALL,
		OUT_ON_THE_FULL, BAD_KICKOFF, DROP_GOAL, CONVERTED, MISSED,
		OFFSIDE_TACKLE, OFFSIDE_BALL, OFFSIDE_IN_THE_WAY, HIGH_TURNED, HIGH_LATE, HOLDING_ON,
		PENALTY_GOAL, MISSED_GOAL }
enum Next { BALL_IN_HAND, KICKOFF, CONVERSION, PENALTY, SCRUM, LINEOUT, HALF_TIME, FULL_TIME }

var call_id: Call = Call.NONE
var ticks_left: int = 0
var ticks_total: int = 1
var next: Next = Next.BALL_IN_HAND
## Who gets the ball, or kicks.
var team: int = 0
var restart_player: int = 0
var mark: Vector2 = Vector2.ZERO
## Who gave the penalty away, or NOBODY.
var offender: int = BallState.NOBODY


## The half or the match ends after this call.
func is_last() -> bool:
	return next == Next.HALF_TIME or next == Next.FULL_TIME


func active() -> bool:
	return ticks_left > 0


func copy_from(o: Stoppage) -> void:
	call_id = o.call_id
	ticks_left = o.ticks_left
	ticks_total = o.ticks_total
	next = o.next
	team = o.team
	restart_player = o.restart_player
	mark = o.mark
	offender = o.offender
