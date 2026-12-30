class_name AttackLine
extends RefCounted
## Teammates fan out either side of a point and stay behind it.


## Where each player should stand. indices excludes whoever is at the anchor.
## Keeps their current left to right order, so nobody crosses over.
static func spots(state: MatchState, indices: Array, anchor: Vector2, attack: Vector2,
		pitch: PitchConfig, play: PlayConfig) -> Dictionary[int, Vector2]:
	var left: Array[int] = []
	var right: Array[int] = []
	for i: int in indices:
		(left if state.players[i].pos.x < anchor.x else right).append(i)
	var by_distance := func(a: int, b: int) -> bool:
		var da := absf(state.players[a].pos.x - anchor.x)
		var db := absf(state.players[b].pos.x - anchor.x)
		return a < b if is_equal_approx(da, db) else da < db
	var out: Dictionary[int, Vector2] = {}
	for side: int in [-1, 1]:
		var group := left if side == -1 else right
		group.sort_custom(by_distance)
		if group.is_empty():
			continue
		# Squeeze together near a touchline.
		var room := maxf(0.0, pitch.width * 0.5 - 2.0 - anchor.x * side)
		var spacing := minf(play.line_spacing, room / group.size())
		for n in group.size():
			var depth := play.line_first_depth + play.line_extra_depth * n
			out[group[n]] = anchor + Vector2(side * spacing * (n + 1), 0.0) - attack * depth
	return out


## Runs a player towards a moving spot.
static func run_to(p: PlayerState, spot: Vector2, spot_vel: Vector2, cfg: MovementConfig) -> void:
	_run_at(p, spot_vel + (spot - p.pos) * 2.5, cfg)


## Times the run so the receiver and the ball reach the target together, without braking.
static func meet_pass(p: PlayerState, ball: BallState, cfg: MovementConfig) -> void:
	var time_left := (ball.flight_total - ball.flight_ticks) * MatchSim.DT
	_run_at(p, (ball.target - p.pos) / time_left if time_left > 0.05 else p.vel, cfg)


## Flat out, without slowing down on arrival.
static func chase(p: PlayerState, spot: Vector2, cfg: MovementConfig) -> void:
	_run_at(p, (spot - p.pos).normalized() * cfg.sprint_speed, cfg)


## Quickly to a fixed spot, braking late.
static func arrive(p: PlayerState, spot: Vector2, cfg: MovementConfig) -> void:
	_run_at(p, ((spot - p.pos) * 8.0).limit_length(cfg.sprint_speed), cfg)


static func _run_at(p: PlayerState, wanted: Vector2, cfg: MovementConfig) -> void:
	var sprint := wanted.length() > cfg.jog_speed + 0.3
	PlayerMotor.step(p, (wanted / (cfg.sprint_speed if sprint else cfg.jog_speed)).limit_length(1.0),
			sprint, cfg, MatchSim.DT)
