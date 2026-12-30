class_name MenuBackdrop
extends Control
## The menu's background: the pitch, with players running across it.

const PLAYER: PackedScene = preload("res://scenes/player_view.tscn")
const ZOOM: float = 2.0
const RUNNERS: int = 8
const SPEED: float = 70.0

var _sprites: Array[Sprite2D] = []
var _time: float = 0.0


func _ready() -> void:
	for i in RUNNERS:
		var view: PlayerView = PLAYER.instantiate()
		add_child(view)
		@warning_ignore("integer_division")
		view.setup(i, ViewScale.TEAM_COLORS[i / (RUNNERS / 2)])
		view.set_process(false)
		view.scale = Vector2.ONE * ZOOM
		_sprites.append(view.get_node("Sprite"))


func _process(delta: float) -> void:
	_time += delta
	for i in _sprites.size():
		# Red runs up the left side of the menu, Blue down the right.
		var red := i < RUNNERS / 2.0
		var lane := (i % 4) * 78.0 + 60.0
		var along := fposmod(_time * SPEED * ZOOM + (i % 4) * 215.0, size.y + 160.0) - 60.0
		var view := _sprites[i].get_parent() as Node2D
		view.position = Vector2(lane if red else size.x - lane, size.y - along if red else along)
		var anim := PlayerPoses.Anim.RUN_BALL if i % 4 == 0 and red else PlayerPoses.Anim.RUN
		_sprites[i].frame_coords = Vector2i(PlayerPoses.start(anim) + int(_time * 11.0 + i) % 8, 6 if red else 2)
		_sprites[i].offset = Vector2.ONE * SpriteRig.FRAME * 0.5 - SpriteRig.FEET


func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * ZOOM)
	var end := size / ZOOM
	for i in ceili(end.y / 64.0):
		PitchView.tile_area(self, PitchView.GRASS, Rect2(0, i * 64, end.x, 64), i % 2)
	draw_rect(Rect2(0, 128, end.x, 2), PitchView.LINE)
