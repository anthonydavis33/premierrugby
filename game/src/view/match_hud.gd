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
}

const NEXT: Dictionary[Stoppage.Next, String] = {
	Stoppage.Next.BALL_IN_HAND: "%s ball",
	Stoppage.Next.KICKOFF: "%s to kick off",
	Stoppage.Next.CONVERSION: "%s to convert",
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
		_call_detail.text = NEXT[f.call_next] % ViewScale.TEAM_NAMES[f.call_team]
		_call_detail.modulate = ViewScale.TEAM_COLORS[f.call_team].lightened(0.4)
	if f.set_kick != null:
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
		if pitch.in_goal_for(f.positions[f.controlled], MatchSim.attack_dir(f.local_team)):
			_hint.text = "A / Space: score the try"
		else:
			_hint.text = "LB / Q: pass left     RB / E: pass right     hold: long pass     hold X / J: punt     B / K: grubber     Y / L: drop goal"
	else:
		_hint.text = "A / Space: tackle     LB / Q: switch player"
