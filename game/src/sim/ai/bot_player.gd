class_name BotPlayer
extends RefCounted
## Stands in for a person: looks at the match and returns the buttons it would press.
## It goes through the same input as everyone else, so it cannot break the rules.
## It only reads the sim. Teammate behaviour is separate and shared by both teams.

const TAP_TICKS: int = 3

var _team: int
var _cfg: BotConfig
var _rng := RandomNumberGenerator.new()
var _held_button: int = 0
var _held_ticks: int = 0
var _held_stick: Vector2
var _tackle_wait: int = 0
var _pass_wait: int = 0
var _switch_wait: int = 0
var _sprinting: bool = true
var _notice_ticks: int = 0
var _last_carrier: int = -1
var _ruck_ticks: int = 0
var _press_at: int = 0
var _next_beat: int = 0
var _commit_at: int = 0
var _wants_extra: bool = false
var _base_wait: int = 0


func _init(team: int, config: BotConfig, random_seed: int = 0) -> void:
	_team = team
	_cfg = config
	if random_seed != 0:
		_rng.seed = random_seed


func think(sim: MatchSim) -> InputFrame:
	var s := sim.state
	if s.stoppage.active():
		_held_ticks = 0
		return InputFrame.new()
	_tackle_wait = maxi(0, _tackle_wait - 1)
	_pass_wait = maxi(0, _pass_wait - 1)
	_switch_wait = maxi(0, _switch_wait - 1)

	if s.phase == MatchPhase.Id.RUCK:
		return _ruck(sim)
	var stick: Vector2
	if s.ball.holder == s.controlled[_team]:
		stick = _attack(sim)
	elif s.ball.mode == BallState.Mode.PASS and s.ball.last_team == _team:
		stick = MatchSim.attack_dir(_team)
	else:
		stick = _defend(sim)

	var buttons := InputFrame.SPRINT if _wants_sprint(s.players[s.controlled[_team]]) else 0
	if _held_ticks > 0:
		_held_ticks -= 1
		buttons |= _held_button
		stick = _held_stick
	return InputFrame.create(stick, buttons)


func _tap(button: int, stick: Vector2) -> void:
	_held_button = button
	_held_ticks = TAP_TICKS
	_held_stick = stick


func _ruck(sim: MatchSim) -> InputFrame:
	var s := sim.state
	var ruck := s.ruck
	var cfg := sim.config.ruck
	if ruck.ticks < _ruck_ticks or ruck.ticks <= 1:
		_held_ticks = 0
		_next_beat = 0
		_plan_press(cfg)
		_commit_at = _rng.randi_range(20, 50)
		_wants_extra = _rng.randf() < (_cfg.quick_ball_chance if ruck.team == _team else _cfg.steal_chance)
		_base_wait = cfg.release_ticks + _rng.randi_range(_cfg.base_wait_min, _cfg.base_wait_max)
	_ruck_ticks = ruck.ticks

	var stick := Vector2.ZERO
	if ruck.contested():
		if ruck.ticks >= _press_at:
			if _rng.randf() < _cfg.beat_chance and _held_ticks == 0:
				_tap(InputFrame.ACTION, Vector2.ZERO)
			_next_beat += 1
			_plan_press(cfg)
		elif ruck.ticks >= _commit_at and _held_ticks == 0:
			_commit_at = ruck.ticks + _rng.randi_range(25, 50)
			var behind := RuckRules.committed(s, _team) < RuckRules.committed(s, 1 - _team)
			if _wants_extra or (behind and _rng.randf() < _cfg.match_numbers_chance):
				_wants_extra = false
				_tap(InputFrame.RIGHT, Vector2.ZERO)
	elif ruck.winner == _team and ruck.ticks - ruck.won_at >= _base_wait and _held_ticks == 0:
		var dir := MatchSim.attack_dir(_team)
		var side := _pass_side(sim, s.players[s.controlled[_team]].pos, dir)
		if side != 0:
			_tap(InputFrame.LEFT if side < 0 else InputFrame.RIGHT, Vector2.ZERO)
		else:
			stick = dir
	# Without the ball, wait in the defensive line.
	if _team != (ruck.team if ruck.contested() else ruck.winner):
		var mine := s.controlled[_team]
		var spots := DefenceLine.spots(sim, _team, s.ball.pos, Vector2.ZERO, MatchSim.attack_dir(1 - _team))
		if spots.has(mine):
			stick = ((spots[mine] - s.players[mine].pos) * 0.5).limit_length(1.0)
	var buttons := 0
	if _held_ticks > 0:
		_held_ticks -= 1
		buttons = _held_button
	return InputFrame.create(stick, buttons)


func _plan_press(cfg: RuckConfig) -> void:
	_press_at = cfg.first_beat + _next_beat * cfg.beat_interval \
			+ _rng.randi_range(-_cfg.beat_error_ticks, _cfg.beat_error_ticks)


## Sprints in bursts instead of draining itself completely.
func _wants_sprint(p: PlayerState) -> bool:
	if p.stamina < 0.1:
		_sprinting = false
	elif p.stamina > 0.4:
		_sprinting = true
	return _sprinting


## Where it believes an opponent is.
func _seen(sim: MatchSim, index: int) -> Vector2:
	return sim.position_ago(index, _cfg.reaction_ticks)


func _attack(sim: MatchSim) -> Vector2:
	var s := sim.state
	var pitch := sim.config.pitch
	var dir := MatchSim.attack_dir(_team)
	var me := s.players[s.controlled[_team]]
	if pitch.in_goal_for(me.pos + me.vel * MatchSim.DT, dir):
		if _held_ticks == 0 and pitch.in_goal_for(me.pos, dir):
			_tap(InputFrame.ACTION, dir)
		return dir

	# Lean away from defenders in front, more the closer they are.
	var steer := 0.0
	var threat := INF
	for i: int in s.members(1 - _team):
		if s.players[i].action == PlayerState.Action.DOWN:
			continue
		var to := _seen(sim, i) - me.pos
		var ahead := to.dot(dir)
		if ahead < -1.0 or ahead > 12.0 or absf(to.x) > 6.0:
			continue
		threat = minf(threat, to.length())
		steer += (-1.0 if to.x >= 0.0 else 1.0) * (1.0 - absf(to.x) / 6.0) * (1.0 - maxf(ahead, 0.0) / 12.0)
	# Do not run into touch.
	var edge := pitch.width * 0.5
	if absf(me.pos.x) > edge - 6.0:
		steer -= signf(me.pos.x) * (absf(me.pos.x) - (edge - 6.0)) / 3.0

	if threat < _cfg.pressure_distance and _pass_wait == 0 and _held_ticks == 0:
		var side := _pass_side(sim, me.pos, dir)
		if side != 0:
			_pass_wait = _cfg.pass_cooldown_ticks
			_tap(InputFrame.LEFT if side < 0 else InputFrame.RIGHT, dir)
	return (dir + Vector2(clampf(steer, -1.2, 1.2), 0.0)).normalized()


## The side with the more open nearest teammate, or 0 if nobody is well placed.
func _pass_side(sim: MatchSim, from: Vector2, dir: Vector2) -> int:
	var s := sim.state
	var best := 0
	var best_space := _cfg.receiver_space
	for side: int in [-1, 1]:
		# The nearest free teammate on that side is who a short pass goes to.
		var receiver := -1
		for i: int in s.members(_team):
			var to := s.players[i].pos - from
			if i == s.controlled[_team] or not s.players[i].is_free() or to.x * side <= sim.config.play.min_pass_width:
				continue
			if receiver == -1 or to.length() < s.players[receiver].pos.distance_to(from):
				receiver = i
		if receiver == -1 or (s.players[receiver].pos - from).dot(dir) > -0.5:
			continue
		var space := INF
		for i: int in s.members(1 - _team):
			space = minf(space, _seen(sim, i).distance_to(s.players[receiver].pos))
		if space > best_space:
			best_space = space
			best = side
	return best


func _defend(sim: MatchSim) -> Vector2:
	var s := sim.state
	var ball := s.ball
	var carried := ball.mode == BallState.Mode.CARRIED
	var ball_pos := _seen(sim, ball.holder) if carried else ball.pos
	var mine := s.controlled[_team]
	var me := s.players[mine]

	# Switch to a better placed player: clearly closer, and not left behind by the carrier.
	if _switch_wait == 0 and _held_ticks == 0:
		var next := s.nearest(_team, ball.pos, mine)
		if next != -1:
			var chasing := (s.players[next].pos - ball_pos).dot(MatchSim.attack_dir(1 - _team)) < -1.0
			var gain := me.pos.distance_to(ball_pos) - s.players[next].pos.distance_to(ball_pos)
			if me.action == PlayerState.Action.DOWN or (gain > 3.0 and not (carried and chasing)):
				_switch_wait = _cfg.switch_cooldown_ticks
				# With no direction held, the switch button picks the player nearest the ball.
				_tap(InputFrame.LEFT, Vector2.ZERO)
				return Vector2.ZERO

	if ball.holder != _last_carrier:
		_last_carrier = ball.holder
		_notice_ticks = _rng.randi_range(_cfg.notice_ticks_min, _cfg.notice_ticks_max)

	# Run to where the ball is going, not where it is.
	var time := clampf(me.pos.distance_to(ball_pos) / sim.config.movement.sprint_speed, 0.0, 1.2)
	var to := ball_pos + ball.vel * time - me.pos
	if carried and ball.carried_ticks >= _notice_ticks and _tackle_wait == 0 and _held_ticks == 0 and me.is_free():
		var reach := ball_pos + ball.vel * 0.15 - me.pos
		if reach.length() < _cfg.tackle_range:
			_tackle_wait = _cfg.tackle_cooldown_ticks
			var error := deg_to_rad(_rng.randf_range(-_cfg.tackle_error_degrees, _cfg.tackle_error_degrees))
			_tap(InputFrame.ACTION, reach.normalized().rotated(error))
	return to.normalized() if to.length() > 0.2 else Vector2.ZERO
