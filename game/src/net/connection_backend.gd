class_name ConnectionBackend
extends RefCounted
## The part that changes when Steam replaces direct IP. A backend only knows how to host or join,
## and hands back a Godot MultiplayerPeer. Nothing above it knows about addresses or ports.
## Results come through signals because Steam lobbies take time to open.

signal peer_ready(peer: MultiplayerPeer)
signal failed(reason: String)


func host() -> void:
	failed.emit("This connection type cannot host")


## target means whatever the backend wants: an address here, a lobby ID for Steam.
func join(_target: String) -> void:
	failed.emit("This connection type cannot join")


## Called once the other person is connected.
func on_connected(_peer: MultiplayerPeer, _id: int) -> void:
	pass


## Push out anything still queued, just before closing on purpose.
func flush(_peer: MultiplayerPeer) -> void:
	pass


func waiting_text() -> String:
	return "Waiting for an opponent"
