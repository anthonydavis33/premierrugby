class_name ClientDriver
extends MatchDriver
## Sends inputs, predicts the local team, and draws the other team slightly in the past.
##
## Prediction works like CharacterMovementComponent's saved moves: act on input at once, remember
## it, and when the host's state arrives, restart from that and replay the inputs it had not seen.
## The whole local team is predicted, not just one player, so passes between them line up.

var prediction_on: bool = true
var predicted: MatchSim
var snapshots_received: int = 0
var last_correction: float = 0.0

var _seq: int = 0
var _pending: Array[InputFrame] = []
var _recent: Array[InputFrame] = []
## Predicted positions one tick ago, for smooth drawing between ticks.
var _previous: PackedVector2Array
var _previous_ball: Vector2

var _snaps: Array[MatchState] = []
var _clock_offset: float = 0.0
## Per player: the distance still being smoothed away after a correction.
var _offsets: PackedVector2Array
var _was_predicted: PackedByteArray
var _ball_offset: Vector2
var _height_offset: float
var _ball_key: String = ""


func _start() -> void:
	predicted = MatchSim.new(config)
	predicted.authority = false
	var count := predicted.state.players.size()
	_offsets.resize(count)
	_was_predicted.resize(count)
	_previous.resize(count)
	for i in count:
		frame.positions[i] = predicted.state.players[i].pos
	_remember_positions()
	session.snapshot_received.connect(_on_snapshot)


func _remember_positions() -> void:
	for i in _previous.size():
		_previous[i] = predicted.state.players[i].pos
	_previous_ball = predicted.state.ball.pos


func _physics_process(_delta: float) -> void:
	if session.status == NetSession.Status.LOST:
		_remember_positions()
		return
	_seq += 1
	var input := _sample()
	input.seq = _seq
	_recent.append(input)
	if _recent.size() > net.input_redundancy:
		_recent.pop_front()
	session.send_input(InputCodec.encode(_recent, maxi(0, roundi(_past_tick())) if not _snaps.is_empty() else 0))
	if _snaps.is_empty():
		return
	_pending.append(input)
	if _pending.size() > net.max_pending_inputs:
		_pending.pop_front()
	_remember_positions()
	predicted.step_predicted(local_team, input)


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
	_remember_positions()
	predicted.state.copy_from(snap.state)
	for input in _pending:
		predicted.step_predicted(local_team, input)
	for i: int in predicted.state.members(local_team):
		var error := _previous[i] - predicted.state.players[i].pos
		if i == predicted.state.controlled[local_team]:
			last_correction = error.length()
		if error.length() < net.snap_distance and _was_predicted[i]:
			_offsets[i] += error


static func _local_ticks() -> float:
	return Time.get_ticks_usec() / 1000000.0 * MatchSim.TICK_RATE


## The host tick we are drawing the other team at.
func _past_tick() -> float:
	return _local_ticks() + _clock_offset - net.interpolation_delay_ticks


func update_frame(delta: float, fraction: float) -> void:
	if _snaps.is_empty():
		return
	var latest := _snaps[-1]
	var past := _past_tick()
	while _snaps.size() > 2 and _snaps[1].tick <= past:
		_snaps.pop_front()

	frame.copy_official(latest)
	frame.controlled = predicted.state.controlled[local_team] if prediction_on \
			else latest.controlled[local_team]
	# Beats are shown in our own time, which is the time our presses are judged in.
	frame.copy_ruck(predicted.state if prediction_on else latest, fraction)
	frame.copy_set_piece(predicted if prediction_on else null, latest, fraction)
	frame.copy_kicks(predicted, _recent[-1] if not _recent.is_empty() else null, fraction)
	var decay := exp(-net.smoothing_rate * delta)
	for i in latest.players.size():
		var use_prediction := prediction_on and latest.team_of(i) == local_team
		var source: Vector2
		if use_prediction:
			var p := predicted.state.players[i]
			source = _previous[i].lerp(p.pos, fraction)
			frame.facings[i] = p.facing
			frame.copy_status(i, p)
		else:
			source = _interpolate(i, past)
			frame.copy_status(i, _snaps[0].players[i])
		if use_prediction != bool(_was_predicted[i]):
			# Changed between "present" and "past": slide across instead of jumping.
			_was_predicted[i] = 1 if use_prediction else 0
			_offsets[i] = frame.positions[i] - source
			if _offsets[i].length() > net.snap_distance:
				_offsets[i] = Vector2.ZERO
		_offsets[i] *= decay
		frame.positions[i] = source + _offsets[i]
	_update_ball(past, fraction, decay)


## The ball is drawn in the same time as whoever has it: ours in the present, theirs in the past.
## A kicked ball is always in the present, or you would miss catches you were standing under.
func _update_ball(past: float, fraction: float, decay: float) -> void:
	var ball := predicted.state.ball
	var loose_pos := _previous_ball.lerp(ball.pos, fraction)
	var ours := prediction_on and (ball.last_team == local_team or ball.mode == BallState.Mode.LOOSE \
			or SetPieceRules.is_set_piece(predicted.state.phase) \
			or ball.mode == BallState.Mode.KICK)
	if not ours:
		var a := _snaps[0]
		ball = a.ball
		loose_pos = ball.pos
		if _snaps.size() > 1 and _snaps[1].ball.mode == ball.mode:
			loose_pos = ball.pos.lerp(_snaps[1].ball.pos, clampf((past - a.tick) / (_snaps[1].tick - a.tick), 0.0, 1.0))
	frame.ball_holder = ball.holder
	frame.ball_mode = ball.mode
	frame.ball_kind = ball.kind
	var height := ball.height()
	var spot := frame.ball_spot(ball, loose_pos)
	# Finding out where their lineout throw is going also moves the ball.
	var piece := predicted.state.set_piece
	var key := "%s %d %d %d" % [ours, ball.mode, ball.holder, piece.picks[piece.team]]
	if key != _ball_key:
		_ball_key = key
		_ball_offset = frame.ball_pos - spot
		_height_offset = frame.ball_height - height
		if _ball_offset.length() > net.snap_distance:
			_ball_offset = Vector2.ZERO
	_ball_offset *= decay
	_height_offset *= decay
	frame.ball_height = maxf(0.0, height + _height_offset)
	frame.ball_pos = spot + _ball_offset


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
