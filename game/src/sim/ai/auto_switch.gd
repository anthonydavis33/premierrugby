class_name AutoSwitch
extends RefCounted
## Host only. Hands a person a more useful player, but only when theirs is out of the action.
## When their own team has the ball, control follows the ball instead (see BallRules.give).


static func check(sim: MatchSim, team: int, just_caught: bool) -> void:
	var s := sim.state
	var ball := s.ball
	var mine := s.controlled[team]
	if ball.holder == mine:
		return
	var me := s.players[mine]
	if me.action == PlayerState.Action.DOWN:
		_switch(sim, team)
		return
	if ball.mode == BallState.Mode.KICK and ball.last_team != team and sim.switch_lock[team] == 0:
		# Give them whoever is best placed to field the kick, early enough to do it.
		var under := KickRules.landing(ball, sim.config.kick)
		var fielder := s.nearest(team, under, -1, true)
		if fielder != -1 and s.players[fielder].pos.distance_to(under) + 3.0 < me.pos.distance_to(under):
			s.controlled[team] = fielder
			sim.switch_lock[team] = sim.config.ai.switch_lock_ticks
		return
	if ball.mode != BallState.Mode.CARRIED or ball.last_team == team or sim.switch_lock[team] > 0:
		return
	var cfg := sim.config.ai
	var carrier := s.players[ball.holder]
	var distance := me.pos.distance_to(carrier.pos)
	var ahead := (me.pos - carrier.pos).dot(MatchSim.attack_dir(1 - team))
	var beaten := ahead < -cfg.beaten_by and distance > cfg.beaten_distance
	if beaten or (just_caught and distance > cfg.pass_away_distance):
		var next := best(sim, team)
		if next != -1 and s.players[next].pos.distance_to(carrier.pos) > cfg.handover_distance:
			_switch(sim, team)


static func _switch(sim: MatchSim, team: int) -> void:
	var next := best(sim, team)
	if next != -1 and next != sim.state.controlled[team]:
		sim.state.controlled[team] = next
		sim.switch_lock[team] = sim.config.ai.switch_lock_ticks


## The standing player best placed to deal with the ball: close, and not already behind it.
static func best(sim: MatchSim, team: int) -> int:
	var s := sim.state
	var ball := s.ball
	var defending := ball.last_team == 1 - team and ball.mode != BallState.Mode.LOOSE
	var meet := ball.pos + (ball.vel * 0.6 if ball.mode == BallState.Mode.CARRIED else Vector2.ZERO)
	var found := -1
	var best_score := INF
	for i: int in s.members(team):
		var p := s.players[i]
		if not p.on_feet() or p.offside:
			continue
		var score := p.pos.distance_to(meet)
		if defending and (p.pos - ball.pos).dot(MatchSim.attack_dir(1 - team)) < 0.0:
			score += 15.0
		if score < best_score:
			found = i
			best_score = score
	return found
