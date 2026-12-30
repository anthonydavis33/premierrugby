class_name RuckState
extends RefCounted
## The contest after a tackle. Who is in it is stored on the players (PlayerState.Action.RUCK).
## Beats are counted from the start of the ruck, so both machines know them in advance.

const NOBODY: int = -1

## The side that brought the ball in.
var team: int = 0
var mark: Vector2 = Vector2.ZERO
var ticks: int = 0
## 1 is kept by team, -1 is stolen.
var balance: float = 0.0
var winner: int = NOBODY
var won_at: int = 0
## How long only one side has been there.
var alone: int = 0
## Who was tackled. Host only: the client never needs it.
var carrier: int = 0
## Per team, for judging the next press and showing how the last one went.
var last_press: PackedInt32Array = [0, 0]
var last_good: PackedInt32Array = [0, 0]


func begin(attacking: int, where: Vector2) -> void:
	copy_from(RuckState.new())
	team = attacking
	mark = where


func contested() -> bool:
	return winner == NOBODY


func copy_from(o: RuckState) -> void:
	team = o.team
	mark = o.mark
	ticks = o.ticks
	balance = o.balance
	winner = o.winner
	won_at = o.won_at
	alone = o.alone
	carrier = o.carrier
	last_press = o.last_press.duplicate()
	last_good = o.last_good.duplicate()
