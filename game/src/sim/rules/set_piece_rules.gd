class_name SetPieceRules
extends PhaseRules
## What scrums and lineouts share: forming up, timed presses, keeping everyone else back, and playing
## the ball from the base once it is won. ScrumRules and LineoutRules add their own parts.
##
## Fair with lag for the same reason as rucks: a press is judged on the tick it was made for.


static func is_set_piece(phase: MatchPhase.Id) -> bool:
	return phase == MatchPhase.Id.SCRUM or phase == MatchPhase.Id.LINEOUT


static func begin(sim: MatchSim, phase: MatchPhase.Id, team: int, mark: Vector2) -> void:
	var s := sim.state
	var cfg := sim.config.set_piece
	var piece := s.set_piece
	piece.copy_from(SetPiece.new())
	piece.team = team
	piece.mark = mark
	# Looks random, but both machines get the same number from the same tick.
	var roll := absi(hash(s.tick))
	if phase == MatchPhase.Id.SCRUM:
		piece.cues = [cfg.hit_at, cfg.hit_at + cfg.feed_after + roll % (cfg.feed_vary + 1)]
	else:
		piece.cues = [cfg.throw_at, cfg.throw_at + cfg.flight_ticks + roll % (cfg.flight_vary + 1)]
	BallRules.drop(sim, s.players[s.stoppage.restart_player].pos, Vector2.ZERO)
	s.ball.last_team = team
	s.ball.in_goal_by = BallState.NOBODY
	for t in MatchState.TEAMS:
		for n in cfg.forwards.size():
			s.players[s.first_of(t) + cfg.forwards[n]].start_action(PlayerState.Action.SET, n + 1)
		s.controlled[t] = s.first_of(t) + cfg.half
	sim.enter_phase(phase)


func step(sim: MatchSim, inputs: Array[InputFrame], only_team: int) -> void:
	var s := sim.state
	var piece := s.set_piece
	piece.ticks += 1
	for team in MatchState.TEAMS:
		if only_team != -1 and only_team != team:
			continue
		if piece.contested():
			_contest(sim, team, inputs[team])
		elif team != piece.winner and sim.pressed(team, inputs[team], InputFrame.LEFT):
			s.controlled[team] = PlayerSwitcher.pick(s, team, inputs[team].move(), s.ball.pos, sim.config.movement)
		var before := PackedVector2Array()
		for i: int in s.members(team):
			before.append(s.players[i].pos)
		_move_controlled(sim, team, inputs[team])
		TeamAi.move(sim, team)
		_hold_back(sim, team, before)
	sim.resolve_bodies()
	_move_ball(sim)
	if piece.contested():
		if sim.authority and piece.ticks > piece.cues[1] + sim.config.set_piece.press_window:
			_win(sim, piece.team if lead(sim) >= 0.0 else 1 - piece.team)
	elif only_team == -1 or only_team == piece.winner:
		RuckRules.play_from_base(sim, piece.winner, piece.ticks - piece.won_at,
				sim.config.set_piece.release_ticks, inputs[piece.winner])


## Each kind of set piece takes its buttons here.
func _contest(_sim: MatchSim, _team: int, _input: InputFrame) -> void:
	pass


func _move_ball(_sim: MatchSim) -> void:
	pass


## One chance per cue: the first press once its ring is showing is the one that counts.
static func take_press(sim: MatchSim, team: int, input: InputFrame, cue: int) -> void:
	var piece := sim.state.set_piece
	var cfg := sim.config.set_piece
	var early := piece.cues[cue] - piece.ticks
	if early <= cfg.ring_ticks and early >= -cfg.press_window and piece.press(team, cue) == 0 \
			and sim.pressed(team, input, InputFrame.ACTION):
		piece.presses[team * 2 + cue] = piece.ticks


## 1 for a perfect press, down to 0 for one that is far out or missing.
static func quality(piece: SetPiece, team: int, cue: int, cfg: SetPieceConfig) -> float:
	var at := piece.press(team, cue)
	return 0.0 if at == 0 else maxf(0.0, 1.0 - absf(at - piece.cues[cue]) / cfg.press_window)


## How far ahead the side putting it in is. Zero or more wins it.
static func lead(sim: MatchSim) -> float:
	if sim.state.phase == MatchPhase.Id.SCRUM:
		return ScrumRules.lead_in(sim.state.set_piece, sim.config.set_piece)
	return LineoutRules.lead_in(sim.state.set_piece, sim.config.set_piece)


static func _win(sim: MatchSim, team: int) -> void:
	var s := sim.state
	var piece := s.set_piece
	piece.winner = team
	piece.won_at = piece.ticks
	s.ball.last_team = team
	# The other person gets a defender in the line.
	var other := 1 - team
	var line := centre(sim) - MatchSim.attack_dir(other) * hold_distance(sim, other)
	var next := s.nearest(other, line, s.controlled[other])
	if next != -1:
		s.controlled[other] = next


## The middle of it: the scrum itself, or halfway along the lineout.
static func centre(sim: MatchSim) -> Vector2:
	var piece := sim.state.set_piece
	if sim.state.phase == MatchPhase.Id.LINEOUT:
		return LineoutRules.zone_spot(piece.mark, SetPiece.Zone.MIDDLE, sim.config.set_piece)
	return piece.mark


static func base_spot(sim: MatchSim, team: int, depth: float) -> Vector2:
	return centre(sim) - MatchSim.attack_dir(team) * depth


## How far back a team's other players have to be. Never behind their own try line.
static func hold_distance(sim: MatchSim, team: int) -> float:
	return _hold(sim, sim.state.phase == MatchPhase.Id.LINEOUT, sim.state.set_piece.mark, team)


static func _hold(sim: MatchSim, lineout: bool, mark: Vector2, team: int) -> float:
	var cfg := sim.config.set_piece
	var to_try_line := sim.config.pitch.length * 0.5 + mark.dot(MatchSim.attack_dir(team))
	return minf(cfg.lineout_hold if lineout else cfg.scrum_hold, to_try_line)


static func slot_spot(sim: MatchSim, index: int) -> Vector2:
	var s := sim.state
	var piece := s.set_piece
	var slot := s.players[index].action_ticks - 1
	return spot_in(sim, s.phase, piece.team, piece.mark, s.team_of(index), slot)


static func spot_in(sim: MatchSim, phase: MatchPhase.Id, with_ball: int, mark: Vector2, team: int, slot: int) -> Vector2:
	if phase == MatchPhase.Id.LINEOUT:
		return LineoutRules.forward_spot(sim, with_ball, mark, team, slot)
	var at := sim.config.set_piece.scrum_slots[slot]
	return mark + Vector2(at.x, 0.0) - MatchSim.attack_dir(team) * at.y


## Where the player who plays it from the base waits.
static func half_spot(sim: MatchSim, team: int) -> Vector2:
	var piece := sim.state.set_piece
	if sim.state.phase == MatchPhase.Id.SCRUM and team == piece.team and piece.contested() \
			and piece.ticks <= piece.cues[1]:
		return ScrumRules.feed_spot(piece.mark, team)
	return base_spot(sim, team, sim.config.set_piece.base_depth)


func _move_controlled(sim: MatchSim, team: int, input: InputFrame) -> void:
	var s := sim.state
	var piece := s.set_piece
	var p := s.players[s.controlled[team]]
	if not p.is_free():
		return
	if piece.contested() or team == piece.winner:
		AttackLine.arrive(p, half_spot(sim, team), sim.config.movement)
		if p.vel.length() < 1.0:
			p.facing = (centre(sim) - p.pos).angle()
	else:
		PlayerMotor.step(p, input.move(), input.held(InputFrame.SPRINT), sim.config.movement, MatchSim.DT)


## Nobody outside the set piece can come closer than the line. Anyone who starts closer is moved back.
static func _hold_back(sim: MatchSim, team: int, before: PackedVector2Array) -> void:
	var s := sim.state
	var piece := s.set_piece
	if team == piece.winner:
		return
	var back := -MatchSim.attack_dir(team)
	var needed := hold_distance(sim, team)
	for i: int in s.members(team):
		var p := s.players[i]
		if p.action == PlayerState.Action.SET or (piece.contested() and i == s.controlled[team]):
			continue
		var depth := (p.pos - piece.mark).dot(back)
		var was := (before[i - s.first_of(team)] - piece.mark).dot(back)
		var least := minf(needed, was + sim.config.movement.jog_speed * MatchSim.DT)
		if depth < least:
			p.pos += back * (least - depth)


## Where everyone walks to while the referee's call is up.
static func restart_spots(sim: MatchSim) -> Dictionary[int, Vector2]:
	var s := sim.state
	var stop := s.stoppage
	var cfg := sim.config.set_piece
	var lineout := stop.next == Stoppage.Next.LINEOUT
	var phase := MatchPhase.Id.LINEOUT if lineout else MatchPhase.Id.SCRUM
	var middle := LineoutRules.zone_spot(stop.mark, SetPiece.Zone.MIDDLE, cfg) if lineout else stop.mark
	var out: Dictionary[int, Vector2] = {}
	for team in MatchState.TEAMS:
		var attack := MatchSim.attack_dir(team)
		var first := s.first_of(team)
		var backs := s.members(team)
		var hold := _hold(sim, lineout, stop.mark, team)
		for n in cfg.forwards.size():
			out[first + cfg.forwards[n]] = spot_in(sim, phase, stop.team, stop.mark, team, n)
			backs.erase(first + cfg.forwards[n])
		var half := first + cfg.half
		backs.erase(half)
		out[half] = middle - attack * cfg.base_depth
		if not lineout and team == stop.team:
			out[half] = ScrumRules.feed_spot(stop.mark, team)
		if team == stop.team:
			out.merge(AttackLine.spots(s, backs, middle - attack * (hold - sim.config.play.line_first_depth), attack,
					sim.config.pitch, sim.config.play))
		else:
			_spread_backs(sim, backs, stop.mark, attack, hold, out)
	return out


static func _spread_backs(sim: MatchSim, backs: Array, mark: Vector2, attack: Vector2, hold: float,
		out: Dictionary[int, Vector2]) -> void:
	var s := sim.state
	backs.sort_custom(func(a: int, b: int) -> bool:
		var xa := s.players[a].pos.x
		var xb := s.players[b].pos.x
		return a < b if is_equal_approx(xa, xb) else xa < xb)
	var gap := sim.config.pitch.width / backs.size()
	for n in backs.size():
		out[backs[n]] = Vector2(-sim.config.pitch.width * 0.5 + gap * (n + 0.5), mark.y - attack.y * hold)
