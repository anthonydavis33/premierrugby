class_name StaminaView
extends Node2D
## The stamina bar over the player you control. Hidden while it is full.

var _full: float = 1.0
var _tired: bool = false


func show_state(f: ViewFrame, at_m: Vector2) -> void:
	position = at_m * ViewScale.PX_PER_M
	_full = f.staminas[f.controlled]
	_tired = f.exhausted[f.controlled] != 0
	queue_redraw()


func _draw() -> void:
	if _full > 0.98:
		return
	var bar := Rect2(-16, -40, 32, 4)
	draw_rect(bar.grow(1.2), Color(0, 0, 0, 0.65))
	bar.size.x *= _full
	draw_rect(bar, Color("e8563f") if _tired else Color("7de05a"))
