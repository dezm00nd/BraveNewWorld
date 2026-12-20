extends RefCounted

const BEAM_RAYS := 33
const MAX_VISIBLE_REGIONS := 48


class Room:
	var rect: Rect2
	var sections: Array[Rect2] = []
	var lamp: Vector2
	var label: String
	var lit := false

	func _init(bounds: Rect2, door: Rect2, room_label: String, cutout := Rect2()) -> void:
		label = room_label
		var edge := bounds.grow(-4.0)
		var point := door.get_center().clamp(edge.position, edge.end)
		if door.size.x >= door.size.y:
			point.x = door.end.x + 8.0 if door.end.x + 8.0 <= edge.end.x else door.position.x - 8.0
		else:
			point.y = door.end.y + 8.0 if door.end.y + 8.0 <= edge.end.y else door.position.y - 8.0
		rect = Rect2(point.clamp(edge.position, edge.end) - Vector2(5, 5), Vector2(10, 10))
		var hole := bounds.intersection(cutout)
		if hole.has_area():
			for strip: Rect2 in [
				Rect2(bounds.position, Vector2(bounds.size.x, hole.position.y - bounds.position.y)),
				Rect2(bounds.position.x, hole.end.y, bounds.size.x, bounds.end.y - hole.end.y),
				Rect2(bounds.position.x, hole.position.y, hole.position.x - bounds.position.x, hole.size.y),
				Rect2(hole.end.x, hole.position.y, bounds.end.x - hole.end.x, hole.size.y),
			]:
				if strip.has_area():
					sections.append(strip)
		else:
			sections.append(bounds)
		var largest := Rect2()
		for section in sections:
			if section.get_area() > largest.get_area():
				largest = section
		lamp = largest.get_center()

	func contains(point: Vector2) -> bool:
		for section in sections:
			if section.has_point(point):
				return true
		return false


static func ray_distance(origin: Vector2, inverse_direction: Vector2, rect: Rect2, limit: float) -> float:
	var a := (rect.position - origin) * inverse_direction
	var b := (rect.end - origin) * inverse_direction
	var entry := maxf(minf(a.x, b.x), minf(a.y, b.y))
	var exit := minf(maxf(a.x, b.x), maxf(a.y, b.y))
	if exit >= maxf(entry, 0.0) and entry < limit:
		return maxf(entry, 0.0)
	return limit
