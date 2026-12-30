class_name BreakRules
extends PhaseRules
## Half time and full time. Both people press to move on. Half time also ends by itself.


static func begin(sim: MatchSim, phase: MatchPhase.Id) -> void:
	var s := sim.state
	s.clock_on = false
	s.break_ticks = 0
	s.ready = [0, 0]
	if phase == MatchPhase.Id.HALF_TIME:
		s.half = 2
		s.clock = 0
	for p in s.players:
		p.start_action(PlayerState.Action.NONE, 0)
		p.stamina = 1.0
		p.exhausted = false
	BallRules.drop(sim, Vector2.ZERO, Vector2.ZERO)
	s.ball.last_team = BallState.NOBODY
	s.ball.in_goal_by = BallState.NOBODY
	sim.place_formation()
	sim.enter_phase(phase)


func step(sim: MatchSim, inputs: Array[InputFrame], only_team: int) -> void:
	var s := sim.state
	s.break_ticks += 1
	for team in MatchState.TEAMS:
		if (only_team == -1 or only_team == team) and s.break_ticks > sim.config.play.break_min_ticks \
				and sim.pressed(team, inputs[team], InputFrame.ACTION):
			s.ready[team] = 1
	if not sim.authority:
		return
	var both := s.ready[0] == 1 and s.ready[1] == 1
	if s.phase == MatchPhase.Id.HALF_TIME:
		if both or s.break_ticks >= sim.config.play.half_time_ticks:
			sim.kick_off(1 - s.first_kicker)
	elif both:
		sim.rematch()
