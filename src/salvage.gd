extends RefCounted

const Inventory = preload("res://inventory.gd")
const P = Inventory.Product

# Maximum quantities per successful, independent roll, in product order.
const PRODUCTS := [P.SCRAP_WOOD, P.BOARD, P.NAILS, P.DOOR_HINGE, P.DOOR_HANDLE, P.GLASS]
const SMALL := [2, 1, 3]
const SHELF := [3, 2, 5]
const CABINET := [5, 4, 8]
const BED := [6, 5, 10]
const SOFA := [4, 3, 7]
const FENCE := [3, 2, 4]
const GATE := [3, 2, 4, 2, 1]
const PALISADE := [6, 4, 8]
const DOOR := [4, 3, 6, 2, 1]
const WINDOW := [2, 1, 3, 0, 0, 2]

class Job:
	const STROKE := 1.25
	var target: RefCounted
	var product := -1
	var duration: float
	var remaining: float
	var strokes: int

	func _init(object: RefCounted, seconds: float, output := -1) -> void:
		product = output
		target = object
		duration = seconds
		remaining = seconds
		# Fit whole strokes to the job so the last contact occurs at completion.
		strokes = maxi(1, roundi(seconds / STROKE))

	func stroke_position() -> float:
		return (1.0 - remaining / duration) * strokes

	func phase() -> float:
		return fposmod(stroke_position(), 1.0)


# Long lot boundaries are stored as one collider. Remove only the clicked span.
class FencePanel:
	var rect: Rect2
	var boundary: Rect2

	func _init(fence: Rect2, point: Vector2, size: float) -> void:
		boundary = fence
		rect = fence
		var axis := 0 if fence.size.x > fence.size.y else 1
		var count := maxi(1, roundi(fence.size[axis] / size))
		var width := fence.size[axis] / count
		var index := clampi(floori((point[axis] - fence.position[axis]) / width), 0, count - 1)
		rect.position[axis] += index * width
		rect.end[axis] = fence.end[axis] if index == count - 1 else fence.position[axis] + (index + 1) * width


static func chance(product: int, level: int) -> float:
	var multiplier := 0.7 if product == P.SCRAP_WOOD else 1.3
	return clampf(float(Inventory.item(product).loot_chance) * pow(multiplier, level - 1), 0.0, 100.0)


static func roll(limits: Array, level: int, rng: RandomNumberGenerator) -> Array[Inventory.Stack]:
	var result: Array[Inventory.Stack] = []
	for i in range(limits.size()):
		var product: int = PRODUCTS[i]
		var maximum: int = limits[i]
		if maximum <= 0:
			continue
		var percent := chance(product, level)
		if percent < 100.0 and rng.randf() * 100.0 >= percent:
			continue
		var grams := int(Inventory.item(product).grams) if product == P.BOARD else 0
		result.append(Inventory.Stack.new(product, rng.randi_range(1, maximum), grams))
	return result
