extends TestCase
## Red (team 0) attacks up (-y) and has the put-in or throw unless the test says so.

var sim: MatchSim


func _step(red: InputFrame = InputFrame.new(), blue: InputFrame = InputFrame.new(), ticks: int = 1) -> void:
	var frames: Array[InputFrame] = [red, blue]
	for i in ticks:
		sim.step(frames)


func _p(i: int) -> PlayerState:
	return sim.state.players[i]


func _piece() -> SetPiece:
	return sim.state.set_piece


func _start(next: Stoppage.Next, mark: Vector2, team: int = 0) -> void:
	sim = MatchSim.new(sevens())
	RefereeRules.blow(sim, Stoppage.Call.KNOCK_ON, team, mark, next)
	for i in 400:
		if not sim.state.stoppage.active():
			break
		_step()


## Plays the contest. offsets are how far from each cue each team presses, or 99 for not at all.
func _contest(red: Array, blue: Array, red_pick: Vector2 = Vector2.UP, blue_pick: Vector2 = Vector2.UP) -> void:
	while _piece().contested() and _piece().ticks < 400:
		var next := _piece().ticks + 1
		var frames: Array[InputFrame] = []
		for team in 2:
			var offsets := red if team == 0 else blue
			var on := false
			for cue in 2:
				on = on or next == _piece().cues[cue] + offsets[cue]
			var stick := (red_pick if team == 0 else blue_pick) if next < _piece().cues[0] else Vector2.ZERO
			frames.append(input(stick, InputFrame.ACTION if on else 0))
		sim.step(frames)


func test_mistakes_lead_to_the_right_set_piece() -> void:
	sim = MatchSim.new(sevens())
	BallRules.give(sim, 0, false)
	_p(0).pos = Vector2(3, 5)
	_p(1).pos = Vector2(10, 0)
	for i in range(2, 7):
		_p(i).pos = Vector2(-20, 20)
	sim.state.ball.pos = _p(0).pos
	BallRules.throw_pass(sim, 1, false)
	var stop := sim.state.stoppage
	check_eq([stop.call_id, stop.next, stop.team], [Stoppage.Call.FORWARD_PASS, Stoppage.Next.SCRUM, 1], "forward pass")
	sim = MatchSim.new(sevens())
	_p(0).pos = Vector2(26, 5)
	BallRules.give(sim, 0, false)
	RefereeRules.check_out_of_play(sim)
	stop = sim.state.stoppage
	check_eq([stop.call_id, stop.next, stop.team], [Stoppage.Call.INTO_TOUCH, Stoppage.Next.LINEOUT, 1], "into touch")
	check_eq(stop.mark, Vector2(25, 5), "on the touchline")


func test_everyone_is_in_place_and_stays_there() -> void:
	var cases := {
		Stoppage.Next.SCRUM: [Vector2(3, 4), Vector2(-20, -45), Vector2(20, 45)],
		Stoppage.Next.LINEOUT: [Vector2(25, 4), Vector2(-25, -45), Vector2(25, 45)],
	}
	for next: int in cases:
		for mark: Vector2 in cases[next]:
			for team in 2:
				_start(next as Stoppage.Next, mark, team)
				var name := "%s at %s for team %d" % [Stoppage.Next.find_key(next), mark, team]
				check(SetPieceRules.is_set_piece(sim.state.phase), "%s starts" % name)
				var before := PackedVector2Array()
				for p in sim.state.players:
					before.append(p.pos)
				# Both people try to run forward and to switch the whole time.
				for n in 60:
					_step(input(Vector2.UP, InputFrame.LEFT * (n % 2)), input(Vector2.DOWN, InputFrame.LEFT * (n % 2)))
				for t in 2:
					check_eq(sim.state.controlled[t], sim.state.first_of(t) + 3, "%s: team %d has its half" % [name, t])
					var bound := 0
					for i: int in sim.state.members(t):
						if _p(i).action == PlayerState.Action.SET:
							bound += 1
							check(_p(i).pos.distance_to(before[i]) < 0.6, "%s: forward %d stays" % [name, i])
							continue
						var depth := (mark - _p(i).pos).dot(MatchSim.attack_dir(t))
						if i != sim.state.controlled[t]:
							check(depth > SetPieceRules.hold_distance(sim, t) - 0.1, "%s: back %d is %.1f m back" % [name, i, depth])
						check(absf(_p(i).pos.y) < 58.0, "%s: %d on the pitch" % [name, i])
					check_eq(bound, 3, "%s: three forwards" % name)


func test_scrum_is_won_on_timing() -> void:
	# [red hit, red push], [blue hit, blue push], winner. Red has the put-in.
	var cases := [
		[[0, 0], [0, 0], 0, "equal goes to the put-in"],
		[[3, -3], [0, 0], 1, "clearly better steals it"],
		[[2, 0], [0, 0], 0, "slightly better does not"],
		[[0, 0], [99, 99], 0, "nobody pushing back"],
		[[99, 0], [0, 0], 1, "missing one press"],
		[[99, 99], [99, 99], 0, "nobody presses"],
		[[0, 13], [0, 2], 1, "nearly too late is worth almost nothing"],
	]
	for c: Array in cases:
		_start(Stoppage.Next.SCRUM, Vector2(4, 0))
		_contest(c[0], c[1])
		check_eq(_piece().winner, c[2], c[3])


func test_mashing_does_not_win() -> void:
	_start(Stoppage.Next.SCRUM, Vector2.ZERO)
	while _piece().contested():
		var next := _piece().ticks + 1
		var good := next in [_piece().cues[0] + 5, _piece().cues[1] - 5]
		_step(input(Vector2.ZERO, InputFrame.ACTION * (next % 2)), input(Vector2.ZERO, InputFrame.ACTION if good else 0))
	check_eq(_piece().winner, 1, "an average pair of presses beats mashing")


func test_lineout_is_a_guess_then_a_jump() -> void:
	# The touchline is on the right (x = 25), so the right stick is the front.
	var cases := [
		[Vector2.LEFT, Vector2.RIGHT, 0, 0, 0, "wrong guess loses when both jump well"],
		[Vector2.LEFT, Vector2.LEFT, 2, 0, 1, "right guess and a better jump steals it"],
		[Vector2.LEFT, Vector2.LEFT, 0, 2, 0, "right guess but a worse jump does not"],
		[Vector2.UP, Vector2.RIGHT, 7, 0, 1, "a bad jump gives it away anyway"],
		[Vector2.UP, Vector2.RIGHT, 2, 0, 0, "a small error does not"],
	]
	for c: Array in cases:
		_start(Stoppage.Next.LINEOUT, Vector2(25, 0))
		_contest([99, c[2]], [99, c[3]], c[0], c[1])
		check_eq(_piece().winner, c[4], c[5])
	_start(Stoppage.Next.LINEOUT, Vector2(-25, 0))
	_contest([99, 0], [99, 0], Vector2.LEFT, Vector2.RIGHT)
	check_eq(_piece().picks, PackedInt32Array([SetPiece.Zone.FRONT, SetPiece.Zone.BACK]), "front is always the touchline side")


func test_choice_is_locked_and_the_ball_goes_there() -> void:
	_start(Stoppage.Next.LINEOUT, Vector2(25, 0))
	_step(input(Vector2.LEFT), input(Vector2.UP), _piece().cues[0])
	check_eq(LineoutRules.jumper(sim, 0), -1, "nobody has moved yet")
	_step(input(Vector2.RIGHT), input(Vector2.RIGHT), _piece().cues[1] - _piece().cues[0])
	check_eq(_piece().picks, PackedInt32Array([SetPiece.Zone.BACK, SetPiece.Zone.MIDDLE]), "too late to change")
	check_near(sim.state.ball.pos.x, 13.0, 0.1, "thrown to the back")
	check_near(_p(LineoutRules.jumper(sim, 0)).pos.x, 13.0, 0.5, "red's jumper is there")


func test_equal_players_keep_about_three_quarters() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var cfg := sevens().set_piece
	for lineout: bool in [false, true]:
		for error: int in [4, 7, 10]:
			var kept := 0
			for n in 4000:
				var piece := SetPiece.new()
				piece.cues = [60, 130]
				for i in 4:
					piece.presses[i] = piece.cues[i % 2] + rng.randi_range(-error, error)
				for t in 2:
					piece.picks[t] = rng.randi_range(0, 2)
				var ahead := LineoutRules.lead_in(piece, cfg) if lineout else ScrumRules.lead_in(piece, cfg)
				kept += 1 if ahead >= 0.0 else 0
			var share := kept / 40.0
			print("      %s, presses up to %d ticks out: kept %.0f%%" % ["lineout" if lineout else "scrum", error, share])
			if error == 7:
				check(share > 70.0 and share < 80.0, "about 75%%, got %.0f%%" % share)


func test_playing_it_from_the_base() -> void:
	for next: int in [Stoppage.Next.SCRUM, Stoppage.Next.LINEOUT]:
		for how: String in ["pass", "run", "wait"]:
			for winner in 2:
				_start(next as Stoppage.Next, Vector2(25 if next == Stoppage.Next.LINEOUT else 5, 0))
				_contest([99, 0] if winner == 0 else [99, 99], [99, 99] if winner == 0 else [0, 0])
				check_eq(_piece().winner, winner, "winner")
				var frame := InputFrame.new()
				if how == "run":
					frame = input(MatchSim.attack_dir(winner))
				var ticks := 0
				while SetPieceRules.is_set_piece(sim.state.phase) and ticks < 400:
					ticks += 1
					if how == "pass":
						frame = input(Vector2.ZERO, (InputFrame.LEFT if next == Stoppage.Next.LINEOUT else InputFrame.RIGHT) * (ticks % 2))
					_step(frame if winner == 0 else InputFrame.new(), frame if winner == 1 else InputFrame.new())
				var what := "%s, %s, team %d" % [Stoppage.Next.find_key(next), how, winner]
				check_eq(sim.state.phase, MatchPhase.Id.OPEN_PLAY, "%s: play on" % what)
				check(ticks < (60 if how != "wait" else 200), "%s: took %d ticks" % [what, ticks])
				_step(InputFrame.new(), InputFrame.new(), 12)
				check(not sim.state.stoppage.active(), "%s: no whistle" % what)
				check_eq(sim.state.ball.last_team, winner, "%s: right team has it" % what)
				for p in sim.state.players:
					check(p.action != PlayerState.Action.SET, "%s: forwards let go" % what)


func test_host_choice_is_secret_until_the_throw() -> void:
	_start(Stoppage.Next.LINEOUT, Vector2(25, 0))
	_step(input(Vector2.LEFT), input(Vector2.LEFT), 20)
	var seen := SnapshotCodec.decode(SnapshotCodec.encode(sim.state, 1), 7).state.set_piece
	check_eq(seen.picks, PackedInt32Array([SetPiece.Zone.UNKNOWN, SetPiece.Zone.BACK]), "hidden, but the client's own is not")
	_step(InputFrame.new(), InputFrame.new(), _piece().cues[0])
	seen = SnapshotCodec.decode(SnapshotCodec.encode(sim.state, 1), 7).state.set_piece
	check_eq(seen.picks, PackedInt32Array([SetPiece.Zone.BACK, SetPiece.Zone.BACK]), "shown after the throw")


func test_attackers_taking_a_kick_over_dead_get_a_scrum() -> void:
	sim = MatchSim.new(sevens())
	_p(7).pos = Vector2(4, -61)
	BallRules.give(sim, 7, false)
	sim.state.ball.pos = _p(7).pos
	RefereeRules.check_out_of_play(sim)
	var stop := sim.state.stoppage
	check_eq([stop.call_id, stop.next, stop.team], [Stoppage.Call.DEAD_BALL, Stoppage.Next.SCRUM, 0], "red scrum")
	check_near(stop.mark.y, -45.0, 0.1, "5 m out")
