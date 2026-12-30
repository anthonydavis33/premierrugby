extends TestCase


func _step(sim: MatchSim, a: InputFrame, b: InputFrame, ticks: int) -> void:
	var inputs: Array[InputFrame] = [a, b]
	for i in ticks:
		sim.step(inputs)


func test_config_is_valid() -> void:
	check_eq(sevens().validate(), "", "validate")
	var broken: MatchConfig = sevens().duplicate()
	broken.team_size = 15
	check(broken.validate() != "", "a team size that does not match the formation is rejected")
	check(broken.fingerprint() != sevens().fingerprint(), "changed config changes the fingerprint")


func test_fingerprint_sees_nested_tuning() -> void:
	var a: MatchConfig = sevens().duplicate()
	a.movement = a.movement.duplicate()
	check_eq(a.fingerprint(), sevens().fingerprint(), "identical copy")
	a.movement.sprint_speed += 0.1
	check(a.fingerprint() != sevens().fingerprint(), "nested change is noticed")


func test_formation_sides() -> void:
	var sim := MatchSim.new(sevens())
	check_eq(sim.state.players.size(), 14, "player count")
	for i in 14:
		check(sim.state.players[i].pos.dot(MatchSim.attack_dir(sim.state.team_of(i))) < 0.0,
				"player %d starts in their own half" % i)


func test_jog_and_sprint_speed() -> void:
	var cfg := sevens().movement
	var sim := MatchSim.new(sevens())
	_step(sim, input(Vector2.UP), input(Vector2.ZERO), 30)
	check_near(sim.state.players[0].vel.length(), cfg.jog_speed, 0.05, "jog speed")
	_step(sim, input(Vector2.UP, InputFrame.SPRINT), input(Vector2.ZERO), 30)
	check_near(sim.state.players[0].vel.length(), cfg.sprint_speed, 0.05, "sprint speed")


func test_diagonal_and_oversized_sticks_are_not_faster() -> void:
	var f := InputFrame.new()
	f.stick_x = 127
	f.stick_y = 127
	check_near(f.move().length(), 1.0, 0.001, "stick length")


func test_stamina_runs_out_and_locks_sprint() -> void:
	var cfg := sevens().movement
	var p := PlayerState.new()
	var ticks := 0
	while not p.exhausted and ticks < 6000:
		PlayerMotor.step(p, Vector2.RIGHT, true, cfg, MatchSim.DT)
		ticks += 1
	check_near(ticks * MatchSim.DT, 1.0 / cfg.sprint_drain, 0.1, "seconds of sprint")
	for i in 60:
		PlayerMotor.step(p, Vector2.RIGHT, true, cfg, MatchSim.DT)
	check(p.exhausted, "still exhausted a second later")
	check_near(p.vel.length(), cfg.jog_speed, 0.05, "slowed to a jog")
	var rest := int(cfg.recover_threshold / cfg.idle_regen * 60.0) + 10
	for i in rest:
		PlayerMotor.step(p, Vector2.ZERO, false, cfg, MatchSim.DT)
	PlayerMotor.step(p, Vector2.RIGHT, true, cfg, MatchSim.DT)
	check(not p.exhausted, "can sprint again after resting")


func test_only_the_controlled_player_moves() -> void:
	var sim := MatchSim.new(sevens())
	var before := sim.state.players[3].pos
	_step(sim, input(Vector2.UP), input(Vector2.ZERO), 20)
	check_eq(sim.state.players[3].pos, before, "teammate")
	check(sim.state.players[0].pos != sevens().formation.spot_for(0, 0), "controlled player moved")


func test_switch_goes_in_the_held_direction() -> void:
	var sim := MatchSim.new(sevens())
	_step(sim, input(Vector2.RIGHT, InputFrame.LEFT), input(Vector2.ZERO), 1)
	check_eq(sim.state.controlled[0], 1, "next player to the right")


func test_holding_switch_only_switches_once() -> void:
	var sim := MatchSim.new(sevens())
	_step(sim, input(Vector2.RIGHT, InputFrame.LEFT), input(Vector2.ZERO), 10)
	check_eq(sim.state.controlled[0], 1, "one switch per press")


func test_switch_with_nobody_there_does_nothing() -> void:
	var sim := MatchSim.new(sevens())
	_step(sim, input(Vector2.LEFT, InputFrame.LEFT), input(Vector2.ZERO), 1)
	check_eq(sim.state.controlled[0], 0, "no teammate to the left")


func test_switch_without_direction_picks_nearest() -> void:
	var sim := MatchSim.new(sevens())
	_step(sim, input(Vector2.ZERO, InputFrame.LEFT), input(Vector2.ZERO), 1)
	check_eq(sim.state.controlled[0], 2, "nearest the ball, which is at the centre spot")


func test_switch_never_leaves_the_team() -> void:
	var sim := MatchSim.new(sevens())
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 400:
		var stick := Vector2.from_angle(rng.randf() * TAU)
		var press := InputFrame.LEFT if i % 2 == 0 else 0
		_step(sim, input(stick, press), input(-stick, press), 1)
		if sim.state.team_of(sim.state.controlled[0]) != 0 or sim.state.team_of(sim.state.controlled[1]) != 1:
			check(false, "controlled a player on the other team")
			return
	check(true, "")


func test_players_stay_on_the_grass() -> void:
	var sim := MatchSim.new(sevens())
	_step(sim, input(Vector2(-1, -1)), input(Vector2(1, 1)), 1800)
	var limit := sevens().pitch.half_extents_with_runoff()
	check_eq(sim.state.players[0].pos, -limit, "corner")


func test_bodies_do_not_overlap() -> void:
	var sim := MatchSim.new(sevens())
	sim.state.players[7].pos = sim.state.players[0].pos + Vector2(0.2, 0)
	_step(sim, input(Vector2.ZERO), input(Vector2.ZERO), 5)
	var gap := sim.state.players[7].pos.distance_to(sim.state.players[0].pos)
	check(gap >= sevens().movement.body_radius * 2.0 - 0.01, "pushed apart, gap %.2f" % gap)


func test_which_phases_exist_so_far() -> void:
	var sim := MatchSim.new(sevens())
	for id: MatchPhase.Id in MatchPhase.Id.values():
		check_eq(sim.has_phase(id), id in [MatchPhase.Id.OPEN_PLAY, MatchPhase.Id.RUCK, MatchPhase.Id.KICKOFF, MatchPhase.Id.CONVERSION,
				MatchPhase.Id.PENALTY, MatchPhase.Id.SCRUM, MatchPhase.Id.LINEOUT,
				MatchPhase.Id.HALF_TIME, MatchPhase.Id.FULL_TIME], MatchPhase.Id.find_key(id))
