class_name PenaltyRules
extends PhaseRules
## The team with the penalty picks: tap and go, kick to touch, or kick at goal.


static func begin(sim: MatchSim, team: int, kicker: int) -> void:
	sim.state.set_kick.begin(team, kicker, sim.state.players[kicker].pos)
	BallRules.give(sim, kicker, false)
	sim.enter_phase(MatchPhase.Id.PENALTY)


static func can_kick_at_goal(spot: Vector2, team: int, config: MatchConfig) -> bool:
	return spot.distance_to(MatchSim.attack_dir(team) * config.pitch.length * 0.5) <= config.penalty.goal_range


func step(sim: MatchSim, inputs: Array[InputFrame], only_team: int) -> void:
	var s := sim.state
	var kick := s.set_kick
	kick.ticks += 1
	for team in MatchState.TEAMS:
		if only_team != -1 and only_team != team:
			continue
		for i: int in s.members(team):
			var p := s.players[i]
			var free := team != kick.team and i == s.controlled[team]
			PlayerMotor.step(p, inputs[team].move() if free else Vector2.ZERO, false, sim.config.movement, MatchSim.DT)
			if free:
				_stay_back(sim, p, team)
		if team != kick.team:
			if sim.pressed(team, inputs[team], InputFrame.LEFT):
				s.controlled[team] = PlayerSwitcher.pick(s, team, inputs[team].move(), s.ball.pos, sim.config.movement)
		elif _choose(sim, inputs[team]):
			return
	BallRules.move(sim)


## Returns true once play has moved on.
static func _choose(sim: MatchSim, input: InputFrame) -> bool:
	var s := sim.state
	var kick := s.set_kick
	var team := kick.team
	if s.kick_kind[team] == 0:
		if sim.pressed(team, input, InputFrame.DROP) and can_kick_at_goal(kick.spot, team, sim.config):
			ConversionRules.begin(sim, team, kick.kicker, sim.config.penalty.points)
			return true
		if sim.pressed(team, input, InputFrame.ACTION) or kick.ticks >= sim.config.penalty.choose_ticks:
			sim.enter_phase(MatchPhase.Id.OPEN_PLAY)
			return true
		if not sim.pressed(team, input, InputFrame.PUNT):
			return false
	if kick.ticks >= sim.config.penalty.choose_ticks:
		# Held for too long: it goes now.
		input = InputFrame.create(input.move(), 0)
	if not KickRules.charge(sim, team, input):
		return false
	s.ball.kind = BallState.Kick.PENALTY
	sim.enter_phase(MatchPhase.Id.OPEN_PLAY)
	return true


static func _stay_back(sim: MatchSim, p: PlayerState, team: int) -> void:
	var attack := MatchSim.attack_dir(1 - team)
	var line := minf(sim.state.set_kick.spot.dot(attack) + sim.config.penalty.retreat, sim.config.pitch.length * 0.5)
	if p.pos.dot(attack) < line:
		p.pos.y = line * attack.y
