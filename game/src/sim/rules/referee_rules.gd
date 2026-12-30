class_name RefereeRules
extends RefCounted
## Stops play, awards tries, and restarts.


## team gets the ball at the mark.
static func blow(sim: MatchSim, call_id: Stoppage.Call, team: int, where: Vector2) -> void:
	var play := sim.config.play
	var pitch := sim.config.pitch
	var stop := sim.state.stoppage
	stop.call_id = call_id
	stop.team = team
	var limit := Vector2(pitch.width, pitch.length) * 0.5 - Vector2.ONE * play.mark_margin
	stop.mark = where.clamp(-limit, limit)
	match call_id:
		Stoppage.Call.TRY:
			stop.ticks_total = play.try_ticks
		Stoppage.Call.START:
			stop.ticks_total = play.start_ticks
		_:
			stop.ticks_total = play.whistle_ticks
	stop.ticks_left = stop.ticks_total
	stop.restart_player = sim.state.nearest(team, stop.mark)
	if stop.restart_player == -1:
		stop.restart_player = sim.state.first_of(team)
	for t in MatchState.TEAMS:
		sim.state.pass_side[t] = 0


## Carrying the ball out, or letting it roll out, gives it to the other team.
static func check_out_of_play(sim: MatchSim) -> void:
	var ball := sim.state.ball
	if ball.last_team == BallState.NOBODY or sim.config.pitch.in_play(ball.pos):
		return
	var sideways := absf(ball.pos.x) > sim.config.pitch.width * 0.5
	blow(sim, Stoppage.Call.INTO_TOUCH if sideways else Stoppage.Call.DEAD_BALL, 1 - ball.last_team, ball.pos)


static func check_try(sim: MatchSim) -> void:
	var ball := sim.state.ball
	if ball.mode != BallState.Mode.CARRIED:
		return
	var p := sim.state.players[ball.holder]
	var team := sim.state.team_of(ball.holder)
	if p.action == PlayerState.Action.GROUNDING and p.action_ticks <= 1 \
			and sim.config.pitch.in_goal_for(p.pos, MatchSim.attack_dir(team)):
		sim.state.scores[team] += sim.config.play.try_points
		blow(sim, Stoppage.Call.TRY, 1 - team, Vector2.ZERO)


static func step_stoppage(sim: MatchSim) -> void:
	var s := sim.state
	var stop := s.stoppage
	var play := sim.config.play
	stop.ticks_left -= 1
	var elapsed := stop.ticks_total - stop.ticks_left
	@warning_ignore("integer_division")
	if elapsed == stop.ticks_total / 2:
		BallRules.give(sim, stop.restart_player, false)
	BallRules.move(sim)
	if elapsed <= mini(play.whistle_hold_ticks, stop.ticks_total / 3):
		for p in s.players:
			if p.is_free():
				PlayerMotor.step(p, Vector2.ZERO, false, sim.config.movement, MatchSim.DT)
			else:
				PlayerMotor.step_action(p, sim.config.movement, play, MatchSim.DT)
		return

	var spots := _restart_spots(sim)
	for i in s.players.size():
		var p := s.players[i]
		p.start_action(PlayerState.Action.NONE, 0)
		p.stamina = minf(1.0, p.stamina + sim.config.movement.idle_regen * MatchSim.DT)
		var to := spots[i] - p.pos
		# Fast enough to get there in time, however far away it is.
		var speed := maxf(sim.config.movement.jog_speed, to.length() / maxf(0.1, (stop.ticks_left - 12) * MatchSim.DT))
		p.vel = (to / MatchSim.DT).limit_length(speed)
		p.pos += p.vel * MatchSim.DT
		p.facing = to.angle() if to.length() > 0.5 else MatchSim.attack_dir(s.team_of(i)).angle()
	if stop.ticks_left == 0:
		for i in s.players.size():
			s.players[i].pos = spots[i]
			s.players[i].vel = Vector2.ZERO
		BallRules.give(sim, stop.restart_player, false)
		s.controlled[1 - stop.team] = s.nearest(1 - stop.team, stop.mark)


static func _restart_spots(sim: MatchSim) -> Dictionary[int, Vector2]:
	var s := sim.state
	var stop := s.stoppage
	var play := sim.config.play
	var pitch := sim.config.pitch
	var attack := MatchSim.attack_dir(stop.team)
	var receivers := s.members(stop.team)
	receivers.erase(stop.restart_player)
	var out := AttackLine.spots(s, receivers, stop.mark, attack, pitch, play)
	out[stop.restart_player] = stop.mark
	# The other team spreads across the pitch in a flat line, in their current left to right order.
	var others := s.members(1 - stop.team)
	others.sort_custom(func(a: int, b: int) -> bool:
		var xa := s.players[a].pos.x
		var xb := s.players[b].pos.x
		return a < b if is_equal_approx(xa, xb) else xa < xb)
	var gap := pitch.width / others.size()
	for n in others.size():
		var x := -pitch.width * 0.5 + gap * (n + 0.5)
		out[others[n]] = Vector2(x, stop.mark.y + attack.y * play.defence_distance)
	return out
