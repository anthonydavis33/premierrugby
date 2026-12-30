class_name KickRules
extends RefCounted
## Kicking from hand, flight, bounces and goals.
##
## Bounces look random but come from the tick of the kick, so a client predicts the same bounce as the host.


## A kick about to be made: velocity over the ground and upwards.
class Launch:
	var vel: Vector2
	var up: float


const BUTTONS: Dictionary[int, BallState.Kick] = {
	InputFrame.PUNT: BallState.Kick.PUNT,
	InputFrame.GRUBBER: BallState.Kick.GRUBBER,
	InputFrame.DROP: BallState.Kick.DROP,
}


static func button_of(kind: BallState.Kick) -> int:
	return BUTTONS.find_key(kind)


## Starts, builds or releases a kick. Returns true if the ball has just been kicked.
static func charge(sim: MatchSim, team: int, input: InputFrame) -> bool:
	var s := sim.state
	for button: int in BUTTONS:
		if s.kick_kind[team] == 0 and sim.pressed(team, input, button):
			s.kick_kind[team] = BUTTONS[button]
			s.kick_ticks[team] = 0
			s.pass_side[team] = 0
	var kind := s.kick_kind[team] as BallState.Kick
	if kind == BallState.Kick.NONE:
		return false
	if input.held(button_of(kind)):
		s.kick_ticks[team] = mini(s.kick_ticks[team] + 1, 255)
		return false
	start(sim, s.ball.holder, from_hand(sim, team, input), kind)
	return true


## What letting go now would do.
static func from_hand(sim: MatchSim, team: int, input: InputFrame) -> Launch:
	var cfg := sim.config.kick
	var s := sim.state
	var p := s.players[s.controlled[team]]
	var forward := MatchSim.attack_dir(team)
	var ticks := s.kick_ticks[team]
	var power := minf(1.0, float(ticks) / cfg.full_power_ticks)
	var aim := input.move().normalized() if input.move().length() > 0.3 else forward
	if s.phase == MatchPhase.Id.KICKOFF:
		var limit := deg_to_rad(cfg.kickoff_aim)
		aim = forward.rotated(clampf(forward.angle_to(aim), -limit, limit))
		return lofted(cfg, aim * lerpf(cfg.kickoff_min, cfg.kickoff_max, power))
	match s.kick_kind[team]:
		BallState.Kick.GRUBBER:
			var out := Launch.new()
			out.vel = aim * lerpf(cfg.grubber_min_speed, cfg.grubber_max_speed, power)
			out.up = cfg.grubber_hop
			return out
		BallState.Kick.DROP:
			var posts := forward * sim.config.pitch.length * 0.5
			var sway := sin(float(ticks) / cfg.drop_sway_ticks * TAU) * deg_to_rad(cfg.drop_sway)
			return lofted(cfg, (posts - p.pos).normalized().rotated(sway) * lerpf(cfg.drop_min, cfg.drop_max, power))
	return lofted(cfg, aim * lerpf(cfg.punt_min, cfg.punt_max, power))


## A kick that comes down exactly there, relative to the kicker.
static func lofted(cfg: KickConfig, to: Vector2) -> Launch:
	var hang := cfg.hang_base + cfg.hang_per_metre * to.length()
	var out := Launch.new()
	out.vel = to / hang
	out.up = cfg.gravity * hang * 0.5
	return out


static func start(sim: MatchSim, kicker: int, launch: Launch, kind: BallState.Kick) -> void:
	var s := sim.state
	var ball := s.ball
	var from := s.players[kicker].pos
	BallRules.drop(sim, from, launch.vel)
	ball.mode = BallState.Mode.KICK
	ball.kind = kind
	ball.last_team = s.team_of(kicker)
	s.players[kicker].start_action(PlayerState.Action.RECOVER, sim.config.kick.follow_through_ticks)
	ball.kicker = kicker
	ball.kicked_from = from
	ball.kick_seed = s.tick & 0xFFFF
	ball.up = launch.up
	ball.flight_ticks = 0
	# A grubber is on the ground from the start.
	ball.bounces = 1 if kind == BallState.Kick.GRUBBER else 0
	for team in MatchState.TEAMS:
		s.kick_kind[team] = 0
	OffsideRules.kicked(sim, kicker)


static func fly(ball: BallState, cfg: KickConfig, lively: bool = true) -> void:
	ball.pos += ball.vel * MatchSim.DT
	ball.up -= cfg.gravity * MatchSim.DT
	ball.z += ball.up * MatchSim.DT
	ball.flight_ticks = mini(ball.flight_ticks + 1, 255)
	if ball.z > 0.0 or ball.up > 0.0:
		return
	ball.z = 0.0
	ball.bounces = mini(ball.bounces + 1, 255)
	var grubber := ball.kind == BallState.Kick.GRUBBER
	var turn := 0.0
	var lift := 1.0
	if lively:
		turn = _chance(ball, 0) * deg_to_rad(cfg.grubber_bounce_angle if grubber else cfg.bounce_angle)
		lift += _chance(ball, 1) * cfg.bounce_variation
	ball.vel = ball.vel.rotated(turn) * (cfg.grubber_bounce_speed if grubber else cfg.bounce_speed)
	ball.up = -ball.up * (0.85 if grubber else cfg.bounce_height) * lift
	if ball.up < cfg.roll_below:
		ball.up = 0.0
		ball.mode = BallState.Mode.LOOSE


## -1 to 1, the same on both machines.
static func _chance(ball: BallState, salt: int) -> float:
	return float(hash(Vector3i(ball.kick_seed, ball.bounces, salt)) % 2001) / 1000.0 - 1.0


## Where a ball in the air next touches the ground.
static func landing(ball: BallState, cfg: KickConfig) -> Vector2:
	if ball.mode != BallState.Mode.KICK:
		return ball.pos
	var time := (ball.up + sqrt(maxf(0.0, ball.up * ball.up + 2.0 * cfg.gravity * ball.z))) / cfg.gravity
	return ball.pos + ball.vel * time


## Where the kick being held would end up: where it lands, or roughly where a grubber stops.
static func preview(sim: MatchSim, team: int, input: InputFrame) -> Vector2:
	var launch := from_hand(sim, team, input)
	var ball := BallState.new()
	ball.mode = BallState.Mode.KICK
	ball.pos = sim.state.players[sim.state.controlled[team]].pos
	ball.vel = launch.vel
	ball.up = launch.up
	if sim.state.kick_kind[team] != BallState.Kick.GRUBBER:
		return landing(ball, sim.config.kick)
	ball.kind = BallState.Kick.GRUBBER
	while ball.mode == BallState.Mode.KICK:
		fly(ball, sim.config.kick, false)
	return ball.pos + ball.vel.normalized() * ball.vel.length_squared() / (2.0 * sim.config.play.ball_friction)


## True on the tick a drop kick goes between the posts and over the bar.
static func goes_over(sim: MatchSim) -> bool:
	var ball := sim.state.ball
	var cfg := sim.config.kick
	if ball.mode != BallState.Mode.KICK or ball.kind != BallState.Kick.DROP or ball.bounces > 0:
		return false
	var attack := MatchSim.attack_dir(ball.last_team)
	var line := sim.config.pitch.length * 0.5
	var before := (ball.pos - ball.vel * MatchSim.DT).dot(attack)
	return before < line and ball.pos.dot(attack) >= line \
			and absf(ball.pos.x) < cfg.post_half_width and ball.z > cfg.bar_height


static func check_drop_goal(sim: MatchSim) -> void:
	if goes_over(sim):
		var team := sim.state.ball.last_team
		sim.state.add_score(team, MatchState.Stat.DROP_GOALS, sim.config.kick.drop_goal_points)
		RefereeRules.blow(sim, Stoppage.Call.DROP_GOAL, team, Vector2.ZERO, Stoppage.Next.KICKOFF)


## A kickoff has to reach the 10 m line before it stops or the kicking team touches it.
static func check_kickoff(sim: MatchSim) -> void:
	var ball := sim.state.ball
	if ball.kind != BallState.Kick.KICKOFF:
		return
	var travelled := (ball.pos - ball.kicked_from).dot(MatchSim.attack_dir(ball.last_team))
	if ball.mode == BallState.Mode.LOOSE and ball.vel.length() < 0.5 and travelled < sim.config.kick.kickoff_must_travel:
		bad_kickoff(sim)


static func bad_kickoff(sim: MatchSim) -> void:
	RefereeRules.blow(sim, Stoppage.Call.BAD_KICKOFF, 1 - sim.state.ball.last_team, Vector2.ZERO)
