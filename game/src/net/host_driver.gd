class_name HostDriver
extends MatchDriver
## The authority. The only place the real match is simulated.

var sim: MatchSim
var remote_inputs: InputBuffer
## Teams run by the AI instead of a person.
var bots: Dictionary[int, BotPlayer] = {}

## Tests turn this off to skip the opening whistle.
var auto_start: bool = true

var _seq: int = 0
var _previous: PackedVector2Array
var _previous_ball: Vector2
var _client_lag: int = 0
var _last_input: InputFrame


func _start() -> void:
	sim = MatchSim.new(config)
	if auto_start:
		sim.begin_match()
	remote_inputs = InputBuffer.new(net.input_buffer_target, net.input_buffer_max)
	session.input_received.connect(_on_input)
	session.resumed.connect(func() -> void: sim.state.frozen = net.resume_ticks)
	_remember_positions()


func _on_input(body: PackedByteArray) -> void:
	var frames := InputCodec.decode(body)
	if frames.is_empty():
		return
	remote_inputs.add(frames)
	# How old the client's picture of our team is. The sim limits how much it believes this.
	_client_lag = clampi(sim.state.tick - InputCodec.view_tick_of(body), 0, 255) + net.input_buffer_target


func _physics_process(_delta: float) -> void:
	_remember_positions()
	if session.status == NetSession.Status.LOST:
		# The match waits for them.
		return
	_seq += 1
	var mine := bots[local_team].think(sim) if bots.has(local_team) else _sample()
	mine.seq = _seq
	_last_input = mine
	var theirs: InputFrame
	if bots.has(1 - local_team):
		theirs = bots[1 - local_team].think(sim)
	else:
		theirs = remote_inputs.consume()
		theirs.view_lag = _client_lag
	var inputs: Array[InputFrame] = [mine, theirs]
	if local_team == 1:
		inputs.reverse()
	sim.step(inputs)
	if sim.state.tick % net.snapshot_interval_ticks == 0:
		session.send_snapshot(SnapshotCodec.encode(sim.state, remote_inputs.acked_seq))


func _remember_positions() -> void:
	_previous.resize(sim.state.players.size())
	_previous_ball = sim.state.ball.pos
	for i in _previous.size():
		_previous[i] = sim.state.players[i].pos


func update_frame(_delta: float, fraction: float) -> void:
	frame.copy_official(sim.state)
	frame.controlled = sim.state.controlled[local_team]
	frame.copy_ruck(sim.state, fraction)
	frame.copy_set_piece(sim, sim.state, fraction)
	frame.copy_kicks(sim, _last_input, fraction)
	for i in sim.state.players.size():
		var p := sim.state.players[i]
		frame.positions[i] = _previous[i].lerp(p.pos, fraction)
		frame.facings[i] = p.facing
		frame.copy_status(i, p)
	var ball := sim.state.ball
	frame.ball_holder = ball.holder
	frame.ball_mode = ball.mode
	frame.ball_kind = ball.kind
	frame.ball_height = ball.height()
	frame.ball_pos = frame.ball_spot(ball, _previous_ball.lerp(ball.pos, fraction))


func debug_text() -> String:
	return "HOST  tick %d\nclient inputs queued %d, late %d" % [
		sim.state.tick, remote_inputs.size(), remote_inputs.starved_ticks]
