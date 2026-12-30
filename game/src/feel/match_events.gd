class_name MatchEvents
extends RefCounted
## Works out what just happened by comparing each frame with the one before, so effects and sound need
## nothing from the sim or the network. It works the same on the host and the client.

enum Type { PASS, CATCH, KICK, BOUNCE, DIVE, TACKLE, WHISTLE, LONG_WHISTLE, TIME_UP, TRY, GOAL, MISS,
		PRESS_GOOD, PRESS_BAD, SCRUM_HIT, WON }

## The same thing cannot happen again sooner than this. A corrected prediction can look like a repeat.
const REPEAT_SECONDS: float = 0.25
const HIT_MEMORY: float = 0.45


class Event:
	var type: Type
	## Index of the player it is about, and of the other one in a tackle, or -1.
	var who: int = -1
	var other: int = -1
	var team: int = -1
	var at: Vector2
	## A big hit, a stolen ball, or a full power kick.
	var strong: bool = false
	## The local person's player was part of it, or it went their team's way.
	var mine: bool = false


var _out: Array[Event] = []
var _clock: float = 0.0
var _last_time: Dictionary[int, float] = {}
var _started: bool = false
var _phase: MatchPhase.Id
var _call: Stoppage.Call
var _mode: BallState.Mode
var _holder: int
var _height: float
var _falling: bool = false
var _actions: PackedByteArray
var _big_hit_at: PackedFloat32Array
var _controlled: int
var _time_up: bool
var _ruck_press: int = 0
var _ruck_winner: int = -1
var _presses: PackedInt32Array = [0, 0]
var _piece_winner: int = -1
var _piece_ticks: float = 0.0


func update(f: ViewFrame, config: MatchConfig, delta: float) -> Array[Event]:
	_out = []
	_clock += delta
	if not _started:
		_started = true
		_big_hit_at.resize(f.actions.size())
		_big_hit_at.fill(-10.0)
	else:
		_ball(f)
		_players(f)
		_referee(f)
		_contests(f, config)
	_phase = f.phase
	_call = f.call_id
	_mode = f.ball_mode
	_holder = f.ball_holder
	# Several frames can be drawn from the same tick, so no change says nothing.
	if not is_equal_approx(f.ball_height, _height):
		_falling = f.ball_height < _height
	_height = f.ball_height
	_actions = f.actions.duplicate()
	_controlled = f.controlled
	_time_up = f.time_up
	return _out


func _add(type: Type, f: ViewFrame, who: int, at: Vector2, strong: bool = false) -> Event:
	if _clock - _last_time.get(type, -10.0) < REPEAT_SECONDS:
		return null
	_last_time[type] = _clock
	var e := Event.new()
	e.type = type
	e.who = who
	e.at = at
	e.strong = strong
	if who >= 0:
		@warning_ignore("integer_division")
		e.team = who / f.team_size
		e.mine = who == f.controlled or who == _controlled
	_out.append(e)
	return e


func _ball(f: ViewFrame) -> void:
	if f.ball_mode != _mode:
		if f.ball_mode == BallState.Mode.PASS:
			_add(Type.PASS, f, _holder, f.ball_pos)
		elif f.ball_mode == BallState.Mode.KICK:
			_add(Type.KICK, f, _holder, f.ball_pos)
		elif f.ball_mode == BallState.Mode.CARRIED and f.phase == MatchPhase.Id.OPEN_PLAY and f.call_id == Stoppage.Call.NONE:
			_add(Type.CATCH, f, f.ball_holder, f.ball_pos)
	elif f.ball_mode == BallState.Mode.KICK and _falling and f.ball_height > _height and f.ball_height < 1.0:
		_add(Type.BOUNCE, f, -1, f.ball_pos)


func _players(f: ViewFrame) -> void:
	for i in f.actions.size():
		var now := f.actions[i] as PlayerState.Action
		if now == PlayerState.Action.BIG_HIT:
			_big_hit_at[i] = _clock
		if now == _actions[i]:
			continue
		if now == PlayerState.Action.LUNGE or now == PlayerState.Action.GROUNDING:
			_add(Type.DIVE, f, i, f.positions[i])
		elif now == PlayerState.Action.DOWN:
			_tackle(f, i)


func _tackle(f: ViewFrame, i: int) -> void:
	@warning_ignore("integer_division")
	var team := i / f.team_size
	var other := -1
	for n in f.team_size:
		var them := (1 - team) * f.team_size + n
		var gap := f.positions[them].distance_to(f.positions[i])
		if gap < 3.0 and (other == -1 or gap < f.positions[other].distance_to(f.positions[i])):
			other = them
	var strong := _clock - _big_hit_at[i] < HIT_MEMORY or (other >= 0 and _clock - _big_hit_at[other] < HIT_MEMORY)
	var e := _add(Type.TACKLE, f, i, f.positions[i], strong)
	if e != null:
		e.other = other
		# Control moves to someone standing at the same moment, so ask about the frame before too.
		e.mine = e.mine or (other >= 0 and (other == f.controlled or other == _controlled))


func _referee(f: ViewFrame) -> void:
	if f.time_up and not _time_up:
		_add(Type.TIME_UP, f, -1, f.ball_pos)
	if f.phase == MatchPhase.Id.KICKOFF and _phase != MatchPhase.Id.KICKOFF:
		_add(Type.WHISTLE, f, -1, f.ball_pos)
	if f.call_id == _call or f.call_id == Stoppage.Call.NONE or f.call_id == Stoppage.Call.START:
		return
	var e: Event
	match f.call_id:
		Stoppage.Call.TRY:
			e = _add(Type.TRY, f, _holder, f.ball_pos)
		Stoppage.Call.CONVERTED, Stoppage.Call.PENALTY_GOAL, Stoppage.Call.DROP_GOAL:
			e = _add(Type.GOAL, f, -1, f.ball_pos)
		Stoppage.Call.MISSED, Stoppage.Call.MISSED_GOAL:
			e = _add(Type.MISS, f, -1, f.ball_pos)
		_:
			e = _add(Type.WHISTLE, f, -1, f.ball_pos)
	if e != null:
		e.team = f.call_team
		e.mine = f.call_team == f.local_team
	if f.call_next == Stoppage.Next.HALF_TIME or f.call_next == Stoppage.Next.FULL_TIME:
		_add(Type.LONG_WHISTLE, f, -1, f.ball_pos)


func _contests(f: ViewFrame, config: MatchConfig) -> void:
	var press := f.ruck.last_press[f.local_team] if f.ruck != null else 0
	if press != _ruck_press and press > 0:
		_press(f, f.ruck.last_good[f.local_team] == 1, f.ruck.mark)
	_ruck_press = press
	var winner := f.ruck.winner if f.ruck != null else -1
	if winner != _ruck_winner and winner >= 0:
		_won(f, winner, winner != f.ruck.team, f.ruck.mark)
	_ruck_winner = winner

	var piece := f.set_piece
	for cue in 2:
		var pressed := piece.press(f.local_team, cue) if piece != null else 0
		if pressed != _presses[cue] and pressed > 0:
			_press(f, SetPieceRules.quality(piece, f.local_team, cue, config.set_piece) >= 0.7, piece.mark)
		_presses[cue] = pressed
	if piece != null and f.phase_shown == MatchPhase.Id.SCRUM and _piece_ticks < piece.cues[0] and f.set_piece_time >= piece.cues[0]:
		_add(Type.SCRUM_HIT, f, -1, piece.mark)
	_piece_ticks = f.set_piece_time if piece != null else 0.0
	winner = piece.winner if piece != null else -1
	if winner != _piece_winner and winner >= 0:
		_won(f, winner, winner != piece.team, piece.mark)
	_piece_winner = winner


func _press(f: ViewFrame, good: bool, at: Vector2) -> void:
	var e := _add(Type.PRESS_GOOD if good else Type.PRESS_BAD, f, -1, at)
	if e != null:
		e.mine = true


func _won(f: ViewFrame, team: int, stolen: bool, at: Vector2) -> void:
	var e := _add(Type.WON, f, -1, at, stolen)
	if e != null:
		e.team = team
		e.mine = team == f.local_team
