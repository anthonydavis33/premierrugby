class_name DeviceInput
extends InputSource
## Reads the Input Map (Project Settings > Input Map).

## When a gamepad is pinned to this window, it works even if the other window has focus.
var _pad_pinned: bool = false


## pad: "" uses any device, "none" ignores gamepads, a number uses only that gamepad.
func _init(pad: String) -> void:
	if pad.is_empty():
		return
	_pad_pinned = pad.is_valid_int()
	for action in InputMap.get_actions():
		for event in InputMap.action_get_events(action):
			if not (event is InputEventJoypadButton or event is InputEventJoypadMotion):
				continue
			InputMap.action_erase_event(action, event)
			if _pad_pinned:
				var copy: InputEvent = event.duplicate()
				copy.device = int(pad)
				InputMap.action_add_event(action, copy)


func sample() -> InputFrame:
	# Godot delivers gamepad input to unfocused windows too, which would drive both teams at once
	# when testing with two windows.
	if not _pad_pinned and not DisplayServer.window_is_focused():
		return InputFrame.new()
	var held := 0
	if Input.is_action_pressed(&"sprint"):
		held |= InputFrame.SPRINT
	if Input.is_action_pressed(&"pass_left_or_switch"):
		held |= InputFrame.LEFT
	if Input.is_action_pressed(&"pass_right"):
		held |= InputFrame.RIGHT
	if Input.is_action_pressed(&"action"):
		held |= InputFrame.ACTION
	if Input.is_action_pressed(&"punt"):
		held |= InputFrame.PUNT
	if Input.is_action_pressed(&"grubber"):
		held |= InputFrame.GRUBBER
	if Input.is_action_pressed(&"drop_goal"):
		held |= InputFrame.DROP
	return InputFrame.create(Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down"), held)
