extends TestCase
## Red (team 0) attacks up (-y).

var sim: MatchSim


## Red player 0 has the ball at pos. Everyone else is parked out of the way.
func _setup(pos: Vector2) -> void:
	sim = MatchSim.new(sevens())
	for i in 14:
		sim.state.players[i].pos = Vector2(-24, 40 - i) if i < 7 else Vector2(24, -40 + i)
	sim.state.players[0].pos = pos
	BallRules.give(sim, 0, false)


func _step(red: InputFrame = InputFrame.new(), blue: InputFrame = InputFrame.new(), ticks: int = 1) -> void:
	var frames: Array[InputFrame] = [red, blue]
	for i in ticks:
		sim.step(frames)


func _ball() -> BallState:
	return sim.state.ball


func _call() -> Stoppage.Call:
	return sim.state.stoppage.call_id if sim.state.stoppage.active() else Stoppage.Call.NONE


## Holds a kick button, then lets go.
func _kick(button: int, ticks: int, stick: Vector2 = Vector2.ZERO) -> void:
	_step(input(stick, button), InputFrame.new(), ticks)
	_step(input(stick))


func _run_until(condition: Callable, limit: int = 600) -> bool:
	for i in limit:
		if condition.call():
			return true
		_step()
	return condition.call()


## Puts a kick straight into the air without anyone holding a button.
func _launch(from: Vector2, to: Vector2, kind := BallState.Kick.PUNT) -> void:
	_setup(from)
	KickRules.start(sim, 0, KickRules.lofted(sim.config.kick, to - from), kind)


func test_holding_longer_kicks_further() -> void:
	var lengths: Array[float] = []
	for ticks: int in [2, 20, 45, 90]:
		_setup(Vector2(0, 20))
		_kick(InputFrame.PUNT, ticks)
		check_eq(_ball().mode, BallState.Mode.KICK, "in the air")
		var from := _ball().kicked_from
		check(_run_until(func() -> bool: return _ball().bounces > 0), "lands")
		lengths.append(from.distance_to(_ball().pos))
	check(lengths[0] < lengths[1] and lengths[1] < lengths[2], "further each time: %s" % [lengths])
	check_near(lengths[2], sim.config.kick.punt_max, 0.6, "full power")
	check_near(lengths[3], lengths[2], 0.1, "no further after that")


func test_the_marker_shows_where_it_lands() -> void:
	for stick: Vector2 in [Vector2.UP, Vector2(0.7, -0.7)]:
		_setup(Vector2(-15, 20))
		_step(input(stick, InputFrame.PUNT), InputFrame.new(), 25)
		var marker := KickRules.preview(sim, 0, input(stick))
		_step(input(stick))
		check(_run_until(func() -> bool: return _ball().bounces > 0), "lands")
		check(marker.distance_to(_ball().pos) < 0.6, "%.2f m from the marker" % marker.distance_to(_ball().pos))


func test_grubber_marker_is_close() -> void:
	_setup(Vector2(0, 20))
	_step(input(Vector2.UP, InputFrame.GRUBBER), InputFrame.new(), 20)
	var marker := KickRules.preview(sim, 0, input(Vector2.UP))
	_step(input(Vector2.UP))
	var highest := 0.0
	for n in 300:
		if _ball().vel.length() < 0.1:
			break
		highest = maxf(highest, _ball().z)
		_step()
	check(highest < 0.6, "stays low, highest %.2f m" % highest)
	check(marker.distance_to(_ball().pos) < 5.0, "stops %.1f m from the marker" % marker.distance_to(_ball().pos))


func test_punt_clears_a_defender_but_a_grubber_does_not() -> void:
	for button: int in [InputFrame.PUNT, InputFrame.GRUBBER]:
		_setup(Vector2(0, 20))
		sim.state.players[7].pos = Vector2(0, 16.0)
		sim.state.controlled[1] = 7
		_kick(button, 12)
		var caught := false
		for n in 40:
			_step()
			caught = caught or _ball().holder == 7
		check_eq(caught, button == InputFrame.GRUBBER, "stopped by the defender")


func test_a_pass_cancels_a_kick() -> void:
	_setup(Vector2.ZERO)
	sim.state.players[1].pos = Vector2(8, 4)
	_step(input(Vector2.ZERO, InputFrame.PUNT), InputFrame.new(), 10)
	_step(input(Vector2.ZERO, InputFrame.PUNT | InputFrame.RIGHT))
	_step()
	check_eq(_ball().mode, BallState.Mode.PASS, "passed instead")


func test_holding_a_kick_slows_you_down() -> void:
	_setup(Vector2(0, 20))
	_step(input(Vector2.UP, InputFrame.SPRINT | InputFrame.PUNT), InputFrame.new(), 40)
	check(sim.state.players[0].vel.length() < 4.0, "%.1f m/s" % sim.state.players[0].vel.length())


func test_bounces_vary_but_both_machines_agree() -> void:
	var angles: Array[float] = []
	for tick_offset in 40:
		var ends: Array[Vector2] = []
		for run in 2:
			_setup(Vector2.ZERO)
			sim.state.tick = 100 + tick_offset
			KickRules.start(sim, 0, KickRules.lofted(sim.config.kick, Vector2(0, -20)), BallState.Kick.PUNT)
			while _ball().bounces == 0:
				KickRules.fly(_ball(), sim.config.kick)
			if run == 0:
				angles.append(rad_to_deg(Vector2.UP.angle_to(_ball().vel)))
			while _ball().mode == BallState.Mode.KICK:
				KickRules.fly(_ball(), sim.config.kick)
			ends.append(_ball().pos)
		if ends[0] != ends[1]:
			check(false, "same kick, different bounce")
	check(angles.min() < -10.0 and angles.max() > 10.0, "bounces go both ways: %.0f to %.0f" % [angles.min(), angles.max()])
	check(angles.min() >= -20.1 and angles.max() <= 20.1, "but never more than 20 degrees")


func test_straight_out_gains_nothing_unless_from_your_22() -> void:
	for own_y: float in [10.0, 40.0]:
		_launch(Vector2(15, own_y), Vector2(35, own_y - 20.0))
		check(_run_until(func() -> bool: return _call() != Stoppage.Call.NONE), "whistle")
		check_eq(sim.state.stoppage.team, 1, "blue ball")
		if own_y == 10.0:
			check_eq(_call(), Stoppage.Call.OUT_ON_THE_FULL, "call")
			check_near(sim.state.stoppage.mark.y, own_y, 0.1, "back where it was kicked")
		else:
			check_eq(_call(), Stoppage.Call.INTO_TOUCH, "call from inside the 22")
			check(sim.state.stoppage.mark.y < own_y - 8.0, "where it went out")


func test_bouncing_out_keeps_the_ground() -> void:
	_launch(Vector2(12, 10), Vector2(22, -15))
	for i in range(7, 14):
		sim.state.players[i].pos = Vector2(-24, 45)  # Nobody to field it.
	check(_run_until(func() -> bool: return _call() != Stoppage.Call.NONE), "whistle")
	check_eq(_call(), Stoppage.Call.INTO_TOUCH, "call")
	check(sim.state.stoppage.mark.y < -10.0, "where it went out")


func test_drop_goal() -> void:
	# From 25 m, straight in front. Half a sway is dead centre again.
	_setup(Vector2(0, -25))
	@warning_ignore("integer_division")
	_kick(InputFrame.DROP, sim.config.kick.drop_sway_ticks / 2)
	check(_run_until(func() -> bool: return _call() != Stoppage.Call.NONE), "whistle")
	check_eq(_call(), Stoppage.Call.DROP_GOAL, "call")
	check_eq(sim.state.scores, PackedInt32Array([3, 0]), "three points")
	check_eq(sim.state.stoppage.next, Stoppage.Next.KICKOFF, "then a kickoff")
	check_eq(sim.state.stoppage.team, 0, "by the team that scored")


func test_near_misses_do_not_score() -> void:
	var line := sevens().pitch.length * 0.5
	for to: Vector2 in [Vector2(6, -line - 8), Vector2(0, -line - 1.0)]:
		_launch(Vector2(0, -25), to, BallState.Kick.DROP)
		_step(InputFrame.new(), InputFrame.new(), 150)
		check_eq(sim.state.scores, PackedInt32Array([0, 0]), "kick to %s" % to)
	_launch(Vector2(0, -25), Vector2(0, -line - 10))
	_step(InputFrame.new(), InputFrame.new(), 150)
	check_eq(sim.state.scores, PackedInt32Array([0, 0]), "a punt over the bar is not a goal")


func test_chasing_a_kick_over_the_line_scores() -> void:
	_setup(Vector2(0, -50.5))
	BallRules.drop(sim, Vector2(0, -52), Vector2.ZERO)
	_ball().last_team = 0
	_step(input(Vector2.ZERO, InputFrame.ACTION))
	check(_run_until(func() -> bool: return _call() != Stoppage.Call.NONE, 30), "whistle")
	check_eq(_call(), Stoppage.Call.TRY, "try")


func test_who_restarts_after_a_dead_ball() -> void:
	# Blue grounds it in Blue's in-goal. It matters who put it there.
	for by in 2:
		_setup(Vector2.ZERO)
		sim.state.players[7].pos = Vector2(0, -51)
		sim.state.controlled[1] = 7
		BallRules.drop(sim, Vector2(0, -52), Vector2.ZERO)
		_ball().last_team = by
		_step()
		_step(InputFrame.new(), input(Vector2.ZERO, InputFrame.ACTION))
		check(_run_until(func() -> bool: return _call() != Stoppage.Call.NONE, 30), "whistle")
		check_eq(_call(), Stoppage.Call.DEAD_BALL, "call")
		check_eq(sim.state.stoppage.team, 1 - by, "restart when team %d put it there" % by)
		check_eq(sim.state.scores, PackedInt32Array([0, 0]), "no score")
		check_near(sim.state.stoppage.mark.y, -45.0, 0.1, "5 m out")


func _to_kickoff() -> void:
	sim = MatchSim.new(sevens())
	sim.begin_match()
	check(_run_until(func() -> bool: return sim.state.phase == MatchPhase.Id.KICKOFF), "kickoff")


func test_kickoff() -> void:
	_to_kickoff()
	check_eq(_ball().holder, sim.state.controlled[0], "you run the kicker")
	_step(input(Vector2.LEFT), input(Vector2.DOWN), 200)
	check(sim.state.players[_ball().holder].pos.length() < 0.1, "the kicker waits on the spot")
	for i: int in sim.state.members(1):
		check(sim.state.players[i].pos.y <= -9.9, "receivers stay 10 m back")
	_kick(InputFrame.PUNT, 30)
	check_eq(sim.state.phase, MatchPhase.Id.OPEN_PLAY, "play on")
	check(_run_until(func() -> bool: return _ball().mode == BallState.Mode.CARRIED), "fielded")
	check_eq(_call(), Stoppage.Call.NONE, "legal")


func test_bad_kickoffs() -> void:
	for case: String in ["short", "out"]:
		_to_kickoff()
		if case == "short":
			_kick(InputFrame.PUNT, 1)
		else:
			_kick(InputFrame.PUNT, 45, Vector2(1, -0.3))
		check(_run_until(func() -> bool: return _call() != Stoppage.Call.NONE), "%s: whistle" % case)
		check_eq(_call(), Stoppage.Call.BAD_KICKOFF, case)
		check_eq(sim.state.stoppage.team, 1, "%s: blue ball" % case)
		check(sim.state.stoppage.mark.length() < 0.1, "%s: at halfway" % case)


func test_kickoff_is_taken_for_you() -> void:
	_to_kickoff()
	_step(InputFrame.new(), InputFrame.new(), sim.config.kick.kickoff_limit_ticks + 1)
	check_eq(sim.state.phase, MatchPhase.Id.OPEN_PLAY, "play on")


func _to_conversion(scored_at: Vector2) -> void:
	_setup(scored_at)
	_step(input(Vector2.ZERO, InputFrame.ACTION))
	check(_run_until(func() -> bool: return sim.state.phase == MatchPhase.Id.CONVERSION), "conversion")


## Presses on these ticks of each stage. Returns the call.
func _convert(aim_tick: int, power_tick: int) -> Stoppage.Call:
	while sim.state.set_kick.ticks < aim_tick - 1:
		_step()
	_step(input(Vector2.ZERO, InputFrame.ACTION))
	_step(InputFrame.new(), InputFrame.new(), power_tick - 1)
	_step(input(Vector2.ZERO, InputFrame.ACTION))
	_run_until(func() -> bool: return _call() != Stoppage.Call.NONE)
	return _call()


func test_conversion_is_in_line_with_the_try() -> void:
	var centre := ConversionRules.spot_for(MatchSim.new(sevens()), 0, Vector2(0, -52))
	_to_conversion(Vector2(18, -52))
	var spot := sim.state.set_kick.spot
	check_near(spot.x, 18.0, 0.7, "in line")
	check(spot.y > centre.y + 3.0, "further back out wide")
	check_eq(sim.state.scores, PackedInt32Array([5, 0]), "try counted")


func test_conversion_good_then_kickoff_by_the_scorers() -> void:
	_to_conversion(Vector2(0, -52))
	check_eq(_convert(25, 33), Stoppage.Call.CONVERTED, "straight and in the green")
	check_eq(sim.state.scores, PackedInt32Array([7, 0]), "two points")
	check(_run_until(func() -> bool: return sim.state.phase == MatchPhase.Id.KICKOFF), "kickoff")
	check_eq(sim.state.set_kick.team, 0, "scorers kick off, as in sevens")


func test_conversion_misses() -> void:
	for ticks: Array in [[3, 33], [25, 12], [29, 45]]:
		_to_conversion(Vector2(0, -52))
		check_eq(_convert(ticks[0], ticks[1]), Stoppage.Call.MISSED, "pressed at %s" % [ticks])
		check_eq(sim.state.scores, PackedInt32Array([5, 0]), "no points")


func test_wide_conversions_are_harder() -> void:
	var good := [0, 0]
	for n in 2:
		for tick in range(8, 44):
			_to_conversion(Vector2(n * 20.0, -52))
			if _convert(tick, 33) == Stoppage.Call.CONVERTED:
				good[n] += 1
	print("      ticks where stopping the line scores: %d in front, %d from out wide" % [good[0], good[1]])
	check(good[1] >= 5, "still possible")
	check(good[1] < good[0] * 0.75, "but clearly harder")


func test_someone_goes_for_every_kick() -> void:
	for n in 6:
		sim = MatchSim.new(sevens())
		RefereeRules.blow(sim, Stoppage.Call.START, 0, Vector2(0, 15))
		_run_until(func() -> bool: return _call() == Stoppage.Call.NONE)
		_step(InputFrame.new(), InputFrame.new(), 60)
		_kick(InputFrame.PUNT, 10 + n * 6, Vector2(-0.5 + n * 0.2, -1))
		var ticks := 0
		while _ball().mode != BallState.Mode.CARRIED and _call() == Stoppage.Call.NONE and ticks < 400:
			_step()
			ticks += 1
		check(ticks < 330, "kick %d fielded after %d ticks" % [n, ticks])
