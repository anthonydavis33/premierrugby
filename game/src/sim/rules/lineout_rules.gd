class_name LineoutRules
extends SetPieceRules
## Both sides secretly choose front, middle or back. The ball is thrown, then both time a jump.


func _contest(sim: MatchSim, team: int, input: InputFrame) -> void:
	var piece := sim.state.set_piece
	if piece.ticks <= piece.cues[0]:
		var stick := input.move()
		if stick.length() > 0.5:
			var infield := stick.x * -signf(piece.mark.x)
			piece.picks[team] = SetPiece.Zone.MIDDLE
			if absf(stick.x) > absf(stick.y):
				piece.picks[team] = SetPiece.Zone.BACK if infield > 0.0 else SetPiece.Zone.FRONT
	else:
		take_press(sim, team, input, 1)


func _move_ball(sim: MatchSim) -> void:
	var s := sim.state
	var piece := s.set_piece
	var cfg := sim.config.set_piece
	if not piece.contested():
		s.ball.pos = s.ball.pos.move_toward(base_spot(sim, piece.winner, cfg.ball_depth), 12.0 * MatchSim.DT)
		s.ball.z = move_toward(s.ball.z, 0.0, 6.0 * MatchSim.DT)
		return
	var t := 0.0
	var to := piece.mark
	# A client does not know where the other side is throwing until the host says so.
	if piece.ticks > piece.cues[0] and piece.picks[piece.team] != SetPiece.Zone.UNKNOWN:
		t = clampf(float(piece.ticks - piece.cues[0]) / (piece.cues[1] - piece.cues[0]), 0.0, 1.0)
		to = zone_spot(piece.mark, piece.picks[piece.team], cfg)
	s.ball.pos = piece.mark.lerp(to, t)
	s.ball.z = 1.0 + t * 1.2 + sin(t * PI) * 1.8


static func zone_spot(mark: Vector2, zone: int, cfg: SetPieceConfig) -> Vector2:
	return mark - Vector2(signf(mark.x) * cfg.zones[maxi(zone, 0)], 0.0)


## Slots: the thrower or whoever marks them, then the front and back jumpers. After the throw, the jumper
## who covers the chosen spot moves there. That is also when everyone may know it.
static func forward_spot(sim: MatchSim, with_ball: int, mark: Vector2, team: int, slot: int) -> Vector2:
	var cfg := sim.config.set_piece
	var side := signf(mark.x)
	var back := -MatchSim.attack_dir(team)
	if cfg.forwards[slot] == cfg.thrower:
		return mark + Vector2(side * 0.4, 0.0) if team == with_ball else mark - Vector2(side * 2.0, 0.0) + back * 1.0
	var first_jumper := 0 if cfg.forwards[0] != cfg.thrower else 1
	var is_front := slot == first_jumper
	var zone_in := lerpf(cfg.zones[0], cfg.zones[1], 0.4) if is_front else lerpf(cfg.zones[1], cfg.zones[2], 0.6)
	var piece := sim.state.set_piece
	if sim.state.phase == MatchPhase.Id.LINEOUT and piece.ticks > piece.cues[0]:
		var pick := piece.picks[team]
		if pick != SetPiece.Zone.UNKNOWN and is_front == (pick != SetPiece.Zone.BACK):
			zone_in = cfg.zones[pick]
	return mark - Vector2(side * zone_in, 0.0) + back * 0.6


## The player who jumps for a team, or -1 before the throw.
static func jumper(sim: MatchSim, team: int) -> int:
	var piece := sim.state.set_piece
	var cfg := sim.config.set_piece
	if piece.ticks <= piece.cues[0] or piece.picks[team] == SetPiece.Zone.UNKNOWN:
		return -1
	var jumpers: Array[int] = []
	for place in cfg.forwards:
		if place != cfg.thrower:
			jumpers.append(place)
	return sim.state.first_of(team) + jumpers[1 if piece.picks[team] == SetPiece.Zone.BACK else 0]


static func lead_in(piece: SetPiece, cfg: SetPieceConfig) -> float:
	var out := quality(piece, piece.team, 1, cfg) - quality(piece, 1 - piece.team, 1, cfg)
	return out if piece.picks[0] == piece.picks[1] else out + cfg.wrong_guess
