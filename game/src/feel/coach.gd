class_name Coach
extends PanelContainer
## Explains each situation the first two times it comes up, then stays quiet. The line of buttons at the
## bottom of the screen is always there as a reminder.

const TIMES: int = 2
const SHOW_SECONDS: float = 7.0
const MIN_SECONDS: float = 2.5

const TIPS: Dictionary[String, Array] = {
	"kickoff": ["Your kickoff", "Hold X / J, then let go. Longer goes further, and it has to pass the dashed line."],
	"receive": ["They kick off", "Run to the white circle where the ball will land to catch it."],
	"carry": ["You have the ball", "Run for the line at the %s. Sprint with RT / Shift. Pass sideways or back with LB / Q and RB / E."],
	"goal": ["Over the line!", "Press A / Space to put the ball down and score."],
	"defend": ["Stop them", "Get in front, face the ball carrier and press A / Space to tackle. LB / Q switches player."],
	"ruck": ["Ruck: win the ball", "Press A / Space each time the outer ring closes on the inner one. RB / E sends in help."],
	"base": ["You won the ball", "Pass with LB / Q or RB / E, or just run."],
	"scrum": ["Scrum", "Press A / Space as the ring closes, once for HIT and again for PUSH."],
	"lineout": ["Lineout", "Pick a spot with Stick / WASD. After the throw, press A / Space as the ring closes."],
	"penalty": ["Your penalty", "A / Space plays on. Hold X / J to kick it out and keep the ball. Y / L goes for 3 points when close enough."],
	"convert": ["Kick for goal", "Press A / Space when the line points between the posts, then again when the bar is in the green."],
	"offside": ["You are offside", "Run back towards your own side. Tackling or touching the ball now gives a penalty away."],
	"last": ["Last play", "Time is up. The half ends when the ball next goes dead, so keep it alive if you need points."],
}

var _key: String = ""
var _age: float = 0.0

@onready var _title: Label = $Lines/Title
@onready var _text: Label = $Lines/Text


## Which tip fits what is happening, or "".
static func situation(f: ViewFrame, pitch: PitchConfig) -> String:
	if f.call_id != Stoppage.Call.NONE and f.penalty == null:
		return ""
	if f.phase == MatchPhase.Id.HALF_TIME or f.phase == MatchPhase.Id.FULL_TIME:
		return ""
	if f.penalty != null:
		return "penalty" if f.penalty.team == f.local_team else ""
	if f.set_kick != null:
		return "convert" if f.set_kick.team == f.local_team and f.set_kick.stage != SetKick.Stage.FLYING else ""
	if f.kickoff_team >= 0:
		return "kickoff" if f.kickoff_team == f.local_team else "receive"
	if f.set_piece != null:
		if f.set_piece.contested():
			return "scrum" if f.phase_shown == MatchPhase.Id.SCRUM else "lineout"
		return "base" if f.set_piece.winner == f.local_team else ""
	if f.ruck != null:
		if f.ruck.contested():
			return "ruck"
		return "base" if f.ruck.winner == f.local_team else ""
	if f.ball_holder == f.controlled:
		if pitch.in_goal_for(f.positions[f.controlled], f.attack_dir(f.local_team)):
			return "goal"
		return "last" if f.time_up else "carry"
	if f.offside[f.controlled] != 0:
		return "offside"
	@warning_ignore("integer_division")
	if f.ball_holder >= 0 and f.ball_holder / f.team_size != f.local_team:
		return "defend"
	return ""


func show_state(f: ViewFrame, pitch: PitchConfig, delta: float) -> void:
	var now := situation(f, pitch)
	_age += delta
	if f.call_id == Stoppage.Call.TRY:
		_key = ""
	if not _key.is_empty() and (_age > SHOW_SECONDS or (now != _key and (_age > MIN_SECONDS or _worth(now)))):
		_key = ""
	if _key.is_empty() and _worth(now):
		_key = now
		_age = 0.0
		MenuSettings.current.count_tip(now)
	visible = not _key.is_empty()
	if visible:
		_title.text = TIPS[_key][0]
		var line: String = TIPS[_key][1]
		_text.text = Prompts.text(line % ("top" if f.up_team == f.local_team else "bottom") if "%s" in line else line)
		modulate.a = minf(1.0, _age * 6.0)


func _worth(key: String) -> bool:
	return not key.is_empty() and key != _key and MenuSettings.current.tips and MenuSettings.current.tips_seen.get(key, 0) < TIMES
