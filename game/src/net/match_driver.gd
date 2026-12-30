class_name MatchDriver
extends Node
## Runs a match on this machine. The host version simulates, the client version predicts and draws
## what the host says. The rest of the game does not care which one it has.

var config: MatchConfig
var net: NetConfig
var session: NetSession
var local_team: int
var input_source: InputSource
var frame: ViewFrame


func setup(match_config: MatchConfig, net_config: NetConfig, net_session: NetSession,
		team: int, source: InputSource) -> void:
	config = match_config
	net = net_config
	session = net_session
	local_team = team
	input_source = source
	frame = ViewFrame.new(config.team_size, team)
	_start()


func _start() -> void:
	pass


## What the person is holding, turned to match the pitch. See ViewFrame.on_screen.
func _sample() -> InputFrame:
	var input := input_source.sample()
	if frame.half == 2:
		input.stick_x = -input.stick_x
		input.stick_y = -input.stick_y
	return input


## Fills frame for drawing. fraction is how far we are between two physics ticks, 0 to 1.
func update_frame(_delta: float, _fraction: float) -> void:
	pass


func debug_text() -> String:
	return ""
