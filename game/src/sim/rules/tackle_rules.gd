class_name TackleRules
extends RefCounted
## Host only: decides whether a lunge brings the carrier down.


static func check(sim: MatchSim, team: int, view_lag: int) -> void:
	var s := sim.state
	var ball := s.ball
	if ball.mode != BallState.Mode.CARRIED or s.team_of(ball.holder) == team:
		return
	var play := sim.config.play
	var now := s.players[ball.holder].pos
	# Judge the tackle by where the tackler saw the carrier, within limits.
	var seen := sim.position_ago(ball.holder, clampi(view_lag, 0, play.max_rewind_ticks))
	for i: int in s.members(team):
		var tackler := s.players[i]
		var big := tackler.action == PlayerState.Action.BIG_HIT
		if tackler.action != PlayerState.Action.LUNGE and not big:
			continue
		if i != s.controlled[team]:
			if tackler.offside:
				continue
			# AI defenders see the present, and reach less far.
			if tackler.pos.distance_to(now) <= sim.config.ai.tackle_reach:
				complete(sim, i)
				return
			continue
		var reach := sim.config.penalty.big_hit_reach if big else play.tackle_reach
		if tackler.pos.distance_to(seen) <= reach and tackler.pos.distance_to(now) <= reach + play.rewind_forgiveness:
			if tackler.offside:
				RefereeRules.penalise(sim, Stoppage.Call.OFFSIDE_TACKLE, i, now)
			elif big:
				_big_hit(sim, i, view_lag)
			else:
				complete(sim, i)
			return


## High if it lands late or the carrier has changed direction. An early one knocks the ball loose.
static func _big_hit(sim: MatchSim, tackler: int, view_lag: int) -> void:
	var s := sim.state
	var cfg := sim.config.penalty
	var carrier := s.ball.holder
	var left := s.players[tackler].action_ticks
	var before: Vector2 = sim.hit_heading.get(tackler, Vector2.ZERO)
	var after := sim.velocity_ago(carrier, view_lag)
	var turned := before.length() > 2.0 and after.length() > 2.0 \
			and absf(before.angle_to(after)) > deg_to_rad(cfg.high_turn)
	if turned or left <= cfg.big_hit_late_ticks:
		var call_id := Stoppage.Call.HIGH_TURNED if turned else Stoppage.Call.HIGH_LATE
		RefereeRules.penalise(sim, call_id, tackler, s.players[carrier].pos)
		return
	if left <= cfg.big_hit_ticks - cfg.big_hit_sweet_ticks:
		complete(sim, tackler)
		return
	var p := s.players[carrier]
	var push := Vector2.from_angle(s.players[tackler].facing)
	for i: int in [carrier, tackler]:
		s.players[i].start_action(PlayerState.Action.DOWN, sim.config.play.down_ticks)
		s.players[i].vel *= 0.3
	BallRules.drop(sim, p.pos + push * 0.8, push * cfg.spill_speed)
	# Knocked out forwards, for example by a hit from behind.
	if push.dot(MatchSim.attack_dir(s.team_of(carrier))) > 0.3:
		RefereeRules.blow(sim, Stoppage.Call.KNOCK_ON, s.team_of(tackler), p.pos, Stoppage.Next.SCRUM)


static func complete(sim: MatchSim, tackler: int) -> void:
	var s := sim.state
	var play := sim.config.play
	var carrier := s.ball.holder
	var team := s.team_of(carrier)
	var attack := MatchSim.attack_dir(team)
	var p := s.players[carrier]
	# Timing a hit to force a knock-on is a skill for people. AI defenders just make the tackle.
	var by_person := tackler == s.controlled[1 - team]
	var fresh_catch := by_person and s.ball.carried_ticks <= play.catch_window_ticks
	for i: int in [carrier, tackler]:
		s.players[i].start_action(PlayerState.Action.DOWN, play.down_ticks)
		s.players[i].vel *= 0.3
	if fresh_catch:
		BallRules.drop(sim, p.pos + attack * 0.6, attack * 6.0)
		RefereeRules.blow(sim, Stoppage.Call.KNOCK_ON, 1 - team, p.pos, Stoppage.Next.SCRUM)
		return
	if sim.config.pitch.in_goal_for(p.pos, attack) or sim.config.pitch.in_goal_for(p.pos, -attack):
		# No rucks in goal: the ball just comes loose.
		BallRules.drop(sim, p.pos - attack * 1.1, -attack * 1.5)
		return
	RuckRules.begin(sim, team, p.pos - attack * 0.7, carrier)
