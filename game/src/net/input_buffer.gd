class_name InputBuffer
extends RefCounted
## Host side queue of the client's inputs. Hands out exactly one per tick, hides jitter,
## and works out what to do when inputs are late or too many are waiting.

const WINDOW_TICKS: int = 60

## Last input really used. Sent back so the client knows what to replay.
var acked_seq: int = 0
var starved_ticks: int = 0

var _frames: Dictionary[int, InputFrame] = {}
var _last := InputFrame.new()
var _started: bool = false
var _target: int
var _max: int
var _window_min: int = 1 << 30
var _window_left: int = WINDOW_TICKS


func _init(target: int, max_size: int) -> void:
	_target = target
	_max = max_size


func size() -> int:
	return _frames.size()


func add(frames: Array[InputFrame]) -> void:
	if frames.is_empty():
		return
	if frames[-1].seq > acked_seq + 240:
		# Far ahead of us, for example after a long outage. Start again from here.
		_frames.clear()
		acked_seq = frames[0].seq - 1
	for f in frames:
		if f.seq > acked_seq:
			_frames[f.seq] = f


func consume() -> InputFrame:
	if not _started:
		if _frames.size() < _target:
			return _last
		_started = true
	if _frames.is_empty():
		# Late: keep doing what they were doing. The client gets corrected if that was wrong.
		starved_ticks += 1
		_window_min = 0
		_tick_window()
		return _last
	_take_next()
	while _frames.size() > _max:
		_skip_one()
	_window_min = mini(_window_min, _frames.size())
	_tick_window()
	return _last


## If the queue never got near empty for a whole second, it is adding delay for nothing.
func _tick_window() -> void:
	_window_left -= 1
	if _window_left > 0:
		return
	if _window_min > _target and not _frames.is_empty():
		_skip_one()
	_window_left = WINDOW_TICKS
	_window_min = 1 << 30


func _take_next() -> void:
	var next: int = _frames.keys().min()
	_last = _frames[next]
	_frames.erase(next)
	acked_seq = next


## Drops one tick of movement but keeps any button press from it.
func _skip_one() -> void:
	var held := _last.buttons
	_take_next()
	var merged := InputFrame.new()
	merged.seq = _last.seq
	merged.stick_x = _last.stick_x
	merged.stick_y = _last.stick_y
	merged.buttons = _last.buttons | held
	_last = merged
