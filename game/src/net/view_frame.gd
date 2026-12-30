class_name ViewFrame
extends RefCounted
## What to draw this frame. Views read this and never see networking or the sim.

var phase: MatchPhase.Id = MatchPhase.Id.OPEN_PLAY
var team_size: int
var local_team: int
## Index of the player the local person runs.
var controlled: int
var positions: PackedVector2Array
var velocities: PackedVector2Array
var facings: PackedFloat32Array
var staminas: PackedFloat32Array
var exhausted: PackedByteArray


func _init(size: int, team: int) -> void:
	team_size = size
	local_team = team
	controlled = team * size
	var count := size * MatchState.TEAMS
	positions.resize(count)
	velocities.resize(count)
	facings.resize(count)
	staminas.resize(count)
	exhausted.resize(count)


func copy_status(index: int, p: PlayerState) -> void:
	velocities[index] = p.vel
	staminas[index] = p.stamina
	exhausted[index] = 1 if p.exhausted else 0
