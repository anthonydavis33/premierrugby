class_name ClientDriver
extends MatchDriver
## Sends inputs, predicts the local team, and draws everyone else slightly in the past.
##
## Prediction works like CharacterMovementComponent's saved moves: act on input at once, remember
## it, and when the host's state arrives, restart from that and replay the inputs it had not seen.

var prediction_on: bool = true
var predicted: MatchSim
var snapshots_received: int = 0
var last_correction: float = 0.0

var _seq: int = 0
var _pending: Array[InputFrame] = []
var _recent: Array[InputFrame] = []
## Predicted position one tick ago, for smooth drawing between ticks.
var _previous_pos: Vector2

var _snaps: Array[MatchState] = []
var _clock_offset: float = 0.0
## Per player: the distance still being smoothed away after a correction.
var _offsets: PackedVector2Array
var _was_predicted: PackedByteArray


func _start() -> void:
	predicted = MatchSim.new(config)
	var count := predicted.state.players.size()
	_offsets.resize(count)
	_was_predicted.resize(count)
	for i in count:
		frame.positions[i] = predicted.state.players[i].pos
	_previous_pos = _local_player().pos
	session.snapshot_received.connect(_on_snapshot)


func _local_player() -> PlayerState:
	return predicted.state.players[predicted.state.controlled[local_team]]


func _physics_process(_delta: float) -> void:
	_seq += 1
	var input := input_source.sample()
	input.seq = _seq
	_recent.append(input)
	if _recent.size() > net.input_redundancy:
		_recent.pop_front()
	session.send_input(InputCodec.encode(_recent))
	if _snaps.is_empty():
		return
	_pending.append(input)
	if _pending.size() > net.max_pending_inputs:
		_pending.pop_front()
	var before := predicted.state.controlled[local_team]
	_previous_pos = _local_player().pos
	predicted.step_predicted(local_team, input)
	if predicted.state.controlled[local_team] != before:
		_previous_pos = _local_player().pos


func _on_snapshot(body: PackedByteArray) -> void:
	var snap := SnapshotCodec.decode(body, config.team_size)
	if snap == null or (not _snaps.is_empty() and snap.state.tick <= _snaps[-1].tick):
		return
	snapshots_received += 1
	var sample := snap.state.tick - _local_ticks()
	if _snaps.is_empty() or absf(sample - _clock_offset) > 30.0:
		_clock_offset = sample
	else:
		_clock_offset = lerpf(_clock_offset, sample, 0.05)
	_snaps.append(snap.state)
	if _snaps.size() > 120:
		_snaps.pop_front()
	_reconcile(snap)


func _reconcile(snap: SnapshotCodec.Snapshot) -> void:
	while not _pending.is_empty() and _pending[0].seq <= snap.acked_seq:
		_pending.pop_front()
	var index_before := predicted.state.controlled[local_team]
	var pos_before := _local_player().pos
	predicted.state.copy_from(snap.state)
	for input in _pending:
		predicted.step_predicted(local_team, input)
	if predicted.state.controlled[local_team] != index_before:
		return
	var error := pos_before - _local_player().pos
	last_correction = error.length()
	if last_correction < net.snap_distance and _was_predicted[index_before]:
		_offsets[index_before] += error


static func _local_ticks() -> float:
	return Time.get_ticks_usec() / 1000000.0 * MatchSim.TICK_RATE


func update_frame(delta: float, fraction: float) -> void:
	if _snaps.is_empty():
		return
	var latest := _snaps[-1]
	var past := _local_ticks() + _clock_offset - net.interpolation_delay_ticks
	while _snaps.size() > 2 and _snaps[1].tick <= past:
		_snaps.pop_front()

	frame.phase = latest.phase
	frame.controlled = predicted.state.controlled[local_team] if prediction_on \
			else latest.controlled[local_team]
	var decay := exp(-net.smoothing_rate * delta)
	for i in latest.players.size():
		var use_prediction := prediction_on and i == frame.controlled
		var source: Vector2
		if use_prediction:
			var p := predicted.state.players[i]
			source = _previous_pos.lerp(p.pos, fraction)
			frame.facings[i] = p.facing
			frame.copy_status(i, p)
		else:
			source = _interpolate(i, past)
			frame.copy_status(i, latest.players[i])
		if use_prediction != bool(_was_predicted[i]):
			# Changed between "present" and "past": slide across instead of jumping.
			_was_predicted[i] = 1 if use_prediction else 0
			_offsets[i] = frame.positions[i] - source
			if _offsets[i].length() > net.snap_distance:
				_offsets[i] = Vector2.ZERO
		_offsets[i] *= decay
		frame.positions[i] = source + _offsets[i]


## Position at a past tick, between the two snapshots around it. Also sets the facing.
func _interpolate(index: int, past: float) -> Vector2:
	var a := _snaps[0]
	var pa := a.players[index]
	if _snaps.size() > 1 and past < _snaps[1].tick:
		var b := _snaps[1]
		var pb := b.players[index]
		var t := clampf((past - a.tick) / float(b.tick - a.tick), 0.0, 1.0)
		frame.facings[index] = lerp_angle(pa.facing, pb.facing, t)
		return pa.pos.lerp(pb.pos, t)
	# Nothing newer has arrived: carry on in the same direction for a moment.
	var last := _snaps[-1]
	var pl := last.players[index]
	frame.facings[index] = pl.facing
	var ahead := clampf(past - last.tick, 0.0, net.max_extrapolation_ticks)
	return pl.pos + pl.vel * ahead * MatchSim.DT


func debug_text() -> String:
	return "CLIENT  prediction %s (F4)\ninputs in flight %d, last correction %.2f m" % [
		"on" if prediction_on else "OFF", _pending.size(), last_correction]
