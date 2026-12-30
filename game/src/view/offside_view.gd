class_name OffsideView
extends Node2D
## Offside lines at a ruck, a warning on your player when they are offside, and who a penalty was against.

const WARN := Color("ff9d2e")

var _frame: ViewFrame
var _half_width: float


func setup(pitch: PitchConfig) -> void:
	_half_width = pitch.width * 0.5
	z_index = 3


func show_state(f: ViewFrame) -> void:
	_frame = f
	queue_redraw()


func _draw() -> void:
	if _frame == null:
		return
	for team in MatchState.TEAMS:
		var y := _frame.offside_lines[team]
		if is_finite(y):
			draw_dashed_line(Vector2(-_half_width, y) * ViewScale.PX_PER_M, Vector2(_half_width, y) * ViewScale.PX_PER_M,
					Color(ViewScale.TEAM_COLORS[team].lightened(0.35), 0.8), 3.0, 14.0)
	for i in _frame.positions.size():
		if _frame.offside[i] == 0:
			continue
		var at := _frame.positions[i] * ViewScale.PX_PER_M
		if i == _frame.controlled:
			_ring(at, 24.0, WARN, 4.0)
			_text(at + Vector2(0, 34), "OFFSIDE", 18, WARN)
		else:
			_ring(at, 15.0, Color(WARN, 0.7), 2.0)
	if _frame.call_offender >= 0:
		var at := _frame.positions[_frame.call_offender] * ViewScale.PX_PER_M
		_ring(at, 24.0, Color("ff4040"), 4.0)
		draw_colored_polygon([at + Vector2(0, -40), at + Vector2(-9, -56), at + Vector2(9, -56)], Color("ff4040"))


## A circle lying on the ground.
func _ring(at: Vector2, radius: float, color: Color, width: float) -> void:
	draw_set_transform(at, 0.0, GroundView.FLAT)
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 32, color, width)
	draw_set_transform(Vector2.ZERO)


func _text(at: Vector2, text: String, size: int, color: Color) -> void:
	var font := ThemeDB.fallback_font
	at.x -= font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x * 0.5
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 6, Color(0, 0, 0, 0.75))
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
