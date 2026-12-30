class_name ViewFrame
extends RefCounted
## What to draw this frame. Views read this and never see networking or the sim.

var phase: MatchPhase.Id = MatchPhase.Id.OPEN_PLAY
var team_size: int
var local_team: int
## Index of the player the local person runs.
var controlled: int
var positions: PackedVector2Array
var facings: PackedFloat32Array
var staminas: PackedFloat32Array
var exhausted: PackedByteArray
var actions: PackedByteArray

var ball_pos: Vector2
var ball_height: float
## Index of the carrier, or -1.
var ball_holder: int = -1

var scores: PackedInt32Array = [0, 0]
## The referee's call, or NONE while play is on, and who gets the ball.
var call_id: Stoppage.Call = Stoppage.Call.NONE
var call_team: int = 0

## The ruck, or null outside one. Read only.
var ruck: RuckState
## ruck.ticks plus the part of a tick since, for drawing the beat smoothly.
var ruck_time: float


func _init(size: int, team: int) -> void:
	team_size = size
	local_team = team
	controlled = team * size
	var count := size * MatchState.TEAMS
	positions.resize(count)
	facings.resize(count)
	staminas.resize(count)
	exhausted.resize(count)
	actions.resize(count)


func copy_status(index: int, p: PlayerState) -> void:
	staminas[index] = p.stamina
	exhausted[index] = 1 if p.exhausted else 0
	actions[index] = p.action


## Things that are always shown exactly as the host last said.
func copy_official(state: MatchState) -> void:
	phase = state.phase
	scores = state.scores
	call_id = state.stoppage.call_id if state.stoppage.active() else Stoppage.Call.NONE
	call_team = state.stoppage.team


func copy_ruck(state: MatchState, fraction: float) -> void:
	ruck = state.ruck if state.phase == MatchPhase.Id.RUCK else null
	ruck_time = state.ruck.ticks - 1.0 + fraction


## Where to draw the ball for a given ball state, once player positions are filled in.
func ball_spot(ball: BallState, loose_pos: Vector2) -> Vector2:
	if ball.mode == BallState.Mode.CARRIED:
		return positions[ball.holder] + Vector2.from_angle(facings[ball.holder]) * 0.55
	return loose_pos
