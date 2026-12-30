class_name InputFrame
extends RefCounted
## One tick of input from one person. The stick is stored quantised so the client predicts
## with exactly the values the host will receive.

const SPRINT: int = 1
## Passes left with the ball, switches player without it.
const LEFT: int = 2
## Passes right with the ball.
const RIGHT: int = 4
## Grounds the ball in goal, tackles without the ball.
const ACTION: int = 8
## Hold to build distance, let go to kick.
const PUNT: int = 16
const GRUBBER: int = 32
const DROP: int = 64
const ALL_BUTTONS: int = SPRINT | LEFT | RIGHT | ACTION | PUNT | GRUBBER | DROP

var seq: int = 0
var stick_x: int = 0
var stick_y: int = 0
var buttons: int = 0
## Set by the host, never sent: how many ticks behind this person sees the other team.
var view_lag: int = 0


static func create(stick: Vector2, held: int) -> InputFrame:
	var f := InputFrame.new()
	f.stick_x = clampi(roundi(stick.x * 127.0), -127, 127)
	f.stick_y = clampi(roundi(stick.y * 127.0), -127, 127)
	f.buttons = held & ALL_BUTTONS
	return f


## Length is limited here, on whichever machine simulates, so a client cannot send a faster stick.
func move() -> Vector2:
	return (Vector2(stick_x, stick_y) / 127.0).limit_length(1.0)


func held(button: int) -> bool:
	return (buttons & button) != 0
