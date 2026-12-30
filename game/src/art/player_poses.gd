class_name PlayerPoses
extends RefCounted
## Every animation, as poses for SpriteRig, and where each one sits in the sheet.
## To add one: add it to LENGTHS and give it a pose in draw(), then run tools\make_art.ps1.

enum Anim { IDLE, RUN, SPRINT, IDLE_BALL, RUN_BALL, SPRINT_BALL, PASS_LEFT, PASS_RIGHT, CATCH, HOLD, THROW, KICK,
		DIVE, HIT, SCORE, DOWN, KNEEL, BIND, JUMP, CHEER,
		WHISTLE, ARM_UP, POINT_LEFT, POINT_RIGHT, FLAG_IDLE, FLAG_RUN, FLAG_UP }

const LENGTHS: Dictionary[Anim, int] = {
	Anim.IDLE: 2, Anim.RUN: 8, Anim.SPRINT: 8, Anim.IDLE_BALL: 2, Anim.RUN_BALL: 8, Anim.SPRINT_BALL: 8,
	Anim.PASS_LEFT: 2, Anim.PASS_RIGHT: 2, Anim.CATCH: 1, Anim.HOLD: 1, Anim.THROW: 1, Anim.KICK: 3,
	Anim.DIVE: 2, Anim.HIT: 2, Anim.SCORE: 2, Anim.DOWN: 2, Anim.KNEEL: 2, Anim.BIND: 2, Anim.JUMP: 1, Anim.CHEER: 2,
	# Officials only.
	Anim.WHISTLE: 1, Anim.ARM_UP: 1, Anim.POINT_LEFT: 1, Anim.POINT_RIGHT: 1, Anim.FLAG_IDLE: 2, Anim.FLAG_RUN: 8, Anim.FLAG_UP: 1,
}
## Drawn higher in the frame. See SpriteRig.LOW_SHIFT.
const LOW: Array[Anim] = [Anim.DIVE, Anim.SCORE, Anim.DOWN]

static var _starts: Dictionary[Anim, int] = {}


static func columns() -> int:
	var total := 0
	for anim in LENGTHS:
		total += LENGTHS[anim]
	return total


## The sheet column of an animation's first frame.
static func start(anim: Anim) -> int:
	if _starts.is_empty():
		var at := 0
		for a in LENGTHS:
			_starts[a] = at
			at += LENGTHS[a]
	return _starts[anim]


static func draw(rig: SpriteRig, anim: Anim, n: int) -> void:
	var with_ball := anim in [Anim.IDLE_BALL, Anim.RUN_BALL, Anim.SPRINT_BALL]
	match anim:
		Anim.IDLE, Anim.IDLE_BALL:
			_upright(rig, 0.3, -0.5 * n, _pair(0.0, 3.0, 0.0), _pair(1.6, 7.6, 9.0), with_ball)
		Anim.RUN, Anim.RUN_BALL:
			_run(rig, TAU * n / 8.0, 2.2, 5.0, 4.5, with_ball)
		Anim.SPRINT, Anim.SPRINT_BALL:
			_run(rig, TAU * n / 8.0, 3.2, 5.6, 6.0, with_ball)
		Anim.PASS_LEFT, Anim.PASS_RIGHT:
			var side := -1.0 if anim == Anim.PASS_LEFT else 1.0
			var reach := 8.5 - n * 1.5
			_upright(rig, 1.5, -0.4, _split(4.0), [Vector3(3.5, side * reach - 1.5, 13.5 - n * 2), Vector3(3.5, side * reach + 1.5, 13.5 - n * 2)])
		Anim.CATCH:
			_upright(rig, 1.5, 0, _split(3.0), _pair(6.0, 2.6, 14.0))
		Anim.HOLD:
			_upright(rig, 0.8, -0.3, _split(2.0), _pair(5.0, 2.8, 11.5))
			rig.rugby_ball(Vector3(6.6, 0, 12.0), Vector3(0.4, 0, 1))
		Anim.THROW:
			_upright(rig, 0.0, 0, _split(2.5), _pair(2.5, 3.2, 22.5))
			rig.rugby_ball(Vector3(3.0, 0, 23.0), Vector3(1, 0, 0.3))
		Anim.KICK:
			var swing: Vector3 = [Vector3(6.5, 1.5, 4.5), Vector3(7.5, 1.0, 10.5), Vector3(4.0, 1.5, 3.0)][n]
			_upright(rig, [-0.6, -1.4, 0.4][n], 0, [Vector3(-1.0, -2.4, 0), swing], [Vector3(4.5, -7.5, 14.0), Vector3(-3.0, 7.5, 13.0)])
		Anim.DIVE:
			_flat(rig, 2.5 if n == 0 else 0.0, _pair(11.0, 3.2, 5.5))
		Anim.SCORE:
			_flat(rig, 2.0 if n == 0 else -1.6, _pair(9.5, 3.4, 4.0))
			rig.rugby_ball(Vector3(11.0, 0, 3.6), Vector3(0, 1, 0))
		Anim.HIT:
			var reach := 1.5 * n
			_figure(rig, Vector3(-1.0, 0, 8.6), Vector3(4.5 + reach * 0.5, 0, 13.0), Vector3(7.6 + reach * 0.5, 0, 17.4),
					[Vector3(-6.0, -2.6, 1.5), Vector3(3.0, 2.6, 0)], _pair(7.0 + reach, 7.4 - reach * 1.6, 12.0))
		Anim.DOWN:
			if n == 0:
				_figure(rig, Vector3(-3.0, 0, 5.5), Vector3(2.5, 0, 8.0), Vector3(6.5, 0, 10.0), _pair(-7.5, 3.0, 0.2), _pair(6.5, 6.5, 2.0))
			else:
				_flat(rig, -2.0, [Vector3(7.5, -6.5, 1.6), Vector3(3.0, 7.0, 1.6)])
		Anim.KNEEL:
			_figure(rig, Vector3(-1.0, 0, 6.0 + n * 2), Vector3(1.5, 0, 11.5 + n * 2), Vector3(3.0, 0, 16.8 + n * 2.2),
					[Vector3(-5.0, -2.8, 0), Vector3(2.4, 2.8, 0)], [Vector3(3.5, -6.0, 5.0 + n * 2), Vector3(4.5, 5.0, 8.0 + n * 2)])
		Anim.BIND:
			var push := 1.0 * n
			_figure(rig, Vector3(-4.0 + push, 0, 9.8), Vector3(3.0 + push, 0, 11.4), Vector3(6.6 + push, 0, 11.6),
					[Vector3(-6.5 + n * 2.5, -2.8, 0), Vector3(-4.0 - n * 2.5, 2.8, 0)], _pair(6.5 + push, 6.0, 9.0))
		Anim.JUMP:
			_upright(rig, 0.4, 0, [Vector3(-1.5, -2.0, 1.0), Vector3(-0.5, 2.0, 0)], _pair(2.0, 3.0, 24.0))
		Anim.CHEER:
			_upright(rig, 0.0, n * 1.2, _pair(0, 3.0, n * 1.2), _pair(1.0, 7.6, 20.5 + n * 1.5))

		Anim.WHISTLE:
			_upright(rig, 0.3, 0, _pair(0.0, 3.0, 0.0), [Vector3(1.6, -7.6, 9.0), Vector3(5.4, 1.2, 18.6)])
		Anim.ARM_UP:
			_upright(rig, 0.0, 0, _pair(0.0, 3.0, 0.0), [Vector3(1.6, -7.6, 9.0), Vector3(0.6, 6.6, 24.0)])
		Anim.POINT_LEFT:
			_upright(rig, 0.0, 0, _pair(0.0, 3.0, 0.0), [Vector3(1.0, -11.0, 20.0), Vector3(1.6, 7.6, 9.0)])
		Anim.POINT_RIGHT:
			_upright(rig, 0.0, 0, _pair(0.0, 3.0, 0.0), [Vector3(1.6, -7.6, 9.0), Vector3(1.0, 11.0, 20.0)])
		Anim.FLAG_IDLE:
			_upright(rig, 0.3, -0.5 * n, _pair(0.0, 3.0, 0.0), _pair(1.6, 7.6, 9.0))
			_flag(rig, Vector3(1.6, 7.6, 9.0), Vector3(0.7, 0.1, -0.5))
		Anim.FLAG_RUN:
			_run(rig, TAU * n / 8.0, 2.2, 5.0, 4.5, false)
			_flag(rig, Vector3(4.2 - sin(TAU * n / 8.0 + PI) * 3.5, 6.4, 11.0), Vector3(0.5, 0.0, -0.6))
		Anim.FLAG_UP:
			_upright(rig, 0.0, 0, _pair(0.0, 3.0, 0.0), [Vector3(1.6, -7.6, 9.0), Vector3(1.0, 7.0, 18.0)])
			_flag(rig, Vector3(1.0, 7.0, 18.0), Vector3(0, 0.1, 1.0))


## A short pole with a square of cloth at the far end.
static func _flag(rig: SpriteRig, hand: Vector3, way: Vector3) -> void:
	way = way.normalized()
	rig.limb(hand, hand + way * 5.5, 0.8, 0.8, SpriteRig.Part.POLE)
	for n in 4:
		var at := hand + way * (2.5 + n)
		rig.limb(at + Vector3(0, 0.8, 0), at + Vector3(0, 3.0, 0), 0.9, 0.9, SpriteRig.Part.FLAG)


static func _pair(forward: float, out: float, up: float) -> Array[Vector3]:
	return [Vector3(forward, -out, up), Vector3(forward, out, up)]


## One foot ahead of the other.
static func _split(gap: float) -> Array[Vector3]:
	return [Vector3(gap, -2.6, 0), Vector3(-gap, 2.6, 0)]


static func _run(rig: SpriteRig, turn: float, lean: float, stride: float, lift: float, with_ball: bool) -> void:
	var feet: Array[Vector3] = []
	var hands: Array[Vector3] = []
	for side: int in [-1, 1]:
		var t := turn + (PI if side > 0 else 0.0)
		# Off the ground while it swings forward.
		feet.append(Vector3(sin(t) * stride - 0.4, side * 2.4, maxf(0.0, cos(t)) * lift))
		hands.append(Vector3(-sin(t) * (stride + 0.5) + 2.0 + lean, side * 7.0, 11.0 - sin(t) * 2.0))
	_upright(rig, lean, absf(cos(turn)) * 1.2 - 0.6, feet, hands, with_ball)


static func _upright(rig: SpriteRig, lean: float, bob: float, feet: Array, hands: Array, with_ball: bool = false) -> void:
	if with_ball:
		hands = [hands[0], Vector3(lean + 2.8, 8.0, 11.2 + bob)]
	_figure(rig, Vector3(-0.4, 0, 9.6 + bob), Vector3(lean, 0, 16.0 + bob), Vector3(lean * 1.35 + 0.4, 0, 21.0 + bob), feet, hands)
	if with_ball:
		rig.rugby_ball(Vector3(lean + 2.0, 8.8, 13.0 + bob), Vector3(1, 0, 0.35))


## Stretched out along the ground.
static func _flat(rig: SpriteRig, height: float, hands: Array) -> void:
	_figure(rig, Vector3(-3.5, 0, 5.0 + height), Vector3(3.0, 0, 5.6 + height), Vector3(7.2, 0, 6.6 + height),
			[Vector3(-10.5, -2.6, 1.6 + height * 0.7), Vector3(-9.5, 2.6, 1.6 + height * 0.7)], hands)


static func _figure(rig: SpriteRig, hips: Vector3, chest: Vector3, head: Vector3, feet: Array, hands: Array) -> void:
	var part := SpriteRig.Part
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var hip := hips + Vector3(0, side * 2.4, 0)
		var foot: Vector3 = feet[i] + Vector3(0, 0, 1.6)
		var knee := (hip + foot) * 0.5 + Vector3(1.6, 0, 0.4)
		rig.limb(hip, hip.lerp(knee, 0.8), 2.9, 2.5, part.SHORTS)
		rig.limb(hip.lerp(knee, 0.8), knee.lerp(foot, 0.4), 1.8, 1.8, part.SKIN)
		rig.limb(knee.lerp(foot, 0.5), foot, 1.9, 1.7, part.SHIRT)
		rig.limb(foot + Vector3(-0.4, 0, -0.2), foot + Vector3(1.8, 0, -0.4), 1.7, 1.5, part.BOOT)
	var waist := hips.lerp(chest, 0.28)
	for step in 15:
		var t := step / 14.0
		var wide := lerpf(1.4, 3.6, t)
		var at := waist.lerp(chest, t)
		rig.limb(at - Vector3(0, wide, 0), at + Vector3(0, wide, 0), 3.7, 3.7, part.SHIRT)
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var shoulder := chest + Vector3(0, side * 5.8, 0)
		var hand: Vector3 = hands[i]
		var elbow := (shoulder + hand) * 0.5 + Vector3(-1.5, side * 1.0, -0.6)
		rig.limb(shoulder, elbow, 2.5, 2.2, part.SHIRT)
		rig.limb(elbow, hand, 1.7, 1.8, part.SKIN)
	rig.ball(head, 4.5, part.SKIN)
	rig.ball(head + Vector3(-1.5, 0, 1.1), 4.5, part.HAIR)
	for side: float in [-1.7, 1.7]:
		rig.ball(head + Vector3(4.1, side, 1.0), 0.72, part.EYE)
