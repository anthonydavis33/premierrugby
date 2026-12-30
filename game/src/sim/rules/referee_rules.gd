class_name RefereeRules
extends RefCounted
## Stops play, awards tries, and restarts.


## team gets the ball at the mark, or takes the kick if next says so.
static func blow(sim: MatchSim, call_id: Stoppage.Call, team: int, where: Vector2,
		next: Stoppage.Next = Stoppage.Next.BALL_IN_HAND) -> void:
	var play := sim.config.play
	var pitch := sim.config.pitch
	var stop := sim.state.stoppage
	next = ClockRules.after_whistle(sim, call_id, next)
	stop.call_id = call_id
	stop.team = team
	stop.next = next
	stop.offender = BallState.NOBODY
	OffsideRules.clear(sim)
	var limit := Vector2(pitch.width, pitch.length) * 0.5 - Vector2.ONE * play.mark_margin
	stop.mark = where.clamp(-limit, limit)
	if next == Stoppage.Next.LINEOUT:
		stop.mark.x = pitch.width * 0.5 * (1.0 if where.x >= 0.0 else -1.0)
	match call_id:
		Stoppage.Call.TRY:
			stop.ticks_total = play.try_ticks
		Stoppage.Call.START:
			stop.ticks_total = play.start_ticks
		_ when next == Stoppage.Next.PENALTY:
			stop.ticks_total = sim.config.penalty.stoppage_ticks
		_ when next == Stoppage.Next.SCRUM or next == Stoppage.Next.LINEOUT:
			stop.ticks_total = sim.config.set_piece.stoppage_ticks
		_:
			stop.ticks_total = play.whistle_ticks
	stop.ticks_left = stop.ticks_total
	stop.restart_player = sim.state.nearest(team, stop.mark)
	if stop.restart_player == -1:
		stop.restart_player = sim.state.first_of(team)
	if next == Stoppage.Next.SCRUM:
		stop.restart_player = sim.state.first_of(team) + sim.config.set_piece.half
	elif next == Stoppage.Next.LINEOUT:
		stop.restart_player = sim.state.first_of(team) + sim.config.set_piece.thrower
	for t in MatchState.TEAMS:
		sim.state.pass_side[t] = 0
		sim.state.kick_kind[t] = 0
	# Stoppages are run by open play, whichever phase the whistle went in.
	if sim.state.phase != MatchPhase.Id.OPEN_PLAY:
		sim.enter_phase(MatchPhase.Id.OPEN_PLAY)


## A penalty against one player, at the spot where it happened.
static func penalise(sim: MatchSim, call_id: Stoppage.Call, offender: int, where: Vector2) -> void:
	blow(sim, call_id, 1 - sim.state.team_of(offender), where, Stoppage.Next.PENALTY)
	sim.state.stoppage.offender = offender


static func check_out_of_play(sim: MatchSim) -> void:
	var ball := sim.state.ball
	var pitch := sim.config.pitch
	if ball.last_team == BallState.NOBODY or pitch.in_play(ball.pos):
		return
	var other := 1 - ball.last_team
	if ball.kind == BallState.Kick.KICKOFF and ball.bounces == 0:
		KickRules.bad_kickoff(sim)
	elif absf(ball.pos.y) > pitch.length * 0.5:
		_dead_in_goal(sim)
	elif ball.kind == BallState.Kick.PENALTY:
		# A penalty kicked to touch: the kicking team keeps the ball.
		blow(sim, Stoppage.Call.INTO_TOUCH, ball.last_team, ball.pos, Stoppage.Next.LINEOUT)
	elif ball.mode == BallState.Mode.KICK and ball.bounces == 0 \
			and ball.kicked_from.dot(MatchSim.attack_dir(other)) < pitch.length * 0.5 - pitch.kick_line:
		# Straight out from outside your own 22: no ground gained.
		var level := Vector2(ball.pos.x, ball.kicked_from.y)
		blow(sim, Stoppage.Call.OUT_ON_THE_FULL, other, level, Stoppage.Next.LINEOUT)
	else:
		blow(sim, Stoppage.Call.INTO_TOUCH, other, ball.pos, Stoppage.Next.LINEOUT)


## Dead over a try line. If the other team put it there, the defenders restart from their line.
## If they took it back themselves, the attackers get a scrum 5 m out.
static func _dead_in_goal(sim: MatchSim) -> void:
	var ball := sim.state.ball
	var defenders := 1 if ball.pos.y < 0.0 else 0
	var by := ball.in_goal_by if ball.in_goal_by != BallState.NOBODY else ball.last_team
	if by == defenders:
		blow(sim, Stoppage.Call.DEAD_BALL, 1 - defenders, ball.pos, Stoppage.Next.SCRUM)
	else:
		blow(sim, Stoppage.Call.DEAD_BALL, defenders, ball.pos)


## Grounding the ball in goal scores at one end and makes it dead at the other.
static func check_try(sim: MatchSim) -> void:
	var ball := sim.state.ball
	if ball.mode != BallState.Mode.CARRIED:
		return
	var p := sim.state.players[ball.holder]
	var team := sim.state.team_of(ball.holder)
	if p.action != PlayerState.Action.GROUNDING or p.action_ticks > 1:
		return
	if sim.config.pitch.in_goal_for(p.pos, MatchSim.attack_dir(team)):
		sim.state.add_score(team, MatchState.Stat.TRIES, sim.config.play.try_points)
		blow(sim, Stoppage.Call.TRY, team, Vector2.ZERO, Stoppage.Next.CONVERSION)
		sim.state.stoppage.mark = ConversionRules.spot_for(sim, team, p.pos)
		# Whoever scored takes the kick.
		sim.state.stoppage.restart_player = ball.holder
	elif sim.config.pitch.in_goal_for(p.pos, -MatchSim.attack_dir(team)):
		_dead_in_goal(sim)


static func step_stoppage(sim: MatchSim) -> void:
	var s := sim.state
	var stop := s.stoppage
	var play := sim.config.play
	stop.ticks_left -= 1
	var elapsed := stop.ticks_total - stop.ticks_left
	@warning_ignore("integer_division")
	if elapsed == stop.ticks_total / 2 and not stop.is_last():
		BallRules.give(sim, stop.restart_player, false)
	BallRules.move(sim)
	if stop.is_last() or elapsed <= mini(play.whistle_hold_ticks, stop.ticks_total / 3):
		for p in s.players:
			if p.is_free():
				PlayerMotor.step(p, Vector2.ZERO, false, sim.config.movement, MatchSim.DT)
			else:
				PlayerMotor.step_action(p, sim.config.movement, play, sim.config.penalty, MatchSim.DT)
		if stop.ticks_left == 0:
			BreakRules.begin(sim, MatchPhase.Id.HALF_TIME if stop.next == Stoppage.Next.HALF_TIME else MatchPhase.Id.FULL_TIME)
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
		match stop.next:
			Stoppage.Next.KICKOFF:
				# Receive with someone deep, in the middle.
				var deep := stop.mark + MatchSim.attack_dir(stop.team) * play.kickoff_deep
				s.controlled[1 - stop.team] = s.nearest(1 - stop.team, deep)
				KickoffRules.begin(sim, stop.team, stop.restart_player)
			Stoppage.Next.CONVERSION:
				ConversionRules.begin(sim, stop.team, stop.restart_player, sim.config.kick.conversion_points)
			Stoppage.Next.PENALTY:
				PenaltyRules.begin(sim, stop.team, stop.restart_player)
			Stoppage.Next.SCRUM:
				SetPieceRules.begin(sim, MatchPhase.Id.SCRUM, stop.team, stop.mark)
			Stoppage.Next.LINEOUT:
				SetPieceRules.begin(sim, MatchPhase.Id.LINEOUT, stop.team, stop.mark)


static func _restart_spots(sim: MatchSim) -> Dictionary[int, Vector2]:
	var s := sim.state
	var stop := s.stoppage
	var play := sim.config.play
	var pitch := sim.config.pitch
	var attack := MatchSim.attack_dir(stop.team)
	var receivers := s.members(stop.team)
	receivers.erase(stop.restart_player)
	if stop.next == Stoppage.Next.KICKOFF or stop.next == Stoppage.Next.CONVERSION:
		return _kick_spots(sim, receivers)
	if stop.next == Stoppage.Next.SCRUM or stop.next == Stoppage.Next.LINEOUT:
		return SetPieceRules.restart_spots(sim)
	var out := AttackLine.spots(s, receivers, stop.mark, attack, pitch, play)
	out[stop.restart_player] = stop.mark
	# The other team spreads across the pitch in a flat line, in their current left to right order.
	var others := s.members(1 - stop.team)
	others.sort_custom(func(a: int, b: int) -> bool:
		var xa := s.players[a].pos.x
		var xb := s.players[b].pos.x
		return a < b if is_equal_approx(xa, xb) else xa < xb)
	var gap := pitch.width / others.size()
	var line := stop.mark.dot(attack) + play.defence_distance
	if stop.next == Stoppage.Next.PENALTY:
		# Never further back than their own try line.
		line = minf(stop.mark.dot(attack) + sim.config.penalty.retreat, pitch.length * 0.5)
	for n in others.size():
		var x := -pitch.width * 0.5 + gap * (n + 0.5)
		out[others[n]] = Vector2(x, line * attack.y)
	return out


## Kickoff: kickers level behind the ball, receivers in a front and a deep row.
## Conversion: kickers behind the ball, defenders on their try line.
static func _kick_spots(sim: MatchSim, kickers: Array) -> Dictionary[int, Vector2]:
	var stop := sim.state.stoppage
	var play := sim.config.play
	var attack := MatchSim.attack_dir(stop.team)
	var kickoff := stop.next == Stoppage.Next.KICKOFF
	var out: Dictionary[int, Vector2] = {stop.restart_player: stop.mark}
	var others := sim.state.members(1 - stop.team)
	_spread(sim, kickers, stop.mark.y - attack.y * (1.5 if kickoff else 8.0), 0.0, out)
	if kickoff:
		_spread(sim, others, stop.mark.y + attack.y * play.kickoff_front, attack.y * (play.kickoff_deep - play.kickoff_front), out)
	else:
		_spread(sim, others, attack.y * (sim.config.pitch.length * 0.5 + 1.0), 0.0, out)
	return out


## Evenly across the pitch in their current left to right order. Every other player stands deep.
static func _spread(sim: MatchSim, indices: Array, y: float, deep: float, out: Dictionary[int, Vector2]) -> void:
	var s := sim.state
	indices.sort_custom(func(a: int, b: int) -> bool:
		var xa := s.players[a].pos.x
		var xb := s.players[b].pos.x
		return a < b if is_equal_approx(xa, xb) else xa < xb)
	var gap := sim.config.pitch.width / indices.size()
	for n in indices.size():
		out[indices[n]] = Vector2(-sim.config.pitch.width * 0.5 + gap * (n + 0.5), y + (deep if n % 2 == 1 else 0.0))
