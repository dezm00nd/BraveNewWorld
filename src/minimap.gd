extends Node2D

const Landscape = preload("res://landscape.gd")
const CELL_METERS := 4.0
const REVEAL_METERS := 24.0
const CHUNK_SHIFT := 5
const CHUNK_SIZE := 1 << CHUNK_SHIFT
const CHUNK_MASK := CHUNK_SIZE - 1
const MASK_SIZE := (CHUNK_SIZE * CHUNK_SIZE) >> 3
const PANEL := Rect2(310, 66, 580, 668)
const MAP := Rect2(344, 124, 512, 512)
const FOLLOW := Rect2(728, 660, 128, 34)
const PAPER := Color("#e9e4d5")
const MUTED := Color("#9eada8")
const FRAME := Color("#425451")
const FOG := Color("#111819")

class MapChunk:
	var mask := PackedByteArray()
	var texture: ImageTexture
	var dirty := true

	func _init() -> void:
		mask.resize(MASK_SIZE)

	func has_cell(index: int) -> bool:
		return (mask[index >> 3] & (1 << (index & 7))) != 0

	func reveal(index: int) -> void:
		if not has_cell(index):
			mask[index >> 3] = mask[index >> 3] | (1 << (index & 7))
			dirty = true

var _landscape: Landscape
var _houses: Array[Rect2]
var _garages: Array[Rect2]
var _shops: Array[Rect2]
var _roads: Array[Rect2]
var _bounds: Rect2
var _cell_size: float
var _map_size: Vector2i
var _chunks := {}
var _last_cell := Vector2i(-1, -1)
var _actor_position := Vector2.ZERO
var _actor_facing := Vector2.RIGHT
var _center := Vector2.ZERO
var _zoom := 1.0
var _dragging := false
var _font := ThemeDB.fallback_font


func configure(terrain: Landscape, houses: Array[Rect2], garages: Array[Rect2], shops: Array[Rect2], roads: Array[Rect2], pixels_per_meter: float) -> void:
	_landscape = terrain
	_houses = houses
	_garages = garages
	_shops = shops
	_roads = roads
	_bounds = terrain.bounds
	_cell_size = CELL_METERS * pixels_per_meter
	_map_size = Vector2i((_bounds.size / _cell_size).ceil())


func reset() -> void:
	close()
	_chunks.clear()
	_last_cell = Vector2i(-1, -1)


func open() -> void:
	_zoom = MAP.size.x / (240.0 * _cell_size / CELL_METERS)
	_center = _clamp_center(_actor_position)
	show()
	queue_redraw()


func close() -> void:
	_dragging = false
	hide()


func observe(position: Vector2, facing: Vector2) -> void:
	_actor_position = position
	_actor_facing = facing
	if visible:
		queue_redraw()
	if not _bounds.has_point(position):
		return
	var cell := Vector2i((position - _bounds.position) / _cell_size)
	if cell == _last_cell:
		return
	_last_cell = cell
	var radius := ceili(REVEAL_METERS / CELL_METERS)
	for y in range(maxi(0, cell.y - radius), mini(_map_size.y, cell.y + radius + 1)):
		for x in range(maxi(0, cell.x - radius), mini(_map_size.x, cell.x + radius + 1)):
			var offset := Vector2i(x, y) - cell
			if offset.length_squared() <= radius * radius:
				var key := Vector2i(x >> CHUNK_SHIFT, y >> CHUNK_SHIFT)
				if not _chunks.has(key):
					_chunks[key] = MapChunk.new()
				var chunk: MapChunk = _chunks[key]
				chunk.reveal((y & CHUNK_MASK) * CHUNK_SIZE + (x & CHUNK_MASK))


func save_exploration() -> Dictionary:
	var state := {}
	for key in _chunks:
		var chunk: MapChunk = _chunks[key]
		state[key] = chunk.mask
	return state


func restore_exploration(state: Variant) -> void:
	reset()
	if not state is Dictionary:
		return
	for key in state:
		var mask: Variant = state[key]
		if not key is Vector2i or not Rect2i(Vector2i.ZERO, _map_size).has_point(key * CHUNK_SIZE):
			continue
		if not mask is PackedByteArray or mask.size() != MASK_SIZE:
			continue
		var chunk := MapChunk.new()
		chunk.mask = mask
		_chunks[key] = chunk


func handle_map_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and _dragging:
		_center = _clamp_center(_center - event.relative / _zoom)
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_dragging = event.pressed and MAP.has_point(event.position)
			if event.pressed and FOLLOW.has_point(event.position):
				_center = _clamp_center(_actor_position)
		elif event.pressed and MAP.has_point(event.position) and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			var anchor: Vector2 = event.position - MAP.get_center()
			var old_zoom := _zoom
			var factor := 1.4 if event.button_index == MOUSE_BUTTON_WHEEL_UP else (1.0 / 1.4)
			_zoom = clampf(_zoom * factor, MAP.size.x / _bounds.size.x, MAP.size.x / (_cell_size * 24.0))
			_center = _clamp_center(_center + anchor / old_zoom - anchor / _zoom)
	queue_redraw()


func _clamp_center(center: Vector2) -> Vector2:
	var margin := MAP.size / (2.0 * _zoom)
	return center.clamp(_bounds.position + margin, _bounds.end - margin)


func _draw() -> void:
	if _landscape == null:
		return
	draw_rect(Rect2(0, 0, 1200, 800), Color(0.02, 0.04, 0.04, 0.61))
	draw_rect(PANEL, Color("#192224"))
	draw_rect(PANEL, FRAME, false)
	draw_string(_font, Vector2(344, 106), "Карта", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, PAPER)
	draw_rect(MAP, FOG)
	_draw_explored()
	var marker := MAP.get_center() + (_actor_position - _center) * _zoom
	if MAP.grow(-9).has_point(marker):
		var direction := _actor_facing.normalized()
		var side := direction.orthogonal() * 5.0
		var tail := marker - direction * 5.0
		var arrow := PackedVector2Array([marker + direction * 8.0, tail + side, marker - direction * 2.0, tail - side])
		draw_colored_polygon(arrow, Color("#b3e6bd"))
		arrow.append(arrow[0])
		draw_polyline(arrow, FOG, 1.1, true)
	draw_rect(MAP, FRAME, false)
	var hover := FOLLOW.has_point(get_local_mouse_position())
	draw_rect(FOLLOW, Color("#344b44") if hover else Color("#263633"))
	draw_rect(FOLLOW, FRAME, false)
	draw_string(_font, FOLLOW.position + Vector2(17, 22), "К герою", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, PAPER)
	draw_string(_font, Vector2(344, 680), "ЛКМ — перемещение   ·   Колесо — масштаб", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, MUTED)
	draw_string(_font, Vector2(344, 706), "M / Esc — закрыть", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, MUTED)


func _draw_explored() -> void:
	var span := _cell_size * CHUNK_SIZE
	var view := Rect2(_center - MAP.size / (2.0 * _zoom), MAP.size / _zoom)
	var first := Vector2i(((view.position - _bounds.position) / span).floor())
	var last := Vector2i(((view.end - _bounds.position) / span).floor())
	for y in range(first.y, last.y + 1):
		for x in range(first.x, last.x + 1):
			var key := Vector2i(x, y)
			if not _chunks.has(key):
				continue
			var chunk: MapChunk = _chunks[key]
			if chunk.dirty:
				_paint_chunk(chunk, key)
			var origin := _bounds.position + Vector2(key) * span
			var target := Rect2(MAP.position + (origin - view.position) * _zoom, Vector2.ONE * span * _zoom)
			var clipped := target.intersection(MAP)
			if clipped.has_area():
				var source := Rect2(clipped.position - target.position, clipped.size)
				draw_texture_rect_region(chunk.texture, clipped, Rect2(source.position / (_cell_size * _zoom), source.size / (_cell_size * _zoom)))


func _paint_chunk(chunk: MapChunk, key: Vector2i) -> void:
	var image := Image.create_empty(CHUNK_SIZE, CHUNK_SIZE, false, Image.FORMAT_RGBA8)
	image.fill(Color.TRANSPARENT)
	for y in range(CHUNK_SIZE):
		for x in range(CHUNK_SIZE):
			if chunk.has_cell(y * CHUNK_SIZE + x):
				var point := _bounds.position + (Vector2(key * CHUNK_SIZE) + Vector2(x + 0.5, y + 0.5)) * _cell_size
				image.set_pixel(x, y, _cell_color(point))
	if chunk.texture == null:
		chunk.texture = ImageTexture.create_from_image(image)
	else:
		chunk.texture.update(image)
	chunk.dirty = false


func _cell_color(point: Vector2) -> Color:
	if _landscape.town.has_point(point):
		for house in _houses:
			if house.has_point(point):
				return Color("#a39077")
		for garage in _garages:
			if garage.has_point(point):
				return Color("#8b8e87")
		for shop in _shops:
			if shop.has_point(point):
				return Color("#b2a27c")
		for road in _roads:
			if road.has_point(point):
				return Color("#5c6667")
		return Color("#586b47")
	return _landscape.minimap_color(point)
