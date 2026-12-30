class_name BallRules
extends RefCounted
## Passing, flight, catching and loose balls.


## side is -1 for screen left, 1 for right. A long pass skips the nearest teammate on that side.
## Returns false if there is nobody to pass to.
static func throw_pass(sim: MatchSim, side: int, is_long: bool) -> bool:
	var s := sim.state
	var ball := s.ball
	var passer := ball.holder
	var p := s.players[passer]
	var team := s.team_of(passer)
	var options: Array[int] = []
	for min_width: float in [sim.config.play.min_pass_width, 0.3]:
		if options.is_empty():
			for i: int in s.members(team):
				if i != passer and s.players[i].is_free() and (s.players[i].pos.x - p.pos.x) * side > min_width:
					options.append(i)
	if options.is_empty():
		return false
	options.sort_custom(func(a: int, b: int) -> bool:
		return s.players[a].pos.distance_squared_to(p.pos) < s.players[b].pos.distance_squared_to(p.pos))
	var receiver := options[mini(1 if is_long else 0, options.size() - 1)]

	# Lead the runner: guess the flight time, see where they will be, repeat.
	var play := sim.config.play
	var speed := play.long_pass_speed if is_long else play.short_pass_speed
	var r := s.players[receiver]
	var time := p.pos.distance_to(r.pos) / speed
	var target := r.pos
	# Lead them fully upfield but only a little sideways: teammates drift sideways to reform the line.
	var lead := Vector2(r.vel.x * play.sideways_lead, r.vel.y)
	var edge := sim.config.pitch.width * 0.5 - 1.0
	for i in 4:
		target = r.pos + lead * time
		target.x = clampf(target.x, -edge, edge)
		time = maxf(0.05, p.pos.distance_to(target) / speed)

	ball.mode = BallState.Mode.PASS
	ball.pos = p.pos
	ball.vel = (target - p.pos) / time
	ball.target = target
	ball.receiver = receiver
	ball.holder = BallState.NOBODY
	ball.flight_ticks = 0
	ball.flight_total = clampi(ceili(time * MatchSim.TICK_RATE), 1, 200)
	if sim.authority and is_forward(ball.vel, p.vel, MatchSim.attack_dir(team), play.forward_tolerance):
		RefereeRules.blow(sim, Stoppage.Call.FORWARD_PASS, 1 - team, p.pos)
	return true


## As in the real law, a pass is judged against the passer's own movement: a runner's pass may drift
## upfield. It also has to go forward over the ground, so passing level while retreating is fine.
static func is_forward(ball_vel: Vector2, passer_vel: Vector2, attack: Vector2, tolerance: float) -> bool:
	return minf(ball_vel.dot(attack), (ball_vel - passer_vel).dot(attack)) > tolerance


static func give(sim: MatchSim, index: int, from_pass: bool) -> void:
	var ball := sim.state.ball
	var team := sim.state.team_of(index)
	ball.mode = BallState.Mode.CARRIED
	ball.holder = index
	ball.receiver = BallState.NOBODY
	ball.last_team = team
	ball.carried_ticks = 0 if from_pass else BallState.SECURE
	ball.pos = sim.state.players[index].pos
	ball.vel = Vector2.ZERO
	sim.state.controlled[team] = index


static func drop(sim: MatchSim, pos: Vector2, vel: Vector2) -> void:
	var ball := sim.state.ball
	ball.mode = BallState.Mode.LOOSE
	ball.holder = BallState.NOBODY
	ball.receiver = BallState.NOBODY
	ball.pos = pos
	ball.vel = vel


## Movement only: no catching.
static func move(sim: MatchSim) -> void:
	var ball := sim.state.ball
	match ball.mode:
		BallState.Mode.CARRIED:
			ball.pos = sim.state.players[ball.holder].pos
			ball.vel = sim.state.players[ball.holder].vel
			ball.carried_ticks = mini(ball.carried_ticks + 1, BallState.SECURE)
		BallState.Mode.PASS:
			ball.pos += ball.vel * MatchSim.DT
			ball.flight_ticks += 1
			if ball.flight_ticks > ball.flight_total + 15:
				drop(sim, ball.pos, ball.vel * 0.5)
		BallState.Mode.LOOSE:
			ball.vel = ball.vel.move_toward(Vector2.ZERO, sim.config.play.ball_friction * MatchSim.DT)
			ball.pos += ball.vel * MatchSim.DT


## only_team: a predicting client only predicts its own hands.
static func catch_or_pick_up(sim: MatchSim, only_team: int) -> void:
	var s := sim.state
	var ball := s.ball
	var play := sim.config.play
	if ball.mode == BallState.Mode.CARRIED:
		return
	var in_flight := ball.mode == BallState.Mode.PASS
	var best := -1
	var best_dist := INF
	for i in s.players.size():
		var team := s.team_of(i)
		if (only_team != -1 and team != only_team) or not s.players[i].can_handle():
			continue
		var reach := play.pickup_radius
		if in_flight:
			if team != ball.last_team:
				reach = play.intercept_radius
			elif i == ball.receiver:
				reach = play.catch_radius
			else:
				continue  # Teammates let a pass meant for someone else go by.
		var dist := s.players[i].pos.distance_to(ball.pos)
		if dist <= reach and dist < best_dist:
			best = i
			best_dist = dist
	if best != -1:
		give(sim, best, in_flight)
