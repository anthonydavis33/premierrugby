class_name MatchHud
extends CanvasLayer
## Score, referee calls and button hints.

const CALLS: Dictionary[Stoppage.Call, String] = {
	Stoppage.Call.START: "Get ready",
	Stoppage.Call.TRY: "TRY!",
	Stoppage.Call.FORWARD_PASS: "Forward pass",
	Stoppage.Call.KNOCK_ON: "Knock-on",
	Stoppage.Call.INTO_TOUCH: "Into touch",
	Stoppage.Call.DEAD_BALL: "Over the dead ball line",
}

@onready var _score: Label = $Score
@onready var _team: Label = $TeamLabel
@onready var _call: Label = $Call
@onready var _call_detail: Label = $Call/Detail
@onready var _hint: Label = $Hint


func setup(team: int) -> void:
	_team.text = "You are %s, attacking %s" % [
		ViewScale.TEAM_NAMES[team], "up" if MatchSim.attack_dir(team) == Vector2.UP else "down"]
	_team.modulate = ViewScale.TEAM_COLORS[team].lightened(0.4)


func show_state(f: ViewFrame, pitch: PitchConfig) -> void:
	_score.text = "%s %d - %d %s" % [ViewScale.TEAM_NAMES[0], f.scores[0], f.scores[1], ViewScale.TEAM_NAMES[1]]
	_call.visible = f.call_id != Stoppage.Call.NONE
	if _call.visible:
		_call.text = CALLS[f.call_id]
		_call_detail.text = "%s ball" % ViewScale.TEAM_NAMES[f.call_team]
		_call_detail.modulate = ViewScale.TEAM_COLORS[f.call_team].lightened(0.4)
	if f.ruck != null:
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
		if pitch.in_goal_for(f.positions[f.controlled], MatchSim.attack_dir(f.local_team)):
			_hint.text = "A / Space: score the try"
		else:
			_hint.text = "LB / Q: pass left     RB / E: pass right     hold for a long pass"
	else:
		_hint.text = "A / Space: tackle     LB / Q: switch player"
