class_name SetPiece
extends RefCounted
## A scrum or lineout being contested. The phase says which. Who is in it is stored on the players
## (PlayerState.Action.SET). Both moments are fixed at the start, so both machines know them in advance.

const NOBODY: int = -1
enum Zone { UNKNOWN = -1, FRONT, MIDDLE, BACK }

## The side putting it in or throwing.
var team: int = 0
## For a lineout this is on the touchline.
var mark: Vector2 = Vector2.ZERO
var ticks: int = 0
var winner: int = NOBODY
var won_at: int = 0
## Scrum: the hit, then the push. Lineout: the throw, then the jump.
var cues: PackedInt32Array = [0, 0]
## When each team pressed for each cue, or 0: [team 0 first, team 0 second, team 1 first, team 1 second].
var presses: PackedInt32Array = [0, 0, 0, 0]
## Lineout only: where each team is throwing or jumping. Kept from the other person until the throw.
var picks: PackedInt32Array = [Zone.MIDDLE, Zone.MIDDLE]


func contested() -> bool:
	return winner == NOBODY


func press(of_team: int, cue: int) -> int:
	return presses[of_team * 2 + cue]


func copy_from(o: SetPiece) -> void:
	team = o.team
	mark = o.mark
	ticks = o.ticks
	winner = o.winner
	won_at = o.won_at
	cues = o.cues.duplicate()
	presses = o.presses.duplicate()
	picks = o.picks.duplicate()
