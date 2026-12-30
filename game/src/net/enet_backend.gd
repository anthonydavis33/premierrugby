class_name EnetBackend
extends ConnectionBackend
## Direct IP over UDP. Join targets look like "192.168.1.20" or "192.168.1.20:7777".

## More than one, so someone reconnecting is not kept out by their own dead connection. NetSession only
## ever talks to one.
const MAX_CLIENTS: int = 4

var _port: int


func _init(port: int) -> void:
	_port = port


func host() -> void:
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(_port, MAX_CLIENTS)
	if err != OK:
		failed.emit("Could not open UDP port %d. Another game may already be using it." % _port)
		return
	peer_ready.emit(peer)


func join(target: String) -> void:
	var parsed := parse_target(target, _port)
	if parsed.is_empty():
		failed.emit("Enter an address like 192.168.1.20 or 192.168.1.20:7777")
		return
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(parsed["host"], parsed["port"])
	if err != OK:
		failed.emit("Could not connect to %s" % target)
		return
	peer_ready.emit(peer)


func on_connected(peer: MultiplayerPeer, id: int) -> void:
	var link := (peer as ENetMultiplayerPeer).get_peer(id)
	if link == null:
		return
	# ENet drops unreliable packets on purpose when ping rises. Our state is tiny and
	# already tolerates loss, so turn that off.
	link.throttle_configure(5000, ENetPacketPeer.PACKET_THROTTLE_SCALE, 0)
	# Notice a dead connection in 5 to 10 seconds instead of up to 30.
	link.set_timeout(32, 5000, 10000)


func flush(peer: MultiplayerPeer) -> void:
	var enet := peer as ENetMultiplayerPeer
	if enet.host != null:
		enet.host.flush()


func waiting_text() -> String:
	var text := "Waiting for an opponent on UDP port %d" % _port
	var addresses := local_addresses()
	if not addresses.is_empty():
		text += "\nOn your own network they join: %s" % " or ".join(addresses)
	return text + "\nOver the internet: see docs/hosting.md"


## Addresses other machines on the same network can use.
static func local_addresses() -> PackedStringArray:
	var out: PackedStringArray = []
	for address in IP.get_local_addresses():
		var parts := address.split(".")
		if parts.size() == 4 and (parts[0] == "10" or address.begins_with("192.168.") \
				or (parts[0] == "172" and int(parts[1]) in range(16, 32))):
			out.append(address)
	return out


## Returns {} when the text is not a usable address.
static func parse_target(target: String, fallback_port: int) -> Dictionary:
	var parts := target.strip_edges().split(":")
	if parts.size() > 2 or parts[0].is_empty() or " " in parts[0]:
		return {}
	var port := fallback_port
	if parts.size() == 2:
		if not parts[1].is_valid_int():
			return {}
		port = int(parts[1])
	if port < 1 or port > 65535:
		return {}
	return {"host": parts[0], "port": port}
