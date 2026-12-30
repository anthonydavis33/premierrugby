extends TestCase

var sim: MatchSim
var calls: Dictionary[int, int] = {}
var tackles: int = 0


func _bot(team: int, bot_seed: int) -> BotPlayer:
	return BotPlayer.new(team, load("res://config/bot.tres"), bot_seed)


## Each side is a BotPlayer, or a Callable returning an InputFrame.
func _play(red: Variant, blue: Variant, seconds: float, stop_when: Callable = Callable()) -> bool:
	var last_call := 0
	var was_carried := false
	for n in int(seconds * 60.0):
		var frames: Array[InputFrame] = []
		for side: Variant in [red, blue]:
			var frame: InputFrame = side.think(sim) if side is BotPlayer else side.call()
			frames.append(frame)
		sim.step(frames)
		var now := sim.state.stoppage.call_id if sim.state.stoppage.active() else 0
		if now != 0 and now != last_call:
			calls[now] = calls.get(now, 0) + 1
		last_call = now
		var carried := sim.state.ball.mode == BallState.Mode.CARRIED
		if was_carried and sim.state.ball.mode == BallState.Mode.LOOSE:
			tackles += 1
		was_carried = carried
		if stop_when.is_valid() and stop_when.call():
			return true
	return false


func _idle() -> InputFrame:
	return InputFrame.new()


func test_scores_when_nobody_defends() -> void:
	for team in 2:
		sim = MatchSim.new(sevens())
		RefereeRules.blow(sim, Stoppage.Call.START, team, Vector2.ZERO)
		var scored := func() -> bool: return sim.state.scores[team] >= 5
		var bot := _bot(team, 5)
		check(await _play(bot if team == 0 else _idle, bot if team == 1 else _idle, 40.0, scored), "team %d scores" % team)


func test_stops_a_straight_runner() -> void:
	var stopped := 0
	for n in 20:
		sim = MatchSim.new(sevens())
		RefereeRules.blow(sim, Stoppage.Call.START, 0, Vector2.ZERO)
		var before := tackles
		var run := func() -> InputFrame: return InputFrame.create(Vector2.UP, InputFrame.SPRINT)
		_play(run, _bot(1, n + 1), 9.0, func() -> bool: return tackles > before)
		stopped += tackles - before
	print("      stopped a straight runner %d times out of 20" % stopped)
	check(stopped >= 8, "it defends")


func test_two_bots_play_a_real_match() -> void:
	var points := [0, 0]
	for match_seed in [1, 2, 3]:
		sim = MatchSim.new(sevens())
		sim.begin_match()
		_play(_bot(0, match_seed), _bot(1, match_seed + 50), 240.0)
		for team in 2:
			points[team] += sim.state.scores[team]
	var named := {}
	for id: int in calls:
		named[Stoppage.Call.find_key(id)] = calls[id]
	print("      12 minutes of AI v AI: points %s, tackles %d, calls %s" % [points, tackles, named])
	check(calls.get(Stoppage.Call.KNOCK_ON, 0) < 30, "it does not hit every catcher at once")
	check(points[0] > 0 and points[1] > 0, "both sides score")
	check(tackles > 10, "tackles happen")
	check(calls.get(Stoppage.Call.FORWARD_PASS, 0) < 15, "it does not keep passing forward")


func test_offline_match_needs_no_connection() -> void:
	var session := NetSession.new()
	add_node(session)
	var teams: Array[int] = []
	session.match_ready.connect(func(team: int) -> void: teams.append(team))
	session.start_offline()
	check_eq(teams, [0] as Array[int], "starts at once as Red")
	var host := HostDriver.new()
	host.auto_start = false
	host.setup(sevens(), load("res://config/net.tres"), session, 0, InputSource.new())
	host.bots[1] = _bot(1, 3)
	RefereeRules.blow(host.sim, Stoppage.Call.START, 1, Vector2.ZERO)
	add_node(host)
	var pressed := false
	for i in 150:
		await tree.physics_frame
		pressed = pressed or host.sim.state.prev_buttons[1] != 0
	check(host.sim.state.tick > 100, "it runs")
	check_eq(session.status, NetSession.Status.ACTIVE, "stays up")
	check(pressed, "the AI is pressing buttons")
	session.leave()
	check_eq(session.status, NetSession.Status.IDLE, "leaves cleanly")
