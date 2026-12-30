class_name LinkConditioner
extends RefCounted
## Debug tool: delays and drops packets to imitate a bad connection.
## Runs on the host for both directions, so one setting covers the whole link.

var round_trip_ms: float = 0.0
## 0 to 1, applied to each direction.
var loss: float = 0.0

var _rng := RandomNumberGenerator.new()
var _lanes: Dictionary[StringName, Lane] = {}


class Item:
	var due_ms: float
	var reliable: bool
	var data: PackedByteArray


class Lane:
	var items: Array[Item] = []
	var last_reliable_due: float = 0.0


func seed_random(value: int) -> void:
	_rng.seed = value


func push(lane_name: StringName, data: PackedByteArray, reliable: bool, now_ms: float) -> void:
	var lane: Lane = _lanes.get_or_add(lane_name, Lane.new())
	var due := now_ms + round_trip_ms * 0.5
	if _rng.randf() < loss:
		if not reliable:
			return
		# A lost reliable packet is resent, so it arrives late instead of never.
		due += maxf(round_trip_ms, 50.0)
	if reliable:
		due = maxf(due, lane.last_reliable_due)
		lane.last_reliable_due = due
	var item := Item.new()
	item.due_ms = due
	item.reliable = reliable
	item.data = data
	# Insert by due time, after equal ones, which keeps reliable messages in order.
	var at := lane.items.size()
	while at > 0 and lane.items[at - 1].due_ms > due:
		at -= 1
	lane.items.insert(at, item)


func pop_due(lane_name: StringName, now_ms: float) -> Array[Item]:
	var out: Array[Item] = []
	if not _lanes.has(lane_name):
		return out
	var lane := _lanes[lane_name]
	while not lane.items.is_empty() and lane.items[0].due_ms <= now_ms:
		out.append(lane.items.pop_front())
	return out


func clear() -> void:
	_lanes.clear()
