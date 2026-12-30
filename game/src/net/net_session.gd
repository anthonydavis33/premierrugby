class_name NetSession
extends Node
## One connection between two people: handshake, message routing, ping and disconnects.
## Uses its own SceneMultiplayer object, polled at the start of each tick, so packets are always
## handled at the same point in the frame and tests can run a host and client in one process.

signal waiting(text: String)
signal match_ready(local_team: int)
signal ended(reason: String)
## The connection dropped mid-match, and came back.
signal interrupted
signal resumed
signal input_received(body: PackedByteArray)
signal snapshot_received(body: PackedByteArray)

enum Status { IDLE, OPENING, WAITING, ACTIVE, LOST }
enum Msg { HELLO, WELCOME, REFUSED, INPUT, SNAPSHOT, PING, PONG, BYE }

## Raise this whenever a message layout or the simulation changes.
const PROTOCOL: int = 9
const HOST_TEAM: int = 0
const CLIENT_TEAM: int = 1
const PING_INTERVAL_MS: float = 500.0
const HANDSHAKE_TIMEOUT_MS: float = 10000.0
## Hearing nothing for this long mid-match means the connection is lost.
const SILENCE_MS: float = 3000.0
## How long to wait for it to come back, and how often the client tries again.
const RECONNECT_MS: float = 30000.0
const REDIAL_MS: float = 3000.0
const TOKEN_SIZE: int = 8
## ENet throws away a goodbye that arrives together with the disconnect, so close this long after it.
const GOODBYE_MS: float = 250.0

var status: Status = Status.IDLE
var is_host: bool = false
var ping_ms: float = 0.0
var conditioner := LinkConditioner.new()

var _config_hash: int = 0
var _backend: ConnectionBackend
var _api: SceneMultiplayer
var _remote_id: int = 0
var _next_ping_ms: float = 0.0
var _connected_at_ms: float = 0.0
var _close_reason: String = ""
var _drop_remote_at_ms: float = INF
var _last_heard_ms: float = 0.0
var _lost_at_ms: float = 0.0
var _redial_at_ms: float = 0.0
var _target: String = ""
## Made up by the host for each match, so only the same person can come back into it.
var _token: PackedByteArray = []
## A connection we have left and are about to close.
var _leaving: SceneMultiplayer
var _leaving_until_ms: float = 0.0


func _ready() -> void:
	# Run before the drivers so they always see the newest packets.
	process_physics_priority = -100


func host(backend: ConnectionBackend, config_hash: int) -> void:
	_open(backend, config_hash, true)
	backend.host()


## A match with nobody else in it. This machine is the host and nothing is sent.
func start_offline() -> void:
	_teardown()
	is_host = true
	_become_active(HOST_TEAM)


func join(backend: ConnectionBackend, config_hash: int, target: String) -> void:
	_open(backend, config_hash, false)
	_target = target
	backend.join(target)


func _open(backend: ConnectionBackend, config_hash: int, as_host: bool) -> void:
	_teardown()
	_finish_leaving()
	_backend = backend
	_config_hash = config_hash
	is_host = as_host
	status = Status.OPENING
	backend.peer_ready.connect(_on_peer_ready)
	backend.failed.connect(_on_backend_failed)


## Leaves without emitting ended: whoever called this already knows.
func leave() -> void:
	if (status == Status.ACTIVE or status == Status.LOST) and _api != null and _remote_id != 0:
		# Say so, or the other side would wait for us to come back.
		_transmit(PackedByteArray([Msg.BYE]), true)
		_backend.flush(_api.multiplayer_peer)
		_finish_leaving()
		_leaving = _api
		_leaving_until_ms = _now_ms() + GOODBYE_MS
		_api = null
		_forget_remote()
	_teardown()


func _finish_leaving() -> void:
	if _leaving != null:
		_leaving.multiplayer_peer.close()
		_leaving = null


## Seconds left for a lost connection to come back.
func reconnect_seconds() -> int:
	return ceili(maxf(0.0, _lost_at_ms + RECONNECT_MS - _now_ms()) / 1000.0)


func send_input(body: PackedByteArray) -> void:
	_send(Msg.INPUT, body, false)


func send_snapshot(body: PackedByteArray) -> void:
	_send(Msg.SNAPSHOT, body, false)


func _on_backend_failed(reason: String) -> void:
	if status == Status.LOST:
		return
	_teardown()
	ended.emit(reason)


func _on_peer_ready(peer: MultiplayerPeer) -> void:
	_api = MultiplayerAPI.create_default_interface() as SceneMultiplayer
	_api.root_path = get_path()
	_api.server_relay = false
	_api.peer_packet.connect(_on_packet)
	_api.peer_disconnected.connect(_on_peer_disconnected)
	if is_host:
		_api.peer_connected.connect(_on_client_connected)
	else:
		_api.connected_to_server.connect(_on_connected_to_host)
		_api.connection_failed.connect(_close_soon.bind(
				"Could not reach the host. Check the address, their firewall, and that they are hosting."))
		_api.server_disconnected.connect(_on_host_disconnected)
	_api.multiplayer_peer = peer
	if status == Status.LOST:
		return
	status = Status.WAITING
	waiting.emit(_backend.waiting_text() if is_host else "Connecting")


func _physics_process(_delta: float) -> void:
	var now := _now_ms()
	if _leaving != null:
		_leaving.poll()
		if now >= _leaving_until_ms:
			_finish_leaving()
	if status == Status.LOST:
		if now - _lost_at_ms > RECONNECT_MS:
			_close_soon("The connection was lost")
		elif not is_host and now >= _redial_at_ms:
			_redial_at_ms = now + REDIAL_MS
			_close_peer()
			_backend.join(_target)
	if _api == null:
		_finish_closing()
		return
	_api.poll()
	if is_host and _close_reason.is_empty():
		_pump_conditioner(now)
	if status == Status.ACTIVE and now >= _next_ping_ms:
		_next_ping_ms = now + PING_INTERVAL_MS
		var body := PackedByteArray()
		body.resize(8)
		body.encode_double(0, now)
		_send(Msg.PING, body, false)
	if status == Status.ACTIVE and now - _last_heard_ms > SILENCE_MS:
		_lose_connection()
	if (status == Status.WAITING or (is_host and status == Status.LOST)) and _remote_id != 0:
		if now >= _drop_remote_at_ms or now - _connected_at_ms > HANDSHAKE_TIMEOUT_MS:
			_drop_remote()
	_finish_closing()


func _finish_closing() -> void:
	if not _close_reason.is_empty():
		var reason := _close_reason
		_teardown()
		ended.emit(reason)


func _lose_connection() -> void:
	status = Status.LOST
	_lost_at_ms = _now_ms()
	_redial_at_ms = 0.0
	if is_host and _remote_id != 0:
		_api.disconnect_peer(_remote_id)
	_forget_remote()
	interrupted.emit()


func _drop_remote() -> void:
	if not is_host:
		_close_soon("The host did not answer")
		return
	_api.disconnect_peer(_remote_id)
	_forget_remote()


func _forget_remote() -> void:
	_remote_id = 0
	_drop_remote_at_ms = INF
	conditioner.clear()


## Signals arrive in the middle of polling, where closing the connection is unsafe.
func _close_soon(reason: String) -> void:
	if _close_reason.is_empty():
		_close_reason = reason


func _close_peer() -> void:
	if _api != null:
		_api.multiplayer_peer.close()
		_api.multiplayer_peer = null
		_api = null
	_forget_remote()


func _teardown() -> void:
	_close_peer()
	if _backend != null:
		_backend.peer_ready.disconnect(_on_peer_ready)
		_backend.failed.disconnect(_on_backend_failed)
		_backend = null
	_close_reason = ""
	_next_ping_ms = 0.0
	ping_ms = 0.0
	status = Status.IDLE
	_token = []


func _exit_tree() -> void:
	leave()
	if _leaving != null:
		OS.delay_msec(60)
		_finish_leaving()


func _on_client_connected(id: int) -> void:
	if _remote_id != 0:
		_api.disconnect_peer(id)
		return
	_remote_id = id
	_connected_at_ms = _now_ms()
	_backend.on_connected(_api.multiplayer_peer, id)


func _on_connected_to_host() -> void:
	_remote_id = MultiplayerPeer.TARGET_PEER_SERVER
	_connected_at_ms = _now_ms()
	_backend.on_connected(_api.multiplayer_peer, _remote_id)
	var body := PackedByteArray()
	body.resize(6)
	body.encode_u16(0, PROTOCOL)
	body.encode_u32(2, _config_hash)
	# Empty unless we are coming back.
	body.append_array(_token)
	_send(Msg.HELLO, body, true)


func _on_peer_disconnected(id: int) -> void:
	if not is_host or id != _remote_id:
		return
	# Already gone, so _lose_connection must not try to disconnect it.
	_forget_remote()
	if status == Status.ACTIVE:
		_lose_connection()


func _on_host_disconnected() -> void:
	if status == Status.ACTIVE:
		_lose_connection()
	elif status == Status.WAITING:
		_close_soon("The host is busy with someone else, or stopped hosting")


# Sending and receiving. On the host, both directions pass through the conditioner.

func _send(type: Msg, body: PackedByteArray, reliable: bool) -> void:
	if _remote_id == 0:
		return
	var data := PackedByteArray([type])
	data.append_array(body)
	if is_host:
		conditioner.push(&"out", data, reliable, _now_ms())
	else:
		_transmit(data, reliable)


func _transmit(data: PackedByteArray, reliable: bool) -> void:
	_api.send_bytes(data, _remote_id, MultiplayerPeer.TRANSFER_MODE_RELIABLE if reliable
			else MultiplayerPeer.TRANSFER_MODE_UNRELIABLE)


func _on_packet(id: int, data: PackedByteArray) -> void:
	if id != _remote_id or data.is_empty():
		return
	_last_heard_ms = _now_ms()
	if data[0] == Msg.BYE:
		if status == Status.ACTIVE or status == Status.LOST:
			_close_soon("Your opponent left the match" if is_host else "The host left the match")
		return
	if is_host:
		conditioner.push(&"in", data, data[0] == Msg.HELLO, _now_ms())
	else:
		_handle(data)


func _pump_conditioner(now: float) -> void:
	# We only get here once per tick. Release at the nearest tick, not the next one,
	# or the fake latency would come out longer than asked for.
	now += 500.0 / MatchSim.TICK_RATE
	for item in conditioner.pop_due(&"in", now):
		_handle(item.data)
	for item in conditioner.pop_due(&"out", now):
		_transmit(item.data, item.reliable)


func _handle(data: PackedByteArray) -> void:
	var body := data.slice(1)
	match data[0]:
		Msg.HELLO when is_host and (status == Status.WAITING or status == Status.LOST):
			_on_hello(body)
		Msg.WELCOME when not is_host and (status == Status.WAITING or status == Status.LOST) and body.size() == TOKEN_SIZE:
			_token = body
			_become_active(CLIENT_TEAM)
		Msg.REFUSED when not is_host:
			_close_soon(body.get_string_from_utf8())
		Msg.INPUT when is_host and status == Status.ACTIVE:
			input_received.emit(body)
		Msg.SNAPSHOT when not is_host and status == Status.ACTIVE:
			snapshot_received.emit(body)
		Msg.PING when body.size() == 8:
			_send(Msg.PONG, body, false)
		Msg.PONG when body.size() == 8:
			var sample := _now_ms() - body.decode_double(0)
			if is_finite(sample) and sample >= 0.0:
				ping_ms = sample if ping_ms == 0.0 else lerpf(ping_ms, sample, 0.3)


func _on_hello(body: PackedByteArray) -> void:
	var problem := ""
	if body.size() < 6 or body.decode_u16(0) != PROTOCOL:
		problem = "You and the host have different versions of the game"
	elif body.decode_u32(2) != _config_hash:
		problem = "You and the host have different match settings"
	elif body.slice(6) != _token:
		problem = "The host is in the middle of a match" if status == Status.LOST else "That match is over"
	if not problem.is_empty():
		_send(Msg.REFUSED, problem.to_utf8_buffer(), true)
		_drop_remote_at_ms = _now_ms() + 1000.0 + conditioner.round_trip_ms
		return
	if _token.is_empty():
		_token = Crypto.new().generate_random_bytes(TOKEN_SIZE)
	_send(Msg.WELCOME, _token, true)
	_become_active(HOST_TEAM)


func _become_active(local_team: int) -> void:
	var coming_back := status == Status.LOST
	status = Status.ACTIVE
	_last_heard_ms = _now_ms()
	if coming_back:
		resumed.emit()
	else:
		match_ready.emit(local_team)


static func _now_ms() -> float:
	return Time.get_ticks_usec() / 1000.0
