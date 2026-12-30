class_name TeamAi
extends RefCounted
## Runs every player on a team that nobody is controlling.


static func move(sim: MatchSim, team: int) -> void:
	var s := sim.state
	var ball := s.ball
	var cfg := sim.config.movement
	var mine := s.controlled[team]
	var spots: Dictionary[int, Vector2] = {}
	var spot_vel := Vector2.ZERO
	var anchor := ball.target if ball.mode == BallState.Mode.PASS else ball.pos
	# Once it is kicked, the kickers chase as a defensive line and the other team gets ready to run it back.
	var kicked := ball.kind != BallState.Kick.NONE
	if SetPieceRules.is_set_piece(s.phase):
		anchor = SetPieceRules.centre(sim)
		if s.set_piece.contested():
			# Both back lines stand off until it is won.
			anchor -= MatchSim.attack_dir(team) * (SetPieceRules.hold_distance(sim, team) - sim.config.play.line_first_depth)
	var attacking := (ball.last_team == team) != kicked
	if kicked:
		anchor = KickRules.landing(ball, sim.config.kick)
	if attacking:
		if ball.mode == BallState.Mode.CARRIED:
			spot_vel = s.players[ball.holder].vel
		spots = _attack_spots(sim, team, anchor, spot_vel)
	elif ball.last_team != BallState.NOBODY:
		spots = DefenceLine.spots(sim, team, anchor, ball.vel if ball.mode == BallState.Mode.CARRIED else Vector2.ZERO,
				MatchSim.attack_dir(1 - team))

	# One player each goes for a loose ball or gets under a kick. If that is the controlled player, it is up to them.
	var chaser := -1
	if s.phase == MatchPhase.Id.OPEN_PLAY and (ball.mode == BallState.Mode.LOOSE \
			or ball.mode == BallState.Mode.KICK) and ball.last_team != BallState.NOBODY:
		chaser = s.nearest(team, anchor, -1, true)

	for i: int in s.members(team):
		var p := s.players[i]
		if i == mine:
			continue
		if p.action == PlayerState.Action.RUCK:
			AttackLine.arrive(p, RuckRules.slot_spot(sim, i), cfg)
			if p.vel.length() < 1.0:
				p.facing = MatchSim.attack_dir(team).angle()
		elif p.action == PlayerState.Action.SET:
			AttackLine.arrive(p, SetPieceRules.slot_spot(sim, i), cfg)
			if p.vel.length() < 1.0:
				p.facing = (SetPieceRules.centre(sim) - p.pos).angle() if s.phase == MatchPhase.Id.LINEOUT else MatchSim.attack_dir(team).angle()
		elif not p.is_free():
			PlayerMotor.step_action(p, cfg, sim.config.play, sim.config.penalty, MatchSim.DT)
		elif i == ball.receiver and attacking:
			AttackLine.meet_pass(p, ball, cfg)
		elif i == chaser and ball.mode == BallState.Mode.KICK:
			AttackLine.arrive(p, anchor, cfg)
		elif i == chaser:
			AttackLine.chase(p, ball.pos + ball.vel * 0.2, cfg)
		elif p.offside and s.offside.kind == OffsideState.Kind.KICK:
			# Ahead of the kicker: drift back until someone runs past.
			AttackLine.run_to(p, p.pos - MatchSim.attack_dir(team) * 2.0, Vector2.ZERO, cfg)
		elif spots.has(i):
			AttackLine.run_to(p, spots[i], spot_vel, cfg)
			if p.vel.length() < 1.0:
				p.facing = (ball.pos - p.pos).angle()
			if sim.authority and not attacking:
				DefenceLine.try_tackle(sim, i)
		else:
			PlayerMotor.step(p, Vector2.ZERO, false, cfg, MatchSim.DT)


## A support runner close behind the ball, and everyone else in a line either side of it.
static func _attack_spots(sim: MatchSim, team: int, anchor: Vector2, carrier_vel: Vector2) -> Dictionary[int, Vector2]:
	var s := sim.state
	var attack := MatchSim.attack_dir(team)
	var others: Array[int] = []
	for i: int in s.members(team):
		if i != s.ball.holder and i != s.ball.receiver and i != s.controlled[team] \
				and s.players[i].on_feet():
			others.append(i)
	if others.is_empty():
		return {}
	var support_spot := anchor - attack * sim.config.ai.support_depth
	var support := others[0]
	for i in others:
		if s.players[i].pos.distance_squared_to(support_spot) < s.players[support].pos.distance_squared_to(support_spot):
			support = i
	others.erase(support)
	var forward := clampf(carrier_vel.dot(attack) / sim.config.movement.jog_speed, 0.0, 1.0)
	var out := AttackLine.spots(s, others, anchor - attack * sim.config.ai.standing_extra_depth * (1.0 - forward),
			attack, sim.config.pitch, sim.config.play)
	out[support] = support_spot
	return out
