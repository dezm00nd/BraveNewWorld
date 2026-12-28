extends RefCounted

const MODEL_SIZE := Vector2(422, 365)
const WALL := 14.0
const FENCE_WIDTH := 6.0
const WALKWAY_WIDTH := 28.0
const GATE_WIDTH := 48.0
const SIDE_WALKWAY_OFFSET := 17.0
const GARAGE_DEPTH := 192.0
const GARAGE_SIDE_CLEARANCE := FENCE_WIDTH + 32.0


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
	bed.position.x = minf(bed.position.x, 35.0)
	var sofa := Rect2(rng.randf_range(47.0, 78.0), MODEL_SIZE.y - WALL - 38.0, 104, 38)
	# Preserve the random sequence used by older saves for subsequent lots.
	rng.randf_range(256.0, 271.0)
	var yard: Array[Rect2] = [Rect2(-65, rng.randf_range(35.0, 56.0), 35, 53), Rect2(130, MODEL_SIZE.y + 33.0, 81, 30)]
	return {
		"house": house, "kitchen": _world_rect(kitchen, house, mirrored),
		"living": _world_rect(Rect2(WALL, WALL, split - WALL, MODEL_SIZE.y - WALL * 2.0), house, mirrored),
		"walls": _world_rects(walls, house, mirrored), "doors": _world_rects(doors, house, mirrored),
		"windows": _world_rects(windows, house, mirrored),
		"yard": _world_rects(yard, house, mirrored), "storage": _world_rects(counter, house, mirrored),
		"sink": _world_rect(sink, house, mirrored), "sofa": _world_rect(sofa, house, mirrored),
		# Leave a walkable gap below the corner cabinet even in the shortest house.
		"stove": _world_rect(Rect2(kitchen.position.x, 78, 32, 46), house, mirrored),
		"sofa_back_at_bottom": true,
		"bed": _world_rect(bed, house, mirrored),
		"rooms": service_rooms(house, split, mirrored),
	}


static func service_rooms(house: Rect2, split: float, mirrored: bool) -> Dictionary:
	var bath_floor := Rect2(106, WALL, split - 106, 119 - WALL)
	var bath_door := Rect2(122, 119, 62, WALL)
	var walls: Array[Rect2] = [Rect2(92, WALL, WALL, 119)]
	var doors: Array[Rect2] = [bath_door]
	_wall_line(walls, Vector2(106, 119), Vector2.RIGHT, split - 106, [bath_door])
	var living_wardrobe := Rect2(split - 25, 244, 25, 63)
	var pantry_wardrobe := Rect2()
	var pantry_floor := Rect2()
	# A separate roll keeps the room and its storage stable when loading a saved lot.
	var room_rng := RandomNumberGenerator.new()
	room_rng.seed = hash(house)
	if room_rng.randf() < 0.8:
		var left := split + WALL
		pantry_floor = Rect2(left, 247, 82, 57)
		pantry_wardrobe = Rect2(left, 251, 25, 49)
		var pantry_door := Rect2(pantry_floor.end.x, 251, WALL, 49)
		doors.append(pantry_door)
		walls.append(Rect2(left, 233, 82 + WALL, WALL))
		walls.append(Rect2(left, pantry_floor.end.y, 82 + WALL, WALL))
		_wall_line(walls, Vector2(pantry_floor.end.x, pantry_floor.position.y), Vector2.DOWN, pantry_floor.size.y, [pantry_door])
	return {
		"walls": _world_rects(walls, house, mirrored), "doors": _world_rects(doors, house, mirrored),
		"bath_floor": _world_rect(bath_floor, house, mirrored),
		"pantry_floor": _world_rect(pantry_floor, house, mirrored) if pantry_floor.has_area() else Rect2(),
		"toilet": _world_rect(Rect2(107, 65, 29, 43), house, mirrored),
		"bath": _world_rect(Rect2(split - 30, 51, 30, 68), house, mirrored),
		"living_wardrobe": _world_rect(living_wardrobe, house, mirrored),
		"tv": _world_rect(Rect2(71, 133, 46, 31), house, mirrored),
		"armchair": _world_rect(Rect2(100, 238, 42, 38), house, mirrored),
		"pantry_wardrobe": _world_rect(pantry_wardrobe, house, mirrored) if pantry_wardrobe.has_area() else Rect2(),
	}


static func garage(house: Rect2, expanded: bool, shelf_count: int, west_limit: float) -> Dictionary:
	var width := 156.0 if expanded else 66.0
	var east := house.position.x - 2.0 * SIDE_WALKWAY_OFFSET
	var west := minf(maxf(east - width, west_limit), east - 66.0)
	width = east - west
	var bounds := Rect2(west, house.position.y + 119.0, width, GARAGE_DEPTH)
	var door := Rect2(bounds.position.x + 11.0, bounds.end.y - WALL, width - 22.0, WALL)
	# Land in the cross-aisle between the parked car and the shutter.
	var window := Rect2(bounds.position.x, door.position.y - 56, WALL, 53)
	var walls: Array[Rect2] = []
	_wall_line(walls, bounds.position, Vector2.RIGHT, width, [])
	_wall_line(walls, Vector2(bounds.position.x, bounds.end.y - WALL), Vector2.RIGHT, width, [door])
	_wall_line(walls, bounds.position + Vector2(0, WALL), Vector2.DOWN, bounds.size.y - WALL * 2, [window])
	_wall_line(walls, bounds.position + Vector2(width - WALL, WALL), Vector2.DOWN, bounds.size.y - WALL * 2, [])
	var shelves: Array[Rect2] = []
	var cell := (width - WALL * 2) / shelf_count
	for i in range(shelf_count):
		shelves.append(Rect2(bounds.position + Vector2(WALL + i * cell + 1, WALL), Vector2(cell - 2, 20)))
	return {"bounds": bounds, "door": door, "window": window, "walls": walls, "shelves": shelves}


static func property_access(lot: Rect2, house: Rect2, entries: Array[Rect2], garage_door: Rect2, street_y: float) -> Dictionary:
	var front_y := lot.end.y - FENCE_WIDTH
	var fences: Array[Rect2] = [
		Rect2(lot.position.x, lot.position.y, lot.size.x, FENCE_WIDTH),
		Rect2(lot.position.x, lot.position.y, FENCE_WIDTH, lot.size.y),
		Rect2(lot.end.x - FENCE_WIDTH, lot.position.y, FENCE_WIDTH, lot.size.y),
	]
	var gates: Array[Rect2] = []
	var paths: Array[Rect2] = []
	var driveway := Rect2()
	for entry in entries:
		var center := entry.get_center()
		var path_x := center.x
		if entry.size.y > entry.size.x:
			path_x = house.position.x - SIDE_WALKWAY_OFFSET if center.x < house.get_center().x else house.end.x + SIDE_WALKWAY_OFFSET
			var left := minf(path_x, center.x)
			var right := maxf(path_x, center.x)
			paths.append(Rect2(left, center.y - WALKWAY_WIDTH * 0.5, right - left, WALKWAY_WIDTH))
		paths.append(Rect2(path_x - WALKWAY_WIDTH * 0.5, center.y - WALKWAY_WIDTH * 0.5, WALKWAY_WIDTH, street_y + 1.0 - center.y + WALKWAY_WIDTH * 0.5))
		gates.append(Rect2(path_x - GATE_WIDTH * 0.5, front_y, GATE_WIDTH, FENCE_WIDTH))
	var gaps := gates.duplicate()
	if garage_door.has_area():
		driveway = Rect2(garage_door.position.x, garage_door.end.y - 1.0, garage_door.size.x, street_y + 2.0 - garage_door.end.y)
		gaps.append(Rect2(driveway.position.x, front_y, driveway.size.x, FENCE_WIDTH))
	gaps.sort_custom(func(a: Rect2, b: Rect2) -> bool: return a.position.x < b.position.x)
	_wall_line(fences, Vector2(lot.position.x, front_y), Vector2.RIGHT, lot.size.x, gaps, FENCE_WIDTH)
	return {"fences": fences, "gates": gates, "paths": paths, "driveway": driveway}


static func shop(origin: Vector2, size: Vector2) -> Dictionary:
	var bounds := Rect2(origin, size)
	var door := Rect2(origin + Vector2((size.x - 84.0) * 0.5, 0), Vector2(84, WALL))
	var windows: Array[Rect2] = [
		Rect2(origin + Vector2(38, 0), Vector2(82, WALL)),
		Rect2(origin + Vector2(size.x - 120.0, 0), Vector2(82, WALL)),
	]
	var walls: Array[Rect2] = []
	_wall_line(walls, origin, Vector2.RIGHT, size.x, [windows[0], door, windows[1]])
	_wall_line(walls, Vector2(origin.x, bounds.end.y - WALL), Vector2.RIGHT, size.x, [])
	_wall_line(walls, origin + Vector2(0, WALL), Vector2.DOWN, size.y - 2.0 * WALL, [])
	_wall_line(walls, Vector2(bounds.end.x - WALL, origin.y + WALL), Vector2.DOWN, size.y - 2.0 * WALL, [])
	return {"bounds": bounds, "door": door, "windows": windows, "walls": walls}


static func _wall_line(walls: Array[Rect2], start: Vector2, direction: Vector2, length: float, gaps: Array, thickness := WALL) -> void:
	var cursor := 0.0
	var cross_section := direction.orthogonal().abs() * thickness
	for gap: Rect2 in gaps:
		var begin := clampf((gap.position - start).dot(direction), 0.0, length)
		if begin > cursor:
			walls.append(Rect2(start + direction * cursor, direction * (begin - cursor) + cross_section))
		cursor = maxf(cursor, minf(length, (gap.end - start).dot(direction)))
	if cursor < length:
		walls.append(Rect2(start + direction * cursor, direction * (length - cursor) + cross_section))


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
