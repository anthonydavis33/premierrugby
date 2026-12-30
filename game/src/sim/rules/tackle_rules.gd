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
	var fresh_catch := s.ball.carried_ticks <= play.catch_window_ticks
	for i: int in [carrier, tackler]:
		s.players[i].start_action(PlayerState.Action.DOWN, play.down_ticks)
		s.players[i].vel *= 0.3
	if fresh_catch:
		BallRules.drop(sim, p.pos + attack * 0.6, attack * 6.0)
		RefereeRules.blow(sim, Stoppage.Call.KNOCK_ON, 1 - team, p.pos)
		return
	BallRules.drop(sim, p.pos - attack * 1.1, -attack * 1.5)
	# Both people's players are on the ground, so hand them someone who can run.
	for t in MatchState.TEAMS:
		if s.players[s.controlled[t]].action == PlayerState.Action.DOWN:
			var next := s.nearest(t, s.ball.pos)
			if next != -1:
				s.controlled[t] = next
