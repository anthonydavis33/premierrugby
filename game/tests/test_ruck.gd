extends TestCase
## Red (team 0) attacks up (-y). In these tests Red brings the ball in, and nobody presses anything
## unless the test says so.

var sim: MatchSim


## Both lines in place, then a tackle on the Red carrier at halfway.
func _start(authority: bool = true) -> void:
	sim = MatchSim.new(sevens())
	RefereeRules.blow(sim, Stoppage.Call.START, 0, Vector2.ZERO)
	while sim.state.stoppage.active():
		_step()
	_step(_none(), _none(), 60)
	sim.authority = authority
	RuckRules.begin(sim, 0, Vector2.ZERO)


func _none() -> InputFrame:
	return InputFrame.new()


func _step(red: InputFrame = InputFrame.new(), blue: InputFrame = InputFrame.new(), ticks: int = 1) -> void:
	var frames: Array[InputFrame] = [red, blue]
	for i in ticks:
		sim.step(frames)


func _ruck() -> RuckState:
	return sim.state.ruck


func _button(on: bool, button: int) -> InputFrame:
	return input(Vector2.ZERO, button if on else 0)


## Plays the contest. red and blue take the ruck tick about to be judged and say whether to press A.
func _contest(red: Callable, blue: Callable) -> void:
	while _ruck().contested() and _ruck().ticks < 1000:
		var next := _ruck().ticks + 1
		_step(_button(red.call(next), InputFrame.ACTION), _button(blue.call(next), InputFrame.ACTION))


func _never(_tick: int) -> bool:
	return false


## Exactly on each beat, plus an offset.
func _beats(offset: int = 0) -> Callable:
	var cfg := sim.config.ruck
	return func(tick: int) -> bool:
		var since := tick - cfg.first_beat - offset
		return since >= 0 and since % cfg.beat_interval == 0


func _win() -> void:
	_contest(_beats(), _never)
	check_eq(_ruck().winner, 0, "red wins")


func test_a_tackle_forms_a_ruck() -> void:
	sim = MatchSim.new(sevens())
	for i in 14:
		sim.state.players[i].pos = Vector2(-20 + (i % 7) * 6, 8 if i < 7 else -8)
	sim.state.players[0].pos = Vector2.ZERO
	sim.state.players[7].pos = Vector2(0, -2)
	sim.state.controlled[1] = 7
	BallRules.give(sim, 0, false)
	_step(_none(), input(Vector2.DOWN, InputFrame.ACTION), 14)
	check_eq(sim.state.phase, MatchPhase.Id.RUCK, "ruck")
	check_eq(_ruck().team, 0, "red brought it in")
	check(_ruck().mark.y > 0.0, "the ball is placed back on red's side")
	for team in 2:
		check_eq(RuckRules.committed(sim.state, team), 1, "team %d sends one in by itself" % team)
		check(sim.state.players[sim.state.controlled[team]].on_feet(), "team %d controls someone standing" % team)


func test_no_ruck_in_goal() -> void:
	sim = MatchSim.new(sevens())
	for y: float in [-53.0, 53.0]:
		sim.state.players[0].pos = Vector2(0, y)
		BallRules.give(sim, 0, false)
		TackleRules.complete(sim, 7)
		check_eq(sim.state.phase, MatchPhase.Id.OPEN_PLAY, "open play at %s" % y)
		check_eq(sim.state.ball.mode, BallState.Mode.LOOSE, "ball comes loose")


func test_each_press_sends_one_more_up_to_the_limit() -> void:
	_start()
	for n in 6:
		_step(_button(true, InputFrame.RIGHT))
		_step()
	check_eq(RuckRules.committed(sim.state, 0), sim.config.ruck.max_committed, "stops at the limit")
	check_eq(RuckRules.committed(sim.state, 1), 1, "the other side is not affected")
	check(sim.state.players[sim.state.controlled[0]].is_free(), "never the player being controlled")
	# The last one may have to come from the far end of the line.
	var arrived := 0
	for n in 150:
		_step()
		arrived = maxi(arrived, RuckRules.bound(sim, 0))
	check_eq(arrived, sim.config.ruck.max_committed, "all arrive")


func test_evenly_matched_the_attack_keeps_it() -> void:
	for pressing: bool in [false, true]:
		_start()
		_contest(_beats() if pressing else _never, _beats() if pressing else _never)
		check_eq(_ruck().winner, 0, "attack keeps it, pressing %s" % pressing)


func test_defenders_steal_with_numbers_or_timing() -> void:
	_start()
	_step(_none(), _button(true, InputFrame.RIGHT))
	_contest(_beats(), _beats())
	check_eq(_ruck().winner, 1, "one extra player, same timing")
	_start()
	_contest(_never, _beats())
	check_eq(_ruck().winner, 1, "same numbers, better timing")
	check_eq(sim.state.ball.last_team, 1, "their ball now")


func test_more_attackers_win_it_faster() -> void:
	var times: Array[int] = []
	for extra in 3:
		_start()
		for n in extra:
			_step(_button(true, InputFrame.RIGHT))
			_step()
		_contest(_beats(), _never)
		times.append(_ruck().ticks)
	check(times[0] > times[1] and times[1] > times[2], "ticks to win with 1, 2 and 3 in: %s" % [times])


func test_timing_beats_mashing() -> void:
	for period: int in [2, 4, 6, 8, 10, 12, 14]:  # 30 to 4 presses a second, held for half of it.
		_start()
		@warning_ignore("integer_division")
		var mash := func(tick: int) -> bool: return tick % period < period / 2
		_contest(mash, _beats())
		check_eq(_ruck().winner, 1, "beats win against a press every %d ticks" % period)


func test_mashing_beats_doing_nothing() -> void:
	_start()
	_contest(_never, func(tick: int) -> bool: return tick % 7 < 3)
	check_eq(_ruck().winner, 1, "defence steals by mashing alone")


func test_beat_window() -> void:
	_start()
	var cfg := sim.config.ruck
	for offset: int in [-cfg.beat_window, cfg.beat_window]:
		check(RuckRules.on_beat(cfg.first_beat + cfg.beat_interval + offset, cfg), "%d is on the beat" % offset)
	for offset: int in [-cfg.beat_window - 1, cfg.beat_window + 1]:
		check(not RuckRules.on_beat(cfg.first_beat + cfg.beat_interval + offset, cfg), "%d is not" % offset)
	check(not RuckRules.on_beat(1, cfg), "nothing before the first beat")


func test_pass_from_the_base() -> void:
	for side: int in [-1, 1]:
		_start()
		_win()
		var button := InputFrame.LEFT if side < 0 else InputFrame.RIGHT
		_step(_button(true, button))
		_step()
		check_eq(sim.state.phase, MatchPhase.Id.RUCK, "a press meant for the contest does not throw it away")
		_step(_none(), _none(), sim.config.ruck.release_ticks)
		var base := sim.state.controlled[0]
		_step(_button(true, button))
		_step(_none(), _none(), 2)
		check_eq(sim.state.phase, MatchPhase.Id.OPEN_PLAY, "ball is out")
		check_eq(sim.state.ball.mode, BallState.Mode.PASS, "passed")
		check((sim.state.players[sim.state.ball.receiver].pos.x - sim.state.players[base].pos.x) * side > 0.0, "to the right side")


func test_stick_picks_it_up_and_runs() -> void:
	_start()
	_win()
	_step(_none(), _none(), sim.config.ruck.release_ticks + 5)
	check_eq(sim.state.phase, MatchPhase.Id.RUCK, "waits for you")
	var base := sim.state.controlled[0]
	_step(input(Vector2.RIGHT), _none(), 20)
	check_eq(sim.state.ball.holder, base, "picked up")
	check(sim.state.players[base].pos.x > 1.0, "running")


func test_waiting_too_long_picks_it_up() -> void:
	_start()
	_win()
	_step(_none(), _none(), sim.config.ruck.auto_pickup_ticks + 1)
	check_eq(sim.state.ball.mode, BallState.Mode.CARRIED, "picked up")
	check_eq(sim.state.team_of(sim.state.ball.holder), 0, "by red")


func test_committed_players_are_out_of_it_for_a_moment() -> void:
	_start()
	_step(_button(true, InputFrame.RIGHT))
	var sent: Array[int] = []
	for i in 14:
		if sim.state.players[i].action == PlayerState.Action.RUCK:
			sent.append(i)
	_win()
	_step(_none(), _none(), sim.config.ruck.release_ticks)
	_step(input(Vector2.RIGHT))
	check(sent.all(func(i: int) -> bool: return sim.state.players[i].action == PlayerState.Action.RECOVER), "all recovering")
	_step(_none(), _none(), sim.config.ruck.unbind_ticks + 1)
	check(sent.all(func(i: int) -> bool: return sim.state.players[i].action != PlayerState.Action.RUCK), "then free")


func test_standing_on_the_ball_does_not_block_it() -> void:
	_start()
	_win()
	for n in sim.config.ruck.auto_pickup_ticks + 5:
		if sim.state.phase != MatchPhase.Id.RUCK:
			break
		sim.state.players[sim.state.controlled[1]].pos = RuckRules.base_spot(sim, 0, sim.config.ruck.ball_depth)
		_step()
	check_eq(sim.state.phase, MatchPhase.Id.OPEN_PLAY, "still comes out")


func test_turnover_player_gets_round_to_the_base() -> void:
	_start()
	_contest(_never, _beats())
	# Worst case: the nearest player is on the far side, with the whole ruck in the way.
	sim.state.players[sim.state.controlled[1]].pos = Vector2(0, 4)
	_step(_none(), _none(), sim.config.ruck.auto_pickup_ticks + 1)
	check_eq(sim.state.phase, MatchPhase.Id.OPEN_PLAY, "ball is out")
	check_eq(sim.state.team_of(sim.state.ball.holder), 1, "blue has it")


func test_a_client_never_decides_the_winner() -> void:
	_start(false)
	for n in 200:
		_step(_button(_beats().call(_ruck().ticks + 1), InputFrame.ACTION))
	check(_ruck().contested(), "waits for the host")


## The milestone's goal, over AI matches: attacks last several phases and every ruck ends.
func test_attacks_go_through_phases() -> void:
	var longest := 0
	var rucks := 0
	var steals := 0
	for match_seed: int in [1, 2, 3, 4]:
		sim = MatchSim.new(sevens())
		sim.begin_match()
		var bots := [BotPlayer.new(0, load("res://config/bot.tres"), match_seed), BotPlayer.new(1, load("res://config/bot.tres"), match_seed + 50)]
		var chain := 0
		var team := -1
		var in_ruck := false
		var length := 0
		for n in 9000:
			_step(bots[0].think(sim), bots[1].think(sim))
			var now := sim.state.phase == MatchPhase.Id.RUCK
			length = length + 1 if now else 0
			if length > 480:
				check(false, "stuck in a ruck at tick %d" % n)
				return
			if now and not in_ruck:
				rucks += 1
				chain = chain + 1 if team == _ruck().team else 1
				team = _ruck().team
				longest = maxi(longest, chain)
			elif in_ruck and not now and _ruck().winner != _ruck().team:
				steals += 1
			if sim.state.stoppage.active():
				team = -1
			in_ruck = now
	print("      %d rucks, %d stolen, longest attack %d phases" % [rucks, steals, longest])
	check(longest >= 4, "attacks last several phases")
	check(steals > 0 and steals * 2 < rucks, "steals happen, but the attack usually keeps it")
