class_name MatchScreen
extends Node2D
## Owns the driver and copies its view frame onto the visuals.

const CAMERA_PLAYER_WEIGHT: float = 0.3
const PLAYER_VIEW: PackedScene = preload("res://scenes/player_view.tscn")

var driver: MatchDriver
var _views: Array[PlayerView] = []
var _config: MatchConfig

@onready var _pitch: PitchView = $PitchView
@onready var _players: Node2D = $Players
@onready var _camera: MatchCamera = $MatchCamera
@onready var _ball: BallView = $BallView
@onready var _hud: MatchHud = $HUD
@onready var _ruck: RuckView = $RuckView
@onready var _kick: KickView = $KickView
@onready var _offside: OffsideView = $OffsideView
@onready var _set_piece: SetPieceView = $SetPieceView


## Call after adding to the tree.
func setup(config: MatchConfig, net: NetConfig, session: NetSession, team: int, source: InputSource) -> void:
	_config = config
	driver = HostDriver.new() if session.is_host else ClientDriver.new()
	driver.name = "Driver"
	driver.setup(config, net, session, team, source)
	add_child(driver)
	_pitch.setup(config.pitch)
	_ruck.setup(config.ruck)
	_kick.setup(config)
	_offside.setup(config.pitch)
	_set_piece.setup(config.set_piece)
	for i in config.team_size * MatchState.TEAMS:
		@warning_ignore("integer_division")
		var owner_team := i / config.team_size
		var view: PlayerView = PLAYER_VIEW.instantiate()
		_players.add_child(view)
		view.setup(i % config.team_size + 1, ViewScale.TEAM_COLORS[owner_team])
		_views.append(view)
	driver.update_frame(0.0, 1.0)
	_camera.setup(config.pitch, driver.frame.ball_pos)
	_hud.setup(team, config)


func _process(delta: float) -> void:
	if driver == null:
		return
	driver.update_frame(delta, Engine.get_physics_interpolation_fraction())
	# Everything below draws the frame as turned for this half.
	var f := driver.frame.on_screen()
	for i in _views.size():
		_views[i].show_state(f.positions[i], f.facings[i], f.staminas[i], f.exhausted[i] != 0,
				i == f.controlled, f.actions[i] as PlayerState.Action, f.lifts[i])
	_ball.show_state(f.ball_pos, f.ball_height, f.ball_holder != BallState.NOBODY, delta)
	_ruck.show_state(f, delta)
	_kick.show_state(f)
	_offside.show_state(f)
	_set_piece.show_state(f)
	var session := driver.session
	_hud.show_state(f, _config.pitch, session.reconnect_seconds() if session.status == NetSession.Status.LOST else -1)
	# Mostly the ball, leaning towards the player you run.
	var focus := f.ball_pos.lerp(f.positions[f.controlled], CAMERA_PLAYER_WEIGHT)
	if f.set_kick != null or (f.call_id != Stoppage.Call.NONE and f.call_next == Stoppage.Next.CONVERSION):
		# Keep both the ball and the posts in view, and be there before the kick can start.
		var spot := f.set_kick.spot if f.set_kick != null else f.call_mark
		focus = (spot + Vector2(0, signf(spot.y) * _config.pitch.length * 0.5)) * 0.5
	elif f.kick_marker.is_finite():
		focus = (f.ball_pos + f.kick_marker) * 0.5
	elif f.landing.is_finite():
		focus = f.ball_pos.lerp(f.landing, 0.5)
	_camera.follow(focus, delta)


func show_notice(text: String) -> void:
	_hud.show_notice(text)


## The result is up, so leaving loses nothing.
func is_over() -> bool:
	return driver.frame.phase == MatchPhase.Id.FULL_TIME
