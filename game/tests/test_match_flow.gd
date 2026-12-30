extends TestCase
## The clock, half time, full time and rematches. Red (team 0) attacks up in the sim in both halves.

var sim: MatchSim


func _step(red: InputFrame = InputFrame.new(), blue: InputFrame = InputFrame.new(), ticks: int = 1) -> void:
	var frames: Array[InputFrame] = [red, blue]
	for i in ticks:
		sim.step(frames)


func _run_until(condition: Callable, limit: int = 1500) -> bool:
	for i in limit:
		if condition.call():
			return true
		_step()
	return condition.call()


## Open play with Red carrying the ball at halfway and this many ticks left.
func _setup(ticks_left: int, half: int = 1) -> void:
	sim = MatchSim.new(sevens())
	for i in 14:
		sim.state.players[i].pos = Vector2(-20, 45 - i) if i < 7 else Vector2(20, -45 + i)
	sim.state.players[0].pos = Vector2.ZERO
	BallRules.give(sim, 0, false)
	sim.state.half = half
	sim.state.clock_on = true
	sim.state.clock = sim.state.half_ticks - ticks_left


func _next() -> Stoppage.Next:
	return sim.state.stoppage.next


func test_clock_starts_with_the_kick_and_never_stops() -> void:
	sim = MatchSim.new(sevens())
	sim.begin_match()
	check(_run_until(func() -> bool: return sim.state.phase == MatchPhase.Id.KICKOFF), "kickoff")
	_step(InputFrame.new(), InputFrame.new(), 30)
	check_eq(sim.state.clock, 0, "not before the kick")
	check(_run_until(func() -> bool: return sim.state.phase == MatchPhase.Id.OPEN_PLAY), "kicked")
	var from := sim.state.tick - sim.state.clock
	RefereeRules.blow(sim, Stoppage.Call.KNOCK_ON, 1, Vector2.ZERO, Stoppage.Next.SCRUM)
	_step(InputFrame.new(), InputFrame.new(), 700)
	check_eq(sim.state.tick - sim.state.clock, from, "runs through stoppages and scrums")


func test_play_goes_on_until_the_ball_is_dead() -> void:
	_setup(10)
	_step(InputFrame.new(), InputFrame.new(), 60)
	check(ClockRules.time_up(sim.state), "time is up")
	check_eq(sim.state.phase, MatchPhase.Id.OPEN_PLAY, "still playing")
	check(not sim.state.stoppage.active(), "no whistle")


func test_what_ends_a_half() -> void:
	var c := Stoppage.Call
	var n := Stoppage.Next
	var cases := [
		[c.KNOCK_ON, n.SCRUM, true], [c.FORWARD_PASS, n.SCRUM, true], [c.INTO_TOUCH, n.LINEOUT, true],
		[c.DEAD_BALL, n.BALL_IN_HAND, true], [c.DROP_GOAL, n.KICKOFF, true], [c.CONVERTED, n.KICKOFF, true],
		[c.MISSED, n.KICKOFF, true], [c.PENALTY_GOAL, n.KICKOFF, true], [c.MISSED_GOAL, n.BALL_IN_HAND, true],
		[c.TRY, n.CONVERSION, false], [c.HIGH_LATE, n.PENALTY, false], [c.BAD_KICKOFF, n.BALL_IN_HAND, false],
	]
	for case: Array in cases:
		for half: int in [1, 2]:
			for left: int in [600, 0]:
				_setup(left, half)
				RefereeRules.blow(sim, case[0], 1, Vector2.ZERO, case[1])
				var last := n.HALF_TIME if half == 1 else n.FULL_TIME
				check_eq(_next(), last if case[2] and left == 0 else case[1],
						"%s in half %d with %d ticks left" % [c.find_key(case[0]), half, left])
	_setup(20)
	RefereeRules.blow(sim, c.CONVERTED, 0, Vector2.ZERO, n.KICKOFF)
	check_eq(_next(), n.HALF_TIME, "no kickoff that could only be taken after time")
	# Awarded before time ran out: still taken.
	_setup(5)
	RefereeRules.blow(sim, c.KNOCK_ON, 1, Vector2.ZERO, n.SCRUM)
	check(_run_until(func() -> bool: return sim.state.phase == MatchPhase.Id.SCRUM), "a scrum awarded in time is played")
	_setup(0)
	sim.state.ball.kind = BallState.Kick.PENALTY
	RefereeRules.blow(sim, c.INTO_TOUCH, 0, Vector2(25, 0), n.LINEOUT)
	check_eq(_next(), n.LINEOUT, "a penalty kicked to touch still gets its lineout")


func test_try_after_time_is_converted_then_it_is_over() -> void:
	_setup(0, 2)
	sim.state.players[0].pos = Vector2(0, -52)
	_step(input(Vector2.ZERO, InputFrame.ACTION))
	check(_run_until(func() -> bool: return sim.state.phase == MatchPhase.Id.CONVERSION, 400), "conversion")
	check(_run_until(func() -> bool: return sim.state.phase == MatchPhase.Id.FULL_TIME), "then full time")
	check_eq(sim.state.scores[0], 5 + 2 * sim.state.stats[MatchState.Stat.CONVERSIONS], "score adds up")
	check_eq(sim.state.stats[MatchState.Stat.TRIES], 1, "try counted")


func test_half_time_then_the_other_team_kicks_off() -> void:
	_setup(0)
	sim.state.add_score(0, MatchState.Stat.TRIES, 5)
	RefereeRules.blow(sim, Stoppage.Call.KNOCK_ON, 1, Vector2.ZERO, Stoppage.Next.SCRUM)
	check(_run_until(func() -> bool: return sim.state.phase == MatchPhase.Id.HALF_TIME), "half time")
	check_eq([sim.state.half, sim.state.clock, sim.state.clock_on], [2, 0, false], "second half, clock reset")
	_step(input(Vector2.ZERO, InputFrame.ACTION), InputFrame.new(), 5)
	check_eq(sim.state.ready, PackedInt32Array([0, 0]), "too soon to count")
	_step(InputFrame.new(), InputFrame.new(), 60)
	_step(input(Vector2.ZERO, InputFrame.ACTION))
	_step()
	check_eq(sim.state.phase, MatchPhase.Id.HALF_TIME, "one person is not enough")
	_step(InputFrame.new(), input(Vector2.ZERO, InputFrame.ACTION))
	check(_run_until(func() -> bool: return sim.state.phase == MatchPhase.Id.KICKOFF), "kickoff")
	check_eq(sim.state.set_kick.team, 1, "blue kicks off")
	check_eq(sim.state.scores, PackedInt32Array([5, 0]), "score kept")
	# With nobody pressing it starts by itself.
	BreakRules.begin(sim, MatchPhase.Id.HALF_TIME)
	_step(InputFrame.new(), InputFrame.new(), sim.config.play.half_time_ticks + 1)
	check_eq(sim.state.stoppage.next, Stoppage.Next.KICKOFF, "starts by itself")


func test_rematch_needs_both_and_starts_clean() -> void:
	_setup(0, 2)
	sim.state.add_score(1, MatchState.Stat.DROP_GOALS, 3)
	RefereeRules.blow(sim, Stoppage.Call.KNOCK_ON, 1, Vector2.ZERO, Stoppage.Next.SCRUM)
	check(_run_until(func() -> bool: return sim.state.phase == MatchPhase.Id.FULL_TIME), "full time")
	_step(InputFrame.new(), InputFrame.new(), 2000)
	check_eq(sim.state.phase, MatchPhase.Id.FULL_TIME, "waits as long as it takes")
	_step(input(Vector2.ZERO, InputFrame.ACTION))
	_step(InputFrame.new(), InputFrame.new(), 100)
	check_eq(sim.state.phase, MatchPhase.Id.FULL_TIME, "one is not enough")
	_step(InputFrame.new(), input(Vector2.ZERO, InputFrame.ACTION))
	check(_run_until(func() -> bool: return sim.state.phase == MatchPhase.Id.KICKOFF), "new match")
	check_eq([sim.state.scores, sim.state.half, sim.state.clock], [PackedInt32Array([0, 0]), 1, 0], "clean start")
	check_eq(sim.state.stats.count(0), 8, "clean stats")
	check_eq(sim.state.set_kick.team, 1, "the other team kicks off this time")


func test_screen_turns_for_the_second_half() -> void:
	sim = MatchSim.new(sevens())
	for half in [1, 2]:
		sim.state.half = half
		var frame := ViewFrame.new(7, 0)
		frame.copy_official(sim.state)
		frame.positions[0] = Vector2(3, 20)
		frame.kick_marker = Vector2(1, -4)
		var shown := frame.on_screen()
		check_eq(shown.positions[0], Vector2(3, 20) * (1.0 if half == 1 else -1.0), "position in half %d" % half)
		check_eq(shown.kick_marker, Vector2(1, -4) * (1.0 if half == 1 else -1.0), "marker in half %d" % half)
		check(not shown.landing.is_finite(), "nothing landing in half %d" % half)
		check_eq(shown.attack_dir(0), Vector2.UP if half == 1 else Vector2.DOWN, "red's way in half %d" % half)
		check_eq(frame.positions[0], Vector2(3, 20), "the original is left alone")
		# A left pass goes left on screen, which is the other way in the sim after the turn.
		_setup(1000, half)
		sim.state.players[1].pos = Vector2(-8, 4)
		sim.state.players[2].pos = Vector2(8, 4)
		_step(input(Vector2.ZERO, InputFrame.LEFT))
		_step()
		check_eq(sim.state.ball.receiver, 1 if half == 1 else 2, "left pass in half %d" % half)
		check_eq(MatchSim.pass_button(sim.state, -1), InputFrame.LEFT if half == 1 else InputFrame.RIGHT, "button for it")


func test_match_length_does_not_block_joining() -> void:
	var short: MatchConfig = sevens().duplicate()
	short.half_minutes = 2.0
	check_eq(short.fingerprint(), sevens().fingerprint(), "the host chooses the length")
	check_eq(MatchSim.new(short).state.half_ticks, 7200, "two minutes")


func test_menu_remembers() -> void:
	var path := "user://test_settings_%d.cfg" % OS.get_process_id()
	var a := MenuSettings.new()
	a.address = "10.0.0.5:7000"
	a.next_length()
	a.save_to(path)
	var b := MenuSettings.new()
	b.load_from(path)
	check_eq([b.address, b.half_minutes], ["10.0.0.5:7000", 10.0], "same after a restart")
	DirAccess.remove_absolute(path)


func test_ai_kicks_it_out_when_ahead_after_time() -> void:
	for half: int in [1, 2]:
		for team: int in [0, 1]:
			_setup(0, half)
			sim.state.scores[team] = 5
			BallRules.give(sim, team * 7, false)
			sim.state.players[team * 7].pos = Vector2(-5, 0)
			var bot := BotPlayer.new(team, load("res://config/bot.tres"), 3)
			for i in 400:
				var frames: Array[InputFrame] = [InputFrame.new(), InputFrame.new()]
				frames[team] = bot.think(sim)
				sim.step(frames)
				if sim.state.stoppage.active():
					break
			check_eq(sim.state.stoppage.next, Stoppage.Next.HALF_TIME if half == 1 else Stoppage.Next.FULL_TIME,
					"team %d ends half %d" % [team, half])


## Every menu item can be reached and pressed with the D-pad and A.
func test_menu_works_with_a_gamepad() -> void:
	var menu: ConnectScreen = load("res://scenes/connect_screen.tscn").instantiate()
	add_node(menu)
	var settings := MenuSettings.new()
	menu.setup(settings)
	var seen: Array[String] = []
	for i in 7:
		seen.append(String(menu.get_viewport().gui_get_focus_owner().name))
		if seen[-1] == "Length":
			await _pad(JOY_BUTTON_A)
			check_eq(settings.half_minutes, 10.0, "A changes the match length")
		elif seen[-1] == "Address":
			# Into the text and out again.
			await _pad(JOY_BUTTON_A)
			await _pad(JOY_BUTTON_B)
		await _pad(JOY_BUTTON_DPAD_DOWN)
	check_eq(seen, ["Solo", "Host", "Length", "Shake", "Address", "Join", "Quit"] as Array[String], "D-pad goes through the menu")


func _pad(button: JoyButton) -> void:
	for down: bool in [true, false]:
		var event := InputEventJoypadButton.new()
		event.button_index = button
		event.pressed = down
		Input.parse_input_event(event)
		await tree.process_frame
		await tree.process_frame


## A whole short match between two AI teams, then a rematch.
func test_ai_plays_a_whole_match() -> void:
	var short: MatchConfig = sevens().duplicate()
	short.half_minutes = 1.5
	sim = MatchSim.new(short)
	sim.begin_match()
	var bots: Array[BotPlayer] = []
	for team in 2:
		bots.append(BotPlayer.new(team, load("res://config/bot.tres"), 7 + team))
	var seen: Array[String] = []
	var last := -1
	var late := 0
	for n in 40000:
		var frames: Array[InputFrame] = [bots[0].think(sim), bots[1].think(sim)]
		sim.step(frames)
		late = maxi(late, sim.state.clock - sim.state.half_ticks)
		if sim.state.phase != last:
			last = sim.state.phase
			if last == MatchPhase.Id.HALF_TIME or last == MatchPhase.Id.FULL_TIME:
				seen.append(MatchPhase.Id.find_key(last))
				if last == MatchPhase.Id.FULL_TIME:
					print("      full time at %s, %s, longest last play %.0f s" % [sim.state.scores, sim.state.stats, late / 60.0])
		if seen.size() == 3:
			break
	check_eq(seen, ["HALF_TIME", "FULL_TIME", "HALF_TIME"] as Array[String], "match, then a rematch")
