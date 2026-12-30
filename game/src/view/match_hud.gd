class_name MatchHud
extends CanvasLayer
## Score, referee calls and button hints.

const CALLS: Dictionary[Stoppage.Call, String] = {
	Stoppage.Call.START: "Get ready",
	Stoppage.Call.TRY: "TRY!",
	Stoppage.Call.FORWARD_PASS: "Forward pass",
	Stoppage.Call.KNOCK_ON: "Knock-on",
	Stoppage.Call.INTO_TOUCH: "Into touch",
	Stoppage.Call.DEAD_BALL: "Dead ball",
	Stoppage.Call.OUT_ON_THE_FULL: "Out on the full",
	Stoppage.Call.BAD_KICKOFF: "Bad kickoff",
	Stoppage.Call.DROP_GOAL: "DROP GOAL!",
	Stoppage.Call.CONVERTED: "Conversion good!",
	Stoppage.Call.MISSED: "Conversion missed",
	Stoppage.Call.OFFSIDE_TACKLE: "Offside",
	Stoppage.Call.OFFSIDE_BALL: "Offside",
	Stoppage.Call.OFFSIDE_IN_THE_WAY: "Offside",
	Stoppage.Call.HIGH_TURNED: "High tackle",
	Stoppage.Call.HIGH_LATE: "High tackle",
	Stoppage.Call.HOLDING_ON: "Holding on",
	Stoppage.Call.PENALTY_GOAL: "Penalty goal!",
	Stoppage.Call.MISSED_GOAL: "Kick missed",
}

const REASONS: Dictionary[Stoppage.Call, String] = {
	Stoppage.Call.OFFSIDE_TACKLE: "Tackled from an offside position",
	Stoppage.Call.OFFSIDE_BALL: "Played the ball while offside",
	Stoppage.Call.OFFSIDE_IN_THE_WAY: "Got in the way while offside",
	Stoppage.Call.HIGH_TURNED: "Big hit as the carrier changed direction",
	Stoppage.Call.HIGH_LATE: "Big hit landed too late",
	Stoppage.Call.HOLDING_ON: "No support arrived at the ruck",
}
const NEXT: Dictionary[Stoppage.Next, String] = {
	Stoppage.Next.BALL_IN_HAND: "%s ball",
	Stoppage.Next.KICKOFF: "%s to kick off",
	Stoppage.Next.CONVERSION: "%s to convert",
	Stoppage.Next.PENALTY: "Penalty to %s",
	Stoppage.Next.SCRUM: "Scrum, %s ball",
	Stoppage.Next.LINEOUT: "Lineout, %s throw",
	Stoppage.Next.HALF_TIME: "That is half time",
	Stoppage.Next.FULL_TIME: "That is full time",
}

@onready var _scoreboard: Scoreboard = $Scoreboard
@onready var _break: BreakView = $Break
@onready var _notice: Label = $Notice
@onready var _coach: Coach = $Coach

var _last_call: Stoppage.Call = Stoppage.Call.NONE
var _pop: float = 0.0

@onready var _team: Label = $TeamLabel
@onready var _call: Label = $Call
@onready var _call_detail: Label = $Call/Detail
@onready var _hint: Label = $Hint


func setup(team: int, config: MatchConfig) -> void:
	_break.setup(config)
	_team.modulate = ViewScale.TEAM_COLORS[team].lightened(0.4)


## A line of text near the bottom, or "" for none.
func show_notice(text: String) -> void:
	_notice.text = text


func show_state(f: ViewFrame, pitch: PitchConfig, reconnect_seconds: int, delta: float) -> void:
	_coach.show_state(f, pitch, delta)
	# A new call lands big and settles.
	if f.call_id != _last_call:
		_last_call = f.call_id
		_pop = 0.9 if f.call_id == Stoppage.Call.TRY else 0.35
	_pop *= exp(-12.0 * delta)
	_scoreboard.show_state(f)
	_break.show_state(f, reconnect_seconds)
	_team.text = "You are %s, attacking %s" % [
		ViewScale.TEAM_NAMES[f.local_team], "up" if f.up_team == f.local_team else "down"]
	_call.visible = f.call_id != Stoppage.Call.NONE
	if _call.visible:
		# Small and out of the way while a penalty is being aimed.
		var small := f.penalty != null
		_call.pivot_offset = Vector2(_call.size.x * 0.5, 0.0)
		_call.scale = Vector2.ONE * ((0.5 if small else 1.0) + _pop)
		_call.anchor_top = 0.17 if small else 0.25
		_call.anchor_bottom = _call.anchor_top
		_call.text = CALLS[f.call_id]
		var next := NEXT[f.call_next]
		_call_detail.text = next % ViewScale.TEAM_NAMES[f.call_team] if "%s" in next else next
		if REASONS.has(f.call_id):
			_call_detail.text = "%s\n%s" % [REASONS[f.call_id], _call_detail.text]
		_call_detail.modulate = ViewScale.TEAM_COLORS[f.call_team].lightened(0.4)
	if f.phase == MatchPhase.Id.HALF_TIME or f.phase == MatchPhase.Id.FULL_TIME:
		_hint.text = ""
	elif f.penalty != null:
		if f.penalty.team != f.local_team:
			_hint.text = "They are choosing (%d)     move and LB / Q: get into position" % f.seconds_left
		elif f.kick_marker.is_finite():
			_hint.text = "Aim for touch and let go: you keep the ball where it goes out"
		else:
			_hint.text = "A / Space: tap and go     hold X / J: kick to touch     %s     (%d)" % [
				"Y / L: kick at goal" if f.can_kick_at_goal else "too far to kick at goal", f.seconds_left]
	elif f.set_kick != null:
		if f.set_kick.team != f.local_team or f.set_kick.stage == SetKick.Stage.FLYING:
			_hint.text = ""
		elif f.set_kick.stage == SetKick.Stage.AIM:
			_hint.text = "A / Space: stop the line on the posts"
		else:
			_hint.text = "A / Space: stop the bar in the green"
	elif f.kickoff_team == f.local_team:
		_hint.text = "Hold X / J: kick off     stick: aim     it must go 10 m"
	elif f.kickoff_team >= 0:
		_hint.text = "Get ready to catch the kickoff     LB / Q: switch player"
	elif f.kick_marker.is_finite():
		_hint.text = "Let go to kick     LB / Q or RB / E: pass instead"
		if f.kick_kind == BallState.Kick.DROP:
			_hint.text = "Let go when it lines up, with the marker well past the posts"
	elif f.set_piece != null:
		_hint.text = _set_piece_hint(f)
	elif f.ruck != null:
		var with_ball := f.ruck.team if f.ruck.contested() else f.ruck.winner
		if f.ruck.contested():
			_hint.text = "A / Space: push on the beat     RB / E: send in another player"
			if f.local_team != with_ball:
				_hint.text += "     LB / Q: switch"
		elif f.local_team == with_ball:
			_hint.text = "LB / Q: pass left     RB / E: pass right     move: pick up and run"
		else:
			_hint.text = "Get ready to defend     LB / Q: switch player"
	elif f.ball_holder == f.controlled:
		if pitch.in_goal_for(f.positions[f.controlled], f.attack_dir(f.local_team)):
			_hint.text = "A / Space: score the try"
		else:
			_hint.text = "LB / Q: pass left     RB / E: pass right     hold: long     RT / Shift: sprint     hold X / J: punt     B / K: grubber     Y / L: drop goal"
	elif f.offside[f.controlled] != 0:
		_hint.text = "OFFSIDE: get back, and do not tackle or touch the ball     LB / Q: switch player"
	else:
		_hint.text = "A / Space: tackle     keep holding: big hit     LB / Q: switch player     RT / Shift: sprint"
	_hint.text = Prompts.text(_hint.text)


func _set_piece_hint(f: ViewFrame) -> String:
	var piece := f.set_piece
	if not piece.contested():
		if piece.winner == f.local_team:
			return "LB / Q: pass left     RB / E: pass right     move: pick up and run"
		return "Get ready to defend     LB / Q: switch player"
	if f.phase_shown == MatchPhase.Id.SCRUM:
		return "A / Space as the ring closes: once for the hit, once for the push"
	if f.set_piece_time > piece.cues[0]:
		return "A / Space as the ring closes: jump"
	var sides := "left: front     up: middle     right: back" if piece.mark.x < 0.0 else "left: back     up: middle     right: front"
	return "%s     %s" % ["Choose where to throw" if piece.team == f.local_team else "Guess where they will throw", sides]
