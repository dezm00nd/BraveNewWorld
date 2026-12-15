extends RefCounted

enum Product { SODA, SANDWICH, SAUSAGES, CHEESE, MILK, ANALOG_WATCH, DIGITAL_WATCH, CROWBAR }

const ITEM_KEYS := ["soda", "sandwich", "sausages", "cheese", "milk", "analog_watch", "digital_watch", "crowbar"]
const EQUIPMENT_LABELS := ["Голова", "Тело", "Ноги", "Руки", "Обувь", "Оружие в руках", "Аксессуар 1", "Аксессуар 2"]
const ACCESSORY_START := 6
const STORAGE_SIZE := 4
const FRAME := Rect2(248, 148, 704, 494)
const CLOSE_BUTTON := Rect2(902, 168, 30, 30)
const CHARACTER_BUTTON := Rect2(700, 736, 150, 42)
const EQUIPMENT_BUTTON := Rect2(858, 736, 154, 42)
const PACK_BUTTON := Rect2(1020, 736, 156, 42)
const ALARM_BUTTON := Rect2(268, 579, 299, 36)
const ROW_HEIGHT := 38
const VISIBLE_ROWS := 8
const LEFT_LIST := Rect2(268, 244, 299, ROW_HEIGHT * VISIBLE_ROWS)
const SPLIT_PACK_LIST := Rect2(588, 244, 344, ROW_HEIGHT * VISIBLE_ROWS)
const FULL_PACK_LIST := Rect2(268, 244, 664, ROW_HEIGHT * VISIBLE_ROWS)

enum Page { CLOSED, PACK, EQUIPMENT, CHARACTER }
enum Side { NONE, STORAGE, PACK, EQUIPMENT }
enum Drop { CANCELLED, MOVED, PARTIAL, TOO_HEAVY }

class Stack:
	var product: int
	var quantity: int

	func _init(product_id: int, units: int) -> void:
		product = product_id
		quantity = units


var pack: Array[Stack] = []
var storage: Array[Stack] = []
var equipment: Array[Stack] = []
var storage_title := ""
var page := Page.CLOSED
var visible: bool:
	get:
		return page != Page.CLOSED
var pack_scroll := 0
var drag_side := Side.NONE
var drag_index := -1


func reset() -> void:
	close()
	pack.clear()
	equipment.clear()
	equipment.resize(EQUIPMENT_LABELS.size())


func open(title := "", items: Array[Stack] = []) -> void:
	cancel_drag()
	storage = items
	storage_title = title
	page = Page.PACK
	pack_scroll = 0


func toggle(next_page: int) -> void:
	var was_open := page == next_page
	close()
	if not was_open:
		page = next_page


func close() -> void:
	cancel_drag()
	storage = []
	storage_title = ""
	page = Page.CLOSED
	pack_scroll = 0


func cancel_drag() -> void:
	drag_side = Side.NONE
	drag_index = -1


func slot_rect(side: int, index: int) -> Rect2:
	var bounds := list_rect(side)
	var row := index - pack_scroll if side == Side.PACK else index
	return Rect2(bounds.position + Vector2(0, row * ROW_HEIGHT), Vector2(bounds.size.x, ROW_HEIGHT))


func list_rect(side: int) -> Rect2:
	if side != Side.PACK:
		return LEFT_LIST
	return SPLIT_PACK_LIST if page == Page.EQUIPMENT or not storage_title.is_empty() else FULL_PACK_LIST


func scroll_pack(steps: int) -> void:
	pack_scroll = clampi(pack_scroll + steps, 0, maxi(0, pack.size() - VISIBLE_ROWS))


func start_drag(position: Vector2) -> void:
	cancel_drag()
	for side in _visible_sides():
		var items := _items(side)
		var index := slot_at(side, position)
		if index >= 0 and items[index] != null:
			drag_side = side
			drag_index = index
			return


func drop(position: Vector2) -> int:
	if drag_side == Side.NONE:
		return Drop.CANCELLED
	for side in _visible_sides():
		var index := slot_at(side, position)
		if side == Side.PACK and index < 0 and list_rect(side).has_point(position):
			index = pack.size()
		if index >= 0:
			var result := _transfer(side, index)
			cancel_drag()
			scroll_pack(0)
			return result
	cancel_drag()
	return Drop.CANCELLED


func _transfer(side: int, index: int) -> int:
	if side == Side.EQUIPMENT or drag_side == Side.EQUIPMENT:
		return _transfer_equipment(side, index)
	var source := _items(drag_side)
	var target := _items(side)
	var stack := source[drag_index]
	var destination := target[index] if index < target.size() else null
	if side == drag_side:
		if index == drag_index:
			return Drop.CANCELLED
		if destination != null and destination.product == stack.product and is_food(stack.product):
			destination.quantity += stack.quantity
			_put(drag_side, drag_index, null)
		elif index == target.size():
			target.append(stack)
			source.remove_at(drag_index)
		else:
			source[drag_index] = destination
			target[index] = stack
		return Drop.MOVED

	if is_food(stack.product):
		for i in range(target.size()):
			if target[i] != null and target[i].product == stack.product:
				index = i
				destination = target[i]
				break
	if side == Side.PACK and destination != null and (destination.product != stack.product or not is_food(stack.product)):
		index = pack.size()
		destination = null
	if destination != null and (destination.product != stack.product or not is_food(stack.product)):
		return Drop.CANCELLED

	var quantity := stack.quantity
	if side == Side.PACK:
		var grams: int = item(stack.product).grams
		quantity = mini(quantity, floori(float(weight_limit() - weight()) / grams))
		if quantity <= 0:
			return Drop.TOO_HEAVY
	if destination == null:
		_put(side, index, Stack.new(stack.product, quantity))
	else:
		destination.quantity += quantity
	stack.quantity -= quantity
	if stack.quantity == 0:
		_put(drag_side, drag_index, null)
		return Drop.MOVED
	return Drop.PARTIAL


func _transfer_equipment(side: int, index: int) -> int:
	if side == Side.EQUIPMENT and index < ACCESSORY_START:
		return Drop.CANCELLED
	if side == drag_side and index == drag_index:
		return Drop.CANCELLED
	var source := _items(drag_side)
	var target := _items(side)
	var stack := source[drag_index]
	var destination := target[index] if index < target.size() else null
	if side == Side.PACK:
		index = pack.size()
		destination = null
	if not is_watch(stack.product) or (destination != null and not is_watch(destination.product)):
		return Drop.CANCELLED
	var change := _stack_weight(stack) - _stack_weight(destination)
	if (side == Side.PACK and change > 0 and weight() + change > weight_limit()) or (drag_side == Side.PACK and change < 0 and weight() - change > weight_limit()):
		return Drop.TOO_HEAVY
	_put(drag_side, drag_index, destination)
	_put(side, index, stack)
	return Drop.MOVED


func _put(side: int, index: int, stack: Stack) -> void:
	var items := _items(side)
	if side == Side.PACK and stack == null:
		items.remove_at(index)
	elif index == items.size():
		items.append(stack)
	else:
		items[index] = stack


func has_watch(digital_only := false) -> bool:
	for i in range(ACCESSORY_START, equipment.size()):
		var stack := equipment[i]
		if stack != null and (stack.product == Product.DIGITAL_WATCH or (not digital_only and stack.product == Product.ANALOG_WATCH)):
			return true
	return false


static func is_watch(product: int) -> bool:
	return product == Product.ANALOG_WATCH or product == Product.DIGITAL_WATCH


static func item(product: int) -> Dictionary:
	return GameData.section("weapon" if product == Product.CROWBAR else "item." + ITEM_KEYS[product])


static func is_food(product: int) -> bool:
	return product >= 0 and product < Product.ANALOG_WATCH


static func required_food_count() -> int:
	var count := 0
	for product in range(Product.ANALOG_WATCH):
		if item(product).loot_chance > 0.0:
			count += 1
	return count


static func weight_limit() -> int:
	return GameData.integer("survival.carry_limit")


func dragged_stack() -> Stack:
	return _items(drag_side)[drag_index] if drag_side != Side.NONE else null


func stack_at(position: Vector2) -> Stack:
	for side in _visible_sides():
		var index := slot_at(side, position)
		if index >= 0:
			return _items(side)[index]
	return null


func take_one_from_pack(index: int) -> void:
	var stack := pack[index]
	stack.quantity -= 1
	if stack.quantity == 0:
		pack.remove_at(index)
		scroll_pack(0)


func weight() -> int:
	var grams := 0
	for stack in pack:
		grams += _stack_weight(stack)
	return grams


func _stack_weight(stack: Stack) -> int:
	return stack.quantity * int(item(stack.product).grams) if stack != null else 0


func has_required_food() -> bool:
	var needed := required_food_count()
	return needed > 0 and distinct_count() == needed


func distinct_count() -> int:
	var kinds := 0
	for stack in pack:
		if stack != null and is_food(stack.product) and item(stack.product).loot_chance > 0.0:
			kinds |= 1 << stack.product
	var found := 0
	for product in range(Product.ANALOG_WATCH):
		if (kinds & (1 << product)) != 0:
			found += 1
	return found


static func encode_slots(items: Array[Stack]) -> Array[Vector2i]:
	var encoded: Array[Vector2i] = []
	for stack in items:
		encoded.append(Vector2i(stack.product, stack.quantity) if stack != null else Vector2i(-1, 0))
	return encoded


static func decode_slots(encoded: Variant, size: int, weight_limit := 0) -> Array[Stack]:
	var items: Array[Stack] = []
	if not encoded is Array or encoded.size() != size:
		return items
	var grams := 0
	for entry in encoded:
		if not entry is Vector2i:
			return []
		if entry == Vector2i(-1, 0):
			items.append(null)
		elif entry.x >= 0 and entry.x < ITEM_KEYS.size() and entry.y > 0 and (is_food(entry.x) or entry.y == 1):
			grams += entry.y * int(item(entry.x).grams)
			items.append(Stack.new(entry.x, entry.y))
		else:
			return []
	return items if weight_limit == 0 or grams <= weight_limit else []


static func decode_pack(encoded: Variant) -> Variant:
	if not encoded is Array:
		return null
	var items := decode_slots(encoded, encoded.size())
	if items.size() != encoded.size():
		return null
	return items.filter(func(stack: Stack) -> bool: return stack != null)


static func decode_equipment(encoded: Variant) -> Array[Stack]:
	var items := decode_slots(encoded, EQUIPMENT_LABELS.size())
	for i in range(items.size()):
		if items[i] != null and (i < ACCESSORY_START or not is_watch(items[i].product)):
			return []
	return items


func _items(side: int) -> Array[Stack]:
	match side:
		Side.PACK: return pack
		Side.EQUIPMENT: return equipment
		_: return storage


func _visible_sides() -> Array:
	match page:
		Page.EQUIPMENT: return [Side.EQUIPMENT, Side.PACK]
		Page.PACK: return [Side.STORAGE, Side.PACK] if not storage_title.is_empty() else [Side.PACK]
		_: return []


func slot_at(side: int, position: Vector2) -> int:
	if side not in _visible_sides() or not list_rect(side).has_point(position):
		return -1
	var index := floori((position.y - list_rect(side).position.y) / ROW_HEIGHT)
	if side == Side.PACK:
		index += pack_scroll
	return index if index < _items(side).size() else -1
