class_name EffectsView
extends Node2D
## Small square particles, impact rings, and the streak behind a fast ball. All in art pixels.

const MAX_BITS: int = 260
const TRAIL: int = 9
const DUST := Color("cdbf93")
const GRASS := Color("7cc26a")


class Bit:
	var at: Vector2
	var vel: Vector2
	var up: float
	var rise: float
	var life: float
	var total: float
	var size: float
	var color: Color


class Ring:
	var at: Vector2
	var age: float
	var size: float


var _bits: Array[Bit] = []
var _rings: Array[Ring] = []
var _trail: PackedVector2Array = []
var _trail_step: float = 0.0


func _ready() -> void:
	scale = Vector2.ONE * ViewScale.ART
	z_index = 2


func puff(at_m: Vector2, count: int, color: Color = DUST, speed: float = 45.0) -> void:
	for i in count:
		_add(at_m, Vector2.from_angle(randf() * TAU) * randf_range(0.3, 1.0) * speed, randf_range(10, 50), randf_range(0.25, 0.5),
				randf_range(1.5, 3.0), color.darkened(randf() * 0.25))


func confetti(at_m: Vector2, color: Color) -> void:
	for i in 90:
		_add(at_m + Vector2(randf_range(-4, 4), randf_range(-2, 2)), Vector2.from_angle(randf() * TAU) * randf_range(5, 60),
				randf_range(60, 150), randf_range(0.9, 1.7), 2.0, [color, color.lightened(0.45), Color.WHITE][i % 3])


func impact(at_m: Vector2, size: float) -> void:
	var r := Ring.new()
	r.at = at_m * ViewScale.ART_PX_PER_M + Vector2(0, -9)
	r.size = size
	_rings.append(r)


func _add(at_m: Vector2, vel: Vector2, rise: float, life: float, size: float, color: Color) -> void:
	if _bits.size() >= MAX_BITS:
		return
	var b := Bit.new()
	b.at = at_m * ViewScale.ART_PX_PER_M
	b.vel = vel
	b.rise = rise
	b.life = life
	b.total = life
	b.size = size
	b.color = color
	_bits.append(b)


func show_state(f: ViewFrame, delta: float) -> void:
	for b in _bits:
		b.life -= delta
		b.at += b.vel * delta
		b.vel *= exp(-3.0 * delta)
		b.rise -= 190.0 * delta
		b.up = maxf(0.0, b.up + b.rise * delta)
	_bits = _bits.filter(func(b: Bit) -> bool: return b.life > 0.0)
	for r in _rings:
		r.age += delta
	_rings = _rings.filter(func(r: Ring) -> bool: return r.age < 0.22)

	_trail_step -= delta
	if _trail_step <= 0.0:
		_trail_step = 0.014
		if f.ball_mode == BallState.Mode.PASS or f.ball_mode == BallState.Mode.KICK:
			var at := f.ball_pos * ViewScale.ART_PX_PER_M + Vector2(0, -4.0 - f.ball_height * ViewScale.UP_ART_PX)
			if not _trail.is_empty() and _trail[-1].distance_to(at) > 40.0:
				_trail.clear()
			_trail.append(at)
			if _trail.size() > TRAIL:
				_trail.remove_at(0)
		elif not _trail.is_empty():
			_trail.remove_at(0)
	queue_redraw()


func _draw() -> void:
	for i in range(1, _trail.size()):
		var t := float(i) / TRAIL
		draw_line(_trail[i - 1], _trail[i], Color(1.0, 0.98, 0.88, t * 0.5), 1.0 + t * 3.0)
	for b in _bits:
		var size := roundf(b.size)
		draw_rect(Rect2((b.at - Vector2(0, b.up)).round(), Vector2(size, size)), Color(b.color, minf(1.0, b.life / b.total * 2.0)))
	for r in _rings:
		var t := r.age / 0.22
		draw_arc(r.at, r.size * (0.35 + t), 0.0, TAU, 28, Color(1, 1, 1, 1.0 - t), 4.0 * (1.0 - t) + 1.0)
		for n in 8:
			var way := Vector2.from_angle(n * TAU / 8.0 + 0.3)
			draw_line(r.at + way * r.size * (0.5 + t), r.at + way * r.size * (0.8 + t * 1.2), Color(1, 1, 1, 1.0 - t), 2.0)
