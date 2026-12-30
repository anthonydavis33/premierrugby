class_name Stoppage
extends RefCounted
## The referee has blown. Everyone walks to their places, then play resumes as next says.
## Until scrums and lineouts exist, most restarts give restart_player the ball at the mark.

enum Call { NONE, START, TRY, FORWARD_PASS, KNOCK_ON, INTO_TOUCH, DEAD_BALL,
		OUT_ON_THE_FULL, BAD_KICKOFF, DROP_GOAL, CONVERTED, MISSED }
enum Next { BALL_IN_HAND, KICKOFF, CONVERSION }

var call_id: Call = Call.NONE
var ticks_left: int = 0
var ticks_total: int = 1
var next: Next = Next.BALL_IN_HAND
## Who gets the ball, or kicks.
var team: int = 0
var restart_player: int = 0
var mark: Vector2 = Vector2.ZERO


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
