extends TestCase
## A host and a client in this process, talking over real UDP on localhost.

## Differs per process, so test shards can run side by side.
var port: int = 20000 + OS.get_process_id() % 20000

var host_session: NetSession
var client_session: NetSession
var host: HostDriver
var client: ClientDriver
var host_input := ScriptedInput.new()
var client_input := ScriptedInput.new()
var end_reasons: Dictionary[String, String] = {}


class ScriptedInput extends InputSource:
	var stick := Vector2.ZERO
	var buttons: int = 0

	func sample() -> InputFrame:
		return InputFrame.create(stick, buttons)


func _wait(seconds: float) -> void:
	await tree.create_timer(seconds).timeout


func _wait_until(condition: Callable, seconds: float) -> bool:
	var deadline := Time.get_ticks_msec() + seconds * 1000.0
	while Time.get_ticks_msec() < deadline:
		if condition.call():
			return true
		await tree.physics_frame
	return false


func _connect_pair(rtt: float, loss: float, client_hash: int = 1) -> bool:
	host_session = NetSession.new()
	client_session = NetSession.new()
	add_node(host_session)
	add_node(client_session)
	host_session.conditioner.seed_random(3)
	host_session.conditioner.round_trip_ms = rtt
	host_session.conditioner.loss = loss
	host_session.ended.connect(func(r: String) -> void: end_reasons["host"] = r)
	client_session.ended.connect(func(r: String) -> void: end_reasons["client"] = r)
	host_session.match_ready.connect(func(team: int) -> void:
		host = HostDriver.new()
		host.auto_start = false
		host.setup(sevens(), load("res://config/net.tres"), host_session, team, host_input)
		add_node(host))
	client_session.match_ready.connect(func(team: int) -> void:
		client = ClientDriver.new()
		client.setup(sevens(), load("res://config/net.tres"), client_session, team, client_input)
		add_node(client))
	host_session.host(EnetBackend.new(port), 1)
	client_session.join(EnetBackend.new(port), client_hash, "127.0.0.1")
	return await _wait_until(func() -> bool: return client != null and client.snapshots_received > 10, 5.0)


func _host_player() -> PlayerState:
	return host.sim.state.players[host.sim.state.controlled[1]]


func _client_player() -> PlayerState:
	return client.predicted.state.players[client.predicted.state.controlled[1]]


func test_play_at_100_ms() -> void:
	check(await _connect_pair(100.0, 0.0), "connects")
	await _wait(1.0)
	# Each machine only looks at the network once per tick, which adds up to a few ticks.
	print("      measured ping: client %.0f ms, host %.0f ms" % [client_session.ping_ms, host_session.ping_ms])
	check_near(client_session.ping_ms, 125.0, 35.0, "client ping")
	check_near(host_session.ping_ms, 125.0, 35.0, "host ping")

	# Our own player reacts on the next tick, well before the host can have heard about it.
	var start := _client_player().pos
	client_input.stick = Vector2.DOWN
	for i in 3:
		await tree.physics_frame
	check(_client_player().pos.y > start.y, "own player moves within 3 ticks")
	check_near(_host_player().pos.y, start.y, 0.02, "host has not heard yet")

	client_input.buttons = InputFrame.SPRINT
	var worst := 0.0
	for i in 60:
		await tree.physics_frame
		worst = maxf(worst, client.last_correction)
	print("      largest correction while sprinting: %.3f m" % worst)
	check(worst < 0.4, "corrections stay small, worst %.2f m" % worst)

	client_input.stick = Vector2.ZERO
	client_input.buttons = 0
	await _wait(0.8)
	check_near(_client_player().pos.distance_to(_host_player().pos), 0.0, 0.03, "both agree after stopping")


func test_switching_at_100_ms_with_loss() -> void:
	check(await _connect_pair(100.0, 0.1), "connects with 10% loss")
	await _wait(0.5)
	client_input.stick = Vector2.LEFT
	client_input.buttons = InputFrame.LEFT
	await tree.physics_frame
	await tree.physics_frame
	check_eq(client.predicted.state.controlled[1], 8, "switches at once on the client")
	client_input.buttons = 0
	client_input.stick = Vector2.ZERO
	await _wait(0.6)
	check_eq(host.sim.state.controlled[1], 8, "host agrees")
	# Tap repeatedly: every press must survive the lost packets.
	var expected := 8
	for i in 4:
		client_input.stick = Vector2.LEFT
		client_input.buttons = InputFrame.LEFT
		await _wait(0.05)
		client_input.buttons = 0
		client_input.stick = Vector2.ZERO
		await _wait(0.1)
		expected += 1
	await _wait(0.5)
	check_eq(host.sim.state.controlled[1], expected, "all presses arrived")
	check_eq(client.predicted.state.controlled[1], expected, "client matches")


func test_client_sees_host_move_smoothly() -> void:
	check(await _connect_pair(100.0, 0.02), "connects")
	host_input.stick = Vector2.DOWN
	await _wait(0.8)
	var last := client.frame.positions[0]
	var last_time := Time.get_ticks_usec()
	var worst_speed := 0.0
	for i in 60:
		await tree.process_frame
		await _wait(0.012)
		var now := Time.get_ticks_usec()
		client.update_frame((now - last_time) / 1e6, 0.5)
		var pos := client.frame.positions[0]
		if i > 0:
			worst_speed = maxf(worst_speed, pos.distance_to(last) / ((now - last_time) / 1e6))
		last = pos
		last_time = now
	print("      fastest apparent speed of a 6.5 m/s runner: %.1f m/s" % worst_speed)
	check(worst_speed > 5.0 and worst_speed < 13.0, "no jumps, fastest %.1f m/s" % worst_speed)


func test_mismatched_settings_are_refused() -> void:
	check(not await _connect_pair(0.0, 0.0, 2), "does not connect")
	check("settings" in end_reasons.get("client", ""), "client is told why: %s" % [end_reasons])
	check_eq(host_session.status, NetSession.Status.WAITING, "host keeps waiting for someone else")


func test_client_leaving_ends_the_host_match() -> void:
	check(await _connect_pair(0.0, 0.0), "connects")
	client_session.leave()
	await _wait_until(func() -> bool: return end_reasons.has("host"), 3.0)
	check_eq(end_reasons.get("host", ""), "Your opponent left the match", "host is told")


func test_host_leaving_ends_the_client_match() -> void:
	check(await _connect_pair(0.0, 0.0), "connects")
	host_session.leave()
	await _wait_until(func() -> bool: return end_reasons.has("client"), 3.0)
	check_eq(end_reasons.get("client", ""), "The host left the match", "client is told")


func test_port_in_use_is_reported() -> void:
	check(await _connect_pair(0.0, 0.0), "connects")
	var third := NetSession.new()
	add_node(third)
	third.ended.connect(func(r: String) -> void: end_reasons["third"] = r)
	third.host(EnetBackend.new(port), 1)
	check("port" in end_reasons.get("third", ""), "second host on the same port: %s" % [end_reasons])


func test_prediction_toggle_changes_the_delay() -> void:
	check(await _connect_pair(100.0, 0.0), "connects")
	var delays: Array[float] = []
	for on: bool in [true, false]:
		client.prediction_on = on
		client_input.stick = Vector2.ZERO
		for i in 40:
			await tree.process_frame
			await _wait(0.012)
			client.update_frame(0.016, 1.0)
		var start := client.frame.positions[client.frame.controlled]
		var pressed_at := Time.get_ticks_usec()
		client_input.stick = Vector2.DOWN
		while client.frame.positions[client.frame.controlled].distance_to(start) < 0.05:
			await tree.physics_frame
			client.update_frame(1.0 / 60.0, 1.0)
			if Time.get_ticks_usec() - pressed_at > 2000000:
				break
		delays.append((Time.get_ticks_usec() - pressed_at) / 1000.0)
	print("      visible reaction: %.0f ms with prediction, %.0f ms without" % [delays[0], delays[1]])
	check(delays[0] < 90.0, "fast with prediction")
	check(delays[1] > 140.0 and delays[1] < 400.0, "slow without")


## Runs a pass, a tackle and a try through the network at 100 ms.
func test_ball_play_at_100_ms() -> void:
	check(await _connect_pair(100.0, 0.02), "connects")
	var s := host.sim.state
	# The client is Blue, attacking down the screen.
	for i in 14:
		s.players[i].pos = Vector2(-18 + (i % 7) * 6, 40 if i < 7 else -20)
	BallRules.give(host.sim, 9, false)
	await _wait(0.6)
	check_eq(client.predicted.state.ball.holder, 9, "client sees its carrier")

	client_input.buttons = InputFrame.RIGHT
	await _wait(0.05)
	client_input.buttons = 0
	for i in 3:
		await tree.physics_frame
	check_eq(client.predicted.state.ball.mode, BallState.Mode.PASS, "pass leaves at once on the client")
	check_eq(s.ball.mode, BallState.Mode.CARRIED, "before the host has heard")
	check(await _wait_until(func() -> bool: return s.ball.holder == 10, 2.0), "caught on the host")
	await _wait(0.3)
	check_eq(client.predicted.state.ball.holder, 10, "client agrees")
	check_eq(client.predicted.state.controlled[1], 10, "client controls the catcher")

	# Run at the Red player and lunge at what the client can see.
	BallRules.give(host.sim, 0, false)
	s.players[0].pos = s.players[10].pos + Vector2(-7, 3)
	host_input.stick = Vector2.RIGHT
	await _wait(0.2)
	var in_range := func() -> bool:
		client.update_frame(1.0 / 60.0, 1.0)
		return client.frame.positions[0].x > client.frame.positions[10].x - 1.5
	check(await _wait_until(in_range, 3.0), "carrier runs past")
	client_input.stick = Vector2.DOWN
	client_input.buttons = InputFrame.ACTION
	check(await _wait_until(func() -> bool: return s.ball.mode == BallState.Mode.LOOSE, 1.0), "client's tackle counts")
	client_input.stick = Vector2.ZERO
	client_input.buttons = 0
	host_input.stick = Vector2.ZERO

	check_eq(s.phase, MatchPhase.Id.RUCK, "and starts a ruck")
	host.sim.enter_phase(MatchPhase.Id.OPEN_PLAY)
	s.players[10].start_action(PlayerState.Action.NONE, 0)
	s.players[10].pos = Vector2(0, 52)
	BallRules.give(host.sim, 10, false)
	await _wait(0.4)
	client_input.buttons = InputFrame.ACTION
	check(await _wait_until(func() -> bool: return s.scores[1] == 5, 1.5), "client scores a try")
	await _wait(0.3)
	client.update_frame(1.0 / 60.0, 1.0)
	check_eq(client.frame.scores, PackedInt32Array([0, 5]), "score shown on the client")
	check_eq(client.frame.call_id, Stoppage.Call.TRY, "call shown on the client")


## Both people press on every beat they see. The laggy one must get exactly as much out of it.
func test_ruck_timing_is_fair_with_lag() -> void:
	for rtt: float in [100.0, 200.0]:
		check(await _connect_pair(rtt, 0.02), "connects")
		var cfg := host.sim.config.ruck
		for i in 14:
			host.sim.state.players[i].pos = Vector2(-18 + (i % 7) * 6, 6 if i < 7 else -6)
		await _wait(0.6)
		RuckRules.begin(host.sim, 0, Vector2.ZERO)
		var good := [0, 0]
		var seen := [0, 0]
		var first_seen := -1
		var worst_shift := 0
		while host.sim.state.ruck.contested():
			for side in 2:
				# Each works only from what is on their own screen.
				var sim := host.sim if side == 0 else client.predicted
				var next := sim.state.ruck.ticks + 1
				var on := sim.state.phase == MatchPhase.Id.RUCK and next >= cfg.first_beat \
						and (next - cfg.first_beat) % cfg.beat_interval < 3
				(host_input if side == 0 else client_input).buttons = InputFrame.ACTION if on else 0
			if first_seen < 0 and client.predicted.state.phase == MatchPhase.Id.RUCK:
				first_seen = client.predicted.state.ruck.ticks
			await tree.physics_frame
			var ruck := host.sim.state.ruck
			for side in 2:
				if ruck.last_press[side] != seen[side]:
					seen[side] = ruck.last_press[side]
					good[side] += ruck.last_good[side]
					# They pressed on the exact beat, so any difference is what lag did to it.
					worst_shift = maxi(worst_shift, absi(posmod(seen[side] - cfg.first_beat + 14, cfg.beat_interval) - 14))
		print("      %d ms: client first saw the ruck %d ticks in, beats hit: host %d, client %d, judged up to %d ticks off" % [rtt, first_seen, good[0], good[1], worst_shift])
		check(worst_shift <= 2, "presses are judged when they were made")
		check(first_seen < cfg.first_beat - cfg.beat_interval * 0.5, "client has time to see the first beat coming")
		check_eq(good[1], good[0], "same beats at %d ms" % rtt)
		check(good[0] >= 3, "beats were hit")
		check_eq(host.sim.state.ruck.winner, 0, "even contest goes to the attack")
		var waited := await _wait_until(func() -> bool: return not client.predicted.state.ruck.contested(), 1.0)
		check(waited, "client hears who won")
		check(client.predicted.state.ruck.ticks - client.predicted.state.ruck.won_at < cfg.release_ticks,
				"client knows before the ball is playable")
		cleanup()
		host = null
		client = null
		host_input.buttons = 0
		client_input.buttons = 0


## A client's punt leaves at once, and lands and bounces where they saw it land and bounce.
func test_kicks_agree_at_100_ms() -> void:
	check(await _connect_pair(100.0, 0.02), "connects")
	var s := host.sim.state
	for i in 14:
		s.players[i].pos = Vector2(-24 + (i % 7), 45 if i < 7 else -45)
	s.players[9].pos = Vector2(5, -20)
	BallRules.give(host.sim, 9, false)
	await _wait(0.5)
	client_input.buttons = InputFrame.PUNT
	await _wait(0.4)
	client.update_frame(1.0 / 60.0, 1.0)
	var marker := client.frame.kick_marker
	check(marker.is_finite(), "client sees the marker")
	client_input.buttons = 0
	var mine := client.predicted.state
	for i in 3:
		await tree.physics_frame
	check_eq(mine.ball.mode, BallState.Mode.KICK, "leaves at once on the client")
	check_eq(s.ball.mode, BallState.Mode.CARRIED, "before the host has heard")
	# Compare where each machine has the ball at the same tick.
	var seen: Dictionary[int, Vector2] = {}
	var worst := 0.0
	var landed := Vector2.INF
	var compared := 0
	for i in 170:
		await tree.physics_frame
		seen[mine.tick] = mine.ball.pos
		if s.ball.mode == BallState.Mode.KICK and seen.has(s.tick):
			worst = maxf(worst, seen[s.tick].distance_to(s.ball.pos))
			compared += 1
			if s.ball.bounces == 1 and not landed.is_finite():
				landed = s.ball.pos
	print("      kick compared for %d ticks, bounces included: worst difference %.2f m, landed %.2f m from the marker" % [
		compared, worst, landed.distance_to(marker)])
	check(compared > 60, "saw the flight")
	check(worst < 0.5, "both machines see the same kick")
	check(landed.distance_to(marker) < 1.5, "lands at the marker")


func test_conversion_is_fair_with_lag() -> void:
	for rtt: float in [100.0, 200.0]:
		check(await _connect_pair(rtt, 0.02), "connects")
		var kicker := 8
		host.sim.state.players[kicker].pos = Vector2(0, 32)
		await _wait(0.3)
		ConversionRules.begin(host.sim, 1, kicker, 2)
		var mine := client.predicted.state
		var kick := host.sim.state.set_kick
		var wanted := [25, 33]
		var stopped := -1.0
		for i in 400:
			var ours := mine.set_kick
			var on := false
			if mine.phase == MatchPhase.Id.CONVERSION and ours.stage == SetKick.Stage.AIM:
				on = ours.ticks + 1 in range(wanted[0], wanted[0] + 3)
			elif mine.phase == MatchPhase.Id.CONVERSION and ours.stage == SetKick.Stage.POWER:
				on = ours.ticks + 1 - ours.stage_at in range(wanted[1], wanted[1] + 3)
			client_input.buttons = InputFrame.ACTION if on else 0
			await tree.physics_frame
			if kick.stage == SetKick.Stage.POWER and stopped < 0.0:
				stopped = kick.stage_at
			if host.sim.state.stoppage.active():
				break
		print("      %d ms: aim pressed on tick %d, host used %d, call %s" % [
			rtt, wanted[0], stopped, Stoppage.Call.find_key(host.sim.state.stoppage.call_id)])
		check_eq(int(stopped), wanted[0], "aim judged when it was pressed")
		check_eq(host.sim.state.stoppage.call_id, Stoppage.Call.CONVERTED, "goes over")
		cleanup()
		host = null
		client = null
		client_input.buttons = 0


func test_penalty_choices_with_lag() -> void:
	for button: int in [InputFrame.ACTION, InputFrame.PUNT, InputFrame.DROP]:
		check(await _connect_pair(100.0, 0.02), "connects")
		RefereeRules.penalise(host.sim, Stoppage.Call.HIGH_LATE, 3, Vector2(5, 25))
		var mine := client.predicted.state
		var s := host.sim.state
		for i in 300:
			await tree.physics_frame
			if mine.phase == MatchPhase.Id.PENALTY:
				break
		check_eq(mine.phase, MatchPhase.Id.PENALTY, "client gets to choose")
		check_eq(mine.stoppage.offender, 3, "and knows who did it")
		client_input.stick = Vector2(0.9, 0.4)
		client_input.buttons = button
		for i in 25:
			await tree.physics_frame
		client_input.buttons = 0
		for i in 4:
			await tree.physics_frame
		var expected := MatchPhase.Id.CONVERSION if button == InputFrame.DROP else MatchPhase.Id.OPEN_PLAY
		check_eq(mine.phase, expected, "at once on the client")
		if button == InputFrame.PUNT:
			check_eq(mine.ball.mode, BallState.Mode.KICK, "kicked at once on the client")
		for i in 12:
			await tree.physics_frame
		check_eq(s.phase, expected, "same on the host")
		check_eq(s.ball.kind, mine.ball.kind, "same kick on the host")
		check(client.last_correction < 0.5, "no jump: %.2f" % client.last_correction)


func test_set_pieces_are_fair_with_lag() -> void:
	for rtt: float in [100.0, 200.0]:
		for next: Stoppage.Next in [Stoppage.Next.SCRUM, Stoppage.Next.LINEOUT]:
			check(await _connect_pair(rtt, 0.02), "connects")
			RefereeRules.blow(host.sim, Stoppage.Call.KNOCK_ON, 0, Vector2(25, 3), next)
			var mine := client.predicted.state
			var piece := host.sim.state.set_piece
			var lineout := next == Stoppage.Next.LINEOUT
			var learnt := -1
			var early_look := false
			for i in 500:
				var ours := mine.set_piece
				var on := false
				if SetPieceRules.is_set_piece(mine.phase):
					for cue in ([1] if lineout else [0, 1]):
						on = on or ours.ticks + 1 in range(ours.cues[cue], ours.cues[cue] + 3)
					if lineout and ours.picks[0] == SetPiece.Zone.BACK:
						early_look = early_look or ours.ticks <= ours.cues[0]
						learnt = ours.ticks if learnt < 0 else learnt
				client_input.buttons = InputFrame.ACTION if on else 0
				host_input.stick = Vector2.LEFT
				client_input.stick = Vector2.RIGHT
				await tree.physics_frame
				if SetPieceRules.is_set_piece(host.sim.state.phase) and not piece.contested():
					break
			for cue in ([1] if lineout else [0, 1]):
				check_eq(piece.press(1, cue), piece.cues[cue], "press %d judged when it was made" % cue)
			check_eq(piece.winner, 1, "the host never pressed")
			if lineout:
				check_eq(piece.picks, PackedInt32Array([SetPiece.Zone.BACK, SetPiece.Zone.FRONT]), "both choices count")
				check(not early_look, "client cannot see the host's choice early")
				check(learnt < piece.cues[1] - 12, "client sees the throw before the jump")
			print("      %d ms %s: client pressed on ticks %s for cues %s%s" % [rtt, Stoppage.Next.find_key(next).to_lower(),
					[piece.press(1, 0), piece.press(1, 1)], piece.cues, ", saw the throw %d ticks after it" % (learnt - piece.cues[0]) if lineout else ""])
			var heard := await _wait_until(func() -> bool: return not mine.set_piece.contested(), 1.0)
			check(heard, "client hears who won")
			check(mine.set_piece.ticks - mine.set_piece.won_at < host.sim.config.set_piece.release_ticks,
					"client knows before the ball is playable")
			cleanup()
			host = null
			client = null
			for source in [host_input, client_input]:
				source.buttons = 0
				source.stick = Vector2.ZERO


## Cuts the line without a goodbye, as a network drop would.
func _cut() -> void:
	client_session._api.multiplayer_peer.close()


func test_a_dropped_connection_comes_back() -> void:
	check(await _connect_pair(100.0, 0.02), "connects")
	var events: Array[String] = []
	for side: NetSession in [host_session, client_session]:
		var who := "host" if side == host_session else "client"
		side.interrupted.connect(func() -> void: events.append(who + " lost"))
		side.resumed.connect(func() -> void: events.append(who + " back"))
	RefereeRules.blow(host.sim, Stoppage.Call.START, 1, Vector2.ZERO)
	await _wait(2.0)
	client_input.stick = Vector2.DOWN
	_cut()
	check(await _wait_until(func() -> bool: return host_session.status == NetSession.Status.LOST, 4.5), "host notices")
	var tick := host.sim.state.tick
	var before := _host_player().pos
	check(await _wait_until(func() -> bool: return client_session.status == NetSession.Status.LOST, 4.5), "client notices")
	check_eq(host.sim.state.tick, tick, "match stands still")
	check(host_session.reconnect_seconds() <= 30, "countdown")
	var started := Time.get_ticks_msec()
	check(await _wait_until(func() -> bool: return host_session.status == NetSession.Status.ACTIVE \
			and client_session.status == NetSession.Status.ACTIVE, 10.0), "comes back")
	print("      reconnected %.1f s after the client noticed: %s" % [(Time.get_ticks_msec() - started) / 1000.0, events])
	check_eq(events.size(), 4, "each side lost it and got it back once")
	await _wait(0.5)
	check(host.sim.state.frozen > 0, "short pause to get ready")
	check(_host_player().pos.distance_to(before) < 0.01, "carries on from the same place")
	await _wait(2.5)
	check(_host_player().pos.y > before.y + 1.0, "client's stick works again")
	check(client.last_correction < 0.3, "and both agree: %.2f" % client.last_correction)
	check(end_reasons.is_empty(), "nobody was sent to the menu")


func test_waiting_for_a_lost_connection_ends() -> void:
	check(await _connect_pair(0.0, 0.0), "connects")
	host_session._lose_connection()
	client_session.leave()
	host_session._lost_at_ms -= NetSession.RECONNECT_MS - 500.0
	check(await _wait_until(func() -> bool: return end_reasons.has("host"), 2.0), "gives up")
	check_eq(end_reasons.get("host", ""), "The connection was lost", "host is told")


func test_a_stranger_cannot_join_a_match_in_progress() -> void:
	check(await _connect_pair(0.0, 0.0), "connects")
	var early := NetSession.new()
	add_node(early)
	early.ended.connect(func(r: String) -> void: end_reasons["early"] = r)
	early.join(EnetBackend.new(port), 1, "127.0.0.1")
	check(await _wait_until(func() -> bool: return end_reasons.has("early"), 4.0), "turned away while playing")
	check("busy" in end_reasons.get("early", ""), "told why: %s" % [end_reasons])
	check_eq(host_session.status, NetSession.Status.ACTIVE, "the match is not disturbed")
	client_session.process_mode = Node.PROCESS_MODE_DISABLED
	host_session._lose_connection()
	var third := NetSession.new()
	add_node(third)
	third.ended.connect(func(r: String) -> void: end_reasons["third"] = r)
	third.join(EnetBackend.new(port), 1, "127.0.0.1")
	check(await _wait_until(func() -> bool: return end_reasons.has("third"), 4.0), "turned away")
	check_eq(end_reasons.get("third", ""), "The host is in the middle of a match", "and told why")
	check_eq(host_session.status, NetSession.Status.LOST, "host still waits for the right person")
