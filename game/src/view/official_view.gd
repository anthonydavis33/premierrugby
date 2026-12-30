class_name OfficialView
extends Node2D
## The sprite of a referee or touch judge. Officials decides where they go and what they signal.

const SHIRT := Color("f0d235")
const TOP_SPEED: float = 9.0
const ACCELERATION: float = 22.0

var pos_m: Vector2
var facing: float = PI * 0.5
var has_flag: bool = false

var _vel: Vector2
var _run_m: float = 0.0
var _time: float = 0.0
var _signal: PlayerPoses.Anim
var _signal_left: float = 0.0
var _signal_facing: float
var _sprite := Sprite2D.new()


func setup(flag: bool, skin: Color, hair: Color) -> void:
	has_flag = flag
	_sprite.texture = PlayerView.SHEET
	_sprite.material = preload("res://art/pixel_material.tres")
	_sprite.hframes = PlayerPoses.columns()
	_sprite.vframes = 8
	_sprite.scale = Vector2.ONE * ViewScale.ART
	_sprite.offset = Vector2.ONE * SpriteRig.FRAME * 0.5 - SpriteRig.FEET
	_sprite.set_instance_shader_parameter(&"shirt", SHIRT)
	_sprite.set_instance_shader_parameter(&"skin", skin)
	_sprite.set_instance_shader_parameter(&"hair", hair)
	add_child(_sprite)


func jump_to(where: Vector2) -> void:
	pos_m = where
	_vel = Vector2.ZERO


## Stands still in this pose. Replaces whatever was being signalled.
func signal_with(anim: PlayerPoses.Anim, seconds: float, face: float = PI * 0.5) -> void:
	_signal = anim
	_signal_left = seconds
	_signal_facing = face


func signalling() -> PlayerPoses.Anim:
	return _signal if _signal_left > 0.0 else PlayerPoses.Anim.IDLE


## Runs towards where, slowing down in time to stop there, and watches the ball when standing.
func step(where: Vector2, ball: Vector2, delta: float) -> void:
	_time += delta
	_signal_left -= delta
	var to := where - pos_m
	var wanted := Vector2.ZERO
	# Does not fidget over the last metre.
	if _signal_left <= 0.0 and to.length() > (0.3 if _vel.length() > 0.5 else 1.2):
		wanted = to.normalized() * minf(TOP_SPEED, to.length() * 2.5)
	_vel = _vel.move_toward(wanted, ACCELERATION * delta)
	pos_m += _vel * delta
	_run_m += _vel.length() * delta
	position = pos_m * ViewScale.PX_PER_M

	var a := PlayerPoses.Anim
	var anim := a.FLAG_IDLE if has_flag else a.IDLE
	var n := int(_time * 1.6) % 2
	if _signal_left > 0.0:
		anim = _signal
		facing = _signal_facing
		n = 0
	elif _vel.length() > 0.8:
		facing = _vel.angle()
		anim = a.FLAG_RUN if has_flag else a.RUN
		n = int(_run_m / PlayerView.RUN_STRIDE * 8.0) % 8
	else:
		facing = (ball - pos_m).angle()
	_sprite.frame_coords = Vector2i(PlayerPoses.start(anim) + n, posmod(roundi(facing / (TAU / 8.0)), 8))


func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, GroundView.FLAT)
	draw_circle(Vector2.ZERO, 11.0, GroundView.SHADOW)
