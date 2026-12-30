class_name ClockRules
extends RefCounted
## The clock runs from the first kickoff of a half without stopping. Once time is up, play goes on until
## the ball is dead.


static func step(s: MatchState) -> void:
	if s.clock_on:
		s.clock += 1


static func time_up(s: MatchState) -> bool:
	return s.clock_on and s.clock >= s.half_ticks


## What really follows a whistle: the end of the half, if time is up and nothing is still owed.
static func after_whistle(sim: MatchSim, call_id: Stoppage.Call, next: Stoppage.Next) -> Stoppage.Next:
	var s := sim.state
	# No kickoff either if time runs out before the teams are back at halfway.
	var too_late := next == Stoppage.Next.KICKOFF and s.clock_on and s.clock + sim.config.play.whistle_ticks >= s.half_ticks
	if not time_up(s) and not too_late:
		return next
	match next:
		# A try still gets its conversion, and a penalty can still be taken.
		Stoppage.Next.CONVERSION, Stoppage.Next.PENALTY:
			return next
	# A penalty kicked to touch still gets its lineout. A bad kickoff must not be a way to end the match.
	if call_id == Stoppage.Call.BAD_KICKOFF \
			or (next == Stoppage.Next.LINEOUT and s.ball.kind == BallState.Kick.PENALTY):
		return next
	return Stoppage.Next.HALF_TIME if s.half == 1 else Stoppage.Next.FULL_TIME
