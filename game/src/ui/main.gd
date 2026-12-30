class_name Main
extends Node
## Starts the game, swaps screens, and handles launch options and debug keys.
##
## Options go after "--":  --solo  --bot  --host  --join=ADDRESS  --port=N  --rtt=MS  --loss=PERCENT  --pad=N|none  --half=MINUTES

const CONNECT_SCREEN: PackedScene = preload("res://scenes/connect_screen.tscn")
const MATCH_SCREEN: PackedScene = preload("res://scenes/match.tscn")
const LATENCY_STEPS: Array[float] = [0.0, 50.0, 100.0, 150.0, 200.0]
## Leaving a match in progress takes two presses this close together.
const LEAVE_WINDOW_MS: int = 3000
const LOSS_STEPS: Array[float] = [0.0, 0.02, 0.05, 0.1]

@export var match_config: MatchConfig
@export var net_config: NetConfig
@export var bot_config: BotConfig

var match_screen: MatchScreen
var _connect_screen: ConnectScreen
var _source: DeviceInput
var _port: int
## --bot: the AI plays for this window. Only works on the host.
var _bot_plays_here: bool = false
var _solo: bool = false
var _settings := MenuSettings.new()
## Two windows on one computer would play everything twice, so only the one in use makes sound.
var _focused: bool = true
## match_config with the chosen match length.
var _config: MatchConfig
## --half: minutes, overriding the menu. 0 if not given.
var _half_option: float = 0.0
var _leave_pressed_ms: int = -LEAVE_WINDOW_MS

@onready var _session: NetSession = $NetSession
@onready var _screen: Node = $Screen
@onready var _overlay: DebugOverlay = $DebugOverlay


func _ready() -> void:
	var options := _parse_options(OS.get_cmdline_user_args())
	MenuSettings.current = _settings
	_settings.load_from()
	_settings.tips_path = MenuSettings.PATH
	Prompts.setup(options.get("pad", ""))
	_overlay.visible = options.has("rtt")
	_half_option = clampf(float(options.get("half", "0")), 0.0, 15.0)
	_port = int(options.get("port", str(net_config.default_port)))
	_bot_plays_here = options.has("bot")
	_source = DeviceInput.new(options.get("pad", ""))
	_session.conditioner.round_trip_ms = clampf(float(options.get("rtt", "0")), 0.0, 1000.0)
	_session.conditioner.loss = clampf(float(options.get("loss", "0")) / 100.0, 0.0, 0.5)
	_session.waiting.connect(_on_waiting)
	_session.match_ready.connect(_on_match_ready)
	_session.ended.connect(_show_connect_screen)
	_show_connect_screen("")

	var problem := match_config.validate()
	if not problem.is_empty():
		push_error(problem)
		_connect_screen.show_status("Config error: " + problem)
		return
	if options.has("solo"):
		_start_solo()
	elif options.has("host"):
		_start_host()
	elif options.has("join"):
		_start_join(options["join"])


static func _parse_options(args: PackedStringArray) -> Dictionary[String, String]:
	var out: Dictionary[String, String] = {}
	for arg in args:
		var parts := arg.trim_prefix("--").split("=", true, 1)
		out[parts[0]] = parts[1] if parts.size() > 1 else ""
	return out


func _use_length() -> void:
	_config = match_config.duplicate()
	_config.half_minutes = _half_option if _half_option > 0.0 else _settings.half_minutes


func _start_solo() -> void:
	_solo = true
	_use_length()
	_session.start_offline()


func _start_host() -> void:
	_solo = false
	_use_length()
	_connect_screen.set_busy(true)
	_session.host(EnetBackend.new(_port), match_config.fingerprint())


func _start_join(target: String) -> void:
	_solo = false
	_settings.address = target.strip_edges()
	_use_length()
	_connect_screen.set_busy(true)
	_session.join(EnetBackend.new(_port), match_config.fingerprint(), target)


func _input(event: InputEvent) -> void:
	Prompts.notice(event)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_IN or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_focused = what == NOTIFICATION_APPLICATION_FOCUS_IN


func _clear_screen() -> void:
	for child in _screen.get_children():
		child.queue_free()
	match_screen = null
	_connect_screen = null


func _show_connect_screen(message: String) -> void:
	_clear_screen()
	_connect_screen = CONNECT_SCREEN.instantiate()
	_screen.add_child(_connect_screen)
	_connect_screen.setup(_settings)
	_connect_screen.quit_requested.connect(get_tree().quit)
	_connect_screen.solo_requested.connect(_start_solo)
	_connect_screen.host_requested.connect(_start_host)
	_connect_screen.join_requested.connect(_start_join)
	_connect_screen.cancel_requested.connect(_leave)
	# Only remember what was chosen in the menu, not launch options.
	for chosen: Signal in [_connect_screen.solo_requested, _connect_screen.host_requested, _connect_screen.settings_changed]:
		chosen.connect(_settings.save_to)
	_connect_screen.join_requested.connect(func(_target: String) -> void: _settings.save_to())
	_connect_screen.show_status(message)


func _leave() -> void:
	_session.leave()
	_show_connect_screen("")


func _on_waiting(text: String) -> void:
	_connect_screen.show_status(text)


func _on_match_ready(team: int) -> void:
	_clear_screen()
	match_screen = MATCH_SCREEN.instantiate()
	_screen.add_child(match_screen)
	match_screen.setup(_config, net_config, _session, team, _source)
	var host := match_screen.driver as HostDriver
	if host != null and _solo:
		host.bots[1 - team] = BotPlayer.new(1 - team, bot_config)
	if host != null and _bot_plays_here:
		host.bots[team] = BotPlayer.new(team, bot_config)


func _ask_to_leave() -> void:
	var now := Time.get_ticks_msec()
	if match_screen.is_over() or now - _leave_pressed_ms < LEAVE_WINDOW_MS:
		_leave_pressed_ms = -LEAVE_WINDOW_MS
		_leave()
		return
	_leave_pressed_ms = now
	match_screen.show_notice(Prompts.text("Press Esc / Back again to leave the match"))


func _input_next(steps: Array[float], current: float) -> float:
	for step in steps:
		if step > current + 0.001:
			return step
	return steps[0]


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"debug_overlay"):
		_overlay.visible = not _overlay.visible
	elif event.is_action_pressed(&"leave_match") and match_screen != null:
		if DisplayServer.window_is_focused():
			_ask_to_leave()
	elif event.is_action_pressed(&"debug_latency") and _session.is_host:
		_session.conditioner.round_trip_ms = _input_next(LATENCY_STEPS, _session.conditioner.round_trip_ms)
	elif event.is_action_pressed(&"debug_loss") and _session.is_host:
		_session.conditioner.loss = _input_next(LOSS_STEPS, _session.conditioner.loss)
	elif event.is_action_pressed(&"debug_prediction") and match_screen != null:
		var client := match_screen.driver as ClientDriver
		if client != null:
			client.prediction_on = not client.prediction_on


func _process(_delta: float) -> void:
	AudioServer.set_bus_volume_linear(0, _settings.sound if _focused else 0.0)
	if match_screen != null and Time.get_ticks_msec() - _leave_pressed_ms > LEAVE_WINDOW_MS:
		match_screen.show_notice("")
	if not _overlay.visible:
		return
	var text := "%d fps   ping %d ms\n" % [Engine.get_frames_per_second(), roundi(_session.ping_ms)]
	if _session.is_host or _session.status == NetSession.Status.IDLE:
		text += "fake latency %d ms round trip (F2), loss %d%% (F3)\n" % [
			roundi(_session.conditioner.round_trip_ms), roundi(_session.conditioner.loss * 100.0)]
	else:
		text += "fake latency and loss: set on the host\n"
	if match_screen != null:
		text += match_screen.driver.debug_text() + "\n"
	_overlay.show_text(text + "F1 hides this")
