class_name Prompts
extends RefCounted
## Knows whether this window was last played with a gamepad or the keyboard, and names only those buttons.
## Text is written with both, like "A / Space: tackle".

const BUTTONS: Array[Array] = [
	["RT / Shift", "RT", "Shift"], ["A / Space", "A", "Space"], ["LB / Q", "LB", "Q"], ["RB / E", "RB", "E"], ["X / J", "X", "J"],
	["B / K", "B", "K"], ["Y / L", "Y", "L"], ["Esc / Back", "Back", "Esc"], ["Stick / WASD", "Left stick", "WASD"],
]

static var using_pad: bool = false
static var pad: int = 0
## --pad=N: only this gamepad counts, and it works without focus.
static var pad_pinned: bool = false


static func setup(option: String) -> void:
	pad_pinned = option.is_valid_int()
	if pad_pinned:
		pad = int(option)
		using_pad = true


static func notice(event: InputEvent) -> void:
	if event is InputEventKey:
		using_pad = pad_pinned
	elif event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf((event as InputEventJoypadMotion).axis_value) > 0.5):
		if not pad_pinned:
			using_pad = true
			pad = event.device


static func text(both: String) -> String:
	for names in BUTTONS:
		both = both.replace(names[0], names[1] if using_pad else names[2])
	return both
