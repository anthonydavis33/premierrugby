class_name BreakView
extends Control
## The half time and full time screens, and the message while a lost connection is coming back.

const ROWS: PackedStringArray = ["Tries", "Conversions", "Penalties", "Drop goals"]
const PANEL := Color(0.05, 0.07, 0.09, 0.92)

var _frame: ViewFrame
var _half_time_seconds: float
## Seconds left to reconnect, or -1.
var _reconnect: int = -1


func setup(config: MatchConfig) -> void:
	_half_time_seconds = float(config.play.half_time_ticks) / MatchSim.TICK_RATE


func show_state(f: ViewFrame, reconnect_seconds: int) -> void:
	_frame = f
	_reconnect = reconnect_seconds
	queue_redraw()


func _draw() -> void:
	if _frame == null:
		return
	if _frame.phase == MatchPhase.Id.HALF_TIME or _frame.phase == MatchPhase.Id.FULL_TIME:
		_draw_break()
	var middle := size * 0.5
	if _reconnect >= 0:
		draw_rect(Rect2(middle - Vector2(300, 60), Vector2(600, 120)), PANEL)
		_text(Vector2(middle.x, middle.y - 8), "Connection lost", 34, Color.WHITE)
		_text(Vector2(middle.x, middle.y + 34), "Waiting for it to come back: %d" % _reconnect, 20, Color(1, 1, 1, 0.8))
	elif _frame.frozen > 0:
		_text(middle, "Back in %d" % ceili(float(_frame.frozen) / MatchSim.TICK_RATE), 44, Color.WHITE)


func _draw_break() -> void:
	var full := _frame.phase == MatchPhase.Id.FULL_TIME
	var middle := size.x * 0.5
	var top := size.y * 0.5 - 220.0
	draw_rect(Rect2(middle - 330, top, 660, 440), PANEL)
	_text(Vector2(middle, top + 56), "FULL TIME" if full else "HALF TIME", 42, Color.WHITE)
	var ahead := signi(_frame.scores[0] - _frame.scores[1])
	if full:
		var winner := 0 if ahead > 0 else 1
		_text(Vector2(middle, top + 92), "It's a draw" if ahead == 0 else "%s win" % ViewScale.TEAM_NAMES[winner], 26,
				Color.WHITE if ahead == 0 else ViewScale.TEAM_COLORS[winner].lightened(0.4))
	for team in MatchState.TEAMS:
		var x := middle + (-200.0 if team == 0 else 200.0)
		var color := ViewScale.TEAM_COLORS[team].lightened(0.4)
		_text(Vector2(x, top + 140), ViewScale.TEAM_NAMES[team], 24, color)
		_text(Vector2(x, top + 192), str(_frame.scores[team]), 52, Color.WHITE)
		for n in ROWS.size():
			_text(Vector2(x, top + 236 + n * 28), str(_frame.stats[team * ROWS.size() + n]), 20, Color.WHITE)
	for n in ROWS.size():
		_text(Vector2(middle, top + 236 + n * 28), ROWS[n], 20, Color(1, 1, 1, 0.75))

	var me := _frame.local_team
	var other := ViewScale.TEAM_NAMES[1 - me]
	var line := "A / Space: %s" % ("rematch" if full else "start the second half")
	if _frame.ready[me] == 1:
		line = "Waiting for %s" % other
	elif _frame.ready[1 - me] == 1:
		line = "%s %s     %s" % [other, "want a rematch" if full else "are ready", line]
	_text(Vector2(middle, top + 384), line, 22, Color("ffe14d"))
	var second := "Esc / Back: leave"
	if not full:
		second = "Teams swap ends. Starts by itself in %d" % ceili(maxf(0.0, _half_time_seconds - _frame.break_time))
	_text(Vector2(middle, top + 416), second, 17, Color(1, 1, 1, 0.75))


func _text(at: Vector2, text: String, font_size: int, color: Color) -> void:
	text = Prompts.text(text)
	var font := ThemeDB.fallback_font
	at.x -= font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x * 0.5
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 5, Color(0, 0, 0, 0.6))
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
