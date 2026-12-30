class_name SnapshotCodec
extends RefCounted
## Packs a whole MatchState into one small packet. Positions are centimetres.
## The writer and reader must list the same fields in the same order.

static var _sizes: Dictionary[int, int] = {}


class Snapshot:
	var state: MatchState
	var acked_seq: int


## Every packet for a team size is the same length. Measured once, by writing one.
static func packet_size(team_size: int) -> int:
	if not _sizes.has(team_size):
		_sizes[team_size] = encode(MatchState.new(team_size), 0).size()
	return _sizes[team_size]


static func encode(state: MatchState, acked_seq: int) -> PackedByteArray:
	var w := StreamPeerBuffer.new()
	w.put_u32(state.tick)
	w.put_u32(acked_seq)
	w.put_u8(state.phase)
	for team in MatchState.TEAMS:
		w.put_u8(state.controlled[team])
		w.put_u8(state.prev_buttons[team])
		w.put_u8(state.scores[team])
		w.put_8(state.pass_side[team])
		w.put_u8(state.pass_ticks[team])
		w.put_u8(state.pass_released[team])
		w.put_u8(state.kick_kind[team])
		w.put_u8(state.kick_ticks[team])
	w.put_u8((state.half - 1) | (2 if state.clock_on else 0) | state.first_kicker << 2 | state.ready[0] << 3 | state.ready[1] << 4)
	w.put_u16(mini(state.clock, 65535))
	w.put_u16(mini(state.half_ticks, 65535))
	w.put_u16(mini(state.break_ticks, 65535))
	w.put_u8(state.frozen)
	for n in state.stats.size():
		w.put_u8(state.stats[n])
	var ball := state.ball
	w.put_u8(ball.mode)
	_put_vec(w, ball.pos)
	_put_vec(w, ball.vel)
	_put_vec(w, ball.target)
	w.put_8(ball.holder)
	w.put_8(ball.receiver)
	w.put_8(ball.last_team)
	w.put_u8(ball.carried_ticks)
	w.put_u8(ball.flight_ticks)
	w.put_u8(ball.flight_total)
	w.put_u8(ball.kind)
	w.put_16(roundi(ball.z * 100.0))
	w.put_16(roundi(ball.up * 100.0))
	w.put_u8(ball.bounces)
	w.put_8(ball.kicker)
	_put_vec(w, ball.kicked_from)
	w.put_u16(ball.kick_seed)
	w.put_8(ball.in_goal_by)
	var stop := state.stoppage
	w.put_u8(stop.call_id)
	w.put_u8(stop.next)
	w.put_u8(stop.ticks_left)
	w.put_u8(stop.ticks_total)
	w.put_u8(stop.team)
	w.put_u8(stop.restart_player)
	_put_vec(w, stop.mark)
	w.put_8(stop.offender)
	var ruck := state.ruck
	w.put_u8(ruck.team)
	_put_vec(w, ruck.mark)
	w.put_u16(mini(ruck.ticks, 65535))
	w.put_16(roundi(clampf(ruck.balance, -1.0, 1.0) * 32767.0))
	w.put_8(ruck.winner)
	w.put_u16(mini(ruck.won_at, 65535))
	w.put_u8(mini(ruck.alone, 255))
	for team in MatchState.TEAMS:
		w.put_u16(mini(ruck.last_press[team], 65535))
		w.put_u8(ruck.last_good[team])
	var kick := state.set_kick
	w.put_u8(kick.team)
	w.put_u8(kick.kicker)
	_put_vec(w, kick.spot)
	w.put_u16(mini(kick.ticks, 65535))
	w.put_u8(kick.stage)
	w.put_u16(mini(kick.stage_at, 65535))
	w.put_16(roundi(kick.aim * 10000.0))
	w.put_u8(kick.points)
	var piece := state.set_piece
	w.put_u8(piece.team)
	_put_vec(w, piece.mark)
	w.put_u16(mini(piece.ticks, 65535))
	w.put_8(piece.winner)
	w.put_u8(piece.won_at)
	for n in 2:
		w.put_u8(piece.cues[n])
	for n in 4:
		w.put_u8(piece.presses[n])
	# The host is team 0. Its choice stays secret until the throw, so a client cannot peek.
	var secret := state.phase == MatchPhase.Id.LINEOUT and piece.ticks <= piece.cues[0]
	w.put_8(SetPiece.Zone.UNKNOWN if secret else piece.picks[0])
	w.put_8(piece.picks[1])
	var off := state.offside
	w.put_u8(off.kind)
	w.put_u8(off.team)
	w.put_16(roundi(off.line * 100.0))
	_put_vec(w, off.from)
	w.put_8(off.holder)
	for p in state.players:
		_put_vec(w, p.pos)
		_put_vec(w, p.vel)
		w.put_u16(roundi(p.stamina * 65535.0))
		w.put_u8(roundi(fposmod(p.facing, TAU) / TAU * 256.0) & 0xFF)
		# Low bit: exhausted. High bit: offside. Between: action. Then its timer.
		w.put_u8((1 if p.exhausted else 0) | (p.action << 1) | (128 if p.offside else 0))
		w.put_u8(p.action_ticks)
	return w.data_array


## Returns null if the packet is malformed.
static func decode(data: PackedByteArray, team_size: int) -> Snapshot:
	var state := MatchState.new(team_size)
	var count := state.players.size()
	if data.size() != packet_size(team_size):
		return null
	var r := StreamPeerBuffer.new()
	r.data_array = data
	var snap := Snapshot.new()
	snap.state = state
	state.tick = r.get_u32()
	snap.acked_seq = r.get_u32()
	var phase := r.get_u8()
	if phase >= MatchPhase.Id.size():
		return null
	state.phase = phase as MatchPhase.Id
	for team in MatchState.TEAMS:
		var index := r.get_u8()
		if index >= count or state.team_of(index) != team:
			return null
		state.controlled[team] = index
		state.prev_buttons[team] = r.get_u8()
		state.scores[team] = r.get_u8()
		state.pass_side[team] = r.get_8()
		state.pass_ticks[team] = r.get_u8()
		state.pass_released[team] = r.get_u8()
		state.kick_kind[team] = r.get_u8()
		state.kick_ticks[team] = r.get_u8()
		if state.kick_kind[team] >= BallState.Kick.size():
			return null
	var flow := r.get_u8()
	state.half = 1 + (flow & 1)
	state.clock_on = (flow & 2) != 0
	state.first_kicker = flow >> 2 & 1
	state.ready = [flow >> 3 & 1, flow >> 4 & 1]
	state.clock = r.get_u16()
	state.half_ticks = r.get_u16()
	state.break_ticks = r.get_u16()
	state.frozen = r.get_u8()
	for n in state.stats.size():
		state.stats[n] = r.get_u8()
	var ball := state.ball
	var mode := r.get_u8()
	ball.pos = _get_vec(r)
	ball.vel = _get_vec(r)
	ball.target = _get_vec(r)
	ball.holder = r.get_8()
	ball.receiver = r.get_8()
	ball.last_team = r.get_8()
	ball.carried_ticks = r.get_u8()
	ball.flight_ticks = r.get_u8()
	ball.flight_total = maxi(1, r.get_u8())
	var kind := r.get_u8()
	ball.z = r.get_16() / 100.0
	ball.up = r.get_16() / 100.0
	ball.bounces = r.get_u8()
	ball.kicker = r.get_8()
	ball.kicked_from = _get_vec(r)
	ball.kick_seed = r.get_u16()
	ball.in_goal_by = r.get_8()
	if mode >= BallState.Mode.size() or kind >= BallState.Kick.size() or ball.kicker >= count or ball.holder >= count or ball.receiver >= count \
			or ball.last_team >= MatchState.TEAMS or (mode == BallState.Mode.CARRIED and ball.holder < 0):
		return null
	ball.mode = mode as BallState.Mode
	ball.kind = kind as BallState.Kick
	var stop := state.stoppage
	var call_id := r.get_u8()
	var next := r.get_u8()
	stop.ticks_left = r.get_u8()
	stop.ticks_total = maxi(1, r.get_u8())
	stop.team = r.get_u8()
	stop.restart_player = r.get_u8()
	stop.mark = _get_vec(r)
	stop.offender = r.get_8()
	if call_id >= Stoppage.Call.size() or next >= Stoppage.Next.size() or stop.team >= MatchState.TEAMS or stop.restart_player >= count \
			or stop.offender >= count:
		return null
	stop.call_id = call_id as Stoppage.Call
	stop.next = next as Stoppage.Next
	var ruck := state.ruck
	ruck.team = r.get_u8()
	ruck.mark = _get_vec(r)
	ruck.ticks = r.get_u16()
	ruck.balance = r.get_16() / 32767.0
	ruck.winner = r.get_8()
	ruck.won_at = r.get_u16()
	ruck.alone = r.get_u8()
	for team in MatchState.TEAMS:
		ruck.last_press[team] = r.get_u16()
		ruck.last_good[team] = r.get_u8()
	if ruck.team >= MatchState.TEAMS or ruck.winner < RuckState.NOBODY or ruck.winner >= MatchState.TEAMS:
		return null
	var kick := state.set_kick
	kick.team = r.get_u8()
	kick.kicker = r.get_u8()
	kick.spot = _get_vec(r)
	kick.ticks = r.get_u16()
	var stage := r.get_u8()
	kick.stage_at = r.get_u16()
	kick.aim = r.get_16() / 10000.0
	kick.points = r.get_u8()
	var piece := state.set_piece
	piece.team = r.get_u8()
	piece.mark = _get_vec(r)
	piece.ticks = r.get_u16()
	piece.winner = r.get_8()
	piece.won_at = r.get_u8()
	for n in 2:
		piece.cues[n] = r.get_u8()
	for n in 4:
		piece.presses[n] = r.get_u8()
	for n in 2:
		piece.picks[n] = r.get_8()
		if piece.picks[n] < SetPiece.Zone.UNKNOWN or piece.picks[n] > SetPiece.Zone.BACK:
			return null
	if piece.team >= MatchState.TEAMS or piece.winner < SetPiece.NOBODY or piece.winner >= MatchState.TEAMS:
		return null
	var off := state.offside
	var off_kind := r.get_u8()
	off.team = r.get_u8()
	off.line = r.get_16() / 100.0
	off.from = _get_vec(r)
	off.holder = r.get_8()
	if off_kind >= OffsideState.Kind.size() or off.team >= MatchState.TEAMS:
		return null
	off.kind = off_kind as OffsideState.Kind
	if kick.team >= MatchState.TEAMS or kick.kicker >= count or stage >= SetKick.Stage.size():
		return null
	kick.stage = stage as SetKick.Stage
	for p in state.players:
		p.pos = _get_vec(r)
		p.vel = _get_vec(r)
		p.stamina = r.get_u16() / 65535.0
		p.facing = r.get_u8() / 256.0 * TAU
		var flags := r.get_u8()
		p.exhausted = (flags & 1) != 0
		p.offside = (flags & 128) != 0
		var action := (flags & 127) >> 1
		if action >= PlayerState.Action.size():
			return null
		p.action = action as PlayerState.Action
		p.action_ticks = r.get_u8()
	return snap


static func _put_vec(w: StreamPeerBuffer, v: Vector2) -> void:
	w.put_16(clampi(roundi(v.x * 100.0), -32768, 32767))
	w.put_16(clampi(roundi(v.y * 100.0), -32768, 32767))


static func _get_vec(r: StreamPeerBuffer) -> Vector2:
	var x := r.get_16()
	return Vector2(x, r.get_16()) / 100.0
