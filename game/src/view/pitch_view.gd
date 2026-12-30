class_name PitchView
extends Node2D
## Grass, lines and corner flags, drawn from the pitch config in art pixels. Drawn once.

const GRASS: Texture2D = preload("res://art/grass.png")
const LINE := Color("eef3e6")
const FAINT := Color("cfe3c4")
enum Tile { LIGHT, DARK, IN_GOAL, SURROUND }

var _pitch: PitchConfig


func setup(pitch: PitchConfig) -> void:
	_pitch = pitch
	scale = Vector2.ONE * ViewScale.ART
	queue_redraw()


func _draw() -> void:
	if _pitch == null:
		return
	var hx := _pitch.width * 0.5
	var hy := _pitch.length * 0.5
	var dead := hy + _pitch.in_goal_depth
	var outer := _pitch.half_extents_with_runoff() + Vector2(12, 12)
	_tile(Rect2(-outer, outer * 2.0), Tile.SURROUND)
	_tile(Rect2(-hx, -dead, hx * 2.0, dead * 2.0), Tile.IN_GOAL)
	var stripes := roundi(_pitch.length / 5.0)
	var deep := _pitch.length / stripes
	for i in stripes:
		_tile(Rect2(-hx, -hy + i * deep, hx * 2.0, deep), Tile.LIGHT if i % 2 == 0 else Tile.DARK)

	# Solid: touch, dead ball, try, 22 and halfway. Dashed: 10 m and the 5 m tramlines.
	for x: float in [-hx, hx]:
		_line(Vector2(x, -dead), Vector2(x, dead), 2)
	for y: float in [-dead, -hy, -hy + 22.0, 0.0, hy - 22.0, hy, dead]:
		_line(Vector2(-hx, y), Vector2(hx, y), 2)
	for y: float in [-10.0, 10.0]:
		for i in int(hx):
			_line(Vector2(-hx + i * 2.0 + 0.5, y), Vector2(-hx + i * 2.0 + 1.5, y), 1, FAINT)
	for x: float in [-hx + 5.0, hx - 5.0]:
		for i in int(hy * 0.5):
			_line(Vector2(x, -hy + i * 4.0 + 1.0), Vector2(x, -hy + i * 4.0 + 3.0), 1, FAINT)
	for y: float in [-dead, -hy, hy, dead]:
		for x: float in [-hx, hx]:
			_flag(Vector2(x, y))


func _tile(area_m: Rect2, tile: Tile) -> void:
	tile_area(self, GRASS, Rect2((area_m.position * ViewScale.ART_PX_PER_M).round(), Vector2.ZERO).expand(
			(area_m.end * ViewScale.ART_PX_PER_M).round()), tile)


## Fills an area with one 64x64 tile from a strip of them.
static func tile_area(on: CanvasItem, strip: Texture2D, area: Rect2, tile: int) -> void:
	var y := area.position.y
	while y < area.end.y:
		var x := area.position.x
		while x < area.end.x:
			var size := Vector2(minf(64, area.end.x - x), minf(64, area.end.y - y))
			on.draw_texture_rect_region(strip, Rect2(Vector2(x, y), size), Rect2(tile * 64, 0, size.x, size.y))
			x += 64
		y += 64


func _line(from_m: Vector2, to_m: Vector2, width: int, color: Color = LINE) -> void:
	var a := (from_m * ViewScale.ART_PX_PER_M).round()
	var b := (to_m * ViewScale.ART_PX_PER_M).round()
	draw_rect(Rect2(a, (b - a).max(Vector2(width, width))), color)


func _flag(at_m: Vector2) -> void:
	var at := (at_m * ViewScale.ART_PX_PER_M).round()
	draw_rect(Rect2(at.x, at.y - 15, 2, 16), SpriteRig.OUTLINE)
	draw_rect(Rect2(at.x, at.y - 14, 1, 14), LINE)
	draw_rect(Rect2(at.x + 2, at.y - 14, 6, 5), Color("f2862c"))
