class_name OffsideRules
extends RefCounted
## Being offside is allowed. Tackling, playing the ball or getting in the way while offside is a penalty.
## Only people are penalised: AI players stay out of it until they are onside again.


static func clear(sim: MatchSim) -> void:
	sim.state.offside.kind = OffsideState.Kind.NONE
	sim.contact = [0, 0]
	for p in sim.state.players:
		p.offside = false


## How far behind the ball a team's line is at a ruck.
static func ruck_depth(sim: MatchSim, team: int) -> float:
	var cfg := sim.config.penalty
	var depth := cfg.line_min_depth
	for i: int in sim.state.members(team):
		if sim.state.players[i].action == PlayerState.Action.RUCK:
			var back := (sim.state.ruck.mark - RuckRules.slot_spot(sim, i)).dot(MatchSim.attack_dir(team))
			depth = maxf(depth, back + cfg.line_margin)
	return depth


static func ruck_line(sim: MatchSim, team: int) -> float:
	return RuckRules.base_spot(sim, team, ruck_depth(sim, team)).y


## Every tick of a ruck. Whoever has won it can go anywhere.
static func at_ruck(sim: MatchSim, only_team: int) -> void:
	var s := sim.state
	for team in MatchState.TEAMS:
		if only_team != -1 and only_team != team:
			continue
		var line := ruck_line(sim, team)
		for i: int in s.members(team):
			var p := s.players[i]
			p.offside = team != s.ruck.winner and p.on_feet() and _ahead(team, p.pos.y, line)
	if sim.authority and not s.ruck.contested():
		_check_contact(sim, 1 - s.ruck.winner, s.players[s.controlled[s.ruck.winner]].pos)


static func _ahead(team: int, y: float, line: float) -> bool:
	return (y - line) * MatchSim.attack_dir(team).y > 0.0


## The ball has left a ruck: the other side's stragglers stay offside for now.
static func ball_out(sim: MatchSim, winner: int) -> void:
	var off := sim.state.offside
	off.kind = OffsideState.Kind.RUCK
	off.team = 1 - winner
	off.line = ruck_line(sim, off.team)
	off.from = sim.state.ball.pos
	off.holder = sim.state.ball.holder


## Teammates ahead of the kicker are offside.
static func kicked(sim: MatchSim, kicker: int) -> void:
	clear(sim)
	var s := sim.state
	var off := s.offside
	off.kind = OffsideState.Kind.KICK
	off.team = s.team_of(kicker)
	off.holder = BallState.NOBODY
	var attack := MatchSim.attack_dir(off.team)
	var line := s.players[kicker].pos.dot(attack) + sim.config.penalty.kick_tolerance
	for i: int in s.members(off.team):
		s.players[i].offside = i != kicker and s.players[i].pos.dot(attack) > line


## Every tick of open play: puts players back onside, and catches the ones getting in the way.
static func step(sim: MatchSim, only_team: int) -> void:
	var s := sim.state
	var off := s.offside
	var ball := s.ball
	if off.kind == OffsideState.Kind.NONE:
		return
	if ball.mode == BallState.Mode.CARRIED:
		if s.team_of(ball.holder) == off.team:
			clear(sim)
			return
		if off.holder == BallState.NOBODY:
			off.holder = ball.holder
			off.from = ball.pos
		if off.holder != ball.holder or ball.pos.distance_to(off.from) >= sim.config.penalty.carry_distance:
			clear(sim)
			return
	if only_team != -1 and only_team != off.team:
		return
	var attack := MatchSim.attack_dir(off.team)
	# After a kick, anyone onside who runs past puts them onside too.
	var front := -INF
	if off.kind == OffsideState.Kind.KICK:
		for i: int in s.members(off.team):
			if not s.players[i].offside:
				front = maxf(front, s.players[i].pos.dot(attack))
	else:
		front = off.line * attack.y
	var left := 0
	for i: int in s.members(off.team):
		var p := s.players[i]
		p.offside = p.offside and p.pos.dot(attack) > front
		left += 1 if p.offside else 0
	if left == 0 and sim.authority:
		clear(sim)
	elif sim.authority and ball.mode == BallState.Mode.CARRIED:
		_check_contact(sim, off.team, ball.pos)


static func _check_contact(sim: MatchSim, team: int, carrier: Vector2) -> void:
	var cfg := sim.config.penalty
	var me := sim.state.controlled[team]
	var p := sim.state.players[me]
	var close := p.offside and p.on_feet() and p.pos.distance_to(carrier) < cfg.contact_distance
	sim.contact[team] = sim.contact[team] + 1 if close else 0
	if sim.contact[team] >= cfg.contact_ticks:
		RefereeRules.penalise(sim, Stoppage.Call.OFFSIDE_IN_THE_WAY, me, p.pos)


static func is_controlled(sim: MatchSim, index: int) -> bool:
	return sim.state.controlled[sim.state.team_of(index)] == index
