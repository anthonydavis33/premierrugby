class_name PlayerMotor
extends RefCounted
## Moves one player for one tick. Used by the host and by client prediction.


static func step(p: PlayerState, move: Vector2, wants_sprint: bool, cfg: MovementConfig, dt: float) -> void:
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
		target = move * (cfg.sprint_speed if sprinting else cfg.jog_speed)
		p.facing = move.angle()
	p.vel = p.vel.move_toward(target, (cfg.acceleration if moving else cfg.deceleration) * dt)
	p.pos += p.vel * dt
