class_name Stoppage
extends RefCounted
## The referee has blown. Play resumes with restart_player holding the ball at the mark.
## Until scrums, lineouts and kickoffs exist, every restart works like this.

enum Call { NONE, START, TRY, FORWARD_PASS, KNOCK_ON, INTO_TOUCH, DEAD_BALL }

var call_id: Call = Call.NONE
var ticks_left: int = 0
var ticks_total: int = 1
## Who gets the ball next.
var team: int = 0
var restart_player: int = 0
var mark: Vector2 = Vector2.ZERO


func active() -> bool:
	return ticks_left > 0


func copy_from(o: Stoppage) -> void:
	call_id = o.call_id
	ticks_left = o.ticks_left
	ticks_total = o.ticks_total
	team = o.team
	restart_player = o.restart_player
	mark = o.mark
