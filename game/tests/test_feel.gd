extends TestCase
## Effects, sound, tips and settings. None of this may change the match.

const T := MatchEvents.Type

var sim: MatchSim
var frame: ViewFrame
var events: MatchEvents


func _setup() -> void:
	sim = MatchSim.new(sevens())
	for i in 14:
		sim.state.players[i].pos = Vector2(-20, 40 - i * 2) if i < 7 else Vector2(20, -40 + i)
	sim.state.players[0].pos = Vector2.ZERO
	sim.state.controlled[0] = 0
	frame = ViewFrame.new(7, 0)
	events = MatchEvents.new()


## The types seen since the last call.
func _look(delta: float = 0.3) -> Array:
	var s := sim.state
	frame.copy_official(s)
	frame.controlled = s.controlled[0]
	frame.copy_ruck(s, 1.0)
	frame.copy_set_piece(sim, s, 1.0)
	frame.copy_kicks(sim, InputFrame.new(), 1.0)
	for i in 14:
		frame.positions[i] = s.players[i].pos
		frame.facings[i] = s.players[i].facing
		frame.copy_status(i, s.players[i])
	frame.ball_holder = s.ball.holder
	frame.ball_mode = s.ball.mode
	frame.ball_height = s.ball.height()
	frame.ball_pos = s.ball.pos
	return events.update(frame, sim.config, delta)


func _types(list: Array) -> Array:
	return list.map(func(e: MatchEvents.Event) -> int: return e.type)


func test_events_from_play() -> void:
	_setup()
	BallRules.give(sim, 0, false)
	check_eq(_look().size(), 0, "nothing on the first frame")
	check_eq(_look().size(), 0, "nothing while nothing happens")
	sim.state.players[1].pos = Vector2(8, 3)
	BallRules.throw_pass(sim, 1, false)
	var seen := _look()
	check_eq(_types(seen), [T.PASS], "pass")
	check(seen[0].mine and seen[0].who == 0, "by the player we control")
	BallRules.give(sim, 1, true)
	check_eq(_types(_look()), [T.CATCH], "catch")

	sim.state.players[7].pos = sim.state.players[1].pos + Vector2(1, 0)
	sim.state.players[7].start_action(PlayerState.Action.BIG_HIT, 5)
	_look()
	sim.state.players[1].start_action(PlayerState.Action.DOWN, 60)
	seen = _look()
	check_eq(_types(seen), [T.TACKLE], "tackle")
	check(seen[0].strong and seen[0].other == 7, "a big hit, and by whom")
	sim.state.players[7].start_action(PlayerState.Action.DOWN, 60)
	check_eq(_look(0.02).size(), 0, "one tackle, although both go down")


func test_bounces_are_seen_at_any_frame_rate() -> void:
	for draws: int in [1, 2, 3]:
		_setup()
		var ball := sim.state.ball
		ball.mode = BallState.Mode.KICK
		ball.kind = BallState.Kick.PUNT
		ball.last_team = 0
		ball.z = 6.0
		ball.vel = Vector2(3, 0)
		var bounces := 0
		for i in 90:
			KickRules.fly(ball, sim.config.kick, false)
			for n in draws:
				bounces += _types(_look(1.0 / 60.0 / draws)).count(T.BOUNCE)
		check(bounces >= 1, "%d frames a tick: %d" % [draws, bounces])


func test_events_from_the_referee() -> void:
	_setup()
	BallRules.give(sim, 0, false)
	_look()
	RefereeRules.blow(sim, Stoppage.Call.TRY, 1, Vector2.ZERO, Stoppage.Next.CONVERSION)
	var seen := _look()
	check_eq(_types(seen), [T.TRY], "try")
	check_eq([seen[0].team, seen[0].mine], [1, false], "theirs")
	check_eq(_look().size(), 0, "once")
	_setup()
	sim.state.clock_on = true
	sim.state.clock = sim.state.half_ticks - 1
	_look()
	sim.state.clock += 1
	check_eq(_types(_look()), [T.TIME_UP], "horn")
	RefereeRules.blow(sim, Stoppage.Call.KNOCK_ON, 1, Vector2.ZERO, Stoppage.Next.SCRUM)
	check_eq(_types(_look()), [T.WHISTLE, T.LONG_WHISTLE], "long whistle to end the half")


func test_tips_fit_and_run_out() -> void:
	_setup()
	var pitch := sim.config.pitch
	BallRules.give(sim, 0, false)
	_look()
	check_eq(Coach.situation(frame, pitch), "carry", "with the ball")
	sim.state.players[0].pos = Vector2(0, -52)
	_look()
	check_eq(Coach.situation(frame, pitch), "goal", "over their line")
	BallRules.give(sim, 7, false)
	_look()
	check_eq(Coach.situation(frame, pitch), "defend", "they have it")
	for key in ["kickoff", "receive", "carry", "goal", "defend", "ruck", "base", "scrum", "lineout", "penalty", "convert", "offside", "last"]:
		check(Coach.TIPS.has(key) and not str(Coach.TIPS[key][1]).is_empty(), key + " has a tip")

	var before := MenuSettings.current
	MenuSettings.current = MenuSettings.new()
	var hud: MatchHud = load("res://scenes/match.tscn").instantiate().get_node("HUD")
	var coach: Coach = hud.get_node("Coach")
	hud.get_parent().remove_child(hud)
	add_node(hud)
	var shown := 0
	for n in 4:
		coach.show_state(frame, pitch, 0.1)
		shown += int(coach.visible)
		coach.show_state(frame, pitch, 10.0)
		coach.show_state(ViewFrame.new(7, 0), pitch, 0.1)
	check_eq(shown, Coach.TIMES, "each tip only appears this often")
	MenuSettings.current = before


func test_prompts_name_one_device() -> void:
	var was := Prompts.using_pad
	Prompts.using_pad = true
	check_eq(Prompts.text("LB / Q or RB / E, A / Space, Esc / Back"), "LB or RB, A, Back", "gamepad")
	Prompts.using_pad = false
	check_eq(Prompts.text("LB / Q or RB / E, A / Space, Esc / Back"), "Q or E, Space, Esc", "keyboard")
	Prompts.using_pad = was


func test_feel_settings_are_remembered() -> void:
	var path := "user://test_feel_%d.cfg" % OS.get_process_id()
	var a := MenuSettings.new()
	a.shake = MenuSettings.next_amount(a.shake)
	a.rumble = 0.0
	a.sound = 0.4
	a.save_to(path)
	a.tips_path = path
	a.address = "launch option"
	a.count_tip("ruck")
	var b := MenuSettings.new()
	b.load_from(path)
	check_eq([b.shake, b.rumble, b.sound, b.tips_seen, b.address], [0.7, 0.0, 0.4, {"ruck": 1}, "127.0.0.1"], "same after a restart")
	b.toggle_tips()
	b.toggle_tips()
	check_eq(b.tips_seen, {}, "tips start again when turned back on")
	DirAccess.remove_absolute(path)


func test_every_pose_and_sound_exists() -> void:
	var sheet: Texture2D = load("res://art/player.png")
	check_eq(sheet.get_size(), Vector2(PlayerPoses.columns() * 32, 256), "the sheet matches PlayerPoses. Run tools/make_art.ps1")
	check_eq(PlayerPoses.LENGTHS.size(), PlayerPoses.Anim.size(), "every animation has a length")
	var code := FileAccess.get_file_as_string("res://src/feel/match_feel.gd")
	var names := RegEx.create_from_string("_sound\\.play\\(\"(\\w+)\"")
	var found := names.search_all(code)
	check(found.size() > 12, "found the sounds")
	for m in found:
		check(ResourceLoader.exists("res://audio/%s.wav" % m.get_string(1)), m.get_string(1))


func test_officials_follow_play_and_signal() -> void:
	_setup()
	var officials := Officials.new()
	var on := Node2D.new()
	add_node(on)
	add_node(officials)
	officials.setup(sim.config.pitch, on)
	var a := PlayerPoses.Anim
	BallRules.give(sim, 0, false)
	for half: int in [1, 2]:
		sim.state.half = half
		sim.state.stoppage.ticks_left = 0
		sim.state.players[0].pos = Vector2(10, 0)
		_look()
		officials.show_state(frame.on_screen(), 0.016)
		sim.state.players[0].pos = Vector2(10, -30)
		for i in 400:
			_look(0.016)
			officials.show_state(frame.on_screen(), 0.016)
		var ball := frame.on_screen().ball_pos
		var gap := officials.referee.pos_m.distance_to(ball)
		check(gap > 2.0 and gap < 11.0, "referee near the ball in half %d: %.1f m" % [half, gap])
		for judge in officials.judges:
			check(absf(judge.pos_m.x) > 25.0 and absf(judge.pos_m.y - ball.y) < 1.5, "touch judge level, off the pitch")
	sim.state.half = 1
	_look()
	officials.show_state(frame, 0.016)
	frame.ball_pos = Vector2(25, 0)
	RefereeRules.blow(sim, Stoppage.Call.INTO_TOUCH, 0, Vector2(25, 0), Stoppage.Next.LINEOUT)
	frame.copy_official(sim.state)
	officials.show_state(frame, 0.016)
	check_eq([officials.referee.signalling(), officials.judges[0].signalling(), officials.judges[1].signalling()],
			[a.WHISTLE, a.IDLE, a.FLAG_UP], "whistle, and the flag on that side")
	for i in 40:
		officials.show_state(frame, 0.016)
	check_eq(officials.referee.signalling(), a.POINT_RIGHT, "then points towards Red's end")


## Two AI teams in the real match screen, with everything on.
func test_the_whole_game_runs() -> void:
	var before := MenuSettings.current
	var main: Main = load("res://scenes/main.tscn").instantiate()
	add_node(main)
	MenuSettings.current.tips_path = ""
	main._start_solo()
	await tree.process_frame
	var host := main.match_screen.driver as HostDriver
	host.bots[0] = BotPlayer.new(0, load("res://config/bot.tres"), 3)
	for i in 420:
		await tree.physics_frame
	check(host.sim.state.tick > 380, "match runs")
	check_eq(main.match_screen._views.size(), 14, "everyone is drawn")
	main._leave()
	await tree.process_frame
	check(main.match_screen == null, "back to the menu")
	MenuSettings.current = before
