extends RefCounted

const Clothing = preload("res://clothing.gd")
signal nearby_stack_removed(stack: Stack)

enum Product {
	SODA, SANDWICH, SAUSAGES, CHEESE, MILK, ANALOG_WATCH, DIGITAL_WATCH, CROWBAR,
	SHIRT, JEANS, SNEAKERS, DRESS_SHOES, NEEDLE, THREAD, RAGS, DENIM,
}

const ITEM_KEYS := [
	"soda", "sandwich", "sausages", "cheese", "milk", "analog_watch", "digital_watch", "crowbar",
	"shirt", "jeans", "sneakers", "dress_shoes", "needle", "thread", "rags", "denim",
]
const BODY_SLOT := 1
const LEGS_SLOT := 2
const FOOTWEAR_SLOT := 4
const EQUIPMENT_LABELS := ["Голова", "Тело", "Ноги", "Руки", "Обувь", "Оружие в руках", "Аксессуар 1", "Аксессуар 2"]
const ACCESSORY_START := 6
const STORAGE_SIZE := 4
const FULL_SEWING_SUPPLY := 1000
const FRAME := Rect2(248, 148, 704, 494)
const CLOSE_BUTTON := Rect2(902, 168, 30, 30)
const CHARACTER_BUTTON := Rect2(1068, 742, 36, 36)
const EQUIPMENT_BUTTON := Rect2(1104, 742, 36, 36)
const PACK_BUTTON := Rect2(1140, 742, 36, 36)
const ALARM_BUTTON := Rect2(268, 579, 299, 36)
const ROW_HEIGHT := 38
const ITEM_MENU_ROW_HEIGHT := 34
const ITEM_MENU_WIDTH := 182
const VISIBLE_ROWS := 8
const GROUND_GROUP := 0
const LEFT_LIST := Rect2(268, 244, 299, ROW_HEIGHT * VISIBLE_ROWS)
const SPLIT_PACK_LIST := Rect2(588, 244, 344, ROW_HEIGHT * VISIBLE_ROWS)
const FULL_PACK_LIST := Rect2(268, 244, 664, ROW_HEIGHT * VISIBLE_ROWS)

enum Page { CLOSED, PACK, EQUIPMENT, CHARACTER }
enum Side { NONE, STORAGE, PACK, EQUIPMENT }
enum Drop { CANCELLED, MOVED, PARTIAL, TOO_HEAVY }
enum ItemAction { USE, REPAIR, TEAR, DROP }

class Stack:
	var product: int
	var quantity: int
	var variant: int
	var durability: int
	var sewing_charge: int

	func _init(product_id: int, units: int, style := 0, condition_percent := 100, charge := FULL_SEWING_SUPPLY) -> void:
		product = product_id
		quantity = units
		variant = style
		durability = condition_percent
		sewing_charge = charge


class NearbyGroup:
	var id: int
	var items: Array[Stack] = []

	func _init(group_id: int) -> void:
		id = group_id


var pack: Array[Stack] = []
var storage: Array[Stack] = []
var equipment: Array[Stack] = []
var storage_title := ""
var nearby_open := false
var nearby_headers := {}
var _nearby_groups: Array[NearbyGroup] = []
var _nearby_numbers := {}
var _collapsed_groups := {}
var page := Page.CLOSED
var visible: bool:
	get:
		return page != Page.CLOSED
var pack_scroll := 0
var storage_scroll := 0
var drag_side := Side.NONE
var drag_index := -1
var menu_stack: Stack
var menu_side := Side.NONE
var menu_rect := Rect2()


func reset() -> void:
	close()
	pack.clear()
	equipment.clear()
	equipment.resize(EQUIPMENT_LABELS.size())


func equip_starting_clothes(seed_value: int) -> void:
	var variants := Clothing.outfit(seed_value)
	equipment[BODY_SLOT] = Stack.new(Product.SHIRT, 1, variants.x)
	equipment[LEGS_SLOT] = Stack.new(Product.JEANS, 1, variants.y)


func equip_starting_footwear() -> void:
	equipment[FOOTWEAR_SLOT] = Stack.new(Product.SNEAKERS, 1)


func stomp_multiplier() -> float:
	var footwear := equipment[FOOTWEAR_SLOT]
	return 1.0 + float(item(footwear.product).stomp_bonus) / 100.0 if footwear != null else 1.0


func outfit() -> Vector4i:
	var shirt := equipment[BODY_SLOT]
	var jeans := equipment[LEGS_SLOT]
	return Clothing.appearance(shirt.variant if shirt != null else -1, jeans.variant if jeans != null else -1,
		shirt.durability if shirt != null else 0, jeans.durability if jeans != null else 0)


func damage_clothing(slot: int, wear: int) -> String:
	var garment := equipment[slot]
	if garment == null or wear <= 0:
		return ""
	garment.durability = maxi(0, garment.durability - wear)
	if garment.durability > 0:
		return ""
	equipment[slot] = null
	return item(garment.product).name


func open(title := "", items: Array[Stack] = []) -> void:
	cancel_drag()
	menu_stack = null
	storage = items
	storage_title = title
	_reset_nearby_groups()
	page = Page.PACK
	pack_scroll = 0
	storage_scroll = 0


func open_nearby() -> void:
	open("Рядом · 2 м")
	nearby_open = true


func update_nearby(groups: Array[NearbyGroup]) -> void:
	_nearby_groups = groups
	for group in groups:
		if group.id != GROUND_GROUP and not _nearby_numbers.has(group.id):
			_nearby_numbers[group.id] = _nearby_numbers.size() + 1
	_rebuild_nearby_rows()


func nearby_group_label(group: NearbyGroup) -> String:
	return "Земля" if group.id == GROUND_GROUP else "Зомби %d" % _nearby_numbers[group.id]


func nearby_group_collapsed(group: NearbyGroup) -> bool:
	return _collapsed_groups.has(group.id)


func toggle_nearby_group_at(position: Vector2) -> bool:
	var group: NearbyGroup = nearby_headers.get(slot_at(Side.STORAGE, position))
	if group == null:
		return false
	cancel_drag()
	if nearby_group_collapsed(group):
		_collapsed_groups.erase(group.id)
	else:
		_collapsed_groups[group.id] = true
	_rebuild_nearby_rows()
	return true


func _rebuild_nearby_rows() -> void:
	storage = []
	nearby_headers.clear()
	for group in _nearby_groups:
		if group.id != GROUND_GROUP and group.items.is_empty():
			continue
		nearby_headers[storage.size()] = group
		storage.append(null)
		if not nearby_group_collapsed(group):
			storage.append_array(group.items)
	scroll_storage(0)


func _reset_nearby_groups() -> void:
	nearby_open = false
	nearby_headers.clear()
	_nearby_groups.clear()
	_nearby_numbers.clear()
	_collapsed_groups.clear()


func toggle(next_page: int) -> void:
	var was_open := page == next_page
	close()
	if not was_open:
		page = next_page


func close() -> void:
	cancel_drag()
	menu_stack = null
	storage = []
	storage_title = ""
	_reset_nearby_groups()
	page = Page.CLOSED
	pack_scroll = 0
	storage_scroll = 0


func cancel_drag() -> void:
	drag_side = Side.NONE
	drag_index = -1


func slot_rect(side: int, index: int) -> Rect2:
	var bounds := list_rect(side)
	var row := index - _scroll_offset(side)
	return Rect2(bounds.position + Vector2(0, row * ROW_HEIGHT), Vector2(bounds.size.x, ROW_HEIGHT))


func list_rect(side: int) -> Rect2:
	if side != Side.PACK:
		return LEFT_LIST
	return SPLIT_PACK_LIST if page == Page.EQUIPMENT or not storage_title.is_empty() else FULL_PACK_LIST


func scroll_pack(steps: int) -> void:
	menu_stack = null
	pack_scroll = clampi(pack_scroll + steps, 0, maxi(0, pack.size() - VISIBLE_ROWS))


func scroll_storage(steps: int) -> void:
	if steps != 0:
		menu_stack = null
	storage_scroll = clampi(storage_scroll + steps, 0, maxi(0, storage.size() - VISIBLE_ROWS))


func _scroll_offset(side: int) -> int:
	match side:
		Side.PACK: return pack_scroll
		Side.STORAGE: return storage_scroll
		_: return 0


func start_drag(position: Vector2) -> void:
	cancel_drag()
	for side in _visible_sides():
		var items := _items(side)
		var index := slot_at(side, position)
		if index >= 0 and items[index] != null:
			drag_side = side
			drag_index = index
			return


func open_item_menu(mouse: Vector2, viewport: Rect2) -> void:
	cancel_drag()
	menu_stack = null
	menu_side = Side.NONE
	var pack_index := slot_at(Side.PACK, mouse)
	if pack_index >= 0:
		menu_stack = pack[pack_index]
		menu_side = Side.PACK
	else:
		var storage_index := slot_at(Side.STORAGE, mouse)
		if storage_index >= 0 and storage[storage_index] != null and is_clothing(storage[storage_index].product):
			menu_stack = storage[storage_index]
			menu_side = Side.STORAGE
	if menu_stack == null:
		return
	var rows := menu_actions().size()
	var size := Vector2(ITEM_MENU_WIDTH, ITEM_MENU_ROW_HEIGHT * rows)
	var anchor := (mouse + Vector2(6, 6)).clamp(viewport.position, viewport.end - size)
	menu_rect = Rect2(anchor, size)


func menu_actions() -> Array[int]:
	var actions: Array[int] = []
	var product := menu_stack.product
	if product == Product.CROWBAR or is_food(product):
		actions.append(ItemAction.USE)
	elif is_clothing(product):
		if menu_stack.durability < 100:
			actions.append(ItemAction.REPAIR)
		actions.append(ItemAction.TEAR)
	if menu_side == Side.PACK:
		actions.append(ItemAction.DROP)
	return actions


func menu_action_label(action: int) -> String:
	match action:
		ItemAction.USE:
			if menu_stack.product == Product.CROWBAR:
				return "Взять в руки"
			return "Выпить" if item(menu_stack.product).drink else "Съесть"
		ItemAction.REPAIR: return "Починить"
		ItemAction.TEAR: return "Распороть на ткань" if menu_stack.product == Product.JEANS else "Порвать на тряпки"
	return "Выбросить стопку" if menu_stack.quantity > 1 else "Выбросить"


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
			if nearby_open and result == Drop.MOVED:
				_rebuild_nearby_rows()
			return result
	cancel_drag()
	return Drop.CANCELLED


func _transfer(side: int, index: int) -> int:
	if side == Side.STORAGE and nearby_open:
		return Drop.CANCELLED
	if side == Side.EQUIPMENT or drag_side == Side.EQUIPMENT:
		return _transfer_equipment(side, index)
	var source := _items(drag_side)
	var target := _items(side)
	var stack := source[drag_index]
	var destination := target[index] if index < target.size() else null
	if side == drag_side:
		if index == drag_index:
			return Drop.CANCELLED
		if _can_merge(destination, stack):
			destination.quantity += stack.quantity
			_put(drag_side, drag_index, null)
		elif index == target.size():
			target.append(stack)
			source.remove_at(drag_index)
		else:
			source[drag_index] = destination
			target[index] = stack
		return Drop.MOVED

	if side == Side.PACK:
		if take_into_pack(stack) == 0:
			return Drop.TOO_HEAVY
		if stack.quantity == 0:
			if nearby_open and drag_side == Side.STORAGE:
				for group in _nearby_groups:
					if group.items.has(stack):
						group.items.erase(stack)
						break
				nearby_stack_removed.emit(stack)
			else:
				_put(drag_side, drag_index, null)
			return Drop.MOVED
		return Drop.PARTIAL

	if is_stackable(stack.product):
		for i in range(target.size()):
			if _can_merge(target[i], stack):
				index = i
				destination = target[i]
				break
	if destination != null and not _can_merge(destination, stack):
		return Drop.CANCELLED
	if destination == null:
		_put(side, index, stack)
	else:
		destination.quantity += stack.quantity
	_put(drag_side, drag_index, null)
	return Drop.MOVED


func _transfer_equipment(side: int, index: int) -> int:
	if side == drag_side and index == drag_index:
		return Drop.CANCELLED
	var source := _items(drag_side)
	var target := _items(side)
	var stack := source[drag_index]
	var destination := target[index] if index < target.size() else null
	if side == Side.PACK:
		index = pack.size()
		destination = null
	if side == Side.EQUIPMENT and not _fits_slot(stack.product, index):
		return Drop.CANCELLED
	if drag_side == Side.EQUIPMENT and destination != null and not _fits_slot(destination.product, drag_index):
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


static func is_clothing(product: int) -> bool:
	return product == Product.SHIRT or product == Product.JEANS


static func is_footwear(product: int) -> bool:
	return product == Product.SNEAKERS or product == Product.DRESS_SHOES


static func _fits_slot(product: int, index: int) -> bool:
	match product:
		Product.SHIRT: return index == BODY_SLOT
		Product.JEANS: return index == LEGS_SLOT
		Product.SNEAKERS, Product.DRESS_SHOES: return index == FOOTWEAR_SLOT
		_: return index >= ACCESSORY_START and is_watch(product)


static func display_name(stack: Stack) -> String:
	var name: String = item(stack.product).name
	if stack.product == Product.SHIRT:
		return "%s · %s" % [name, Clothing.shirt_description(stack.variant)]
	if stack.product == Product.JEANS:
		return "%s · %s" % [name, Clothing.DENIM_NAMES[stack.variant]]
	return name


static func item(product: int) -> Dictionary:
	return GameData.section("weapon" if product == Product.CROWBAR else "item." + ITEM_KEYS[product])


static func is_food(product: int) -> bool:
	return product >= 0 and product < Product.ANALOG_WATCH


static func is_sewing_supply(product: int) -> bool:
	return product >= Product.NEEDLE and product <= Product.DENIM


static func is_stackable(product: int) -> bool:
	return is_food(product) or is_sewing_supply(product)


static func has_sewing_charge(product: int) -> bool:
	return product == Product.NEEDLE or product == Product.THREAD


static func _can_merge(destination: Stack, source: Stack) -> bool:
	return destination != null and is_stackable(source.product) and destination.product == source.product \
		and destination.sewing_charge == source.sewing_charge


static func garment_material(product: int) -> int:
	return Product.RAGS if product == Product.SHIRT else Product.DENIM


func pack_item_index(product: int) -> int:
	for i in range(pack.size()):
		if pack[i].product == product:
			return i
	return -1


func can_repair_garment(garment: Stack, side: int, thread_use: int) -> bool:
	return is_clothing(garment.product) and garment.durability < 100 and _items(side).has(garment) \
		and _sewing_supply(Product.NEEDLE, 1) != null and _sewing_supply(Product.THREAD, thread_use) != null \
		and pack_item_index(garment_material(garment.product)) >= 0


func repair_garment(garment: Stack, side: int, restored: int, needle_wear: int, thread_use: int) -> bool:
	if restored <= 0 or not can_repair_garment(garment, side, thread_use):
		return false
	var needle := _sewing_supply(Product.NEEDLE, 1)
	var thread := _sewing_supply(Product.THREAD, thread_use)
	take_one_from_pack(pack_item_index(garment_material(garment.product)))
	_spend_sewing_supply(needle, needle_wear)
	_spend_sewing_supply(thread, thread_use)
	garment.durability = mini(100, garment.durability + restored)
	return true


func _sewing_supply(product: int, minimum_charge: int) -> Stack:
	var selected: Stack
	for stack in pack:
		if stack.product == product and stack.sewing_charge >= minimum_charge:
			if selected == null or stack.sewing_charge < selected.sewing_charge:
				selected = stack
	return selected


func _spend_sewing_supply(stack: Stack, amount: int) -> void:
	if amount <= 0:
		return
	var remaining := stack.sewing_charge - amount
	if stack.quantity == 1 and remaining > 0:
		stack.sewing_charge = remaining
		return
	take_one_from_pack(pack.find(stack))
	if remaining > 0:
		_add_pack_units(Stack.new(stack.product, 1, 0, 100, remaining), 1)


func can_tear_garment(garment: Stack, side: int, amount: int) -> bool:
	if not is_clothing(garment.product) or amount <= 0 or not _items(side).has(garment):
		return false
	var freed := _stack_weight(garment) if side == Side.PACK else 0
	var fabric_grams := int(item(garment_material(garment.product)).grams) * amount
	return weight() - freed + fabric_grams <= weight_limit()


func tear_garment(garment: Stack, side: int, amount: int) -> bool:
	if not can_tear_garment(garment, side, amount):
		return false
	if side == Side.STORAGE and nearby_open:
		nearby_stack_removed.emit(garment)
	else:
		_put(side, _items(side).find(garment), null)
	var material := garment_material(garment.product)
	_add_pack_units(Stack.new(material, amount), amount)
	scroll_pack(0)
	return true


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


func remove_pack_stack(index: int) -> Stack:
	var stack := pack[index]
	pack.remove_at(index)
	cancel_drag()
	scroll_pack(0)
	return stack


func take_into_pack(stack: Stack) -> int:
	var grams: int = item(stack.product).grams
	var quantity := mini(stack.quantity, floori(float(weight_limit() - weight()) / grams))
	if quantity <= 0:
		return 0
	stack.quantity -= quantity
	_add_pack_units(stack, quantity)
	return quantity


func _add_pack_units(stack: Stack, quantity: int) -> void:
	if is_stackable(stack.product):
		for existing in pack:
			if _can_merge(existing, stack):
				existing.quantity += quantity
				return
	pack.append(Stack.new(stack.product, quantity, stack.variant, stack.durability, stack.sewing_charge))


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


static func encode_slots(items: Array[Stack]) -> Array:
	var encoded := []
	for stack in items:
		if stack == null:
			encoded.append(Vector2i(-1, 0))
		elif is_clothing(stack.product):
			encoded.append(Vector4i(stack.product, stack.quantity, stack.variant, stack.durability))
		elif has_sewing_charge(stack.product):
			encoded.append(Vector3i(stack.product, stack.quantity, stack.sewing_charge))
		else:
			encoded.append(Vector2i(stack.product, stack.quantity))
	return encoded


static func decode_slots(encoded: Variant, size: int, weight_limit := 0) -> Array[Stack]:
	var items: Array[Stack] = []
	if not encoded is Array or encoded.size() != size:
		return items
	var grams := 0
	for entry in encoded:
		if not (entry is Vector2i or entry is Vector3i or entry is Vector4i):
			return []
		if entry is Vector2i and entry == Vector2i(-1, 0):
			items.append(null)
		elif entry.x >= 0 and entry.x < ITEM_KEYS.size() and entry.y > 0 and (is_stackable(entry.x) or entry.y == 1):
			var styled := is_clothing(entry.x)
			var charged := has_sewing_charge(entry.x)
			if (styled and entry is Vector2i) or (not styled and entry is Vector4i) or (not styled and not charged and entry is Vector3i):
				return []
			var style: int = entry.z if styled else 0
			var limit := Clothing.SHIRT_VARIANTS if entry.x == Product.SHIRT else Clothing.DENIM_VARIANTS
			var durability: int = entry.w if entry is Vector4i else 100
			var charge: int = entry.z if charged and entry is Vector3i else FULL_SEWING_SUPPLY
			if style < 0 or style >= limit or durability < 1 or durability > 100 or charge < 1 or charge > FULL_SEWING_SUPPLY:
				return []
			grams += entry.y * int(item(entry.x).grams)
			items.append(Stack.new(entry.x, entry.y, style, durability, charge))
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
		if items[i] != null and not _fits_slot(items[i].product, i):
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
	index += _scroll_offset(side)
	return index if index < _items(side).size() else -1
