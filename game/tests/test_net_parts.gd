extends TestCase


func _frames(from: int, to: int, buttons: int = 0) -> Array[InputFrame]:
	var out: Array[InputFrame] = []
	for seq in range(from, to + 1):
		var f := input(Vector2.RIGHT, buttons)
		f.seq = seq
		out.append(f)
	return out


func test_input_round_trip() -> void:
	var sent := _frames(5, 9, InputFrame.SPRINT)
	var got := InputCodec.decode(InputCodec.encode(sent, 42))
	check_eq(got.size(), 5, "count")
	check_eq(got[0].seq, 5, "first seq")
	check_eq(got[4].move(), sent[4].move(), "stick")
	check(got[4].held(InputFrame.SPRINT), "button")


func test_bad_input_packets_are_ignored() -> void:
	check_eq(InputCodec.decode(PackedByteArray()).size(), 0, "empty")
	check_eq(InputCodec.decode(PackedByteArray([1, 2, 3])).size(), 0, "short")
	var data := InputCodec.encode(_frames(5, 9), 42)
	check_eq(InputCodec.decode(data.slice(0, -1)).size(), 0, "truncated")
	data.encode_u8(8, 255)
	check_eq(InputCodec.decode(data).size(), 0, "lying count")


func test_snapshot_round_trip() -> void:
	var sim := MatchSim.new(sevens())
	sim.state.tick = 1234
	sim.state.controlled = [3, 9]
	sim.state.players[9].vel = Vector2(-9.5, 3.25)
	sim.state.players[9].stamina = 0.4
	sim.state.players[9].exhausted = true
	sim.state.players[9].start_action(PlayerState.Action.DOWN, 33)
	sim.state.scores = [10, 5]
	sim.state.pass_side = [-1, 1]
	sim.state.ball.mode = BallState.Mode.PASS
	sim.state.ball.last_team = 1
	sim.state.ball.receiver = 9
	sim.state.ball.vel = Vector2(20.5, -3)
	RefereeRules.blow(sim, Stoppage.Call.KNOCK_ON, 1, Vector2(4, -20))
	sim.state.pass_side = [-1, 1]
	sim.state.phase = MatchPhase.Id.RUCK
	var ruck := sim.state.ruck
	ruck.begin(1, Vector2(-3.5, 12.25))
	ruck.ticks = 300
	ruck.balance = -0.625
	ruck.winner = 0
	ruck.won_at = 130
	ruck.alone = 7
	ruck.last_press = [98, 126]
	ruck.last_good = [0, 1]
	sim.state.kick_kind = [2, 0]
	sim.state.kick_ticks = [31, 0]
	var kicked := sim.state.ball
	kicked.kind = BallState.Kick.DROP
	kicked.z = 7.25
	kicked.up = -11.5
	kicked.bounces = 2
	kicked.kicker = 8
	kicked.kicked_from = Vector2(3, 4.5)
	kicked.kick_seed = 60000
	kicked.in_goal_by = 1
	sim.state.stoppage.next = Stoppage.Next.CONVERSION
	var kick := sim.state.set_kick
	kick.begin(1, 9, Vector2(8, 20))
	kick.ticks = 412
	kick.next_stage(SetKick.Stage.POWER)
	kick.aim = -0.125
	kick.points = 3
	sim.state.stoppage.offender = 12
	sim.state.players[9].offside = true
	var off := sim.state.offside
	off.kind = OffsideState.Kind.RUCK
	off.team = 1
	off.line = -7.5
	off.from = Vector2(2, 6)
	off.holder = 4
	var piece := sim.state.set_piece
	piece.team = 1
	piece.mark = Vector2(-25, 13.5)
	piece.ticks = 171
	piece.winner = 0
	piece.won_at = 150
	piece.cues = [90, 135]
	piece.presses = [0, 131, 0, 140]
	piece.picks = [2, 0]
	sim.state.stats = [1, 2, 3, 4, 5, 6, 7, 8]
	sim.state.half = 2
	sim.state.clock = 25201
	sim.state.clock_on = true
	sim.state.half_ticks = 36000
	sim.state.first_kicker = 1
	sim.state.break_ticks = 700
	sim.state.ready = [0, 1]
	sim.state.frozen = 90
	var data := SnapshotCodec.encode(sim.state, 77)
	check(data.size() < 350, "snapshot is %d bytes" % data.size())
	var snap := SnapshotCodec.decode(data, 7)
	check_eq(snap.acked_seq, 77, "ack")
	check_eq(snap.state.tick, 1234, "tick")
	check_eq(snap.state.controlled, sim.state.controlled, "controlled")
	var p := snap.state.players[9]
	check_near(p.pos.distance_to(sim.state.players[9].pos), 0.0, 0.01, "position")
	check_near(p.vel.x, -9.5, 0.01, "velocity")
	check_near(p.stamina, 0.4, 0.001, "stamina")
	check_near(angle_difference(p.facing, PI * 0.5), 0.0, 0.02, "facing")
	check(p.exhausted, "exhausted")
	check_eq([p.action, p.action_ticks], [PlayerState.Action.DOWN, 33], "action")
	check_eq(snap.state.scores, sim.state.scores, "scores")
	check_eq(snap.state.pass_side, sim.state.pass_side, "pass side")
	var b := snap.state.ball
	check_eq([b.mode, b.last_team, b.receiver, b.holder], [BallState.Mode.PASS, 1, 9, -1], "ball")
	check(b.vel.distance_to(Vector2(20.5, -3)) < 0.01, "ball velocity")
	var stop := snap.state.stoppage
	check_eq([stop.call_id, stop.team, stop.ticks_left, stop.mark], [Stoppage.Call.KNOCK_ON, 1, 150, Vector2(4, -20)], "stoppage")
	check_eq([b.kind, b.z, b.up, b.bounces, b.kicker, b.kicked_from, b.kick_seed, b.in_goal_by],
			[BallState.Kick.DROP, 7.25, -11.5, 2, 8, Vector2(3, 4.5), 60000, 1], "kicked ball")
	check_eq([snap.state.kick_kind, snap.state.kick_ticks], [sim.state.kick_kind, sim.state.kick_ticks], "kick being held")
	var k := snap.state.set_kick
	check_eq([stop.next, k.team, k.kicker, k.spot, k.ticks, k.stage, k.stage_at],
			[Stoppage.Next.CONVERSION, 1, 9, Vector2(8, 20), 412, SetKick.Stage.POWER, 412], "set kick")
	check_near(k.aim, -0.125, 0.0001, "aim")
	var o := snap.state.offside
	check_eq([k.points, stop.offender, p.offside, snap.state.players[8].offside], [3, 12, true, false], "penalty")
	check_eq([o.kind, o.team, o.line, o.from, o.holder], [OffsideState.Kind.RUCK, 1, -7.5, Vector2(2, 6), 4], "offside")
	var sp := snap.state.set_piece
	check_eq([sp.team, sp.mark, sp.ticks, sp.winner, sp.won_at, sp.cues, sp.presses, sp.picks],
			[1, Vector2(-25, 13.5), 171, 0, 150, piece.cues, piece.presses, piece.picks], "set piece")
	var m := snap.state
	check_eq([m.stats, m.half, m.clock, m.clock_on, m.half_ticks, m.first_kicker, m.break_ticks, m.ready, m.frozen],
			[sim.state.stats, 2, 25201, true, 36000, 1, 700, PackedInt32Array([0, 1]), 90], "match flow")
	var r := snap.state.ruck
	check_eq([snap.state.phase, r.team, r.mark, r.ticks, r.winner, r.won_at, r.alone, r.last_press, r.last_good],
			[MatchPhase.Id.RUCK, 1, ruck.mark, 300, 0, 130, 7, ruck.last_press, ruck.last_good], "ruck")
	check_near(r.balance, -0.625, 0.001, "ruck balance")
	check(SnapshotCodec.decode(data.slice(0, 40), 7) == null, "truncated snapshot is rejected")


func test_buffer_plays_inputs_in_order_and_ignores_repeats() -> void:
	var b := InputBuffer.new(2, 8)
	b.add(_frames(1, 3))
	b.add(_frames(2, 4))
	for expected in range(1, 5):
		b.consume()
		check_eq(b.acked_seq, expected, "ack")
	b.add(_frames(1, 4))
	check_eq(b.size(), 0, "old inputs are ignored")


func test_buffer_repeats_last_input_when_late() -> void:
	var b := InputBuffer.new(1, 8)
	b.add(_frames(1, 1, InputFrame.SPRINT))
	b.consume()
	var again := b.consume()
	check(again.held(InputFrame.SPRINT), "keeps doing the same thing")
	check_eq(b.acked_seq, 1, "does not acknowledge what it has not seen")
	check_eq(b.starved_ticks, 1, "counts it")


func test_buffer_trims_but_keeps_presses() -> void:
	var b := InputBuffer.new(1, 4)
	var frames := _frames(1, 10)
	frames[3].buttons = InputFrame.LEFT
	b.add(frames)
	var used := b.consume()
	check_eq(b.size(), 4, "trimmed to the limit")
	check(used.held(InputFrame.LEFT), "a press inside the dropped ticks still counts")


func test_buffer_recovers_after_an_outage() -> void:
	var b := InputBuffer.new(2, 8)
	b.add(_frames(1, 3))
	b.consume()
	b.add(_frames(1000, 1003))
	b.consume()
	check_eq(b.acked_seq, 1000, "resumes from the new inputs")


func test_conditioner_delays_and_drops() -> void:
	var c := LinkConditioner.new()
	c.seed_random(1)
	c.round_trip_ms = 100.0
	c.push(&"x", PackedByteArray([1]), false, 0.0)
	check_eq(c.pop_due(&"x", 49.0).size(), 0, "not yet")
	check_eq(c.pop_due(&"x", 50.0).size(), 1, "half the round trip")
	c.loss = 0.5
	for i in 1000:
		c.push(&"x", PackedByteArray([1]), false, 100.0)
	check_near(c.pop_due(&"x", 1000.0).size(), 500, 60, "about half survive")


func test_conditioner_never_loses_or_reorders_reliable() -> void:
	var c := LinkConditioner.new()
	c.seed_random(2)
	c.round_trip_ms = 100.0
	c.loss = 0.5
	for i in 100:
		c.push(&"x", PackedByteArray([i]), true, i)
	var got := c.pop_due(&"x", 5000.0)
	check_eq(got.size(), 100, "all arrive")
	for i in got.size():
		if got[i].data[0] != i:
			check(false, "out of order at %d" % i)
			return


func test_addresses() -> void:
	check_eq(EnetBackend.parse_target(" 10.0.0.2 ", 7777), {"host": "10.0.0.2", "port": 7777}, "default port")
	check_eq(EnetBackend.parse_target("example.com:9000", 7777), {"host": "example.com", "port": 9000}, "port")
	for bad: String in ["", "a b", "1.2.3.4:x", "1.2.3.4:99999", ":7777"]:
		check_eq(EnetBackend.parse_target(bad, 7777), {}, "rejects '%s'" % bad)
