class_name PlayerView
extends Node2D
## One player's sprite. Chooses the animation from what the sim says they are doing and how fast they are
## moving, plus short one-off animations (a pass, a kick) asked for by MatchFeel.

const SHEET: Texture2D = preload("res://art/player.png")
const SKINS: Array[Color] = [Color("f3c9a2"), Color("c98a5e"), Color("8a5636"), Color("5b3825"), Color("e0ac82")]
const HAIRS: Array[Color] = [Color("3a2418"), Color("1f1a1d"), Color("b9803a"), Color("7a3b1c"), Color("4a4038"), Color("d9b45c")]
## Metres covered by one run or sprint cycle.
const RUN_STRIDE: float = 3.2
const SPRINT_STRIDE: float = 4.2
## How high a lineout jump goes, in metres.
const JUMP_M: float = 1.3

## Where they are drawn, in metres. Differs from the sim for a moment after a hit stop.
var shown_m: Vector2

var _action: PlayerState.Action = PlayerState.Action.NONE
var _action_time: float = 0.0
var _speed: float = 0.0
var _run_m: float = 0.0
var _time: float = 0.0
var _anim: PlayerPoses.Anim
var _anim_once: PlayerPoses.Anim
var _once_left: float = 0.0
var _once_length: float = 1.0
var _frozen: float = 0.0
var _behind: Vector2
var _flash: float = 0.0
var _started: bool = false

@onready var _sprite: Sprite2D = $Sprite


func setup(index: int, shirt: Color) -> void:
	_sprite.hframes = PlayerPoses.columns()
	_sprite.vframes = 8
	_sprite.scale = Vector2.ONE * ViewScale.ART
	_sprite.set_instance_shader_parameter(&"shirt", shirt)
	_sprite.set_instance_shader_parameter(&"skin", SKINS[(index * 7 + 3) % SKINS.size()])
	_sprite.set_instance_shader_parameter(&"hair", HAIRS[(index * 5 + 1) % HAIRS.size()])
	# So they do not all breathe in step.
	_time = index * 0.37


## A short animation on top of standing or running.
func play_once(anim: PlayerPoses.Anim, seconds: float) -> void:
	_anim_once = anim
	_once_left = seconds
	_once_length = seconds


## Hit stop: this player stands still on screen for a moment, then catches up. Only the picture stops.
## The sim carries on, so it costs nobody any time and cannot upset prediction.
func freeze(seconds: float, flash: float = 0.0) -> void:
	_frozen = maxf(_frozen, seconds)
	_flash = maxf(_flash, flash)


## Stopped in a pose with the ball drawn in it, so the real one should not show as well.
func is_frozen_with_ball() -> bool:
	return _frozen > 0.0 and _anim in [PlayerPoses.Anim.IDLE_BALL, PlayerPoses.Anim.RUN_BALL, PlayerPoses.Anim.SPRINT_BALL,
			PlayerPoses.Anim.HOLD, PlayerPoses.Anim.SCORE]


func show_state(f: ViewFrame, index: int, delta: float) -> void:
	var target := f.positions[index]
	if _frozen > 0.0:
		_frozen -= delta
		_behind = shown_m - target
		if _behind.length() > 3.0:
			_frozen = 0.0
	else:
		_behind *= exp(-18.0 * delta)
		var moved := (target + _behind).distance_to(shown_m)
		if not _started or moved > 2.0:
			_behind = Vector2.ZERO
			moved = 0.0
		_started = true
		shown_m = target + _behind
		if delta > 0.0:
			_speed = lerpf(_speed, minf(moved / delta, 12.0), 1.0 - exp(-20.0 * delta))
		_run_m += moved
		_time += delta
		_once_left -= delta
		_action_time += delta
		var action := f.actions[index] as PlayerState.Action
		if action != _action:
			if _action == PlayerState.Action.DOWN and action == PlayerState.Action.NONE:
				play_once(PlayerPoses.Anim.KNEEL, 0.18)
			_action = action
			_action_time = 0.0
		_choose(f, index)
	_flash = maxf(0.0, _flash - delta * 9.0)
	_sprite.set_instance_shader_parameter(&"flash", minf(_flash, 1.0))
	position = shown_m * ViewScale.PX_PER_M


func _choose(f: ViewFrame, index: int) -> void:
	var a := PlayerPoses.Anim
	var lift := f.lifts[index]
	var has_ball := f.ball_holder == index
	if lift > 0.02:
		return _pose(a.JUMP, 0, f.facings[index], lift)
	match _action:
		PlayerState.Action.LUNGE:
			return _pose(a.DIVE, 0 if _action_time < 0.07 else 1, f.facings[index])
		PlayerState.Action.BIG_HIT:
			return _pose(a.HIT, 0 if _action_time < 0.07 else 1, f.facings[index])
		PlayerState.Action.GROUNDING:
			return _pose(a.SCORE, 0 if _action_time < 0.08 else 1, f.facings[index])
		PlayerState.Action.DOWN:
			return _pose(a.DOWN, 0 if _action_time < 0.12 else 1, f.facings[index])
		PlayerState.Action.RECOVER:
			return _pose(a.KNEEL, 0 if _action_time < 0.25 else 1, f.facings[index])
		PlayerState.Action.RUCK when _speed < 2.0:
			return _pose(a.BIND, int(_time * 5.0) % 2, f.facings[index])
		PlayerState.Action.SET when _speed < 2.0:
			if f.phase_shown == MatchPhase.Id.SCRUM:
				return _pose(a.BIND, int(_time * 4.0) % 2, f.facings[index])
	if _once_left > 0.0:
		var count := PlayerPoses.LENGTHS[_anim_once]
		return _pose(_anim_once, mini(int((1.0 - _once_left / _once_length) * count), count - 1), f.facings[index])
	if _speed < 0.8:
		if f.call_id == Stoppage.Call.TRY and index / f.team_size == f.call_team:
			return _pose(a.CHEER, int(_time * 5.0) % 2, f.facings[index])
		if has_ball and (f.set_kick != null or f.kickoff_team >= 0 or f.penalty != null or f.kick_marker.is_finite()):
			return _pose(a.HOLD, 0, f.facings[index])
		return _pose(a.IDLE_BALL if has_ball else a.IDLE, int(_time * 1.6) % 2, f.facings[index])
	var sprinting := _speed > 7.6
	var stride := SPRINT_STRIDE if sprinting else RUN_STRIDE
	var step := int(_run_m / stride * 8.0) % 8
	if sprinting:
		_pose(a.SPRINT_BALL if has_ball else a.SPRINT, step, f.facings[index])
	else:
		_pose(a.RUN_BALL if has_ball else a.RUN, step, f.facings[index])


func _pose(anim: PlayerPoses.Anim, n: int, facing: float, lift: float = 0.0) -> void:
	_anim = anim
	_sprite.frame_coords = Vector2i(PlayerPoses.start(anim) + n, posmod(roundi(facing / (TAU / 8.0)), 8))
	var down := SpriteRig.LOW_SHIFT if anim in PlayerPoses.LOW else 0
	_sprite.offset = Vector2.ONE * SpriteRig.FRAME * 0.5 - SpriteRig.FEET \
			+ Vector2(0, down - roundf(lift * JUMP_M * ViewScale.UP_ART_PX))
