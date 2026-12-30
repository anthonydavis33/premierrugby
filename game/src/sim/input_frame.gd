class_name InputFrame
extends RefCounted
## One tick of input from one person. The stick is stored quantised so the client predicts
## with exactly the values the host will receive.

const SPRINT: int = 1
const SWITCH: int = 2
const ALL_BUTTONS: int = SPRINT | SWITCH

var seq: int = 0
var stick_x: int = 0
var stick_y: int = 0
var buttons: int = 0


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
