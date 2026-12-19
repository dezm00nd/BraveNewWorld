extends RefCounted

const WIDTH_METERS := 10000.0
const CHUNK_METERS := 40.0
const GROUND_SAMPLES := 80
const CACHE_LIMIT := 64
const MAX_CROWN_METERS := 4.2
const YOUNG_TRUNK_MIN_RADIUS := 0.05
const YOUNG_TRUNK_MAX_RADIUS := 0.25
const MATURE_TRUNK_MAX_RADIUS := 0.48
const BRANCH_SPEED := 0.5
enum Water { LAND, SHALLOW, DEEP }

class Chunk:
	var trees := PackedVector4Array()
	var bushes := PackedVector4Array()
	var ground: Texture2D

var bounds: Rect2
var town: Rect2
var scale: float
var chunk_size: float
var seed_value: int
var vegetation := FastNoiseLite.new()
var banks := FastNoiseLite.new()
var lakes: Array[Rect2] = []
var river_positions := PackedFloat32Array()
var ford_offset := 0.0
var chunks := {}
var crown_texture: Texture2D
var felled_trees := {}


func _init(settlement: Rect2, pixels_per_meter: float) -> void:
	town = settlement
	scale = pixels_per_meter
	chunk_size = CHUNK_METERS * scale
	var size := Vector2.ONE * WIDTH_METERS * scale
	bounds = Rect2(town.get_center() - size * 0.5, size)
	vegetation.frequency = 0.004
	banks.frequency = 0.0012


func populate(world_seed: int) -> void:
	seed_value = world_seed
	vegetation.seed = hash([world_seed, 1])
	banks.seed = hash([world_seed, 2])
	var random := RandomNumberGenerator.new()
	random.seed = hash([world_seed, 3])
	ford_offset = random.randf_range(0.0, 320.0)
	river_positions = PackedFloat32Array([random.randf_range(-2200.0, -1500.0), random.randf_range(1500.0, 2200.0)])
	lakes.clear()
	for y in [-1.0, 1.0]:
		for x in [-1.0, 1.0]:
			for i in range(2):
				var center := Vector2(x * random.randf_range(650.0, 4400.0), y * random.randf_range(650.0, 4400.0))
				var radius := Vector2(random.randf_range(65.0, 235.0), random.randf_range(45.0, 170.0))
				lakes.append(Rect2(center - radius, radius * 2.0))
	chunks.clear()
	felled_trees.clear()


func _water(point: Vector2) -> Water:
	var shore := banks.get_noise_2dv(point)
	for lake in lakes:
		if lake.grow(65.0).has_point(point):
			var normalized := (point - lake.get_center()) / (lake.size * 0.5)
			if normalized.length_squared() < 1.0 + shore * 0.48:
				return Water.DEEP
	for i in range(river_positions.size()):
		var center := river_positions[i] + 540.0 * banks.get_noise_2d(i * 3200.0, point.y)
		center += 95.0 * sin(point.y / 190.0 + i * 2.0)
		var width := 7.0 + shore * 4.0
		if absf(point.x - center) < width:
			var ford := fposmod(point.y + ford_offset + i * 110.0, 320.0)
			return Water.SHALLOW if ford < 7.0 else Water.DEEP
	return Water.LAND


func _meters(point: Vector2) -> Vector2:
	return (point - town.get_center()) / scale


func minimap_color(point: Vector2) -> Color:
	var local := _meters(point)
	match _water(local):
		Water.DEEP:
			return Color("#406f81")
		Water.SHALLOW:
			return Color("#6d9496")
	var forest := smoothstep(-0.10, 0.30, vegetation.get_noise_2dv(local))
	return Color("#879059").lerp(Color("#304f3c"), forest)


func _chunk_area(area: Rect2) -> Rect2i:
	var first := Vector2i((area.position / chunk_size).floor())
	var end := Vector2i((area.end / chunk_size).floor()) + Vector2i.ONE
	return Rect2i(first, end - first)


func _chunk(coord: Vector2i) -> Chunk:
	if chunks.has(coord):
		var cached: Chunk = chunks[coord]
		chunks.erase(coord)
		chunks[coord] = cached
		return cached
	if chunks.size() >= CACHE_LIMIT:
		chunks.erase(chunks.keys()[0])
	var chunk := Chunk.new()
	chunks[coord] = chunk
	var random := RandomNumberGenerator.new()
	random.seed = hash([seed_value, coord])
	var origin := Vector2(coord) * chunk_size
	var border := town.grow(12.0 * scale)
	for y in range(7):
		for x in range(7):
			var point := origin + (Vector2(x, y) + Vector2(random.randf(), random.randf())) * (chunk_size / 7.0)
			if border.has_point(point) or not bounds.has_point(point):
				continue
			var meters := _meters(point)
			if _water(meters) != Water.LAND:
				continue
			var forest := vegetation.get_noise_2dv(meters)
			if forest > 0.055 and random.randf() < clampf(0.42 + forest, 0.0, 0.96):
				var young := posmod(hash([seed_value, point]), 4) == 0
				var trunk := random.randf_range(YOUNG_TRUNK_MIN_RADIUS if young else 0.25, YOUNG_TRUNK_MAX_RADIUS if young else MATURE_TRUNK_MAX_RADIUS)
				# Use the same number of random draws per tree to keep the seeded placements stable.
				var crown := random.randf_range(2.0, MAX_CROWN_METERS)
				if young:
					var size := inverse_lerp(YOUNG_TRUNK_MIN_RADIUS, YOUNG_TRUNK_MAX_RADIUS, trunk)
					crown = lerpf(0.7, 1.9, size)
				if not felled_trees.has(point):
					chunk.trees.append(Vector4(point.x, point.y, trunk * scale, crown * scale))
			elif random.randf() < (0.21 if forest > -0.15 else 0.045):
				chunk.bushes.append(Vector4(point.x, point.y, random.randf_range(0.6, 1.35) * scale, random.randf()))
	return chunk


func nearest_tree(position: Vector2, reach: float) -> Vector4:
	if town.grow(6.0 * scale).has_point(position):
		return Vector4.ZERO
	var search := reach + maxf(YOUNG_TRUNK_MAX_RADIUS, MATURE_TRUNK_MAX_RADIUS) * scale
	var area := _chunk_area(Rect2(position, Vector2.ZERO).grow(search))
	var nearest := Vector4.ZERO
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			for tree in _chunk(Vector2i(x, y)).trees:
				var distance := position.distance_to(Vector2(tree.x, tree.y)) - tree.z
				if distance < reach:
					reach = distance
					nearest = tree
	return nearest


func fell_tree(tree: Vector4) -> bool:
	var position := Vector2(tree.x, tree.y)
	# Rounded coordinates can land exactly on a chunk boundary.
	var area := _chunk_area(Rect2(position, Vector2.ZERO).grow(0.1))
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			var chunk := _chunk(Vector2i(x, y))
			var index := chunk.trees.find(tree)
			if index >= 0:
				felled_trees[position] = true
				chunk.trees.remove_at(index)
				return true
	return false


func save_felled_trees() -> PackedVector2Array:
	return PackedVector2Array(felled_trees.keys())


func restore_felled_trees(stored: Variant) -> void:
	felled_trees.clear()
	if stored is PackedVector2Array:
		for point: Vector2 in stored:
			if point.is_finite() and bounds.has_point(point):
				felled_trees[point] = true
	chunks.clear()


func blocks(point: Vector2, radius: float) -> bool:
	if town.grow(6.0 * scale).has_point(point):
		return false
	if _water(_meters(point)) == Water.DEEP:
		return true
	var reach := radius + maxf(YOUNG_TRUNK_MAX_RADIUS, MATURE_TRUNK_MAX_RADIUS) * scale
	var area := _chunk_area(Rect2(point, Vector2.ZERO).grow(reach))
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			for tree in _chunk(Vector2i(x, y)).trees:
				if point.distance_squared_to(Vector2(tree.x, tree.y)) < (radius + tree.z) ** 2:
					return true
	return false


func movement_factor(point: Vector2) -> float:
	if town.grow(6.0 * scale).has_point(point):
		return 1.0
	var area := _chunk_area(Rect2(point, Vector2.ZERO).grow(MAX_CROWN_METERS * scale))
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			for tree in _chunk(Vector2i(x, y)).trees:
				if point.distance_squared_to(Vector2(tree.x, tree.y)) < tree.w * tree.w:
					return BRANCH_SPEED
	return 1.0


func draw_ground(canvas: Node2D, visible: Rect2) -> void:
	var area := _chunk_area(visible)
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			var coord := Vector2i(x, y)
			var rect := Rect2(Vector2(coord) * chunk_size, Vector2.ONE * chunk_size)
			if town.encloses(rect) or not bounds.intersects(rect):
				continue
			var chunk := _chunk(coord)
			if chunk.ground == null:
				chunk.ground = _paint_ground(rect.position)
			var region := Rect2(Vector2.ONE, Vector2.ONE * GROUND_SAMPLES)
			canvas.draw_texture_rect_region(chunk.ground, rect, region, Color.WHITE, false, false)


func _paint_ground(origin: Vector2) -> Texture2D:
	var image := Image.create_empty(GROUND_SAMPLES + 2, GROUND_SAMPLES + 2, false, Image.FORMAT_RGBA8)
	var step := chunk_size / GROUND_SAMPLES
	for y in range(image.get_height()):
		for x in range(image.get_width()):
			var point := origin + Vector2(x - 0.5, y - 0.5) * step
			if town.has_point(point):
				continue
			var meters := _meters(point)
			var damp := banks.get_noise_2dv(meters)
			var cover := vegetation.get_noise_2dv(meters)
			var tint := Color(0.41, 0.44, 0.25, 0.55).lerp(Color(0.16, 0.24, 0.15, 0.68), smoothstep(-0.13, 0.26, cover))
			match _water(meters):
				Water.DEEP:
					var ripples := sin(meters.y * 2.1 + sin(meters.x * 0.22) + damp * 17.0)
					tint = Color(0.13, 0.24, 0.25).lightened(0.06 + ripples * 0.025 + damp * 0.07)
				Water.SHALLOW:
					tint = Color(0.32, 0.37, 0.30).lightened(damp * 0.12)
			image.set_pixel(x, y, tint)
	return ImageTexture.create_from_image(image)


func draw_plants(canvas: Node2D, visible: Rect2, player: Vector2, crowns: bool, shaking_tree := Vector4.ZERO, shake := Vector2.ZERO) -> void:
	if crown_texture == null:
		crown_texture = _paint_crown()
	var area := _chunk_area(visible.grow(MAX_CROWN_METERS * scale))
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			var chunk := _chunk(Vector2i(x, y))
			for tree in chunk.trees:
				var center := Vector2(tree.x, tree.y)
				var rect := Rect2(center, Vector2.ZERO).grow(tree.w)
				if tree == shaking_tree:
					rect.position += shake
				if not visible.intersects(rect):
					continue
				if crowns:
					var alpha := 0.4 if center.distance_squared_to(player) < tree.w * tree.w else 0.96
					var warmth := 0.87 + fposmod(tree.x + tree.y, 23.0) / 100.0
					canvas.draw_texture_rect(crown_texture, rect, false, Color(warmth, 1.0, 0.94, alpha))
				else:
					canvas.draw_texture_rect(crown_texture, Rect2(rect.position + Vector2(tree.w * 0.22, tree.w * 0.18), rect.size), false, Color(0.06, 0.08, 0.04, 0.36))
					canvas.draw_circle(center, tree.z, Color("#514638"), true, -1.0, true)
			if not crowns:
				for bush in chunk.bushes:
					var rect := Rect2(Vector2(bush.x, bush.y), Vector2.ZERO).grow(bush.z)
					if visible.intersects(rect):
						canvas.draw_texture_rect(crown_texture, rect, false, Color(1.02, 1.03, 0.78 + bush.w * 0.22))


func _paint_crown() -> Texture2D:
	var image := Image.create_empty(128, 128, false, Image.FORMAT_RGBA8)
	var leaves := FastNoiseLite.new()
	leaves.seed = 89123
	leaves.frequency = 0.17
	for y in range(128):
		for x in range(128):
			var point := Vector2(x - 63.5, y - 63.5)
			var clusters := leaves.get_noise_2dv(point * 0.36)
			var edge := 56.0 - point.length() + clusters * 27.0 + cos(point.angle() * 7.0) * 3.0
			var tone := clampf(0.52 + clusters * 0.83 + leaves.get_noise_2dv(point * 2.6) * 0.33 - (point.x + point.y) * 0.004, 0.0, 1.0)
			var leaf := Color("#202f21").lerp(Color("#66754a"), tone)
			leaf.a = smoothstep(-2.0, 2.0, edge)
			image.set_pixel(x, y, leaf)
	return ImageTexture.create_from_image(image)
