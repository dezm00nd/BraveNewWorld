extends RefCounted

const MODEL_SIZE := Vector2(422, 365)
const WALL := 14.0


static func generate(slot: Rect2, rng: RandomNumberGenerator) -> Dictionary:
	var factor := Vector2(rng.randf_range(0.94, 1.0), rng.randf_range(0.92, 1.0))
	var size := (slot.size * factor).floor()
	var house := Rect2((slot.get_center() - size * 0.5).round(), size)
	var mirrored := rng.randi_range(0, 1) == 1
	var split := float(rng.randi_range(198, 224))
	var partition_door := float(rng.randi_range(133, 169))
	var west_door := float(rng.randi_range(227, 251))
	var east_entry := rng.randi_range(0, 1) == 1
	var kitchen_door := float(rng.randi_range(163, 198) if east_entry else rng.randi_range(265, 323))
	var north_window := float(rng.randi_range(109, 137))
	var west_window := float(rng.randi_range(137, 157))
	var east_window := float(rng.randi_range(75, 96))

	var doors: Array[Rect2] = [
		Rect2(0, west_door, WALL, 62),
		Rect2(split, partition_door, WALL, 64),
		Rect2(MODEL_SIZE.x - WALL, kitchen_door, WALL, 64) if east_entry else Rect2(kitchen_door, MODEL_SIZE.y - WALL, 64, WALL),
	]
	var windows: Array[Rect2] = [
		Rect2(north_window, 0, 55, WALL),
		Rect2(0, west_window, WALL, 56),
		Rect2(MODEL_SIZE.x - WALL, east_window, WALL, 56),
	]
	var walls: Array[Rect2] = []
	_wall_line(walls, Vector2.ZERO, Vector2.RIGHT, MODEL_SIZE.x, [windows[0]])
	_wall_line(walls, Vector2(0, MODEL_SIZE.y - WALL), Vector2.RIGHT, MODEL_SIZE.x, [] if east_entry else [doors[2]])
	_wall_line(walls, Vector2(0, WALL), Vector2.DOWN, MODEL_SIZE.y - 2.0 * WALL, [windows[1], doors[0]])
	_wall_line(walls, Vector2(MODEL_SIZE.x - WALL, WALL), Vector2.DOWN, MODEL_SIZE.y - 2.0 * WALL, [windows[2], doors[2]] if east_entry else [windows[2]])
	_wall_line(walls, Vector2(split, WALL), Vector2.DOWN, MODEL_SIZE.y - 2.0 * WALL, [doors[1]])

	var kitchen := Rect2(split + WALL, WALL, MODEL_SIZE.x - split - WALL * 2.0, MODEL_SIZE.y - WALL * 2.0)
	var counter_start := rng.randf_range(kitchen.position.x, kitchen.end.x - 167.0)
	var counter: Array[Rect2] = [Rect2(counter_start, WALL, 38, 30), Rect2(counter_start + 137, WALL, 30, 30), Rect2(counter_start + 38, WALL, 38, 30)]
	var sink := Rect2(counter_start + 76, WALL, 61, 30)
	var bed := Rect2(rng.randf_range(18.0, 43.0), WALL, 56, 79) if rng.randi_range(0, 1) == 0 else Rect2(WALL, rng.randf_range(28.0, 45.0), 56, 79)
	var sofa := Rect2(rng.randf_range(47.0, 78.0), MODEL_SIZE.y - WALL - 38.0, 104, 38)
	var furniture: Array[Rect2] = [Rect2(split + WALL, rng.randf_range(256.0, 271.0), 38, 48)]
	var yard: Array[Rect2] = [Rect2(-65, rng.randf_range(35.0, 56.0), 35, 53), Rect2(130, MODEL_SIZE.y + 33.0, 81, 30)]
	return {
		"house": house, "kitchen": _world_rect(kitchen, house, mirrored),
		"walls": _world_rects(walls, house, mirrored), "doors": _world_rects(doors, house, mirrored),
		"windows": _world_rects(windows, house, mirrored), "furniture": _world_rects(furniture, house, mirrored),
		"yard": _world_rects(yard, house, mirrored), "storage": _world_rects(counter, house, mirrored),
		"sink": _world_rect(sink, house, mirrored), "sofa": _world_rect(sofa, house, mirrored),
		"sofa_back_at_bottom": true,
		"bed": _world_rect(bed, house, mirrored),
	}


static func _wall_line(walls: Array[Rect2], start: Vector2, direction: Vector2, length: float, gaps: Array) -> void:
	var cursor := 0.0
	for gap: Rect2 in gaps:
		var begin := (gap.position - start).dot(direction)
		walls.append(Rect2(start + direction * cursor, direction * (begin - cursor) + direction.orthogonal().abs() * WALL))
		cursor = begin + gap.size.dot(direction)
	walls.append(Rect2(start + direction * cursor, direction * (length - cursor) + direction.orthogonal().abs() * WALL))


static func _world_rect(rect: Rect2, house: Rect2, mirrored: bool) -> Rect2:
	if mirrored:
		rect.position.x = MODEL_SIZE.x - rect.end.x
	var ratio := house.size / MODEL_SIZE
	var start := (house.position + rect.position * ratio).round()
	return Rect2(start, (house.position + rect.end * ratio).round() - start)


static func _world_rects(rects: Array[Rect2], house: Rect2, mirrored: bool) -> Array[Rect2]:
	var result: Array[Rect2] = []
	for rect in rects:
		result.append(_world_rect(rect, house, mirrored))
	return result
