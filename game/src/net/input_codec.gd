class_name InputCodec
extends RefCounted
## Input packet body: newest sequence number, the host tick being drawn for the other team, count,
## then that many frames, oldest first.

const HEADER: int = 9
const FRAME: int = 3
const MAX_FRAMES: int = 16


static func encode(frames: Array[InputFrame], view_tick: int) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(HEADER + frames.size() * FRAME)
	out.encode_u32(0, frames[-1].seq)
	out.encode_u32(4, view_tick)
	out.encode_u8(8, frames.size())
	for i in frames.size():
		var at := HEADER + i * FRAME
		out.encode_s8(at, frames[i].stick_x)
		out.encode_s8(at + 1, frames[i].stick_y)
		out.encode_u8(at + 2, frames[i].buttons)
	return out


## Only call this after decode accepted the packet.
static func view_tick_of(data: PackedByteArray) -> int:
	return data.decode_u32(4)


## Returns an empty list for anything malformed. This data comes from the client: do not trust it.
static func decode(data: PackedByteArray) -> Array[InputFrame]:
	var out: Array[InputFrame] = []
	if data.size() < HEADER:
		return out
	var newest := data.decode_u32(0)
	var count := data.decode_u8(8)
	if count < 1 or count > MAX_FRAMES or count > newest or data.size() != HEADER + count * FRAME:
		return out
	for i in count:
		var at := HEADER + i * FRAME
		var f := InputFrame.new()
		f.seq = newest - (count - 1 - i)
		f.stick_x = data.decode_s8(at)
		f.stick_y = data.decode_s8(at + 1)
		f.buttons = data.decode_u8(at + 2) & InputFrame.ALL_BUTTONS
		out.append(f)
	return out
