extends RefCounted

const SHIRT_TONES := [
	Color("#b5b698"), Color("#8e594e"), Color("#698875"), Color("#638492"),
	Color("#9a8051"), Color("#7e7b9a"), Color("#aab6aa"), Color("#685957"),
]
const SHIRT_NAMES := ["кремовая", "бордовая", "зелёная", "голубая", "охра", "лиловая", "светло-серая", "графитовая"]
const PRINT_NAMES := ["однотонная", "в полоску", "в клетку", "с ромбами"]
const DENIM_TONES := [Color("#a5b9c6"), Color("#829eb3"), Color("#5e819f"), Color("#456583"), Color("#2d4460"), Color("#202d43")]
const DENIM_NAMES := ["выбеленные", "светло-голубые", "голубые", "синие", "тёмно-синие", "индиго"]
const SHIRT_VARIANTS := 32
const DENIM_VARIANTS := 6
const TILE := 192
const FOOTWEAR_ROW := 5
const UNDERSHIRT_ROW := 6
const SHORTS_ROW := 7
const BARE_FEET_ROW := 8
const WORN_ROW := 9
const OUTFIT_ROWS := 5
enum ShoeStyle { BARE, SNEAKERS, DRESS }
const BASES := [
	preload("res://artwork/survivor.png"), preload("res://artwork/survivor_resting.png"),
	preload("res://artwork/zombie.png"), preload("res://artwork/zombie_body.png"),
]

var _atlas: ImageTexture


static func outfit(seed_value: int) -> Vector2i:
	return Vector2i(posmod(hash([seed_value, 793]), SHIRT_VARIANTS), posmod(hash([seed_value, 391]), DENIM_VARIANTS))


static func shirt_tone(variant: int) -> Color:
	return SHIRT_TONES[variant >> 2]


static func shirt_description(variant: int) -> String:
	return "%s, %s" % [SHIRT_NAMES[variant >> 2], PRINT_NAMES[variant & 3]]


static func appearance(shirt: int, jeans: int, shirt_condition: int, jeans_condition: int) -> Vector4i:
	return Vector4i(shirt if shirt_condition > 0 else -1, jeans if jeans_condition > 0 else -1, shirt_condition, jeans_condition)


static func wear_stage(durability: int) -> int:
	if durability <= 0:
		return 3
	if durability <= 30:
		return 2
	return 1 if durability <= 70 else 0


func _wear_row(stage: int) -> int:
	return 0 if stage == 0 else WORN_ROW + (stage - 1) * OUTFIT_ROWS


func draw(canvas: Node2D, sprite: Texture2D, bounds: Rect2, tint: Color, variants: Vector4i, footwear := -1) -> void:
	canvas.draw_texture_rect(sprite, bounds, false, tint)
	var pose := BASES.find(sprite)
	if pose < 0:
		return
	if _atlas == null:
		_atlas = _build_atlas()
	var size := sprite.get_size()
	var shirt_stage := wear_stage(variants.z)
	var jeans_stage := wear_stage(variants.w)
	if shirt_stage > 0:
		canvas.draw_texture_rect_region(_atlas, bounds, Rect2(Vector2(pose, UNDERSHIRT_ROW) * TILE, size), tint)
	if variants.x >= 0 and shirt_stage < 3:
		var shirt := Rect2(Vector2(pose, _wear_row(shirt_stage) + (variants.x & 3)) * TILE, size)
		canvas.draw_texture_rect_region(_atlas, bounds, shirt, shirt_tone(variants.x) * tint)
	if jeans_stage > 0:
		canvas.draw_texture_rect_region(_atlas, bounds, Rect2(Vector2(pose, SHORTS_ROW) * TILE, size), tint)
	if variants.y >= 0 and jeans_stage < 3:
		var jeans := Rect2(Vector2(pose, _wear_row(jeans_stage) + 4) * TILE, size)
		canvas.draw_texture_rect_region(_atlas, bounds, jeans, DENIM_TONES[variants.y] * tint)
	if footwear == ShoeStyle.BARE:
		canvas.draw_texture_rect_region(_atlas, bounds, Rect2(Vector2(pose, BARE_FEET_ROW) * TILE, size), tint)
	elif footwear >= 0:
		var leather := Color("#715140") if footwear == ShoeStyle.DRESS else Color("#adbaa9")
		canvas.draw_texture_rect_region(_atlas, bounds, Rect2(Vector2(pose, FOOTWEAR_ROW) * TILE, size), leather * tint)


func _build_atlas() -> ImageTexture:
	var atlas := Image.create_empty(TILE * BASES.size(), TILE * (WORN_ROW + 2 * OUTFIT_ROWS), false, Image.FORMAT_RGBA8)
	for pose in range(BASES.size()):
		var base: Image = BASES[pose].get_image()
		if base.is_compressed():
			base.decompress()
		var shirt := Image.create_empty(base.get_width(), base.get_height(), false, Image.FORMAT_RGBA8)
		var jeans := Image.create_empty(base.get_width(), base.get_height(), false, Image.FORMAT_RGBA8)
		var shoes := Image.create_empty(base.get_width(), base.get_height(), false, Image.FORMAT_RGBA8)
		_paint_masks(pose, shirt, jeans)
		_paint_shoes(pose, shoes)
		for y in range(base.get_height()):
			for x in range(base.get_width()):
				var pixel := base.get_pixel(x, y)
				if pixel.a < 0.05:
					continue
				var shade := clampf(0.37 + pixel.get_luminance() * 1.35, 0.0, 1.0)
				var shirt_alpha := shirt.get_pixel(x, y).a * pixel.a
				var denim_alpha := jeans.get_pixel(x, y).a * pixel.a
				var tear_distance := _tear_distance(x, y, pose) if shirt_alpha > 0.0 or denim_alpha > 0.0 else 0.0
				if shirt_alpha > 0.0:
					var horizontal := (pose & 1) != 0
					var u := y if horizontal else x
					var v := x if horizontal else y
					for pattern in range(4):
						var value := clampf(shade * _print_shade(u, v, pattern), 0.0, 1.0)
						_paint_fabric(atlas, pose * TILE + x, y, pattern, Color(value, value, value, shirt_alpha), tear_distance)
					var torso := y >= 24 and y <= 70 if horizontal else x < 111
					var tone := Color("#9b9c8e") if torso else Color("#a89886")
					atlas.set_pixel(pose * TILE + x, UNDERSHIRT_ROW * TILE + y, Color(tone.darkened((1.0 - shade) * 0.55), shirt_alpha))
				if denim_alpha > 0.0:
					var denim_tear := tear_distance
					if pose == 2:
						# The standing zombie shows only two narrow patches of denim.
						var near_knee := float(absi(x - 121) + absi(y - 86))
						var far_knee := float(absi(x - 101) + absi(y - 120))
						denim_tear = minf(tear_distance, minf(near_knee, far_knee) * 1.45)
					_paint_fabric(atlas, pose * TILE + x, y, 4, Color(shade, shade, shade, denim_alpha), denim_tear)
					var shorts := x > 57 if (pose & 1) != 0 else x < 135
					var tone := Color("#575451") if shorts else Color("#a89886")
					atlas.set_pixel(pose * TILE + x, SHORTS_ROW * TILE + y, Color(tone.darkened((1.0 - shade) * 0.55), denim_alpha))
				var shoe_alpha := shoes.get_pixel(x, y).a * pixel.a
				if shoe_alpha > 0.0:
					atlas.set_pixel(pose * TILE + x, FOOTWEAR_ROW * TILE + y, Color(shade, shade, shade, shoe_alpha))
					atlas.set_pixel(pose * TILE + x, BARE_FEET_ROW * TILE + y, Color(Color("#9f8f80").darkened((1.0 - shade) * 0.6), shoe_alpha))
	return ImageTexture.create_from_image(atlas)


func _tear_distance(x: int, y: int, pose: int) -> float:
	var band := floori((y + 9.0 * pose) / 51.0)
	var u := absf(fposmod(x + 19.0 * band + 11.0 * pose, 55.0) - 27.5)
	var v := absf(fposmod(y + 9.0 * pose, 51.0) - 25.5)
	return u * 0.84 + v * 1.18 + float((x * 7 + y * 11) % 17 - 8) * 0.40


func _paint_fabric(atlas: Image, x: int, y: int, offset: int, tone: Color, distance: float) -> void:
	atlas.set_pixel(x, offset * TILE + y, tone)
	if distance > 13.0:
		atlas.set_pixel(x, (WORN_ROW + offset) * TILE + y, tone.darkened(0.17) if distance < 16.0 else tone)
	if distance > 27.0:
		atlas.set_pixel(x, (WORN_ROW + OUTFIT_ROWS + offset) * TILE + y, tone.darkened(0.26) if distance < 32.0 else tone.darkened(0.10))


func _print_shade(x: int, y: int, pattern: int) -> float:
	match pattern:
		1:
			return 0.64 if x % 26 < 7 else 1.11
		2:
			return (0.72 if x % 32 < 10 else 1.05) * (0.72 if y % 32 < 10 else 1.05)
		3:
			return 1.33 if absi(x % 29 - 14) + absi(y % 29 - 14) < 7 else 0.85
	return 1.03


func _paint_masks(pose: int, shirt: Image, jeans: Image) -> void:
	match pose:
		0:
			_polygon(shirt, [Vector2(34, 35), Vector2(60, 10), Vector2(107, 1), Vector2(126, 22), Vector2(120, 42), Vector2(86, 39), Vector2(54, 48)])
			_polygon(shirt, [Vector2(42, 120), Vector2(60, 111), Vector2(86, 110), Vector2(116, 101), Vector2(133, 107), Vector2(145, 120), Vector2(133, 149), Vector2(113, 163), Vector2(104, 180), Vector2(81, 192), Vector2(58, 179), Vector2(44, 153)])
			_polygon(jeans, [Vector2(136, 90), Vector2(153, 85), Vector2(162, 89), Vector2(160, 103), Vector2(144, 110)])
			_polygon(jeans, [Vector2(137, 119), Vector2(160, 122), Vector2(160, 140), Vector2(148, 151), Vector2(128, 153)])
		1:
			_polygon(shirt, [Vector2(65, 11), Vector2(86, 3), Vector2(125, 0), Vector2(157, 9), Vector2(168, 20), Vector2(169, 29), Vector2(133, 35), Vector2(167, 52), Vector2(152, 67), Vector2(132, 76), Vector2(86, 77), Vector2(66, 65), Vector2(74, 51), Vector2(90, 39), Vector2(66, 25)])
			_polygon(jeans, [Vector2(15, 17), Vector2(69, 14), Vector2(89, 27), Vector2(89, 48), Vector2(73, 63), Vector2(16, 61), Vector2(16, 46), Vector2(58, 44), Vector2(62, 38), Vector2(15, 36)])
		2:
			_polygon(shirt, [Vector2(1, 85), Vector2(10, 48), Vector2(42, 14), Vector2(87, 2), Vector2(126, 5), Vector2(134, 24), Vector2(108, 38), Vector2(76, 39), Vector2(48, 50), Vector2(44, 75), Vector2(41, 104), Vector2(61, 125), Vector2(108, 124), Vector2(127, 142), Vector2(136, 168), Vector2(109, 185), Vector2(70, 191), Vector2(38, 176), Vector2(13, 149), Vector2(1, 113)])
			_polygon(jeans, [Vector2(116, 69), Vector2(132, 73), Vector2(131, 94), Vector2(106, 106), Vector2(98, 96)])
			_polygon(jeans, [Vector2(99, 103), Vector2(109, 108), Vector2(113, 125), Vector2(100, 137), Vector2(82, 125)])
		3:
			_polygon(shirt, [Vector2(86, 19), Vector2(112, 17), Vector2(102, 6), Vector2(120, 1), Vector2(142, 10), Vector2(155, 22), Vector2(168, 33), Vector2(168, 63), Vector2(149, 81), Vector2(123, 96), Vector2(104, 95), Vector2(94, 85), Vector2(112, 76), Vector2(88, 76)])
			_polygon(jeans, [Vector2(13, 19), Vector2(61, 23), Vector2(91, 23), Vector2(98, 33), Vector2(96, 60), Vector2(88, 75), Vector2(46, 74), Vector2(13, 70), Vector2(13, 48), Vector2(51, 48), Vector2(58, 43), Vector2(13, 41)])


func _polygon(image: Image, vertices: Array[Vector2]) -> void:
	var polygon := PackedVector2Array(vertices)
	var bounds := Rect2(polygon[0], Vector2.ZERO)
	for point in polygon:
		bounds = bounds.expand(point)
	for y in range(int(bounds.position.y), mini(ceili(bounds.end.y), image.get_height())):
		for x in range(int(bounds.position.x), mini(ceili(bounds.end.x), image.get_width())):
			if Geometry2D.is_point_in_polygon(Vector2(x + 0.5, y + 0.5), polygon):
				image.set_pixel(x, y, Color.WHITE)


func _paint_shoes(pose: int, shoes: Image) -> void:
	if pose == 2:
		_polygon(shoes, [Vector2(124, 67), Vector2(143, 71), Vector2(145, 90), Vector2(130, 98), Vector2(123, 94)])
		_polygon(shoes, [Vector2(101, 103), Vector2(117, 108), Vector2(116, 127), Vector2(105, 134), Vector2(97, 125)])
	elif pose == 3:
		_polygon(shoes, [Vector2(0, 17), Vector2(19, 17), Vector2(19, 41), Vector2(0, 43)])
		_polygon(shoes, [Vector2(0, 48), Vector2(19, 49), Vector2(19, 74), Vector2(0, 76)])
