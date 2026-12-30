extends SceneTree
## Makes every picture in this folder. Run it with tools\make_art.ps1.
## The game only reads the PNG files, so you can repaint any of them by hand instead.
## Running this again overwrites them.

const PLAYER := "res://art/player.png"
const GRASS := "res://art/grass.png"
const BALL := "res://art/ball.png"
const POSTS := "res://art/posts.png"
const CROWD := "res://art/crowd.png"


func _initialize() -> void:
	_player()
	_grass()
	_ball()
	_posts()
	_crowd()
	quit()


## One column per frame, one row per direction, starting at facing right and turning clockwise.
func _player() -> void:
	var rig := SpriteRig.new()
	var size := SpriteRig.FRAME
	var sheet := Image.create_empty(PlayerPoses.columns() * size, 8 * size, false, Image.FORMAT_RGBA8)
	for row in 8:
		for anim in PlayerPoses.LENGTHS:
			for n in PlayerPoses.LENGTHS[anim]:
				rig.begin(row * TAU / 8.0, anim in PlayerPoses.LOW)
				PlayerPoses.draw(rig, anim, n)
				sheet.blit_rect(rig.finish(), Rect2i(0, 0, size, size), Vector2i(PlayerPoses.start(anim) + n, row) * size)
	sheet.save_png(PLAYER)


## Four 64x64 tiles side by side: light stripe, dark stripe, in-goal, and outside the pitch.
func _grass() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var bases: Array[Color] = [Color("4f9e4a"), Color("459143"), Color("3b8246"), Color("2f6b3f")]
	var sheet := Image.create_empty(256, 64, false, Image.FORMAT_RGBA8)
	for tile in 4:
		sheet.fill_rect(Rect2i(tile * 64, 0, 64, 64), bases[tile])
		for i in 150:
			var at := Vector2i(rng.randi_range(0, 63), rng.randi_range(0, 63))
			var color := bases[tile].lightened(0.09) if i % 2 == 0 else bases[tile].darkened(0.09)
			# A blade of grass: two pixels, one above the other. Wraps, so the tile repeats cleanly.
			for up in 2:
				sheet.set_pixel(tile * 64 + at.x, posmod(at.y - up, 64), color)
	sheet.save_png(GRASS)


## Eight steps of half a turn, which is all a ball needs, in 16x16 frames.
func _ball() -> void:
	var sheet := Image.create_empty(8 * 16, 16, false, Image.FORMAT_RGBA8)
	var rig := SpriteRig.new()
	for n in 8:
		rig.begin(0.0)
		var angle := n * PI / 8.0
		rig.rugby_ball(Vector3(0, 0, 12.0), Vector3(cos(angle), 0, sin(angle)))
		var middle := SpriteRig.FEET - Vector2(0, 12.0 * SpriteRig.TILT_UP)
		sheet.blit_rect(rig.finish(), Rect2i(Vector2i(middle.round()) - Vector2i(8, 8), Vector2i(16, 16)), Vector2i(n * 16, 0))
	sheet.save_png(BALL)


## 5.6 m apart with the bar at 3 m, at 13.5 pixels a metre. Pads round the feet.
func _posts() -> void:
	var image := Image.create_empty(88, 96, false, Image.FORMAT_RGBA8)
	var parts: Array[Array] = [
		[Rect2i(6, 58, 76, 3), Color("f4f1e4"), Color("b9b6b4")],
		[Rect2i(5, 1, 3, 94), Color("f4f1e4"), Color("b9b6b4")], [Rect2i(80, 1, 3, 94), Color("f4f1e4"), Color("b9b6b4")],
		[Rect2i(3, 77, 7, 18), Color("f2b632"), Color("b87a1f")], [Rect2i(78, 77, 7, 18), Color("f2b632"), Color("b87a1f")],
	]
	for part in parts:
		var area: Rect2i = part[0]
		image.fill_rect(area.grow(1), SpriteRig.OUTLINE)
		image.fill_rect(area, part[1])
		# Shaded along the right or the bottom.
		var shade := Rect2i(area.position.x, area.end.y - 1, area.size.x, 1) if area.size.x > area.size.y \
				else Rect2i(area.end.x - maxi(1, area.size.x / 3), area.position.y, maxi(1, area.size.x / 3), area.size.y)
		image.fill_rect(shade, part[2])
	image.save_png(POSTS)


## Two 64x64 tiles of spectators: sitting, and with some of them up and waving. Dull colours, so the
## players stand out.
func _crowd() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var sheet := Image.create_empty(128, 64, false, Image.FORMAT_RGBA8)
	sheet.fill(Color("26252f"))
	var skins: Array[Color] = [Color("b08a72"), Color("8d6650"), Color("5f4436"), Color("443229")]
	var tops: Array[Color] = [Color("6e4646"), Color("44567a"), Color("6d6a62"), Color("4c5f4d"), Color("7a6a45"), Color("54506a")]
	for row in 8:
		for seat in 8:
			var x := seat * 8 + (4 if row % 2 == 1 else 0)
			var y := row * 8
			var skin := skins[rng.randi() % skins.size()]
			var top := tops[rng.randi() % tops.size()]
			var hair := skin.darkened(0.55)
			var keen := rng.randf() < 0.5
			for tile in 2:
				var up := 2 if tile == 1 and keen else 0
				var put := func(dx: int, dy: int, w: int, h: int, color: Color) -> void:
					for py in h:
						for px in w:
							sheet.set_pixel(tile * 64 + posmod(x + dx + px, 64), posmod(y + dy - up + py, 64), color)
				put.call(1, 5, 5, 3 + up, top)
				put.call(2, 2, 3, 3, skin)
				put.call(2, 1, 3, 1, hair)
				if up > 0:
					put.call(0, 2, 1, 4, skin)
					put.call(6, 2, 1, 4, skin)
	sheet.save_png(CROWD)
