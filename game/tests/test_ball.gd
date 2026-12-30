extends TestCase
## Red (team 0) attacks up, which is -y.

const NONE := Vector2.ZERO
var sim: MatchSim


## Red player `carrier` has the ball at pos. Everyone else is parked far away.
func _setup(pos: Vector2, carrier: int = 0) -> void:
	sim = MatchSim.new(sevens())
	for i in 14:
		sim.state.players[i].pos = Vector2(-20 + (i % 7) * 6, 45 if i < 7 else -45)
	sim.state.players[carrier].pos = pos
	BallRules.give(sim, carrier, false)


func _step(red: InputFrame, blue: InputFrame = InputFrame.new(), ticks: int = 1) -> void:
	var inputs: Array[InputFrame] = [red, blue]
	for i in ticks:
		sim.step(inputs)


func _ball() -> BallState:
	return sim.state.ball


func _call() -> Stoppage.Call:
	return sim.state.stoppage.call_id if sim.state.stoppage.active() else Stoppage.Call.NONE


func _run_until(condition: Callable, red: InputFrame, blue: InputFrame = InputFrame.new(), limit: int = 300) -> bool:
	for i in limit:
		if condition.call():
			return true
		_step(red, blue)
	return condition.call()


func test_tap_passes_to_the_nearest_on_that_side() -> void:
	_setup(Vector2(0, 0))
	sim.state.players[1].pos = Vector2(7, 3)
	sim.state.players[2].pos = Vector2(14, 5)
	sim.state.players[3].pos = Vector2(-7, 3)
	_step(input(NONE, InputFrame.RIGHT), input(NONE), 3)
	check_eq(_ball().mode, BallState.Mode.CARRIED, "still charging")
	_step(input(NONE))
	check_eq(_ball().receiver, 1, "receiver")
	check(_run_until(func() -> bool: return _ball().holder == 1, input(NONE)), "caught")
	check_eq(sim.state.controlled[0], 1, "control follows the ball")
	check_eq(_call(), Stoppage.Call.NONE, "legal pass")


func test_left_button_passes_left() -> void:
	_setup(Vector2(0, 0))
	sim.state.players[1].pos = Vector2(7, 3)
	sim.state.players[3].pos = Vector2(-7, 3)
	_step(input(NONE, InputFrame.LEFT))
	_step(input(NONE))
	check_eq(_ball().receiver, 3, "receiver")
	check_eq(sim.state.controlled[0], 0, "did not switch player")


func test_hold_throws_long_and_skips_one() -> void:
	_setup(Vector2(0, 0))
	sim.state.players[1].pos = Vector2(7, 3)
	sim.state.players[2].pos = Vector2(14, 5)
	_step(input(NONE, InputFrame.RIGHT), input(NONE), sim.config.play.long_pass_hold_ticks)
	check_eq(_ball().receiver, 2, "skips the nearest")
	check(_run_until(func() -> bool: return _ball().holder == 2, input(NONE)), "goes past the nearest and is caught")


func test_pass_down_the_line_at_full_speed() -> void:
	_setup(Vector2(-20, 0))
	for i in range(1, 7):
		sim.state.players[i].pos = Vector2(-20 + i * 7, 3 + i * 1.5)
	var up := input(Vector2.UP, InputFrame.SPRINT)
	_step(up, input(NONE), 60)
	var hands := [_ball().holder]
	for n in 4:
		_step(input(Vector2.UP, InputFrame.SPRINT | InputFrame.RIGHT), input(NONE), 3)
		_step(up)
		if not _run_until(func() -> bool: return _ball().mode == BallState.Mode.CARRIED and _ball().holder != hands[-1], up, input(NONE), 90):
			break
		hands.append(_ball().holder)
		_step(up, input(NONE), 12)
	check_eq(hands.size(), 5, "through five pairs of hands: %s" % [hands])
	for i in range(1, hands.size()):
		check(hands[i] > hands[i - 1], "always on to the next player along: %s" % [hands])
	check_eq(_call(), Stoppage.Call.NONE, "no whistle")


func test_pass_pressed_early_is_thrown_on_the_catch() -> void:
	_setup(Vector2(0, 0))
	sim.state.players[1].pos = Vector2(8, 3)
	sim.state.players[2].pos = Vector2(16, 5)
	_step(input(NONE, InputFrame.RIGHT))
	_step(input(NONE), input(NONE), 5)
	check_eq(_ball().mode, BallState.Mode.PASS, "in the air")
	_step(input(NONE, InputFrame.RIGHT), input(NONE), 2)
	_step(input(NONE))
	check(_run_until(func() -> bool: return _ball().holder == 2, input(NONE)), "goes straight on to the next player")


func test_forward_pass_turns_the_ball_over() -> void:
	_setup(Vector2(0, 0))
	sim.state.players[1].pos = Vector2(5, -8)
	_step(input(NONE, InputFrame.RIGHT))
	_step(input(NONE))
	check_eq(_call(), Stoppage.Call.FORWARD_PASS, "call")
	check_eq(sim.state.stoppage.team, 1, "blue ball")
	check(_run_until(func() -> bool: return sim.state.phase == MatchPhase.Id.SCRUM, input(NONE)), "scrum")
	check_eq(sim.state.set_piece.team, 1, "blue put it in")
	check(sim.state.set_piece.mark.length() < 0.5, "at the spot of the pass")


func test_forward_is_judged_against_the_runner() -> void:
	var up := Vector2.UP
	check(BallRules.is_forward(Vector2(15, -8), Vector2.ZERO, up, 1.5), "standing still, thrown ahead")
	check(not BallRules.is_forward(Vector2(15, -8), Vector2(0, -9), up, 1.5), "drifts forward from a sprint")
	check(not BallRules.is_forward(Vector2(17, 0), Vector2(0, 6), up, 1.5), "level pass while retreating")
	check(not BallRules.is_forward(Vector2(15, 5), Vector2.ZERO, up, 1.5), "backwards")


func test_opponent_can_intercept() -> void:
	_setup(Vector2(0, 0))
	sim.state.players[1].pos = Vector2(14, 1)
	sim.state.players[7].pos = Vector2(7, 0.5)
	_step(input(NONE, InputFrame.RIGHT))
	_step(input(NONE))
	check(_run_until(func() -> bool: return _ball().holder == 7, input(NONE), input(NONE), 60), "intercepted")
	check_eq(sim.state.controlled[1], 7, "blue now controls the interceptor")


func test_tackle_brings_both_down_and_frees_the_ball() -> void:
	_setup(Vector2(0, 0))
	sim.state.players[7].pos = Vector2(0, -3)
	sim.state.controlled[1] = 7
	_step(input(NONE), input(Vector2.DOWN, InputFrame.ACTION))
	check(_run_until(func() -> bool: return _ball().mode == BallState.Mode.LOOSE, input(NONE), input(Vector2.DOWN), 20), "tackled")
	check_eq(sim.state.players[0].action, PlayerState.Action.DOWN, "carrier down")
	check_eq(sim.state.players[7].action, PlayerState.Action.DOWN, "tackler down")
	check(_ball().pos.y > sim.state.players[0].pos.y + 0.5, "ball on the carrier's own side")
	check_eq(_call(), Stoppage.Call.NONE, "play goes on")
	check(sim.state.controlled[0] != 0 and sim.state.controlled[1] != 7, "both people get a standing player")
	_step(input(NONE), input(NONE), sim.config.play.down_ticks + 1)
	check(sim.state.players[0].is_free() and sim.state.players[7].is_free(), "both get up")


func test_missed_tackle_costs_time() -> void:
	_setup(Vector2(0, 0))
	sim.state.controlled[1] = 7
	_step(input(NONE), input(Vector2.DOWN, InputFrame.ACTION))
	_step(input(NONE), input(Vector2.DOWN), sim.config.play.lunge_ticks)
	check_eq(sim.state.players[7].action, PlayerState.Action.RECOVER, "recovering")


func test_hit_while_catching_is_a_knock_on() -> void:
	_setup(Vector2(0, 0))
	BallRules.give(sim, 0, true)
	sim.state.players[7].pos = Vector2(0, -2.5)
	sim.state.controlled[1] = 7
	_step(input(NONE), input(Vector2.DOWN, InputFrame.ACTION), 14)
	check_eq(_call(), Stoppage.Call.KNOCK_ON, "call")
	check_eq(sim.state.stoppage.team, 1, "blue ball")


func test_laggy_tackle_uses_what_they_saw() -> void:
	for lag: int in [0, 10]:
		_setup(Vector2(-8, 0))
		sim.state.controlled[1] = 7
		sim.state.players[7].pos = Vector2(0, -2.2)
		var run := input(Vector2.RIGHT, InputFrame.SPRINT)
		_run_until(func() -> bool: return sim.state.players[0].pos.x > 0.4, run)
		var blue := input(Vector2.DOWN, InputFrame.ACTION)
		blue.view_lag = lag
		_step(run, blue, 14)
		check_eq(_ball().mode == BallState.Mode.LOOSE, lag > 0, "tackled with %d ticks of lag" % lag)


func test_absurd_lag_claims_do_not_help() -> void:
	_setup(Vector2(0, 0))
	sim.state.controlled[1] = 7
	sim.state.players[7].pos = Vector2(0, -20)
	var blue := input(Vector2.DOWN, InputFrame.ACTION)
	blue.view_lag = 100000
	_step(input(Vector2.RIGHT), blue, 14)
	check_eq(_ball().mode, BallState.Mode.CARRIED, "no tackle from far away")


func test_loose_ball_is_picked_up() -> void:
	_setup(Vector2(0, 0))
	BallRules.drop(sim, Vector2(10, 10), NONE)
	sim.state.players[8].pos = Vector2(10, 7)
	sim.state.controlled[1] = 8
	check(_run_until(func() -> bool: return _ball().holder == 8, input(NONE), input(Vector2.DOWN), 60), "blue picks it up")


func test_try_needs_the_button_and_scores_five() -> void:
	_setup(Vector2(0, -48))
	_step(input(Vector2.UP), input(NONE), 40)
	check_eq(_call(), Stoppage.Call.NONE, "crossing the line alone is not a try")
	check(sim.config.pitch.in_goal_for(sim.state.players[0].pos, Vector2.UP), "in goal")
	_step(input(NONE, InputFrame.ACTION), input(NONE), 12)
	check_eq(_call(), Stoppage.Call.TRY, "try")
	check_eq(sim.state.scores, PackedInt32Array([5, 0]), "score")
	check(_run_until(func() -> bool: return sim.state.phase == MatchPhase.Id.CONVERSION, input(NONE)), "conversion next")
	check_eq(_ball().holder, 0, "whoever scored takes it")
	check_eq(sim.state.scores, PackedInt32Array([5, 0]), "scored once")


func test_no_try_in_your_own_in_goal_or_short_of_the_line() -> void:
	for pos: Vector2 in [Vector2(0, 52), Vector2(0, -49)]:
		_setup(pos)
		_step(input(NONE, InputFrame.ACTION), input(NONE), 15)
		check_eq(sim.state.scores, PackedInt32Array([0, 0]), "no score at %s" % pos)


func test_running_out_gives_the_ball_away() -> void:
	_setup(Vector2(24, 0))
	check(_run_until(func() -> bool: return _call() == Stoppage.Call.INTO_TOUCH, input(Vector2.RIGHT), input(NONE), 60), "into touch")
	check_eq(sim.state.stoppage.team, 1, "blue ball")
	check_near(sim.state.stoppage.mark.x, 25.0, 0.01, "lineout on the line")
	_setup(Vector2(0, -58))
	check(_run_until(func() -> bool: return _call() == Stoppage.Call.DEAD_BALL, input(Vector2.UP), input(NONE), 60), "dead ball")


func test_restarts_are_onside_and_on_the_pitch() -> void:
	for where: Vector2 in [Vector2(0, 0), Vector2(-30, -60), Vector2(30, 60), Vector2(24, -10)]:
		for team in 2:
			_setup(Vector2(0, 0))
			RefereeRules.blow(sim, Stoppage.Call.KNOCK_ON, team, where)
			_run_until(func() -> bool: return _call() == Stoppage.Call.NONE, input(NONE))
			var attack := MatchSim.attack_dir(team)
			var ball_pos := _ball().pos
			for i in 14:
				var ahead := (sim.state.players[i].pos - ball_pos).dot(attack)
				var ok := i == _ball().holder or (ahead < 0.0 if sim.state.team_of(i) == team else ahead > 5.0)
				if not ok or absf(sim.state.players[i].pos.x) > 25.0:
					check(false, "player %d badly placed for a restart at %s" % [i, where])
			check_eq(sim.state.team_of(_ball().holder), team, "right team has it")


func test_line_stays_behind_the_carrier() -> void:
	_setup(Vector2(0, 30))
	_step(input(NONE), input(NONE), 180)
	_step(input(Vector2.UP), input(NONE), 120)
	for i in range(1, 7):
		check(sim.state.players[i].pos.y > sim.state.players[0].pos.y + 1.0, "player %d is behind the ball" % i)
	for a in range(1, 7):
		for b in range(a + 1, 7):
			check(sim.state.players[a].pos.distance_to(sim.state.players[b].pos) > 3.0, "%d and %d are spread out" % [a, b])


## Random play for five minutes: nothing should get stuck, vanish or break.
func test_random_play_stays_sane() -> void:
	sim = MatchSim.new(sevens())
	sim.begin_match()
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var calls := {}
	var sticks: Array[Vector2] = [Vector2.UP, Vector2.DOWN]
	var changes := 0
	var last_holder := -2
	var in_phase := 0
	var last_phase := -1
	var longest_other := 0
	for n in 18000:
		var frames: Array[InputFrame] = []
		for team in 2:
			if n % 20 == 0:
				var s := sim.state
				var me := s.players[s.controlled[team]].pos
				var aim := MatchSim.attack_dir(team) if _ball().last_team == team and _ball().mode != BallState.Mode.LOOSE \
						else (_ball().pos - me).normalized()
				sticks[team] = aim.rotated(rng.randf_range(-0.6, 0.6))
			var held := InputFrame.SPRINT if rng.randf() < 0.5 else 0
			if n % 9 == 0 and rng.randf() < 0.3:
				held |= [InputFrame.LEFT, InputFrame.RIGHT, InputFrame.ACTION][rng.randi() % 3]
			frames.append(input(sticks[team], held))
		sim.step(frames)
		calls[_call()] = true
		# Everything except open play has to come to an end by itself.
		in_phase = in_phase + 1 if sim.state.phase == last_phase else 0
		last_phase = sim.state.phase
		if last_phase != MatchPhase.Id.OPEN_PLAY:
			longest_other = maxi(longest_other, in_phase)
		if _ball().holder != last_holder:
			changes += 1
			last_holder = _ball().holder
		for p in sim.state.players:
			if not p.pos.is_finite() or p.stamina < 0.0 or p.stamina > 1.0:
				check(false, "broken player at tick %d" % n)
				return
	print("      calls seen: %s, ball changed hands %d times, score %s" % [
		calls.keys().map(func(c: int) -> String: return Stoppage.Call.find_key(c)), changes, sim.state.scores])
	check(changes > 50, "play kept moving")
	check(longest_other < 600, "nothing gets stuck: longest was %d ticks" % longest_other)
	check(calls.size() >= 4, "several different calls")
