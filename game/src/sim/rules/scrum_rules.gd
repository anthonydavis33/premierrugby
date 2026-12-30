class_name ScrumRules
extends SetPieceRules
## Press on the hit, then again on the push as the ball goes in. The better total wins.


func _contest(sim: MatchSim, team: int, input: InputFrame) -> void:
	for cue in 2:
		take_press(sim, team, input, cue)


func _move_ball(sim: MatchSim) -> void:
	var s := sim.state
	var piece := s.set_piece
	if not piece.contested():
		var spot := base_spot(sim, piece.winner, sim.config.set_piece.ball_depth)
		s.ball.pos = s.ball.pos.move_toward(spot, 8.0 * MatchSim.DT)
	elif piece.ticks < piece.cues[1]:
		var hands := feed_spot(piece.mark, piece.team)
		s.ball.pos = hands + (piece.mark - hands).normalized() * 0.6
	else:
		s.ball.pos = s.ball.pos.move_toward(piece.mark, 9.0 * MatchSim.DT)


## Beside the scrum, on the side nearer touch.
static func feed_spot(mark: Vector2, team: int) -> Vector2:
	return mark + Vector2(2.4 if mark.x >= 0.0 else -2.4, 0.0) - MatchSim.attack_dir(team) * 0.3


static func lead_in(piece: SetPiece, cfg: SetPieceConfig) -> float:
	var out := cfg.scrum_edge
	for cue in 2:
		out += quality(piece, piece.team, cue, cfg) - quality(piece, 1 - piece.team, cue, cfg)
	return out
