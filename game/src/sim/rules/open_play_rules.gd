class_name OpenPlayRules
extends PhaseRules


func step(sim: MatchSim, inputs: Array[InputFrame], only_team: int) -> void:
	if sim.state.stoppage.active():
		RefereeRules.step_stoppage(sim)
		return
	for team in MatchState.TEAMS:
		if only_team == -1 or only_team == team:
			_buttons(sim, team, inputs[team])
			_move_team(sim, team, inputs[team])
	sim.resolve_bodies()
	if sim.state.stoppage.active():
		return
	BallRules.move(sim)
	BallRules.catch_or_pick_up(sim, only_team)
	if not sim.authority:
		return
	for team in MatchState.TEAMS:
		TackleRules.check(sim, team, inputs[team].view_lag)
		if sim.state.stoppage.active():
			return
	RefereeRules.check_try(sim)
	if not sim.state.stoppage.active():
		RefereeRules.check_out_of_play(sim)


func _buttons(sim: MatchSim, team: int, input: InputFrame) -> void:
	var s := sim.state
	var ball := s.ball
	var carrying := ball.mode == BallState.Mode.CARRIED and ball.holder == s.controlled[team]
	var pass_coming := ball.mode == BallState.Mode.PASS and ball.last_team == team
	if carrying or pass_coming:
		# A pass pressed while the ball is still in the air is thrown as soon as it is caught.
		if sim.pressed(team, input, InputFrame.LEFT):
			_start_pass(s, team, -1)
		elif sim.pressed(team, input, InputFrame.RIGHT):
			_start_pass(s, team, 1)
		_charge_pass(sim, team, input, carrying)
	else:
		s.pass_side[team] = 0
		if sim.pressed(team, input, InputFrame.LEFT):
			s.controlled[team] = PlayerSwitcher.pick(s, team, input.move(), ball.pos, sim.config.movement)

	var p := s.players[s.controlled[team]]
	if not p.is_free() or not sim.pressed(team, input, InputFrame.ACTION):
		return
	if carrying:
		if ball.mode == BallState.Mode.CARRIED and sim.config.pitch.in_goal_for(p.pos, MatchSim.attack_dir(team)):
			p.start_action(PlayerState.Action.GROUNDING, sim.config.play.dive_ticks)
	elif not pass_coming:
		if input.move().length() > 0.3:
			p.facing = input.move().angle()
		p.start_action(PlayerState.Action.LUNGE, sim.config.play.lunge_ticks)


func _start_pass(s: MatchState, team: int, side: int) -> void:
	s.pass_side[team] = side
	s.pass_ticks[team] = 0
	s.pass_released[team] = 0


## Tap for short, hold for long.
func _charge_pass(sim: MatchSim, team: int, input: InputFrame, carrying: bool) -> void:
	var s := sim.state
	var side := s.pass_side[team]
	if side == 0:
		return
	if s.pass_released[team] == 0:
		if input.held(InputFrame.LEFT if side < 0 else InputFrame.RIGHT):
			s.pass_ticks[team] = mini(s.pass_ticks[team] + 1, 255)
		else:
			s.pass_released[team] = 1
	var is_long := s.pass_ticks[team] >= sim.config.play.long_pass_hold_ticks
	if carrying and (is_long or s.pass_released[team] == 1) and s.players[s.ball.holder].is_free():
		s.pass_side[team] = 0
		BallRules.throw_pass(sim, side, is_long)


func _move_team(sim: MatchSim, team: int, input: InputFrame) -> void:
	var s := sim.state
	var ball := s.ball
	var move_cfg := sim.config.movement
	var mine := s.controlled[team]
	var spots: Dictionary[int, Vector2] = {}
	var anchor_vel := Vector2.ZERO
	if ball.last_team == team:
		var others := s.members(team)
		others.erase(mine)
		others.erase(ball.holder)
		if ball.mode == BallState.Mode.CARRIED:
			anchor_vel = s.players[ball.holder].vel
		var anchor := ball.target if ball.mode == BallState.Mode.PASS else ball.pos
		others.erase(ball.receiver)
		spots = AttackLine.spots(s, others, anchor, MatchSim.attack_dir(team), sim.config.pitch, sim.config.play)
	for i: int in s.members(team):
		var p := s.players[i]
		if not p.is_free():
			PlayerMotor.step_action(p, move_cfg, sim.config.play, MatchSim.DT)
		elif i == mine:
			PlayerMotor.step(p, input.move(), input.held(InputFrame.SPRINT), move_cfg, MatchSim.DT,
					sim.config.play.carry_speed_scale if i == ball.holder else 1.0)
		elif i == ball.receiver and ball.last_team == team:
			AttackLine.meet_pass(p, ball, move_cfg)
		elif spots.has(i):
			AttackLine.run_to(p, spots[i], anchor_vel, move_cfg)
		else:
			PlayerMotor.step(p, Vector2.ZERO, false, move_cfg, MatchSim.DT)
