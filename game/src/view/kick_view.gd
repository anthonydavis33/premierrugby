class_name KickView
extends Node2D
## Everything drawn on the pitch for kicking: where your kick would go, where a ball in the air will
## land, and the conversion's aim line and power bar.

const BAR := Vector2(18, 120)

var _frame: ViewFrame
var _config: MatchConfig


func setup(config: MatchConfig) -> void:
	_config = config
	z_index = 4


func show_state(f: ViewFrame) -> void:
	_frame = f
	queue_redraw()


func _draw() -> void:
	if _frame == null:
		return
	if _frame.landing.is_finite():
		var at := _frame.landing * ViewScale.PX_PER_M
		draw_set_transform(at, 0.0, GroundView.FLAT)
		draw_arc(Vector2.ZERO, 12.0 + minf(_frame.ball_height, 8.0) * 5.0, 0.0, TAU, 32, Color(1, 1, 1, 0.7), 3.0)
		draw_circle(Vector2.ZERO, 4.0, Color(1, 1, 1, 0.85))
		draw_set_transform(Vector2.ZERO)
	if _frame.kick_marker.is_finite():
		_draw_marker()
	if _frame.set_kick != null and _frame.set_kick.stage != SetKick.Stage.FLYING:
		_draw_conversion()


func _draw_marker() -> void:
	var from := _frame.positions[_frame.controlled] * ViewScale.PX_PER_M
	var to := _frame.kick_marker * ViewScale.PX_PER_M
	draw_dashed_line(from, to, Color("ffe14d", 0.7), 2.0, 10.0)
	draw_set_transform(to, 0.0, GroundView.FLAT)
	draw_arc(Vector2.ZERO, 14.0, 0.0, TAU, 24, Color("ffe14d"), 3.5)
	for d: Vector2 in [Vector2(7, 7), Vector2(7, -7)]:
		draw_line(-d, d, Color("ffe14d"), 3.5)
	draw_set_transform(Vector2.ZERO)


func _draw_conversion() -> void:
	var kick := _frame.set_kick
	var cfg := _config.kick
	var from := kick.spot * ViewScale.PX_PER_M
	var aiming := kick.stage == SetKick.Stage.AIM
	var posts := _frame.attack_dir(kick.team) * _config.pitch.length * 0.5 - kick.spot
	var aim := ConversionRules.aim_at(_frame.set_kick_time, cfg) if aiming else kick.aim
	draw_line(from, from + posts.rotated(aim) * 1.08 * ViewScale.PX_PER_M,
			Color("ffe14d") if aiming else Color.WHITE, 3.0)
	if aiming:
		return
	# Towards the middle of the pitch, so it is always on screen.
	var left := from + Vector2(34 if kick.spot.x <= 0.0 else -34 - BAR.x, -BAR.y * 0.5)
	draw_rect(Rect2(left, BAR).grow(3.0), Color(0, 0, 0, 0.75))
	draw_rect(Rect2(left, BAR), Color("555555"))
	draw_rect(Rect2(left + Vector2(0, BAR.y * (1.0 - cfg.power_high)), Vector2(BAR.x, BAR.y * (cfg.power_high - cfg.power_low))),
			Color("59c94f"))
	var power := ConversionRules.power_at(_frame.set_kick_time - kick.stage_at, cfg)
	draw_rect(Rect2(left + Vector2(-5, BAR.y * (1.0 - power) - 3), Vector2(BAR.x + 10, 6)), Color.WHITE)
