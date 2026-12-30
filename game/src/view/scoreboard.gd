class_name Scoreboard
extends Control
## Team names, scores, the clock and which half it is.

const SIZE := Vector2(440, 40)
const PANEL := Color(0.05, 0.07, 0.09, 0.85)
const WARN := Color("ff9d2e")

var _frame: ViewFrame


func show_state(f: ViewFrame) -> void:
	_frame = f
	queue_redraw()


func _draw() -> void:
	if _frame == null:
		return
	var left := Vector2(size.x * 0.5 - SIZE.x * 0.5, 4)
	draw_rect(Rect2(left, SIZE), PANEL)
	for team in MatchState.TEAMS:
		var x := left.x if team == 0 else left.x + SIZE.x - 160.0
		draw_rect(Rect2(x, left.y, 160, SIZE.y), ViewScale.TEAM_COLORS[team].darkened(0.25))
		var names := x + (55.0 if team == 0 else 105.0)
		var points := x + (128.0 if team == 0 else 32.0)
		_text(names, 31, ViewScale.TEAM_NAMES[team].to_upper(), 20, Color.WHITE)
		_text(points, 33, str(_frame.scores[team]), 28, Color.WHITE)
	var middle := left.x + SIZE.x * 0.5
	if _frame.phase == MatchPhase.Id.HALF_TIME or _frame.phase == MatchPhase.Id.FULL_TIME:
		_text(middle, 30, "Half time" if _frame.phase == MatchPhase.Id.HALF_TIME else "Full time", 18, Color.WHITE)
	elif _frame.time_up:
		_text(middle, 21, "TIME UP", 18, WARN)
		_text(middle, 38, "last play", 13, WARN)
	else:
		@warning_ignore("integer_division")
		_text(middle, 24, "%d:%02d" % [_frame.clock_left / 60, _frame.clock_left % 60], 22, Color.WHITE)
		_text(middle, 39, "1st half" if _frame.half == 1 else "2nd half", 13, Color(1, 1, 1, 0.75))


func _text(x: float, y: float, text: String, font_size: int, color: Color) -> void:
	var font := ThemeDB.fallback_font
	x -= font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x * 0.5
	draw_string(font, Vector2(x, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
