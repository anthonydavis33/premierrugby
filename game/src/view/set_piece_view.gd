class_name SetPieceView
extends Node2D
## Scrums and lineouts: a ring that closes on the moment to press, how your press went, where you are
## throwing or jumping, and who won it.

const RING: float = 34.0
const NAMES: PackedStringArray = ["FRONT", "MIDDLE", "BACK"]

var _frame: ViewFrame
var _cfg: SetPieceConfig


func setup(config: SetPieceConfig) -> void:
	_cfg = config
	z_index = 5


func show_state(f: ViewFrame) -> void:
	_frame = f
	visible = f.set_piece != null
	queue_redraw()


func _draw() -> void:
	if _frame == null or _frame.set_piece == null:
		return
	var piece := _frame.set_piece
	var lineout := _frame.phase_shown == MatchPhase.Id.LINEOUT
	var mine := _frame.local_team
	var at := piece.mark * ViewScale.PX_PER_M
	if lineout:
		at = _zone(piece.picks[mine])
		if piece.contested():
			_draw_zones(piece)
	if not piece.contested():
		var stolen := piece.winner != piece.team
		at = _zone(SetPiece.Zone.MIDDLE) if lineout else at
		_text(at + Vector2(0, -58), "%s WIN IT" % ViewScale.TEAM_NAMES[piece.winner].to_upper() if stolen \
				else "%s ball" % ViewScale.TEAM_NAMES[piece.winner], 22, ViewScale.TEAM_COLORS[piece.winner].lightened(0.45))
		return
	for cue in ([1] if lineout else [0, 1]):
		_draw_cue(piece, cue, at)
	if not lineout:
		_text(at + Vector2(0, -92), "HIT" if _frame.set_piece_time <= piece.cues[0] + 8 else "PUSH", 20, Color.WHITE)


func _zone(zone: int) -> Vector2:
	return LineoutRules.zone_spot(_frame.set_piece.mark, zone, _cfg) * ViewScale.PX_PER_M


func _draw_zones(piece: SetPiece) -> void:
	var mine := _frame.local_team
	var thrown := _frame.set_piece_time > piece.cues[0]
	for zone in NAMES.size():
		var at := _zone(zone)
		var picked := piece.picks[mine] == zone
		draw_arc(at, 20.0, 0.0, TAU, 32, Color("ffe14d") if picked else Color(1, 1, 1, 0.45), 4.0 if picked else 2.0)
		if not thrown:
			_text(at + Vector2(0, -30), NAMES[zone], 14, Color("ffe14d") if picked else Color(1, 1, 1, 0.8))
		elif piece.picks[1 - mine] == zone:
			draw_arc(at, 26.0, 0.0, TAU, 32, ViewScale.TEAM_COLORS[1 - mine].lightened(0.3), 3.0)
	if not thrown:
		# Time left to choose.
		var left := clampf((piece.cues[0] - _frame.set_piece_time) / _cfg.throw_at, 0.0, 1.0)
		var middle := _zone(SetPiece.Zone.MIDDLE)
		draw_rect(Rect2(middle.x - 41, middle.y - 63, 82, 8), Color(0, 0, 0, 0.6))
		draw_rect(Rect2(middle.x - 40, middle.y - 62, 80 * left, 6), Color("ffe14d"))


func _draw_cue(piece: SetPiece, cue: int, at: Vector2) -> void:
	var to_go := piece.cues[cue] - _frame.set_piece_time
	var pressed := piece.press(_frame.local_team, cue)
	if to_go <= _cfg.ring_ticks and to_go > -4.0:
		var gap := maxf(0.0, to_go / _cfg.ring_ticks)
		var hot := to_go < 3.0
		draw_arc(at, RING, 0.0, TAU, 40, Color("ffe14d") if hot else Color(1, 1, 1, 0.75), 5.0 if hot else 3.0)
		draw_arc(at, RING + gap * 50.0, 0.0, TAU, 40, Color(1, 1, 1, 1.0 - gap * 0.6), 3.0)
	var age := _frame.set_piece_time - pressed
	if pressed == 0 or age > 36.0:
		return
	var off := pressed - piece.cues[cue]
	var good := SetPieceRules.quality(piece, _frame.local_team, cue, _cfg) >= 0.7
	var word := "PERFECT" if absi(off) <= 1 else ("GOOD" if good else ("EARLY" if off < 0 else "LATE"))
	var color := Color("7dff6a") if good else Color("ffb04d")
	draw_arc(at, RING + 6.0, 0.0, TAU, 40, Color(color, 0.8), 6.0)
	_text(at + Vector2(0, 66), word, 20, color)


func _text(at: Vector2, text: String, size: int, color: Color) -> void:
	var font := ThemeDB.fallback_font
	at.x -= font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x * 0.5
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 6, Color(0, 0, 0, 0.75))
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
