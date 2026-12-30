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
		if tackler.action != PlayerState.Action.LUNGE:
			continue
		if i != s.controlled[team]:
			# AI defenders see the present, and reach less far.
			if tackler.pos.distance_to(now) <= sim.config.ai.tackle_reach:
				complete(sim, i)
				return
			continue
		if tackler.pos.distance_to(seen) <= play.tackle_reach \
				and tackler.pos.distance_to(now) <= play.tackle_reach + play.rewind_forgiveness:
			complete(sim, i)
			return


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
		RefereeRules.blow(sim, Stoppage.Call.KNOCK_ON, 1 - team, p.pos)
		return
	if sim.config.pitch.in_goal_for(p.pos, attack) or sim.config.pitch.in_goal_for(p.pos, -attack):
		# No rucks in goal: the ball just comes loose.
		BallRules.drop(sim, p.pos - attack * 1.1, -attack * 1.5)
		return
	RuckRules.begin(sim, team, p.pos - attack * 0.7)
