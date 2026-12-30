class_name MatchState
extends RefCounted
## The complete state of a match. Everything here is replicated to the client.

const TEAMS: int = 2
enum Stat { TRIES, CONVERSIONS, PENALTIES, DROP_GOALS }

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
## How each team scored: team 0's Stats, then team 1's.
var stats: PackedInt32Array = [0, 0, 0, 0, 0, 0, 0, 0]
## 1 or 2. In the second half the teams have swapped ends, but only on screen: in here team 0 always
## attacks up. ViewFrame and the drivers turn the picture and the stick around.
var half: int = 1
## Ticks played this half, and how long a half is. The host decides the length.
var clock: int = 0
var clock_on: bool = false
var half_ticks: int = 0
## Who kicked off the first half.
var first_kicker: int = 0
## Half time and full time only: how long it has been, and who has pressed to go on.
var break_ticks: int = 0
var ready: PackedInt32Array = [0, 0]
## Everything stands still for this long, after a lost connection comes back.
var frozen: int = 0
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


func add_score(team: int, stat: Stat, points: int) -> void:
	scores[team] += points
	stats[team * Stat.size() + stat] += 1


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
	stats = o.stats.duplicate()
	half = o.half
	clock = o.clock
	clock_on = o.clock_on
	half_ticks = o.half_ticks
	first_kicker = o.first_kicker
	break_ticks = o.break_ticks
	ready = o.ready.duplicate()
	frozen = o.frozen
	controlled = o.controlled.duplicate()
	prev_buttons = o.prev_buttons.duplicate()
	pass_side = o.pass_side.duplicate()
	pass_ticks = o.pass_ticks.duplicate()
	pass_released = o.pass_released.duplicate()
	for i in players.size():
		players[i].copy_from(o.players[i])
