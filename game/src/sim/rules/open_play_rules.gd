class_name OpenPlayRules
extends PhaseRules


func step(sim: MatchSim, inputs: Array[InputFrame], only_team: int) -> void:
	if sim.state.stoppage.active():
		RefereeRules.step_stoppage(sim)
		return
	for team in MatchState.TEAMS:
		if only_team == -1 or only_team == team:
			_buttons(sim, team, inputs[team])
			if sim.state.stoppage.active():
				return
			_move_team(sim, team, inputs[team])
	sim.resolve_bodies()
	if sim.state.stoppage.active():
		return
	BallRules.move(sim)
	OffsideRules.step(sim, only_team)
	if sim.state.stoppage.active():
		return
	var in_air := sim.state.ball.mode == BallState.Mode.PASS
	BallRules.catch_or_pick_up(sim, only_team)
	var just_caught := in_air and sim.state.ball.mode == BallState.Mode.CARRIED
	if not sim.authority or sim.state.stoppage.active():
		return
	for team in MatchState.TEAMS:
		TackleRules.check(sim, team, inputs[team].view_lag)
		if sim.state.stoppage.active() or sim.state.phase != MatchPhase.Id.OPEN_PLAY:
			return
	for team in MatchState.TEAMS:
		AutoSwitch.check(sim, team, just_caught)
	KickRules.check_drop_goal(sim)
	KickRules.check_kickoff(sim)
	if not sim.state.stoppage.active():
		RefereeRules.check_try(sim)
	if not sim.state.stoppage.active():
		RefereeRules.check_out_of_play(sim)


func _buttons(sim: MatchSim, team: int, input: InputFrame) -> void:
	var s := sim.state
	var ball := s.ball
	var carrying := ball.mode == BallState.Mode.CARRIED and ball.holder == s.controlled[team]
	var pass_coming := ball.mode == BallState.Mode.PASS and ball.last_team == team
	if not carrying:
		s.kick_kind[team] = 0
	elif s.players[ball.holder].is_free() and KickRules.charge(sim, team, input):
		return
	if carrying or pass_coming:
		# A pass pressed while the ball is still in the air is thrown as soon as it is caught.
		if sim.pressed(team, input, InputFrame.LEFT):
			start_pass(s, team, MatchSim.pass_side(s, InputFrame.LEFT))
		elif sim.pressed(team, input, InputFrame.RIGHT):
			start_pass(s, team, MatchSim.pass_side(s, InputFrame.RIGHT))
		_charge_pass(sim, team, input, carrying)
	else:
		s.pass_side[team] = 0
		if sim.pressed(team, input, InputFrame.LEFT):
			sim.switch_lock[team] = sim.config.ai.switch_lock_ticks
			s.controlled[team] = PlayerSwitcher.pick(s, team, input.move(), KickRules.landing(ball, sim.config.kick), sim.config.movement)

	var p := s.players[s.controlled[team]]
	if not p.is_free() or not sim.pressed(team, input, InputFrame.ACTION):
		return
	if carrying:
		if ball.mode == BallState.Mode.CARRIED and _in_any_goal(sim, p.pos):
			p.start_action(PlayerState.Action.GROUNDING, sim.config.play.dive_ticks)
	elif _in_any_goal(sim, ball.pos) and (ball.mode == BallState.Mode.LOOSE or ball.mode == BallState.Mode.KICK) \
			and ball.z < 1.0 and p.pos.distance_to(ball.pos) < sim.config.play.ground_reach:
		if p.offside:
			if sim.authority:
				RefereeRules.penalise(sim, Stoppage.Call.OFFSIDE_BALL, s.controlled[team], ball.pos)
			return
		BallRules.give(sim, s.controlled[team], false)
		p.start_action(PlayerState.Action.GROUNDING, sim.config.play.dive_ticks)
	elif not pass_coming:
		if input.move().length() > 0.3:
			p.facing = input.move().angle()
		p.start_action(PlayerState.Action.LUNGE, sim.config.play.lunge_ticks)


## Over either try line: grounding it is a try at one end and makes it dead at the other.
static func _in_any_goal(sim: MatchSim, pos: Vector2) -> bool:
	return sim.config.pitch.in_goal_for(pos, Vector2.UP) or sim.config.pitch.in_goal_for(pos, Vector2.DOWN)


static func start_pass(s: MatchState, team: int, side: int) -> void:
	s.kick_kind[team] = 0
	s.pass_side[team] = side
	s.pass_ticks[team] = 0
	s.pass_released[team] = 0


## A dive starts the moment you press. Keep holding and it becomes a big hit.
func _maybe_big_hit(sim: MatchSim, index: int, input: InputFrame) -> void:
	var p := sim.state.players[index]
	var cfg := sim.config.penalty
	if p.action != PlayerState.Action.LUNGE or not input.held(InputFrame.ACTION) \
			or p.action_ticks != sim.config.play.lunge_ticks - cfg.big_hit_after:
		return
	p.start_action(PlayerState.Action.BIG_HIT, cfg.big_hit_ticks)
	if sim.authority and sim.state.ball.mode == BallState.Mode.CARRIED:
		sim.hit_heading[index] = sim.velocity_ago(sim.state.ball.holder, input.view_lag)


## Tap for short, hold for long.
func _charge_pass(sim: MatchSim, team: int, input: InputFrame, carrying: bool) -> void:
	var s := sim.state
	var side := s.pass_side[team]
	if side == 0:
		return
	if s.pass_released[team] == 0:
		if input.held(MatchSim.pass_button(s, side)):
			s.pass_ticks[team] = mini(s.pass_ticks[team] + 1, 255)
		else:
			s.pass_released[team] = 1
	var is_long := s.pass_ticks[team] >= sim.config.play.long_pass_hold_ticks
	if carrying and (is_long or s.pass_released[team] == 1) and s.players[s.ball.holder].is_free():
		s.pass_side[team] = 0
		BallRules.throw_pass(sim, side, is_long)


func _move_team(sim: MatchSim, team: int, input: InputFrame) -> void:
	var mine := sim.state.controlled[team]
	var p := sim.state.players[mine]
	if p.is_free():
		var kicking := sim.state.kick_kind[team] != 0
		var speed := sim.config.play.carry_speed_scale if mine == sim.state.ball.holder else 1.0
		PlayerMotor.step(p, input.move(), input.held(InputFrame.SPRINT) and not kicking, sim.config.movement, MatchSim.DT,
				sim.config.kick.charge_speed_scale if kicking else speed)
	else:
		_maybe_big_hit(sim, mine, input)
		PlayerMotor.step_action(p, sim.config.movement, sim.config.play, sim.config.penalty, MatchSim.DT)
	TeamAi.move(sim, team)
