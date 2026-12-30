class_name SnapshotCodec
extends RefCounted
## Packs a whole MatchState into one small packet. Positions are centimetres.

const HEADER: int = 13
const PLAYER: int = 12
const FLAG_EXHAUSTED: int = 1


class Snapshot:
	var state: MatchState
	var acked_seq: int


static func encode(state: MatchState, acked_seq: int) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(HEADER + state.players.size() * PLAYER)
	out.encode_u32(0, state.tick)
	out.encode_u32(4, acked_seq)
	out.encode_u8(8, state.phase)
	for team in MatchState.TEAMS:
		out.encode_u8(9 + team * 2, state.controlled[team])
		out.encode_u8(10 + team * 2, state.prev_buttons[team])
	var at := HEADER
	for p in state.players:
		out.encode_s16(at, roundi(p.pos.x * 100.0))
		out.encode_s16(at + 2, roundi(p.pos.y * 100.0))
		out.encode_s16(at + 4, roundi(p.vel.x * 100.0))
		out.encode_s16(at + 6, roundi(p.vel.y * 100.0))
		out.encode_u16(at + 8, roundi(p.stamina * 65535.0))
		out.encode_u8(at + 10, roundi(fposmod(p.facing, TAU) / TAU * 256.0) & 0xFF)
		out.encode_u8(at + 11, FLAG_EXHAUSTED if p.exhausted else 0)
		at += PLAYER
	return out


## Returns null if the packet is malformed.
static func decode(data: PackedByteArray, team_size: int) -> Snapshot:
	var state := MatchState.new(team_size)
	if data.size() != HEADER + state.players.size() * PLAYER:
		return null
	var snap := Snapshot.new()
	snap.state = state
	state.tick = data.decode_u32(0)
	snap.acked_seq = data.decode_u32(4)
	var phase := data.decode_u8(8)
	if phase >= MatchPhase.Id.size():
		return null
	state.phase = phase as MatchPhase.Id
	for team in MatchState.TEAMS:
		var index := data.decode_u8(9 + team * 2)
		if index >= state.players.size() or state.team_of(index) != team:
			return null
		state.controlled[team] = index
		state.prev_buttons[team] = data.decode_u8(10 + team * 2)
	var at := HEADER
	for p in state.players:
		p.pos = Vector2(data.decode_s16(at), data.decode_s16(at + 2)) / 100.0
		p.vel = Vector2(data.decode_s16(at + 4), data.decode_s16(at + 6)) / 100.0
		p.stamina = data.decode_u16(at + 8) / 65535.0
		p.facing = data.decode_u8(at + 10) / 256.0 * TAU
		p.exhausted = (data.decode_u8(at + 11) & FLAG_EXHAUSTED) != 0
		at += PLAYER
	return snap
