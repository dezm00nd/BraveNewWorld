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
var village: Rect2
var highway: Rect2
var scale: float
var chunk_size: float
var seed_value: int
var vegetation := FastNoiseLite.new()
var banks := FastNoiseLite.new()
var lakes: Array[Rect2] = []
var river_positions := PackedFloat32Array()
var ford_offset := 0.0
var chunks := {}
const CANOPIES = preload("res://artwork/canopies.png")
var foliage: Array[Texture2D] = []
var shadow_vector := Vector2.ZERO
var sunlight := 0.0
var felled_trees := {}
# Settlement trunks are indexed with building obstacles for navigation and vehicles.
var yard_trunks := {}
var yard_by_chunk := {}


func _init(settlement: Rect2, pixels_per_meter: float, rural: Rect2, road: Rect2) -> void:
	town = settlement
	village = rural
	highway = road
	scale = pixels_per_meter
	chunk_size = CHUNK_METERS * scale
	var size := Vector2.ONE * WIDTH_METERS * scale
	bounds = Rect2(town.get_center() - size * 0.5, size)
	vegetation.frequency = 0.004
	banks.frequency = 0.0012


func in_settlement(point: Vector2, margin := 0.0) -> bool:
	return town.grow(margin).has_point(point) or village.grow(margin).has_point(point)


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
	yard_trunks.clear()
	yard_by_chunk.clear()


func plant_yard(lot: Rect2, reserved: Array[Rect2], rural: bool) -> void:
	var random := RandomNumberGenerator.new()
	random.seed = hash([seed_value, lot, 714])
	var remaining := random.randi_range(2, 5) if rural else random.randi_range(1, 3)
	var nearby: Array[Rect2] = []
	for rect in reserved:
		if lot.grow(32).intersects(rect):
			nearby.append(rect)
	for attempt in range(96):
		# Try smaller trees towards the end so narrow yards still get saplings.
		var trunk := random.randf_range(0.09, 0.4 if attempt < 48 else 0.16)
		var crown := lerpf(0.7, 1.9, inverse_lerp(0.05, 0.25, trunk)) if trunk < 0.25 else 2.0 + (trunk - 0.25) * 6.0
		var clearance := maxf(crown * scale, 44.0 + trunk * scale)
		var inner := lot.grow(-clearance)
		if not inner.has_area():
			continue
		var point := (inner.position + Vector2(random.randf(), random.randf()) * inner.size).round()
		var space := Rect2(point, Vector2.ZERO).grow(clearance)
		if nearby.any(func(rect: Rect2) -> bool: return space.intersects(rect)):
			continue
		nearby.append(space)
		var coord := Vector2i((point / chunk_size).floor())
		if not yard_by_chunk.has(coord):
			yard_by_chunk[coord] = []
		yard_by_chunk[coord].append(Vector4(point.x, point.y, trunk * scale, crown * scale))
		yard_trunks[point] = Rect2(point, Vector2.ZERO).grow(trunk * scale)
		remaining -= 1
		if remaining == 0:
			break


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
	if yard_by_chunk.has(coord):
		for tree: Vector4 in yard_by_chunk[coord]:
			if not felled_trees.has(Vector2(tree.x, tree.y)):
				chunk.trees.append(tree)
	var random := RandomNumberGenerator.new()
	random.seed = hash([seed_value, coord])
	var origin := Vector2(coord) * chunk_size
	var border := town.grow(12.0 * scale)
	var rural_border := village.grow(7.0 * scale)
	var roadside := highway.grow(MAX_CROWN_METERS * scale + 12.0)
	for y in range(7):
		for x in range(7):
			var point := origin + (Vector2(x, y) + Vector2(random.randf(), random.randf())) * (chunk_size / 7.0)
			if border.has_point(point) or rural_border.has_point(point) or roadside.has_point(point) or not bounds.has_point(point):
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
	if in_settlement(point, 6.0 * scale) or highway.grow(10.0).has_point(point):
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
	if highway.has_point(point):
		return 1.0
	var area := _chunk_area(Rect2(point, Vector2.ZERO).grow(MAX_CROWN_METERS * scale))
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			for tree in _chunk(Vector2i(x, y)).trees:
				if point.distance_squared_to(Vector2(tree.x, tree.y)) < tree.w * tree.w:
					return BRANCH_SPEED
	return 1.0


func draw_ground(canvas: Node2D, visible: Rect2, surface_mask := false) -> void:
	var area := _chunk_area(visible)
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			var coord := Vector2i(x, y)
			var rect := Rect2(Vector2(coord) * chunk_size, Vector2.ONE * chunk_size)
			if town.encloses(rect) or village.encloses(rect):
				if surface_mask:
					canvas.draw_rect(rect, Color.BLACK)
				continue
			if not bounds.intersects(rect):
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
			if in_settlement(point) or highway.grow(10.0).has_point(point):
				continue
			var distance := minf(point.distance_to(point.clamp(town.position, town.end)), point.distance_to(point.clamp(village.position, village.end)))
			var meters := _meters(point)
			var damp := banks.get_noise_2dv(meters)
			var cover := vegetation.get_noise_2dv(meters)
			var patch := vegetation.get_noise_2dv(meters * 24.0)
			var forest := smoothstep(-0.13, 0.26, cover)
			var tint := Color("#aa9957").lerp(Color("#425631"), forest)
			tint = tint.lerp(Color("#766144"), smoothstep(0.18, 0.52, patch))
			tint.a = clampf(0.31 + patch * 0.28, 0.12, 0.55)
			match _water(meters):
				Water.DEEP:
					var ripples := sin(meters.y * 2.1 + sin(meters.x * 0.22) + damp * 17.0)
					var glint := vegetation.get_noise_2dv(meters * Vector2(31, 170))
					tint = Color("#244044").lightened(0.06 + ripples * 0.018 + damp * 0.07 + glint * 0.12)
				Water.SHALLOW:
					tint = Color(0.32, 0.37, 0.30).lightened(damp * 0.12)
			if distance < 160.0 and tint.a < 1.0:
				tint.a *= smoothstep(0.0, 160.0, distance)
			image.set_pixel(x, y, tint)
	return ImageTexture.create_from_image(image)


func draw_plants(canvas: Node2D, visible: Rect2, player: Vector2, crowns: bool, shaking_tree := Vector4.ZERO, shake := Vector2.ZERO) -> void:
	if foliage.is_empty():
		# Downsample once, keeping neighbouring atlas cells out of the leaf edges.
		var atlas := CANOPIES.get_image()
		for i in range(4):
			var image := atlas.get_region(Rect2i((i % 2) * 627, (i >> 1) * 627, 627, 627))
			var size := 80 if i == 3 else 224
			image.resize(size, size, Image.INTERPOLATE_LANCZOS)
			foliage.append(ImageTexture.create_from_image(image))
	var area := _chunk_area(visible.grow(MAX_CROWN_METERS * scale * 1.65))
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			var chunk := _chunk(Vector2i(x, y))
			for tree in chunk.trees:
				var center := Vector2(tree.x, tree.y)
				var rect := Rect2(center, Vector2.ZERO).grow(tree.w)
				if tree == shaking_tree:
					rect.position += shake
				var cast := Rect2(rect.position + shadow_vector * tree.w * 0.38, rect.size)
				if not visible.intersects(rect) and (crowns or not visible.intersects(cast)):
					continue
				var variety := posmod(hash(center), 3)
				var texture := foliage[variety]
				if crowns:
					var near := smoothstep(tree.w * 0.72, tree.w * 1.12, center.distance_to(player))
					var tone := 0.78 + fposmod(tree.x + tree.y, 22.0) * 0.01
					canvas.draw_texture_rect(texture, rect, false, Color(tone, 0.93, 0.91, lerpf(0.32, 1.0, near)))
				else:
					canvas.draw_texture_rect(texture, cast, false, Color(0.05, 0.08, 0.10, 0.19 + sunlight * 0.39))
					canvas.draw_circle(center, tree.z, Color("#362a22"), true, -1.0, true)
					canvas.draw_circle(center - shadow_vector * tree.z * 0.13, tree.z * 0.81, Color("#6b543c"), true, -1.0, true)
			if not crowns:
				for bush in chunk.bushes:
					var rect := Rect2(Vector2(bush.x, bush.y), Vector2.ZERO).grow(bush.z)
					if visible.intersects(rect):
						var shade := Rect2(rect.position + shadow_vector * bush.z * 0.27, rect.size)
						canvas.draw_texture_rect(foliage[3], shade, false, Color(0.08, 0.09, 0.1, 0.36))
						canvas.draw_texture_rect(foliage[3], rect, false, Color(0.75 + bush.w * 0.18, 0.87, 0.82))
