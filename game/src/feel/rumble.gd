class_name Rumble
extends RefCounted
## Shakes the gamepad last used in this window.


## weak is the light, fast motor and strong the heavy one, both 0 to 1.
static func play(weak: float, strong: float, seconds: float) -> void:
	var amount := MenuSettings.current.rumble
	if amount <= 0.0 or not Prompts.using_pad or not (Prompts.pad_pinned or DisplayServer.window_is_focused()):
		return
	Input.start_joy_vibration(Prompts.pad, weak * amount, strong * amount, seconds)
