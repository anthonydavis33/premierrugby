class_name KickoffRules
extends PhaseRules
## Everyone waits on their own side while one player kicks off with the usual kick buttons.


static func begin(sim: MatchSim, team: int, kicker: int) -> void:
	sim.state.set_kick.begin(team, kicker, sim.state.players[kicker].pos)
	for t in MatchState.TEAMS:
		sim.state.kick_kind[t] = 0
	BallRules.give(sim, kicker, false)
	sim.enter_phase(MatchPhase.Id.KICKOFF)


func step(sim: MatchSim, inputs: Array[InputFrame], only_team: int) -> void:
	var s := sim.state
	var kick := s.set_kick
	kick.ticks += 1
	for team in MatchState.TEAMS:
		if only_team != -1 and only_team != team:
			continue
		for i: int in s.members(team):
			var p := s.players[i]
			var free := i == s.controlled[team] and i != kick.kicker
			PlayerMotor.step(p, inputs[team].move() if free else Vector2.ZERO, false, sim.config.movement, MatchSim.DT)
			if not free or p.vel.length() < 0.5:
				p.facing = (kick.spot - p.pos).angle() if i != kick.kicker else MatchSim.attack_dir(team).angle()
			_stay_back(sim, i)
		if team != kick.team:
			if sim.pressed(team, inputs[team], InputFrame.LEFT):
				s.controlled[team] = PlayerSwitcher.pick(s, team, inputs[team].move(), s.ball.pos, sim.config.movement)
			continue
		if _take(sim, inputs[team]):
			s.clock_on = true
			sim.enter_phase(MatchPhase.Id.OPEN_PLAY)
			return
	BallRules.move(sim)


func _take(sim: MatchSim, input: InputFrame) -> bool:
	var s := sim.state
	var team := s.set_kick.team
	if s.set_kick.ticks >= sim.config.kick.kickoff_limit_ticks:
		if s.kick_kind[team] == 0:
			s.kick_ticks[team] = 25
		KickRules.start(sim, s.set_kick.kicker, KickRules.from_hand(sim, team, input), BallState.Kick.KICKOFF)
		return true
	if not KickRules.charge(sim, team, input):
		return false
	s.ball.kind = BallState.Kick.KICKOFF
	s.ball.bounces = 0
	return true


## The kicking team stays behind halfway, the others 10 m back.
static func _stay_back(sim: MatchSim, index: int) -> void:
	var s := sim.state
	var p := s.players[index]
	var team := s.team_of(index)
	var attack := MatchSim.attack_dir(team)
	var room := 0.0 if team == s.set_kick.team else sim.config.kick.kickoff_must_travel
	var ahead := p.pos.dot(attack) + room
	if index != s.set_kick.kicker and ahead > 0.0:
		p.pos -= attack * ahead
	var half := sim.config.pitch.width * 0.5
	p.pos.x = clampf(p.pos.x, -half, half)
