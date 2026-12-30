class_name MatchState
extends RefCounted
## The complete state of a match. Everything here is replicated to the client.

const TEAMS: int = 2

var tick: int = 0
var phase: MatchPhase.Id = MatchPhase.Id.OPEN_PLAY
var team_size: int
## All players in one list: team 0 first, then team 1.
var players: Array[PlayerState] = []
## Index into players of the player each person is running.
var controlled: PackedInt32Array = [0, 0]
## Buttons held last tick, per team, for detecting fresh presses.
var prev_buttons: PackedInt32Array = [0, 0]


func _init(size: int) -> void:
	team_size = size
	for i in size * TEAMS:
		players.append(PlayerState.new())
	controlled = [0, size]


func team_of(index: int) -> int:
	@warning_ignore("integer_division")
	return index / team_size


func first_of(team: int) -> int:
	return team * team_size


func copy_from(o: MatchState) -> void:
	tick = o.tick
	phase = o.phase
	controlled = o.controlled.duplicate()
	prev_buttons = o.prev_buttons.duplicate()
	for i in players.size():
		players[i].copy_from(o.players[i])
