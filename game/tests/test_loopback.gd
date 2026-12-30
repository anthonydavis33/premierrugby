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
	client_input.buttons = InputFrame.SWITCH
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
		client_input.buttons = InputFrame.SWITCH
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
	check_eq(end_reasons.get("host", ""), "Your opponent disconnected", "host is told")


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
