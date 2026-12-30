class_name DefenceLine
extends RefCounted
## A flat line that comes up to the ball and holds, with one cover defender behind it.
## Roles are worked out for the whole team, including the player a person is running, so the shape
## does not reshuffle when they switch. Nothing is remembered between ticks.


## Where each defender should stand. attack is the direction the other team is going.
static func spots(sim: MatchSim, team: int, ball_pos: Vector2, ball_vel: Vector2, attack: Vector2) -> Dictionary[int, Vector2]:
	var s := sim.state
	var cfg := sim.config.ai
	var pitch := sim.config.pitch
	var out: Dictionary[int, Vector2] = {}
	var line: Array[int] = []
	# At a ruck or set piece they drop back to give the attack room. In open play they hold their ground.
	var standing_off := s.phase == MatchPhase.Id.RUCK
	var gap := sim.config.ruck.defence_gap if standing_off else cfg.line_gap
	if standing_off:
		ball_pos = s.ruck.mark
	elif SetPieceRules.is_set_piece(s.phase):
		standing_off = true
		gap = SetPieceRules.hold_distance(sim, team) + 0.5
		ball_pos = SetPieceRules.centre(sim)
	for i: int in s.members(team):
		if s.players[i].on_feet():
			line.append(i)
	if line.is_empty():
		return out

	# Whoever is closest to the cover spot is the cover. Standing there keeps them in the role.
	var depth := cfg.kick_cover_depth if s.kick_kind[1 - team] != 0 else cfg.cover_depth
	var cover_spot := ball_pos + ball_vel * 0.4 + attack * depth
	cover_spot.x = clampf(cover_spot.x * 0.85, -pitch.width * 0.5, pitch.width * 0.5)
	var cover := line[0]
	for i in line:
		if s.players[i].pos.distance_squared_to(cover_spot) < s.players[cover].pos.distance_squared_to(cover_spot):
			cover = i
	line.erase(cover)
	out[cover] = _hold(s.players[cover].pos, cover_spot, ball_pos, attack, 0.0 if standing_off else depth, pitch)

	line.sort_custom(func(a: int, b: int) -> bool:
		var xa := s.players[a].pos.x
		var xb := s.players[b].pos.x
		return a < b if is_equal_approx(xa, xb) else xa < xb)
	var half := pitch.width * 0.5 - 2.0
	var spacing := minf(cfg.line_spacing, half * 2.0 / maxi(1, line.size() - 1))
	var reach := spacing * (line.size() - 1) * 0.5
	var middle := clampf(ball_pos.x * cfg.line_slide, -maxf(0.0, half - reach), maxf(0.0, half - reach))
	for n in line.size():
		var spot := Vector2(middle - reach + spacing * n, ball_pos.y) + attack * gap
		out[line[n]] = _hold(s.players[line[n]].pos, spot, ball_pos, attack, 0.0 if standing_off else gap, pitch)
	return out


## Come up to the wanted distance, but never back away from a carrier who is still in front:
## that would let them walk the line back to the posts. Once passed, chase back to the spot.
static func _hold(from: Vector2, spot: Vector2, ball_pos: Vector2, attack: Vector2, gap: float,
		pitch: PitchConfig) -> Vector2:
	var ahead := (from - ball_pos).dot(attack)
	if ahead > 0.0 and ahead < gap:
		spot.y = from.y
	# Never drop behind your own try line.
	var line_y := pitch.length * 0.5 - 0.5
	if spot.y * attack.y > line_y:
		spot.y = line_y * attack.y
	return spot


## Host only. An uncontrolled defender lunges at a carrier who runs straight at them. They aim at
## where the carrier is, not where they are going, so a late change of direction beats them.
static func try_tackle(sim: MatchSim, index: int) -> void:
	var s := sim.state
	var ball := s.ball
	var cfg := sim.config.ai
	if ball.mode != BallState.Mode.CARRIED or ball.carried_ticks < cfg.notice_ticks:
		return
	var p := s.players[index]
	if p.offside:
		return
	var carrier := s.players[ball.holder]
	var to_me := p.pos - carrier.pos
	var speed := carrier.vel.length()
	if to_me.length() > cfg.tackle_range or speed < 0.1:
		return
	var heading := carrier.vel / speed
	if carrier.vel.dot(to_me.normalized()) < cfg.min_closing_speed or absf(heading.cross(to_me)) > cfg.tackle_channel:
		return
	p.facing = (-to_me).angle()
	p.start_action(PlayerState.Action.LUNGE, sim.config.play.lunge_ticks)
