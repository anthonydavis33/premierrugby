class_name Officials
extends Node
## The referee and two touch judges. They are only drawn: they are not in the sim, so they never get in
## the way of a player or the ball, and each screen moves its own.

## How far the referee keeps from players.
const ROOM: float = 2.2
const TOUCH_BACK: float = 0.9

var referee := OfficialView.new()
## Left and right touchline.
var judges: Array[OfficialView] = [OfficialView.new(), OfficialView.new()]

var _pitch: PitchConfig
var _started: bool = false
var _half: int = 1
var _call: Stoppage.Call = Stoppage.Call.NONE
var _phase: MatchPhase.Id
## Which side of the ball the referee is on, and who last had it.
var _side: float = 1.0
var _team: int = 0
## Points to the team that gets the ball once the whistle is out of their mouth.
var _point_in: float = -1.0


## on is the y-sorted node the players are in.
func setup(pitch: PitchConfig, on: Node2D) -> void:
	_pitch = pitch
	referee.setup(false, PlayerView.SKINS[1], PlayerView.HAIRS[1])
	judges[0].setup(true, PlayerView.SKINS[0], PlayerView.HAIRS[4])
	judges[1].setup(true, PlayerView.SKINS[2], PlayerView.HAIRS[1])
	for official: OfficialView in [referee, judges[0], judges[1]]:
		on.add_child(official)


func show_state(f: ViewFrame, delta: float) -> void:
	if f.ball_holder >= 0:
		@warning_ignore("integer_division")
		_team = f.ball_holder / f.team_size
	if absf(f.ball_pos.x) > 6.0:
		_side = -signf(f.ball_pos.x)
	var spot := _keep_clear(f, referee_spot(f, _pitch, _side, _team))
	if not _started or f.half != _half:
		# The picture turns round for the second half.
		_started = true
		_half = f.half
		referee.jump_to(spot)
		for i in 2:
			judges[i].jump_to(judge_spot(f, _pitch, i))
	_signals(f, delta)
	referee.step(spot, f.ball_pos, delta)
	for i in 2:
		judges[i].step(judge_spot(f, _pitch, i), f.ball_pos, delta)


## Close enough to see, on the open side, and behind whoever is attacking.
static func referee_spot(f: ViewFrame, pitch: PitchConfig, side: float, team: int) -> Vector2:
	var back := -f.attack_dir(team)
	var at := f.ball_pos + Vector2(side * 6.5, 0.0) + back * 4.0
	if f.set_kick != null:
		at = f.set_kick.spot + Vector2(side * 4.0, 0.0) - f.attack_dir(f.set_kick.team) * 2.0
	elif f.kickoff_team >= 0:
		at = Vector2(5.0, 0.0) - f.attack_dir(f.kickoff_team) * 2.5
	elif f.penalty != null:
		at = f.penalty.spot + Vector2(side * 4.0, 0.0)
	elif f.ruck != null:
		at = f.ruck.mark + Vector2(side * 4.0, 0.0) + f.attack_dir(team) * 1.0
	elif f.set_piece != null:
		if f.phase_shown == MatchPhase.Id.SCRUM:
			at = f.set_piece.mark + Vector2(side * 3.5, 0.0)
		else:
			# Past the back of the line.
			at = f.set_piece.mark - Vector2(signf(f.set_piece.mark.x) * 16.0, 0.0)
	elif f.landing.is_finite():
		at = f.ball_pos.lerp(f.landing, 0.6) + Vector2(side * 6.5, 0.0) + back * 4.0
	var limit := Vector2(pitch.width * 0.5 - 1.5, pitch.length * 0.5 + pitch.in_goal_depth - 1.5)
	return at.clamp(-limit, limit)


## Level with the ball just outside touch, or behind the posts for a kick at goal.
static func judge_spot(f: ViewFrame, pitch: PitchConfig, index: int) -> Vector2:
	var out := -1.0 if index == 0 else 1.0
	var kicking := -1
	if f.set_kick != null:
		kicking = f.set_kick.team
	elif f.call_id != Stoppage.Call.NONE and f.call_next == Stoppage.Next.CONVERSION:
		kicking = f.call_team
	if kicking >= 0:
		return Vector2(out * 4.3, f.attack_dir(kicking).y * (pitch.length * 0.5 + 2.5))
	var x := out * (pitch.width * 0.5 + TOUCH_BACK)
	var end := pitch.length * 0.5 + pitch.in_goal_depth
	var y := f.ball_pos.y
	# Leaves room for whoever is throwing in.
	if f.set_piece != null and f.phase_shown == MatchPhase.Id.LINEOUT and signf(f.set_piece.mark.x) == out:
		y = f.set_piece.mark.y - f.attack_dir(f.set_piece.team).y * 3.0
	return Vector2(x, clampf(y, -end, end))


## Steps aside from players near where the referee wants to stand.
func _keep_clear(f: ViewFrame, spot: Vector2) -> Vector2:
	var push := Vector2.ZERO
	for p in f.positions:
		var away := spot - p
		if away.length() < ROOM:
			push += (away.normalized() if away.length() > 0.05 else Vector2.RIGHT) * (ROOM - away.length())
	var limit := Vector2(_pitch.width * 0.5 - 1.5, _pitch.length * 0.5 + _pitch.in_goal_depth - 1.5)
	return (spot + push.limit_length(3.0)).clamp(-limit, limit)


func _signals(f: ViewFrame, delta: float) -> void:
	var a := PlayerPoses.Anim
	var c := Stoppage.Call
	if f.phase == MatchPhase.Id.KICKOFF and _phase != MatchPhase.Id.KICKOFF:
		referee.signal_with(a.WHISTLE, 0.5)
	_phase = f.phase
	if f.call_id != _call:
		_call = f.call_id
		_point_in = -1.0
		match _call:
			c.NONE, c.START:
				pass
			c.TRY, c.CONVERTED, c.PENALTY_GOAL, c.DROP_GOAL:
				referee.signal_with(a.ARM_UP, 1.6)
				if _call == c.CONVERTED or _call == c.PENALTY_GOAL:
					for judge in judges:
						judge.signal_with(a.FLAG_UP, 1.4)
			_:
				referee.signal_with(a.WHISTLE, 0.5)
				if f.call_next != Stoppage.Next.HALF_TIME and f.call_next != Stoppage.Next.FULL_TIME \
						and f.call_next != Stoppage.Next.KICKOFF:
					_point_in = 0.5
				if _call == c.INTO_TOUCH or _call == c.OUT_ON_THE_FULL:
					judges[0 if f.ball_pos.x < 0.0 else 1].signal_with(a.FLAG_UP, 1.6)
	if _point_in >= 0.0:
		_point_in -= delta
		if _point_in < 0.0:
			# Half turned to the camera so the arm shows, out towards the end that team is defending.
			var right_arm := f.attack_dir(f.call_team) == Vector2.UP
			referee.signal_with(a.POINT_RIGHT if right_arm else a.POINT_LEFT, 1.1, PI * 0.25)
