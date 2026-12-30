class_name MatchCamera
extends Camera2D
## Follows a point up and down the pitch and stops at the edges. Stays centred across the pitch
## when the full width fits on screen.

const FOLLOW_RATE: float = 6.0

var _limit_m: Vector2
var _focus_m: Vector2


func setup(pitch: PitchConfig, start_m: Vector2) -> void:
	var view := get_viewport_rect().size
	var scale_factor := view.y / (ViewScale.VIEW_HEIGHT_M * ViewScale.PX_PER_M)
	zoom = Vector2(scale_factor, scale_factor)
	var half_view := view / scale_factor / ViewScale.PX_PER_M * 0.5
	_limit_m = (pitch.half_extents_with_runoff() - half_view).max(Vector2.ZERO)
	_focus_m = start_m.clamp(-_limit_m, _limit_m)
	position = _focus_m * ViewScale.PX_PER_M
	make_current()


func follow(target_m: Vector2, delta: float) -> void:
	var wanted := target_m.clamp(-_limit_m, _limit_m)
	_focus_m = _focus_m.lerp(wanted, 1.0 - exp(-FOLLOW_RATE * delta))
	position = _focus_m * ViewScale.PX_PER_M
