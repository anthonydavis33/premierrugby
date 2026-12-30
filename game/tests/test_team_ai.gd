extends TestCase
## Red (team 0) attacks up (-y), so Blue defends the top.

var sim: MatchSim


func _start(red_ball: bool = true) -> void:
	sim = MatchSim.new(sevens())
	RefereeRules.blow(sim, Stoppage.Call.START, 0 if red_ball else 1, Vector2.ZERO)
	while sim.state.stoppage.active():
		_step(InputFrame.new(), InputFrame.new())


func _step(red: InputFrame, blue: InputFrame, ticks: int = 1) -> void:
	var frames: Array[InputFrame] = [red, blue]
	for i in ticks:
		sim.step(frames)


func _pos(i: int) -> Vector2:
	return sim.state.players[i].pos


func _still() -> InputFrame:
	return InputFrame.new()


func test_defence_forms_a_line_with_one_cover() -> void:
	_start()
	_step(_still(), _still(), 240)
	var ball := sim.state.ball.pos
	var in_line := 0
	var deep := 0
	var xs: Array[float] = []
	for i: int in sim.state.members(1):
		if i == sim.state.controlled[1]:
			continue
		var depth := ball.y - _pos(i).y
		if absf(depth - sim.config.ai.line_gap) < 1.0:
			in_line += 1
			xs.append(_pos(i).x)
		elif depth > 12.0:
			deep += 1
	check(in_line >= 4, "%d in the line" % in_line)
	check(deep <= 1 and in_line + deep == 6, "the other one covers, %d deep" % deep)
	check(xs.max() - xs.min() > 22.0, "line is spread across the pitch")


func test_defence_does_not_retreat_from_a_walking_carrier() -> void:
	_start()
	_step(_still(), _still(), 200)
	var line_y := INF
	for i: int in sim.state.members(1):
		line_y = minf(line_y, absf(_pos(i).y))
	_step(input(Vector2(0, -0.4)), _still(), 60)
	var held := 0
	for i: int in sim.state.members(1):
		if _pos(i).y > sim.state.ball.pos.y - sim.config.ai.line_gap - 0.5:
			held += 1
	check(held >= 4, "%d held their ground" % held)


func test_ai_tackles_only_when_run_at() -> void:
	# One Blue defender, the rest parked. Blue's person is far away too.
	for offset: float in [0.0, 2.5]:
		sim = MatchSim.new(sevens())
		for i in 14:
			sim.state.players[i].pos = Vector2(-20 + (i % 7) * 6, 55 if i < 7 else 50)
		sim.state.players[0].pos = Vector2(offset, 6)
		sim.state.players[9].pos = Vector2(0, -2)
		sim.state.controlled[1] = 7
		BallRules.give(sim, 0, false)
		sim.switch_lock[1] = 1000  # Keep the person out of it.
		var tackled := false
		for n in 80:
			# Hold the defender's side position still, so only the run at them is tested.
			if sim.state.players[9].is_free():
				sim.state.players[9].pos.x = 0.0
			_step(input(Vector2.UP, InputFrame.SPRINT), _still())
			tackled = tackled or sim.state.ball.mode == BallState.Mode.LOOSE
		check_eq(tackled, offset == 0.0, "carrier %.1f m to the side" % offset)


func test_nearest_teammate_fetches_a_loose_ball() -> void:
	_start()
	BallRules.drop(sim, Vector2(0, 3), Vector2.ZERO)
	# Both people wander off; the ball must not be left lying there.
	sim.state.players[sim.state.controlled[0]].pos = Vector2(-24, 40)
	sim.state.players[sim.state.controlled[1]].pos = Vector2(-24, -40)
	var ticks := 0
	while sim.state.ball.mode == BallState.Mode.LOOSE and ticks < 300:
		_step(_still(), _still())
		ticks += 1
	check(ticks < 120, "picked up after %d ticks" % ticks)
	check_eq(sim.state.controlled[sim.state.ball.last_team], sim.state.ball.holder, "control follows the ball")


func test_only_one_each_goes_for_a_loose_ball() -> void:
	_start()
	_step(_still(), _still(), 60)
	BallRules.drop(sim, Vector2(0, 2), Vector2.ZERO)
	for n in 60:
		if sim.state.ball.mode != BallState.Mode.LOOSE:
			break
		_step(_still(), _still())
	for team in 2:
		var near := 0
		for i: int in sim.state.members(team):
			if _pos(i).distance_to(sim.state.ball.pos) < 2.0:
				near += 1
		check(near <= 2, "team %d has %d players on the ball" % [team, near])


func test_support_runner_follows_the_carrier() -> void:
	_start()
	sim.state.controlled[1] = 13
	_step(input(Vector2.DOWN), _still(), 30)
	_step(_still(), _still(), 90)
	var carrier := sim.state.ball.holder
	var close := 0
	for i: int in sim.state.members(0):
		var behind := _pos(i).y - _pos(carrier).y
		if i != carrier and absf(_pos(i).x - _pos(carrier).x) < 1.5 and behind > 2.0 and behind < 7.0:
			close += 1
	check_eq(close, 1, "one support runner behind the carrier")


func test_a_pass_skips_the_support_runner() -> void:
	_start()
	_step(_still(), _still(), 90)
	var carrier := sim.state.ball.holder
	_step(input(Vector2.ZERO, InputFrame.RIGHT), _still())
	_step(_still(), _still())
	check(_pos(sim.state.ball.receiver).x > _pos(carrier).x + 2.0, "goes to the line")


func test_switches_when_beaten_but_not_when_close() -> void:
	_start()
	var mine := sim.state.controlled[1]
	_step(_still(), _still(), 60)
	check_eq(sim.state.controlled[1], mine, "no switch while in front of the carrier")
	sim.state.players[mine].pos = sim.state.ball.pos + Vector2(6, 9)
	_step(_still(), _still())
	var now := sim.state.controlled[1]
	check(now != mine, "beaten player is swapped")
	check(_pos(now).y < sim.state.ball.pos.y, "for one who is goal side")


func test_no_automatic_switch_right_after_a_manual_one() -> void:
	_start()
	_step(_still(), _still(), 60)
	_step(_still(), input(Vector2.ZERO, InputFrame.LEFT))
	var chosen := sim.state.controlled[1]
	sim.state.players[chosen].pos = sim.state.ball.pos + Vector2(6, 9)
	_step(_still(), _still(), 10)
	check_eq(sim.state.controlled[1], chosen, "their choice stands for a moment")
	_step(_still(), _still(), sim.config.ai.switch_lock_ticks)
	check(sim.state.controlled[1] != chosen, "then the game helps")


func test_switches_when_the_ball_is_passed_far_away() -> void:
	_start()
	var mine := sim.state.controlled[1]
	sim.state.players[mine].pos = Vector2(-22, -6)
	_step(input(Vector2.ZERO, InputFrame.RIGHT), _still(), 14)
	for n in 90:
		if sim.state.ball.mode == BallState.Mode.CARRIED:
			break
		_step(_still(), _still())
	check(sim.state.controlled[1] != mine, "nearer defender given")
	check(_pos(sim.state.controlled[1]).distance_to(sim.state.ball.pos) < 12.0, "who is close to the catcher")


## The milestone's goal: the match keeps its shape instead of everyone chasing the ball.
func test_shape_holds_over_a_match() -> void:
	sim = MatchSim.new(sevens())
	sim.begin_match()
	var bots := [BotPlayer.new(0, load("res://config/bot.tres"), 21), BotPlayer.new(1, load("res://config/bot.tres"), 22)]
	var ticks := 0
	var crowd := 0
	var goal_side := 0
	var widths := [0.0, 0.0]
	for n in 10800:
		_step(bots[0].think(sim), bots[1].think(sim))
		var ball := sim.state.ball
		if sim.state.stoppage.active() or sim.state.phase != MatchPhase.Id.OPEN_PLAY:
			continue
		ticks += 1
		var attack := MatchSim.attack_dir(ball.last_team)
		for team in 2:
			var lo := INF
			var hi := -INF
			for i: int in sim.state.members(team):
				lo = minf(lo, _pos(i).x)
				hi = maxf(hi, _pos(i).x)
				if i != ball.holder and _pos(i).distance_to(ball.pos) < 4.0:
					crowd += 1
				if team != ball.last_team and (_pos(i) - ball.pos).dot(attack) > 0.0:
					goal_side += 1
			widths[0 if team == ball.last_team else 1] += hi - lo
	print("      near the ball %.1f, goal side %.1f of 7, width %.0f m attack %.0f m defence, score %s" % [
		float(crowd) / ticks, float(goal_side) / ticks, widths[0] / ticks, widths[1] / ticks, sim.state.scores])
	check(float(crowd) / ticks < 2.5, "players do not crowd the ball")
	check(float(goal_side) / ticks > 3.5, "most defenders stay between the ball and the line")
	check(widths[0] / ticks > 24.0 and widths[1] / ticks > 24.0, "both teams use the width")


func test_does_not_hand_over_a_defender_about_to_be_hit() -> void:
	sim = MatchSim.new(sevens())
	for i in 14:
		sim.state.players[i].pos = Vector2(-20 + (i % 7) * 6, 55 if i < 7 else 50)
	sim.state.players[0].pos = Vector2(0, 2)
	sim.state.players[9].pos = Vector2(0, -2)
	sim.state.controlled[1] = 7
	BallRules.give(sim, 0, false)
	_step(input(Vector2.UP, InputFrame.SPRINT), _still(), 5)
	check_eq(sim.state.controlled[1], 7, "4 m away is too late to take over")
