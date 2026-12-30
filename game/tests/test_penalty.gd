extends TestCase
## Red (team 0) attacks up (-y).

var sim: MatchSim


## Everyone parked out of the way. Red player 0 has the ball at pos, Blue runs player 7.
func _setup(pos: Vector2 = Vector2.ZERO) -> void:
	sim = MatchSim.new(sevens())
	for i in 14:
		sim.state.players[i].pos = Vector2(-24, 45 - i) if i < 7 else Vector2(24, -45 + i)
	sim.state.players[0].pos = pos
	sim.state.controlled[1] = 7
	sim.switch_lock[1] = 100000
	BallRules.give(sim, 0, false)


func _step(red: InputFrame = InputFrame.new(), blue: InputFrame = InputFrame.new(), ticks: int = 1) -> void:
	var frames: Array[InputFrame] = [red, blue]
	for i in ticks:
		sim.step(frames)


func _p(i: int) -> PlayerState:
	return sim.state.players[i]


func _call() -> Stoppage.Call:
	return sim.state.stoppage.call_id if sim.state.stoppage.active() else Stoppage.Call.NONE


func _run_until(condition: Callable, limit: int = 400) -> bool:
	for i in limit:
		if condition.call():
			return true
		_step()
	return condition.call()


## A ruck at halfway that Red has won, with Blue's player 7 standing at `where`. Both lines are set.
func _won_ruck(where: Vector2) -> void:
	sim = MatchSim.new(sevens())
	RefereeRules.blow(sim, Stoppage.Call.START, 0, Vector2.ZERO)
	_run_until(func() -> bool: return _call() == Stoppage.Call.NONE)
	_step(InputFrame.new(), InputFrame.new(), 60)
	RuckRules.begin(sim, 0, Vector2.ZERO)
	sim.state.controlled[1] = 7 if _p(7).is_free() else 8
	_step(InputFrame.new(), InputFrame.new(), 50)
	sim.state.ruck.balance = 1.0
	_step()
	check_eq(sim.state.ruck.winner, 0, "red wins the ruck")
	_p(sim.state.controlled[1]).pos = where
	_step(InputFrame.new(), InputFrame.new(), 2)


func test_ruck_line_is_behind_the_last_player() -> void:
	_won_ruck(Vector2(8, -6))
	var line := OffsideRules.ruck_line(sim, 1)
	for i: int in sim.state.members(1):
		if _p(i).action == PlayerState.Action.RUCK:
			check(_p(i).pos.y > line, "bound player %d is in front of the line" % i)
	var me := _p(sim.state.controlled[1])
	check(not me.offside, "behind it is onside")
	me.pos.y = line + 0.5
	_step()
	check(me.offside, "in front of it is offside")
	check_eq(_call(), Stoppage.Call.NONE, "but not a penalty by itself")


func test_offside_tackle_after_a_ruck_is_a_penalty() -> void:
	_won_ruck(Vector2(3.0, 3.0))
	_step(InputFrame.new(), InputFrame.new(), sim.config.ruck.release_ticks)
	_step(input(Vector2.RIGHT))
	check_eq(sim.state.phase, MatchPhase.Id.OPEN_PLAY, "red picks it up")
	var me := sim.state.controlled[1]
	check(_p(me).offside, "still offside once the ball is out")
	var to_ball := (sim.state.ball.pos - _p(me).pos).normalized()
	_step(InputFrame.new(), input(to_ball, InputFrame.ACTION))
	_step(InputFrame.new(), input(to_ball), 14)
	check_eq(_call(), Stoppage.Call.OFFSIDE_TACKLE, "call")
	check_eq(sim.state.stoppage.team, 0, "red penalty")
	check_eq(sim.state.stoppage.offender, me, "says who")


func test_ruck_offside_ends() -> void:
	for how: String in ["gets back", "carried 5 m", "passed"]:
		_won_ruck(Vector2(10, 2.0))
		_step(InputFrame.new(), InputFrame.new(), sim.config.ruck.release_ticks)
		var me := _p(sim.state.controlled[1])
		match how:
			"gets back":
				_step(input(Vector2.DOWN))
				check(me.offside, "%s: offside at first" % how)
				me.pos.y = -6.0
				_step()
			"carried 5 m":
				_step(input(Vector2.LEFT))
				check(me.offside, "%s: offside at first" % how)
				_step(input(Vector2.LEFT), InputFrame.new(), 70)
			"passed":
				_step(input(Vector2.ZERO, InputFrame.LEFT))
				_step()
				check(me.offside, "%s: offside at first" % how)
				_run_until(func() -> bool: return sim.state.ball.mode == BallState.Mode.CARRIED, 90)
				_step()
		check(not me.offside, "%s: onside again" % how)


func test_offside_player_cannot_shadow_the_base() -> void:
	_won_ruck(Vector2(0, 4.0))
	var called := false
	for n in 60:
		_p(sim.state.controlled[1]).pos = _p(sim.state.controlled[0]).pos + Vector2(1.1, 0)
		_step()
		called = called or _call() == Stoppage.Call.OFFSIDE_IN_THE_WAY
	check(called, "in the way")


func test_ai_players_do_not_give_away_offside() -> void:
	_won_ruck(Vector2(8, -6))
	var ai := 13 if sim.state.controlled[1] != 13 else 12
	_p(ai).start_action(PlayerState.Action.NONE, 0)
	_p(ai).pos = Vector2(1, 3.5)
	_step(InputFrame.new(), InputFrame.new(), sim.config.ruck.release_ticks)
	_step(input(Vector2.RIGHT), InputFrame.new(), 20)
	check_eq(_call(), Stoppage.Call.NONE, "no penalty")
	check_eq(sim.state.ball.last_team, 0, "and no tackle")


func test_teammates_ahead_of_a_kick() -> void:
	_setup(Vector2(0, 10))
	_p(1).pos = Vector2(5, 2)
	_p(2).pos = Vector2(-5, 14)
	KickRules.start(sim, 0, KickRules.lofted(sim.config.kick, Vector2(0, -25)), BallState.Kick.PUNT)
	check(_p(1).offside, "ahead of the kicker is offside")
	check(not _p(2).offside and not _p(0).offside, "behind is not")
	_p(2).pos = Vector2(-5, -2)
	_step()
	check(not _p(1).offside, "a teammate who was behind runs past and puts them onside")


func test_playing_a_kick_from_offside_is_a_penalty() -> void:
	_setup(Vector2(0, 10))
	_p(1).pos = Vector2(0, -12)
	KickRules.start(sim, 0, KickRules.lofted(sim.config.kick, Vector2(0, -22)), BallState.Kick.PUNT)
	sim.state.controlled[0] = 1
	check(_run_until(func() -> bool: return _call() != Stoppage.Call.NONE, 200), "whistle")
	check_eq(_call(), Stoppage.Call.OFFSIDE_BALL, "call")
	check_eq(sim.state.stoppage.team, 1, "blue penalty")


func test_ai_leaves_a_kick_alone_while_offside() -> void:
	_setup(Vector2(0, 10))
	_p(1).pos = Vector2(0, -12)
	KickRules.start(sim, 0, KickRules.lofted(sim.config.kick, Vector2(0, -22)), BallState.Kick.PUNT)
	_run_until(func() -> bool: return sim.state.ball.bounces > 0)
	check_eq(_call(), Stoppage.Call.NONE, "no penalty")
	check_eq(sim.state.ball.holder, BallState.NOBODY, "not caught by the offside player")


## Blue dives down at the Red carrier from `gap` metres, holding A. The carrier can turn part way.
func _big_hit(gap: float, turn_to: Vector2 = Vector2.ZERO, run: Vector2 = Vector2.UP) -> void:
	_setup(Vector2(0, 6))
	_step(input(run), InputFrame.new(), 30)
	_p(7).pos = _p(0).pos + Vector2(0, -gap)
	for n in 30:
		var stick := run if n < sim.config.penalty.big_hit_after + 2 or turn_to == Vector2.ZERO else turn_to
		_step(input(stick), input(Vector2.DOWN, InputFrame.ACTION))
		if sim.state.ball.mode != BallState.Mode.CARRIED or _call() != Stoppage.Call.NONE:
			return


func test_tap_is_a_safe_tackle_and_hold_is_a_big_hit() -> void:
	_setup()
	_p(7).pos = Vector2(0, -8)
	_step(InputFrame.new(), input(Vector2.DOWN, InputFrame.ACTION))
	check_eq(_p(7).action, PlayerState.Action.LUNGE, "dives at once either way")
	_step(InputFrame.new(), input(Vector2.DOWN), 9)
	check_eq(_p(7).action, PlayerState.Action.LUNGE, "let go: still a safe tackle")
	_setup()
	_p(7).pos = Vector2(0, -8)
	_step(InputFrame.new(), input(Vector2.DOWN, InputFrame.ACTION), 10)
	check_eq(_p(7).action, PlayerState.Action.BIG_HIT, "held: a big hit")


func test_big_hit_knocks_the_ball_loose() -> void:
	_big_hit(4.6)
	check_eq(_call(), Stoppage.Call.NONE, "legal")
	check_eq(sim.state.ball.mode, BallState.Mode.LOOSE, "ball is loose")
	check_eq(sim.state.phase, MatchPhase.Id.OPEN_PLAY, "no ruck")
	check_eq(_p(0).action, PlayerState.Action.DOWN, "carrier down")


func test_big_hit_on_a_carrier_who_steps_is_high() -> void:
	_big_hit(6.8, Vector2(1, -0.2))
	check_eq(_call(), Stoppage.Call.HIGH_TURNED, "call")
	check_eq(sim.state.stoppage.team, 0, "red penalty")
	check_eq(sim.state.stoppage.offender, 7, "says who")


func test_late_big_hit_is_high() -> void:
	# A carrier standing still, just within reach at the very end of the dive.
	for gap: float in [6.0, 6.2, 6.4]:
		_setup()
		_p(7).pos = Vector2(0, -gap)
		_step(InputFrame.new(), input(Vector2.DOWN, InputFrame.ACTION), 26)
		if _call() == Stoppage.Call.HIGH_LATE:
			check(true, "high")
			return
	check(false, "never called a late one")


func test_missing_a_big_hit_costs_more() -> void:
	_setup()
	_p(7).pos = Vector2(15, -20)
	_step(InputFrame.new(), input(Vector2.DOWN, InputFrame.ACTION), sim.config.penalty.big_hit_after + sim.config.penalty.big_hit_ticks + 1)
	check_eq(_p(7).action, PlayerState.Action.RECOVER, "missed")
	check(_p(7).action_ticks > sim.config.play.miss_recovery_ticks, "longer to recover")


func test_holding_on_when_nobody_helps() -> void:
	_setup()
	for i in range(1, 7):
		_p(i).pos = Vector2(-24 + i, 45)
	_p(8).pos = Vector2(2, -3)
	RuckRules.begin(sim, 0, Vector2.ZERO, 0)
	check(_run_until(func() -> bool: return _call() != Stoppage.Call.NONE, 150), "whistle")
	check_eq(_call(), Stoppage.Call.HOLDING_ON, "call")
	check_eq(sim.state.stoppage.offender, 0, "against the tackled player")
	check_eq(sim.state.stoppage.team, 1, "blue penalty")


func test_pushing_an_isolated_ball_is_still_holding_on() -> void:
	_setup()
	for i in range(1, 7):
		_p(i).pos = Vector2(-24 + i, 45)
	for i in range(8, 12):
		_p(i).pos = Vector2(i - 10, -2)
	RuckRules.begin(sim, 0, Vector2.ZERO, 0)
	for n in 90:
		var button := InputFrame.RIGHT if n % 10 == 0 else (InputFrame.ACTION if n == sim.config.ruck.first_beat else 0)
		_step(InputFrame.new(), input(Vector2.ZERO, button))
		if _call() != Stoppage.Call.NONE:
			break
	check_eq(_call(), Stoppage.Call.HOLDING_ON, "not a steal")


func test_set_kicks_start_with_everyone_onside() -> void:
	sim = MatchSim.new(sevens())
	sim.begin_match()
	_run_until(func() -> bool: return sim.state.phase == MatchPhase.Id.KICKOFF)
	_step(input(Vector2.UP, InputFrame.PUNT), InputFrame.new(), 25)
	_step(input(Vector2.UP))
	check_eq(sim.state.ball.mode, BallState.Mode.KICK, "kicked off")
	for i in 14:
		check(not _p(i).offside, "kickoff: player %d" % i)
	_to_penalty(Vector2(5, 10))
	_step(input(Vector2.UP, InputFrame.PUNT), InputFrame.new(), 25)
	_step(input(Vector2.UP))
	check_eq(sim.state.ball.mode, BallState.Mode.KICK, "penalty kicked")
	for i in 14:
		check(not _p(i).offside, "penalty: player %d" % i)


func _to_penalty(mark: Vector2) -> void:
	_setup(mark)
	RefereeRules.penalise(sim, Stoppage.Call.HIGH_LATE, 7, mark)
	check(_run_until(func() -> bool: return sim.state.phase == MatchPhase.Id.PENALTY), "penalty")


func test_defenders_go_back_ten() -> void:
	_to_penalty(Vector2(3, -10))
	_step(InputFrame.new(), input(Vector2.DOWN), 60)
	for i: int in sim.state.members(1):
		check(_p(i).pos.y <= -19.9, "player %d is 10 m back" % i)
	check(_p(sim.state.set_kick.kicker).pos.distance_to(Vector2(3, -10)) < 0.1, "ball on the mark")


func test_penalty_near_the_line_is_five_metres_out() -> void:
	_to_penalty(Vector2(0, -49))
	check_near(sim.state.set_kick.spot.y, -45.0, 0.1, "5 m out")
	for i: int in sim.state.members(1):
		check(_p(i).pos.y >= -50.1, "defenders wait on the try line")


func test_tap_and_go() -> void:
	_to_penalty(Vector2.ZERO)
	_step(input(Vector2.UP, InputFrame.ACTION))
	check_eq(sim.state.phase, MatchPhase.Id.OPEN_PLAY, "play on")
	_step(input(Vector2.UP), InputFrame.new(), 20)
	check_eq(sim.state.team_of(sim.state.ball.holder), 0, "red running with it")


func test_taps_for_you_when_time_runs_out() -> void:
	_to_penalty(Vector2.ZERO)
	_step(InputFrame.new(), InputFrame.new(), sim.config.penalty.choose_ticks + 1)
	check_eq(sim.state.phase, MatchPhase.Id.OPEN_PLAY, "play on")
	# Holding the kick button cannot stall it either.
	_to_penalty(Vector2.ZERO)
	_step(input(Vector2.UP, InputFrame.PUNT), InputFrame.new(), sim.config.penalty.choose_ticks + 1)
	check_eq(sim.state.ball.mode, BallState.Mode.KICK, "kicked")


func test_kick_to_touch_keeps_the_ball() -> void:
	_to_penalty(Vector2(5, 10))
	var aim := Vector2(0.75, -0.65)
	_step(input(aim, InputFrame.PUNT), InputFrame.new(), 45)
	_step(input(aim))
	check(_run_until(func() -> bool: return _call() != Stoppage.Call.NONE, 200), "whistle")
	check_eq(_call(), Stoppage.Call.INTO_TOUCH, "call")
	check_eq(sim.state.stoppage.team, 0, "red keep it")
	check(sim.state.stoppage.mark.y < -5.0, "further up the pitch")


func test_kick_at_goal() -> void:
	for power: int in [33, 10]:
		_to_penalty(Vector2(0, -25))
		_step(input(Vector2.ZERO, InputFrame.DROP))
		check_eq(sim.state.phase, MatchPhase.Id.CONVERSION, "same aim line and bar")
		while sim.state.set_kick.ticks < 24:
			_step()
		_step(input(Vector2.ZERO, InputFrame.ACTION))
		_step(InputFrame.new(), InputFrame.new(), power - 1)
		_step(input(Vector2.ZERO, InputFrame.ACTION))
		check(_run_until(func() -> bool: return _call() != Stoppage.Call.NONE, 300), "whistle")
		if power == 33:
			check_eq(_call(), Stoppage.Call.PENALTY_GOAL, "over")
			check_eq(sim.state.scores, PackedInt32Array([3, 0]), "three points")
			check_eq([sim.state.stoppage.next, sim.state.stoppage.team], [Stoppage.Next.KICKOFF, 0], "scorers kick off")
		else:
			check_eq(_call(), Stoppage.Call.MISSED_GOAL, "short")
			check_eq(sim.state.stoppage.team, 1, "blue restart")
			check_near(sim.state.stoppage.mark.y, -28.0, 0.1, "on their 22")


func test_too_far_to_kick_at_goal() -> void:
	_to_penalty(Vector2(0, 0))
	_step(input(Vector2.ZERO, InputFrame.DROP), InputFrame.new(), 3)
	check_eq(sim.state.phase, MatchPhase.Id.PENALTY, "not offered from halfway")


func test_every_penalty_says_why() -> void:
	for id: int in Stoppage.Call.values():
		if id != Stoppage.Call.NONE:
			check(MatchHud.CALLS.has(id), "%s has a title" % Stoppage.Call.find_key(id))
	for id: int in range(Stoppage.Call.OFFSIDE_TACKLE, Stoppage.Call.HOLDING_ON + 1):
		check(MatchHud.REASONS.has(id), "%s has a reason" % Stoppage.Call.find_key(id))
