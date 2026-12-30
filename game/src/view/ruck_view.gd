class_name RuckView
extends Node2D
## The ruck contest, drawn on the pitch: a ring that closes on each beat, how your last press went,
## and a bar whose marker moves the way the winning team is pushing.

const BAR_HALF: float = 52.0
const BAR_X: float = 74.0
const RING: float = 34.0

var _frame: ViewFrame
var _cfg: RuckConfig
var _shown: float = 0.0


func setup(config: RuckConfig) -> void:
	_cfg = config
	# On top of the players.
	z_index = 5


func show_state(f: ViewFrame, delta: float) -> void:
	if f.ruck == null:
		visible = false
		return
	var target := -f.ruck.balance * BAR_HALF * (1.0 if f.ruck.team == f.up_team else -1.0)
	_shown = lerpf(_shown, target, 1.0 - exp(-14.0 * delta)) if visible else target
	visible = true
	_frame = f
	position = f.ruck.mark * ViewScale.PX_PER_M + Vector2(0, -9)
	queue_redraw()


func _draw() -> void:
	if _frame == null or _frame.ruck == null:
		return
	var ruck := _frame.ruck
	if ruck.contested():
		_draw_beat()
	_draw_bar()
	if not ruck.contested():
		var stolen := ruck.winner != ruck.team
		_text(Vector2(0, -58), "TURNOVER" if stolen else "%s ball" % ViewScale.TEAM_NAMES[ruck.winner], 22,
				ViewScale.TEAM_COLORS[ruck.winner].lightened(0.45))


func _draw_beat() -> void:
	var ruck := _frame.ruck
	var since := _frame.ruck_time - _cfg.first_beat
	var to_next := -since if since < 0.0 else _cfg.beat_interval - fposmod(since, _cfg.beat_interval)
	var hot := RuckRules.on_beat(roundi(_frame.ruck_time), _cfg)
	draw_arc(Vector2.ZERO, RING, 0.0, TAU, 40, Color("ffe14d") if hot else Color(1, 1, 1, 0.75), 5.0 if hot else 3.0)
	if since + _cfg.beat_interval > 0.0 and _frame.ruck_time + to_next <= _cfg.max_ticks:
		var gap := to_next / _cfg.beat_interval
		draw_arc(Vector2.ZERO, RING + gap * 44.0, 0.0, TAU, 40, Color(1, 1, 1, 1.0 - gap * 0.7), 3.0)

	var mine := _frame.local_team
	var age := _frame.ruck_time - ruck.last_press[mine]
	if ruck.last_press[mine] > 0 and age < 16.0:
		var good := ruck.last_good[mine] == 1
		var fade := 1.0 - maxf(age, 0.0) / 16.0
		draw_arc(Vector2.ZERO, RING + (1.0 - fade) * 12.0, 0.0, TAU, 40,
				Color(Color("7dff6a") if good else Color("c8c8c8"), fade), 9.0 if good else 4.0)


func _draw_bar() -> void:
	# On the side nearer the middle of the pitch, so it is always on screen.
	var x := BAR_X if position.x <= 0.0 else -BAR_X
	draw_rect(Rect2(x - 9, -BAR_HALF - 3, 18, BAR_HALF * 2.0 + 6), Color(0, 0, 0, 0.7))
	# Each team wants the marker at their colour.
	for side: int in 2:
		var top := -BAR_HALF if side == _frame.up_team else 0.0
		draw_rect(Rect2(x - 6, top, 12, BAR_HALF), Color(ViewScale.TEAM_COLORS[side], 0.55))
	draw_rect(Rect2(x - 12, _shown - 4, 24, 8), Color.WHITE)
	for side: int in 2:
		var count := 0
		for i in _frame.team_size:
			if _frame.actions[side * _frame.team_size + i] == PlayerState.Action.RUCK:
				count += 1
		_text(Vector2(x, -BAR_HALF - 10 if side == _frame.up_team else BAR_HALF + 24), str(count), 20,
				ViewScale.TEAM_COLORS[side].lightened(0.45))


func _text(at: Vector2, text: String, size: int, color: Color) -> void:
	var font := ThemeDB.fallback_font
	at.x -= font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x * 0.5
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 6, Color(0, 0, 0, 0.75))
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
