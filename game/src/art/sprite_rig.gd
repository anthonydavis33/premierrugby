class_name SpriteRig
extends RefCounted
## Draws one frame of a small figure made of balls, seen from a tilted camera, as clean pixel art.
## Like posing a rough capsule mesh and rendering it to a 32x32 target, so every pose works in every
## direction. Points are (forward, right, up) in art pixels, measured from between the feet.

const FRAME: int = 32
const FEET := Vector2(16, 27)
## Poses lying down are drawn this much higher in the frame, or their legs would not fit below the feet.
const LOW_SHIFT: int = 6
## How much the ground and the figure's height are squashed by the camera tilt.
const TILT_GROUND: float = 0.5
const TILT_UP: float = 0.87
const OUTLINE := Color("1d1626")
## Lightest to darkest, for the parts recoloured in the game.
const TONES: Array[float] = [1.0, 0.8, 0.58]
const LIGHT := Vector3(-0.47, 0.68, 0.56)
## A jump in depth bigger than this gets a dark line, so an arm stands out from the shirt.
const CREASE: float = 3.2

## Parts the game recolours. See team_sprite.gdshader.
enum Part { SHIRT, SKIN, HAIR, SHORTS, BOOT, EYE, BALL, FLAG, POLE }

var _color: PackedColorArray
var _tone: PackedInt32Array
var _part: PackedInt32Array
var _depth: PackedFloat32Array
var _forward: Vector2
var _right: Vector2
var _feet: Vector2


func begin(angle: float, low: bool = false) -> void:
	_feet = FEET - Vector2(0, LOW_SHIFT if low else 0)
	_forward = Vector2.from_angle(angle)
	_right = _forward.orthogonal() * -1.0
	_tone.resize(FRAME * FRAME)
	_part.resize(FRAME * FRAME)
	_part.fill(-1)
	_depth.resize(FRAME * FRAME)
	_depth.fill(-INF)


func ball(at: Vector3, radius: float, part: Part) -> void:
	var ground := _forward * at.x + _right * at.y
	var middle := _feet + Vector2(ground.x, ground.y * TILT_GROUND - at.z * TILT_UP)
	var depth := ground.y * TILT_UP + at.z * TILT_GROUND
	for y in range(maxi(0, floori(middle.y - radius)), mini(FRAME, ceili(middle.y + radius) + 1)):
		for x in range(maxi(0, floori(middle.x - radius)), mini(FRAME, ceili(middle.x + radius) + 1)):
			var d := Vector2(x + 0.5, y + 0.5) - middle
			var left := radius * radius - d.length_squared()
			if left < 0.0:
				continue
			var out := sqrt(left)
			var n := y * FRAME + x
			if depth + out <= _depth[n]:
				continue
			_depth[n] = depth + out
			_part[n] = part
			var lit := Vector3(d.x, -d.y, out).dot(LIGHT) / radius
			_tone[n] = 0 if lit > 0.62 else (1 if lit > 0.12 else 2)


func limb(from: Vector3, to: Vector3, from_radius: float, to_radius: float, part: Part) -> void:
	var steps := maxi(1, ceili(from.distance_to(to)))
	for i in steps + 1:
		var t := float(i) / steps
		ball(from.lerp(to, t), lerpf(from_radius, to_radius, t), part)


## A rugby ball, pointing along axis.
func rugby_ball(at: Vector3, axis: Vector3) -> void:
	for n in range(-3, 4):
		ball(at + axis.normalized() * n, 3.1 - absf(n) * 0.45, Part.BALL)


func finish() -> Image:
	var out := Image.create_empty(FRAME, FRAME, false, Image.FORMAT_RGBA8)
	for y in FRAME:
		for x in FRAME:
			var n := y * FRAME + x
			var nearest := -INF
			var touches := false
			for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				var at := Vector2i(x, y) + d
				if at.x < 0 or at.y < 0 or at.x >= FRAME or at.y >= FRAME:
					continue
				var other := at.y * FRAME + at.x
				if _part[other] >= 0:
					touches = true
					if _part[other] != Part.EYE:
						nearest = maxf(nearest, _depth[other])
			if _part[n] < 0:
				if touches:
					out.set_pixel(x, y, OUTLINE)
				continue
			var tone := 2 if nearest - _depth[n] > CREASE else _tone[n]
			out.set_pixel(x, y, _paint(_part[n] as Part, tone))
	return out


## Magenta, cyan and yellow stand for shirt, skin and hair. The shader swaps them.
static func _paint(part: Part, tone: int) -> Color:
	var v := TONES[tone]
	match part:
		Part.SHIRT:
			return Color(v, 0, v)
		Part.SKIN:
			return Color(0, v, v)
		Part.HAIR:
			return Color(v, v, 0)
		Part.SHORTS:
			return [Color("f2f0e6"), Color("cfcdd3"), Color("9a97a8")][tone]
		Part.BOOT:
			return [Color("4a4557"), Color("35303f"), Color("28232f")][tone]
		Part.FLAG:
			return [Color("ff9a3d"), Color("ee7a22"), Color("b85514")][tone]
		Part.POLE:
			return [Color("f4f1e4"), Color("d5d2c8"), Color("a5a29c")][tone]
		Part.BALL:
			return [Color("fbe9c2"), Color("dcb984"), Color("a87c50")][tone]
	return OUTLINE
