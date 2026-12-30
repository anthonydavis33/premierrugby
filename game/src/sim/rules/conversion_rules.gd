class_name ConversionRules
extends PhaseRules
## Conversions, and penalty kicks at goal. One press stops the aim line, a second stops the power bar. Both move by the tick, so like ruck
## beats they are judged the same however much lag there is.


static func begin(sim: MatchSim, team: int, kicker: int, points: int) -> void:
	sim.state.set_kick.begin(team, kicker, sim.state.players[kicker].pos)
	sim.state.set_kick.points = points
	BallRules.give(sim, kicker, false)
	sim.enter_phase(MatchPhase.Id.CONVERSION)


## In line with where the try was scored, further back the wider it is.
static func spot_for(sim: MatchSim, team: int, scored_at: Vector2) -> Vector2:
	var cfg := sim.config.kick
	var half := sim.config.pitch.width * 0.5 - 1.0
	var x := clampf(scored_at.x, -half, half)
	var back := cfg.conversion_distance + absf(x) * cfg.conversion_extra
	return Vector2(x, 0.0) + MatchSim.attack_dir(team) * (sim.config.pitch.length * 0.5 - back)


func step(sim: MatchSim, inputs: Array[InputFrame], only_team: int) -> void:
	var s := sim.state
	var kick := s.set_kick
	kick.ticks += 1
	for p in s.players:
		p.vel = Vector2.ZERO
		p.stamina = minf(1.0, p.stamina + sim.config.movement.idle_regen * MatchSim.DT)
	if kick.stage != SetKick.Stage.FLYING:
		if only_team == -1 or only_team == kick.team:
			_take(sim, inputs[kick.team])
		BallRules.move(sim)
		return
	BallRules.move(sim)
	if not sim.authority:
		return
	var attack := MatchSim.attack_dir(kick.team)
	if KickRules.goes_over(sim):
		s.add_score(kick.team, MatchState.Stat.PENALTIES if _is_penalty(sim) else MatchState.Stat.CONVERSIONS, kick.points)
		RefereeRules.blow(sim, Stoppage.Call.PENALTY_GOAL if _is_penalty(sim) else Stoppage.Call.CONVERTED, kick.team, Vector2.ZERO, Stoppage.Next.KICKOFF)
	elif s.ball.bounces > 0 or s.ball.pos.dot(attack) > sim.config.pitch.length * 0.5 + 1.0:
		if _is_penalty(sim):
			# The defenders restart from their 22.
			var pitch := sim.config.pitch
			RefereeRules.blow(sim, Stoppage.Call.MISSED_GOAL, 1 - kick.team, attack * (pitch.length * 0.5 - pitch.kick_line))
		else:
			RefereeRules.blow(sim, Stoppage.Call.MISSED, kick.team, Vector2.ZERO, Stoppage.Next.KICKOFF)


static func _is_penalty(sim: MatchSim) -> bool:
	return sim.state.set_kick.points == sim.config.penalty.points


static func _take(sim: MatchSim, input: InputFrame) -> void:
	var kick := sim.state.set_kick
	var press := kick.ticks >= sim.config.kick.conversion_limit_ticks
	for button: int in [InputFrame.ACTION, InputFrame.PUNT, InputFrame.GRUBBER, InputFrame.DROP]:
		press = press or sim.pressed(kick.team, input, button)
	if not press:
		return
	if kick.stage == SetKick.Stage.AIM:
		kick.aim = aim_at(kick.ticks, sim.config.kick)
		kick.next_stage(SetKick.Stage.POWER)
		return
	KickRules.start(sim, kick.kicker, launch(sim, power_at(kick.ticks - kick.stage_at, sim.config.kick)), BallState.Kick.DROP)
	kick.next_stage(SetKick.Stage.FLYING)


## The aim line, in radians either side of the middle of the posts.
static func aim_at(ticks: float, cfg: KickConfig) -> float:
	return -cos(ticks / cfg.aim_sweep_ticks * TAU) * deg_to_rad(cfg.aim_sweep)


## The power bar, 0 to 1 and back.
static func power_at(ticks: float, cfg: KickConfig) -> float:
	return pingpong(ticks / cfg.power_sweep_ticks * 2.0, 1.0)


static func launch(sim: MatchSim, power: float) -> KickRules.Launch:
	var cfg := sim.config.kick
	var kick := sim.state.set_kick
	var to := MatchSim.attack_dir(kick.team) * sim.config.pitch.length * 0.5 - kick.spot
	# The bottom of the green part only just clears the bar.
	var enough := to.length() / cos(kick.aim) + 7.0
	var angle := kick.aim
	if power > cfg.power_high:
		var side := 1.0 if kick.aim >= 0.0 else -1.0
		angle += side * (power - cfg.power_high) / (1.0 - cfg.power_high) * deg_to_rad(cfg.overhit_angle)
	return KickRules.lofted(cfg, to.normalized().rotated(angle) * enough * minf(1.3, power / cfg.power_low))
