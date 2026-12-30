class_name MatchState
extends RefCounted
## The complete state of a match. Everything here is replicated to the client.

const TEAMS: int = 2

var tick: int = 0
var phase: MatchPhase.Id = MatchPhase.Id.OPEN_PLAY
var team_size: int
## All players in one list: team 0 first, then team 1.
var players: Array[PlayerState] = []
var ball := BallState.new()
var stoppage := Stoppage.new()
## Only meaningful in the RUCK phase.
var ruck := RuckState.new()
var set_kick := SetKick.new()
## Only meaningful in the SCRUM and LINEOUT phases.
var set_piece := SetPiece.new()
var offside := OffsideState.new()
var scores: PackedInt32Array = [0, 0]
## Index into players of the player each person is running.
var controlled: PackedInt32Array = [0, 0]
## Buttons held last tick, per team, for detecting fresh presses.
var prev_buttons: PackedInt32Array = [0, 0]
## A pass being charged or queued, per team: side (-1 left, 1 right, 0 none), ticks held, let go.
var pass_side: PackedInt32Array = [0, 0]
var pass_ticks: PackedInt32Array = [0, 0]
var pass_released: PackedInt32Array = [0, 0]
## A kick being held, per team: BallState.Kick and how long for.
var kick_kind: PackedInt32Array = [0, 0]
var kick_ticks: PackedInt32Array = [0, 0]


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


func members(team: int) -> Array:
	return range(team * team_size, (team + 1) * team_size)


## The standing player on a team closest to a point, or -1.
func nearest(team: int, point: Vector2, except: int = -1, onside_only: bool = false) -> int:
	var best := -1
	var best_dist := INF
	for i: int in members(team):
		var dist := players[i].pos.distance_squared_to(point)
		if i != except and players[i].on_feet() and not (onside_only and players[i].offside) and dist < best_dist:
			best = i
			best_dist = dist
	return best


func copy_from(o: MatchState) -> void:
	tick = o.tick
	phase = o.phase
	ball.copy_from(o.ball)
	stoppage.copy_from(o.stoppage)
	ruck.copy_from(o.ruck)
	set_kick.copy_from(o.set_kick)
	set_piece.copy_from(o.set_piece)
	offside.copy_from(o.offside)
	kick_kind = o.kick_kind.duplicate()
	kick_ticks = o.kick_ticks.duplicate()
	scores = o.scores.duplicate()
	controlled = o.controlled.duplicate()
	prev_buttons = o.prev_buttons.duplicate()
	pass_side = o.pass_side.duplicate()
	pass_ticks = o.pass_ticks.duplicate()
	pass_released = o.pass_released.duplicate()
	for i in players.size():
		players[i].copy_from(o.players[i])
