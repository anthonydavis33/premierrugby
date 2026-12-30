class_name PlayerMotor
extends RefCounted
## Moves one player for one tick. Used by the host and by client prediction.


static func step(p: PlayerState, move: Vector2, wants_sprint: bool, cfg: MovementConfig, dt: float,
		speed_scale: float = 1.0) -> void:
	var moving := move.length_squared() > 0.01
	if p.exhausted and p.stamina >= cfg.recover_threshold:
		p.exhausted = false

	var sprinting := wants_sprint and moving and not p.exhausted
	if sprinting:
		p.stamina -= cfg.sprint_drain * dt
		if p.stamina <= 0.0:
			p.stamina = 0.0
			p.exhausted = true
	else:
		p.stamina = minf(1.0, p.stamina + (cfg.jog_regen if moving else cfg.idle_regen) * dt)

	var target := Vector2.ZERO
	if moving:
		target = move * (cfg.sprint_speed if sprinting else cfg.jog_speed) * speed_scale
		p.facing = move.angle()
	p.vel = p.vel.move_toward(target, (cfg.acceleration if moving else cfg.deceleration) * dt)
	p.pos += p.vel * dt


## Runs a lunge, fall or dive, which ignore the stick.
static func step_action(p: PlayerState, cfg: MovementConfig, play: PlayConfig,
		penalty: PenaltyConfig, dt: float) -> void:
	match p.action:
		PlayerState.Action.LUNGE:
			p.vel = Vector2.from_angle(p.facing) * play.lunge_speed
		PlayerState.Action.BIG_HIT:
			p.vel = Vector2.from_angle(p.facing) * penalty.big_hit_speed
		PlayerState.Action.GROUNDING:
			p.vel = Vector2.from_angle(p.facing) * play.dive_speed
		_:
			p.vel = p.vel.move_toward(Vector2.ZERO, cfg.deceleration * dt)
	p.pos += p.vel * dt
	p.action_ticks -= 1
	if p.action_ticks > 0:
		return
	match p.action:
		PlayerState.Action.LUNGE:
			p.start_action(PlayerState.Action.RECOVER, play.miss_recovery_ticks)
		PlayerState.Action.BIG_HIT:
			p.start_action(PlayerState.Action.RECOVER, penalty.big_hit_recovery)
		PlayerState.Action.GROUNDING:
			p.start_action(PlayerState.Action.DOWN, play.down_ticks)
		_:
			p.start_action(PlayerState.Action.NONE, 0)
