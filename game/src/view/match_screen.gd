class_name MatchScreen
extends Node2D
## Owns the driver and copies its view frame onto the visuals.

const PLAYER_VIEW: PackedScene = preload("res://scenes/player_view.tscn")

var driver: MatchDriver
var _views: Array[PlayerView] = []

@onready var _pitch: PitchView = $PitchView
@onready var _players: Node2D = $Players
@onready var _camera: MatchCamera = $MatchCamera
@onready var _team_label: Label = $HUD/TeamLabel


## Call after adding to the tree.
func setup(config: MatchConfig, net: NetConfig, session: NetSession, team: int, source: InputSource) -> void:
	driver = HostDriver.new() if session.is_host else ClientDriver.new()
	driver.name = "Driver"
	driver.setup(config, net, session, team, source)
	add_child(driver)
	_pitch.setup(config.pitch)
	for i in config.team_size * MatchState.TEAMS:
		@warning_ignore("integer_division")
		var owner_team := i / config.team_size
		var view: PlayerView = PLAYER_VIEW.instantiate()
		_players.add_child(view)
		view.setup(i % config.team_size + 1, ViewScale.TEAM_COLORS[owner_team])
		_views.append(view)
	driver.update_frame(0.0, 1.0)
	_camera.setup(config.pitch, driver.frame.positions[driver.frame.controlled])
	_team_label.text = "You are %s, attacking %s" % [
		ViewScale.TEAM_NAMES[team], "up" if MatchSim.attack_dir(team) == Vector2.UP else "down"]
	_team_label.modulate = ViewScale.TEAM_COLORS[team].lightened(0.4)


func _process(delta: float) -> void:
	if driver == null:
		return
	driver.update_frame(delta, Engine.get_physics_interpolation_fraction())
	var f := driver.frame
	for i in _views.size():
		_views[i].show_state(f.positions[i], f.facings[i], f.staminas[i], f.exhausted[i] != 0, i == f.controlled)
	_camera.follow(f.positions[f.controlled], delta)
