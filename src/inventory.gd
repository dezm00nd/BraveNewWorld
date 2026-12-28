extends RefCounted

const Video = preload("res://video.gd")
const Leisure = preload("res://leisure.gd")
const SkillLevels = preload("res://skill_levels.gd")
const Skill = preload("res://fractional_skill.gd")
const Clothing = preload("res://clothing.gd")
signal nearby_stack_removed(stack: Stack)

enum Product {
	SODA, SANDWICH, SAUSAGES, CHEESE, MILK, ANALOG_WATCH, DIGITAL_WATCH, CROWBAR,
	SHIRT, JEANS, SNEAKERS, DRESS_SHOES, NEEDLE, THREAD, RAGS, DENIM, AXE, LOG, SMALL_BRANCH, LONG_BRANCH,
	HANDSAW, BOARD,
	POTATO, CABBAGE, CARROT, TOMATO, CUCUMBER, CHICKEN, BEEF, PORK, EGGS, BEER, WINE,
	BOTTLE_OPENER, CORKSCREW, POT, PAN, KNIFE, SPOON, FORK,
	POT_WATER, BOILED_POTATO, BOILED_EGG, FRIED_EGG, FRIED_CHICKEN, FRIED_BEEF, FRIED_PORK,
	FLASHLIGHT, SHEET, BATTERY,
	TSHIRT, BOOTS, HOODIE, SWEATER, JACKET, CAP, BEANIE,
	APPLE, PEAR, MEDICAL_ALCOHOL, HAMMER,
	SCRAP_WOOD, NAILS, DOOR_HINGE, DOOR_HANDLE, GLASS, BOOK, FICTION, COMIC, VHS, PEN, PENCIL,
	DOOR_GUIDE, WINDOW_GUIDE, WOOD_DOOR, WOOD_WINDOW,
}

const ITEM_KEYS := [
	"soda", "sandwich", "sausages", "cheese", "milk", "analog_watch", "digital_watch", "crowbar",
	"shirt", "jeans", "sneakers", "dress_shoes", "needle", "thread", "rags", "denim", "axe", "log", "branch", "long_branch",
	"handsaw", "board",
	"potato", "cabbage", "carrot", "tomato", "cucumber", "chicken", "beef", "pork", "eggs", "beer", "wine",
	"bottle_opener", "corkscrew", "pot", "pan", "knife", "spoon", "fork",
	"pot_water", "boiled_potato", "boiled_egg", "fried_egg", "fried_chicken", "fried_beef", "fried_pork",
	"flashlight", "sheet", "battery",
	"tshirt", "boots", "hoodie", "sweater", "jacket", "cap", "beanie",
	"apple", "pear", "medical_alcohol", "hammer",
	"scrap_wood", "nails", "door_hinge", "door_handle", "glass", "book", "fiction", "comic", "vhs", "pen", "pencil",
	"door_guide", "window_guide", "wood_door", "wood_window",
]
const HEAD_SLOT := 0
const NEW_TOPS := [Product.TSHIRT, Product.HOODIE, Product.SWEATER, Product.JACKET]
const HATS := [Product.CAP, Product.BEANIE]
const WARDROBE_CLOTHES := [Product.TSHIRT, Product.BOOTS, Product.HOODIE, Product.SWEATER, Product.JACKET, Product.CAP, Product.BEANIE]
const BODY_SLOT := 1
const LEGS_SLOT := 2
const FOOTWEAR_SLOT := 4
const WEAPON_SLOT := 5
const BLUNT_WEAPON := "Дробящее оружие"
const EDGED_WEAPON := "Рубящее оружие"
const EQUIPMENT_LABELS := ["Голова", "Тело", "Ноги", "Руки", "Обувь", "В руках", "Аксессуар 1", "Аксессуар 2"]
const ACCESSORY_START := 6
const STORAGE_SIZE := 4
const FULL_SEWING_SUPPLY := 1000
const FULL_FLASHLIGHT_CHARGE := 1000000
const FRAME := Rect2(248, 148, 704, 494)
const CLOSE_BUTTON := Rect2(902, 168, 30, 30)
const CHARACTER_BUTTON := Rect2(1068, 742, 36, 36)
const EQUIPMENT_BUTTON := Rect2(1104, 742, 36, 36)
const PACK_BUTTON := Rect2(1140, 742, 36, 36)
const ROW_HEIGHT := 38
const CHARACTER_FRAME := Rect2(64, 120, 1072, 544)
const CHARACTER_CLOSE := Rect2(1068, 139, 38, 38)
const CHARACTER_PACK := Rect2(390, 244, 716, ROW_HEIGHT * VISIBLE_ROWS)
const ALARM_BUTTON := Rect2(807, 614, 299, 36)
const SLOT_ORDER := [0, 1, 2, 4, 3, 5, 6, 7]
const ITEM_MENU_ROW_HEIGHT := 34
const ITEM_MENU_WIDTH := 182
const VISIBLE_ROWS := 8
const GROUND_GROUP := 0
const LEFT_LIST := Rect2(268, 244, 299, ROW_HEIGHT * VISIBLE_ROWS)
const SPLIT_PACK_LIST := Rect2(588, 244, 344, ROW_HEIGHT * VISIBLE_ROWS)
const FULL_PACK_LIST := Rect2(268, 244, 664, ROW_HEIGHT * VISIBLE_ROWS)
const FRIDGE_TAB := Rect2(268, 560, 146, 34)
const FREEZER_TAB := Rect2(420, 560, 147, 34)

enum Page { CLOSED, PACK, EQUIPMENT, CHARACTER, SKILLS }
const CHARACTER_TABS := [Page.CHARACTER, Page.EQUIPMENT, Page.SKILLS]
const TAB_NAMES := ["Травмы", "Экипировка", "Навыки"]

static func tab_rect(index: int) -> Rect2:
	return Rect2(390 + index * 216, 139, 208, 38)


enum Side { NONE, STORAGE, PACK, EQUIPMENT }
enum Fabric { CLEAN, DIRTY, DISINFECTED }
enum Drop { CANCELLED, MOVED, PARTIAL, TOO_HEAVY, SELECT_AMOUNT }
enum ItemAction { USE, REPAIR, TEAR, DROP, SAW, OPEN_BOTTLE, REPLACE_BATTERY, EAT_HALF, EAT_QUARTER, TREAT, APPLY_ALCOHOL, READ, READ_LOCKED, CRAFT, INSTALL, PREPARE_EGGS }

class Stack:
	var subject := ""
	var product: int
	var quantity: int
	var variant: int
	var durability: int
	var sewing_charge: int
	var quarters := 4
	var piece_grams := 0 # Zero means a full piece at the configured weight.
	var dirt := 0

	func _init(product_id: int, units: int, style := 0, condition_percent := 100, charge := FULL_SEWING_SUPPLY) -> void:
		product = product_id
		quantity = units
		variant = style
		durability = condition_percent
		sewing_charge = charge

	func copy_units(units: int) -> Stack:
		var result := Stack.new(product, units, variant, durability, sewing_charge)
		result.subject = subject
		result.quarters = quarters
		result.piece_grams = piece_grams
		result.dirt = dirt
		return result


class FoodPickup:
	const PANEL := Rect2(394, 282, 412, 236)
	const SLIDER := Rect2(468, 379, 264, 32)
	const LESS := Rect2(418, 378, 34, 34)
	const MORE := Rect2(748, 378, 34, 34)
	const CANCEL := Rect2(418, 458, 140, 38)
	const ACCEPT := Rect2(572, 458, 210, 38)
	var stack: Stack
	var limit: int
	var count := 1
	var sliding := false

	func _init(source: Stack, available: int) -> void:
		stack = source
		limit = available

	func slide(x: float) -> void:
		var fraction := clampf((x - SLIDER.position.x) / SLIDER.size.x, 0.0, 1.0)
		count = 1 + roundi(fraction * (limit - 1))

	func step(change: int) -> void:
		count = clampi(count + change, 1, limit)


class NearbyGroup:
	var id: int
	var former_player := false
	var items: Array[Stack] = []

	func _init(group_id: int) -> void:
		id = group_id


const REREAD_DAYS := 180
const VHS_OFFSET := Leisure.COUNT * 2
var watched_segments: Dictionary[int, Array] = {}
var reading_day := 0.0
var leisure_finished: Dictionary[int, float] = {}
const GUIDES := {Product.DOOR_GUIDE: Product.WOOD_DOOR, Product.WINDOW_GUIDE: Product.WOOD_WINDOW}
const RECIPES := {
	Product.WOOD_DOOR: {Product.BOARD: 4, Product.DOOR_HINGE: 2, Product.DOOR_HANDLE: 1, Product.NAILS: 4},
	Product.WOOD_WINDOW: {Product.GLASS: 1, Product.BOARD: 2, Product.NAILS: 4},
}
var guide_progress := {}
var leisure_progress: Dictionary[int, float] = {}
var pack: Array[Stack] = []
var storage: Array[Stack] = []
var equipment: Array[Stack] = []
var storage_title := ""
var storage_capacity := 0
var freezer_selected := false
var _main_capacity := 0
var _main_storage: Array[Stack] = []
var _freezer_storage: Array[Stack] = []
var nearby_open := false
var nearby_headers := {}
var _nearby_groups: Array[NearbyGroup] = []
var _nearby_numbers := {}
var _collapsed_groups := {}
var page := Page.CLOSED
var pack_offset := Vector2.ZERO
var character_offset := Vector2.ZERO
var moving_panel := false
var grab_point := Vector2.ZERO
var panel_frame: Rect2:
	get:
		return CHARACTER_FRAME if page in CHARACTER_TABS else FRAME
var panel_offset: Vector2:
	get:
		return character_offset if page in CHARACTER_TABS else pack_offset
	set(value):
		if page in CHARACTER_TABS:
			character_offset = value
		else:
			pack_offset = value
var visible: bool:
	get:
		return page != Page.CLOSED
var pack_scroll := 0
var storage_scroll := 0
var food_pickup: FoodPickup
var drag_side := Side.NONE
var drag_index := -1
var menu_stack: Stack
var menu_side := Side.NONE
var menu_rect := Rect2()
var skills: Dictionary[String, Skill] = {}


func register_skills(character: Node) -> void:
	# The field name is a stable key even when skills are reordered or translated.
	skills.clear()
	for field in character.get_property_list():
		if field.type in [TYPE_OBJECT, TYPE_NIL] and (field.usage & PROPERTY_USAGE_SCRIPT_VARIABLE) != 0:
			var value = character.get(field.name)
			if value is Skill:
				skills[field.name] = value


static func book(subject: String, volume: int) -> Stack:
	var result := Stack.new(Product.BOOK, 1, volume)
	result.subject = subject
	return result


static func is_leisure(product: int) -> bool:
	return product == Product.FICTION or product == Product.COMIC


static func leisure_id(stack: Stack) -> int:
	if stack.product == Product.VHS:
		return VHS_OFFSET + stack.variant
	return stack.variant + (Leisure.COUNT if stack.product == Product.COMIC else 0)


static func sadness_relief(stack: Stack) -> int:
	var rules := item(Product.FICTION if stack.product == Product.VHS else stack.product)
	var low := mini(rules.relief_min, rules.relief_max)
	var high := maxi(rules.relief_min, rules.relief_max)
	# Stable per title so cancelling or reloading cannot reroll the benefit.
	return low + posmod(hash(leisure_id(stack)), high - low + 1)


func reread_days_left(stack: Stack) -> float:
	if (not is_leisure(stack.product) and stack.product != Product.VHS) or read_fraction(stack) < 1.0:
		return 0.0
	var finished: float = leisure_finished.get(leisure_id(stack), reading_day)
	var remaining := finished + REREAD_DAYS - reading_day
	return remaining if remaining > 1.0e-9 else 0.0


func reread_wait(stack: Stack) -> String:
	var days := snappedf(reread_days_left(stack), 0.000000001)
	if days >= 1.0:
		return "Через %d дн." % ceili(days)
	if days >= 1.0 / 24.0:
		return "Через %d ч" % ceili(days * 24.0 - 0.0000001)
	return "Через %d мин" % maxi(1, ceili(days * 1440.0 - 0.000001))


func meets_book_level(stack: Stack) -> bool:
	if GUIDES.has(stack.product) or is_leisure(stack.product):
		return true
	return stack.product == Product.BOOK and skills.has(stack.subject) and skills[stack.subject].level >= SkillLevels.minimum_reading_level(stack.variant)


func read_fraction(stack: Stack) -> float:
	if GUIDES.has(stack.product):
		return guide_progress.get(stack.product, 0.0)
	if is_leisure(stack.product) or stack.product == Product.VHS:
		return leisure_progress.get(leisure_id(stack), 0.0)
	return skills[stack.subject].reading[stack.variant - 1] if skills.has(stack.subject) else 0.0


# Count only distinct scenes watched by this survivor, even after rewinding
# or changing televisions. A tape playing in an empty room leaves a gap.
func watch_tape(tape: int, start: float, end: float) -> bool:
	var key := VHS_OFFSET + tape
	if end <= start or reading_day + 1.0e-9 < leisure_finished.get(key, -REREAD_DAYS) + REREAD_DAYS:
		return false
	var spans: Array = watched_segments.get(key, [])
	var covered := 0.0
	for i in range(spans.size() - 1, -1, -1):
		var part: Vector2 = spans[i]
		if part.y < start - 0.00001 or part.x > end + 0.00001:
			covered += part.y - part.x
		else:
			start = minf(start, part.x)
			end = maxf(end, part.y)
			spans.remove_at(i)
	spans.append(Vector2(start, end))
	var length := Video.duration(tape)
	if spans.size() == 1 and start <= 0.00001 and end >= length - 0.00001:
		watched_segments.erase(key)
		leisure_finished[key] = reading_day
		leisure_progress[key] = 1.0
		return true
	watched_segments[key] = spans
	leisure_progress[key] = clampf((covered + end - start) / length, 0.0, 0.99999)
	return false


func on_header(point: Vector2) -> bool:
	if not panel_frame.has_point(point) or point.y > panel_frame.position.y + 60:
		return false
	if page == Page.PACK:
		return not CLOSE_BUTTON.has_point(point)
	for i in range(CHARACTER_TABS.size()):
		if tab_rect(i).has_point(point):
			return false
	return not CHARACTER_CLOSE.has_point(point)


func move_panel(mouse: Vector2, bounds: Rect2) -> void:
	# Leave enough of the title bar on screen to drag the window back.
	var frame := panel_frame
	panel_offset = (mouse - grab_point).round().clamp(
		Vector2(bounds.position.x + 260 - frame.end.x, 98 - frame.position.y),
		Vector2(bounds.end.x - 260 - frame.position.x, 734 - frame.end.y))


func reset() -> void:
	guide_progress.clear()
	leisure_progress.clear()
	leisure_finished.clear()
	watched_segments.clear()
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


func outfit() -> Clothing.Look:
	return appearance(equipment[BODY_SLOT], equipment[LEGS_SLOT], equipment[HEAD_SLOT], equipment[FOOTWEAR_SLOT])


static func appearance(top: Stack, jeans: Stack, hat: Stack, shoes: Stack) -> Clothing.Look:
	var look := Clothing.Look.new()
	if top != null:
		look.top = ITEM_KEYS[top.product]
		look.fabric = top.variant
		look.condition = top.durability
	if jeans != null:
		look.denim = jeans.variant
		look.jeans_condition = jeans.durability
	if hat != null and hat.product in HATS:
		look.hat = ITEM_KEYS[hat.product]
		look.hat_tone = Clothing.shirt_tone(hat.variant)
		look.hat_condition = hat.durability
	if shoes != null:
		match shoes.product:
			Product.SNEAKERS: look.shoes = Clothing.ShoeStyle.SNEAKERS
			Product.DRESS_SHOES: look.shoes = Clothing.ShoeStyle.DRESS
			Product.BOOTS: look.shoes = Clothing.ShoeStyle.BOOTS
	return look


func soil_equipment(slot: int, amount: int) -> void:
	var worn := equipment[slot]
	if worn != null:
		worn.dirt = mini(100, worn.dirt + amount)


func damage_clothing(slot: int, wear: int) -> String:
	var garment := equipment[slot]
	if garment == null or wear <= 0:
		return ""
	garment.durability = maxi(0, garment.durability - wear)
	if garment.durability > 0:
		return ""
	equipment[slot] = null
	return item(garment.product).name


func open(title := "", items: Array[Stack] = [], capacity := 0, freezer: Array[Stack] = []) -> void:
	cancel_drag()
	food_pickup = null
	menu_stack = null
	storage = items
	storage_title = title
	_main_storage = items
	_freezer_storage = freezer
	_main_capacity = capacity
	storage_capacity = capacity
	freezer_selected = false
	_keep_storage_slot()
	_reset_nearby_groups()
	page = Page.PACK
	pack_scroll = 0
	storage_scroll = 0


func open_nearby() -> void:
	open("Рядом · 2 м")
	nearby_open = true


func update_nearby(groups: Array[NearbyGroup]) -> void:
	var carried := dragged_stack() if drag_side == Side.STORAGE else null
	_nearby_groups = groups
	for group in groups:
		if group.id != GROUND_GROUP and not _nearby_numbers.has(group.id):
			_nearby_numbers[group.id] = _nearby_numbers.size() + 1
	_rebuild_nearby_rows()
	if carried != null:
		drag_index = storage.find(carried)
		if drag_index < 0:
			cancel_drag()
	if food_pickup != null and not storage.has(food_pickup.stack):
		food_pickup = null
	if menu_side == Side.STORAGE and menu_stack != null and not storage.has(menu_stack):
		menu_stack = null


func nearby_group_label(group: NearbyGroup) -> String:
	if group.id == GROUND_GROUP:
		return "Земля"
	var label := "Погибший персонаж" if group.former_player else "Зомби"
	return "%s %d" % [label, _nearby_numbers[group.id]]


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
	food_pickup = null
	cancel_drag()
	menu_stack = null
	storage = []
	storage_title = ""
	storage_capacity = 0
	_main_storage = []
	_freezer_storage = []
	freezer_selected = false
	_reset_nearby_groups()
	page = Page.CLOSED
	pack_scroll = 0
	storage_scroll = 0


func has_freezer() -> bool:
	return not _freezer_storage.is_empty()


func select_storage_tab(position: Vector2) -> bool:
	if not has_freezer() or not (FRIDGE_TAB.has_point(position) or FREEZER_TAB.has_point(position)):
		return false
	cancel_drag()
	menu_stack = null
	freezer_selected = FREEZER_TAB.has_point(position)
	storage = _freezer_storage if freezer_selected else _main_storage
	storage_capacity = GameData.integer("storage.freezer_grams") if freezer_selected else _main_capacity
	storage_scroll = 0
	_keep_storage_slot()
	return true


func _keep_storage_slot() -> void:
	if storage_capacity > 0 and not storage.has(null):
		storage.append(null)


func storage_weight() -> int:
	var grams := 0
	for stack in storage:
		grams += stack_weight(stack)
	return grams


func cancel_drag() -> void:
	moving_panel = false
	drag_side = Side.NONE
	drag_index = -1


func slot_rect(side: int, index: int) -> Rect2:
	if side == Side.EQUIPMENT:
		var order: int = SLOT_ORDER.find(index)
		return Rect2(92 if order < 4 else 304, 191 + order % 4 * 75, 54, 54)
	var bounds := list_rect(side)
	var row := index - _scroll_offset(side)
	return Rect2(bounds.position + Vector2(0, row * ROW_HEIGHT), Vector2(bounds.size.x, ROW_HEIGHT))


func list_rect(side: int) -> Rect2:
	if side != Side.PACK:
		return LEFT_LIST
	if page == Page.EQUIPMENT:
		return CHARACTER_PACK
	return SPLIT_PACK_LIST if not storage_title.is_empty() else FULL_PACK_LIST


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


func open_item_menu(mouse: Vector2, viewport: Rect2, handsaw_ready := false) -> void:
	cancel_drag()
	menu_stack = null
	menu_side = Side.NONE
	var pack_index := slot_at(Side.PACK, mouse)
	if pack_index >= 0:
		menu_stack = pack[pack_index]
		menu_side = Side.PACK
	else:
		var equipment_index := slot_at(Side.EQUIPMENT, mouse)
		if equipment_index >= ACCESSORY_START and equipment[equipment_index] != null and equipment[equipment_index].product == Product.FLASHLIGHT:
			menu_stack = equipment[equipment_index]
			menu_side = Side.EQUIPMENT
		else:
			var storage_index := slot_at(Side.STORAGE, mouse)
			if storage_index >= 0 and storage[storage_index] != null:
				var product := storage[storage_index].product
				if is_clothing(product) or (handsaw_ready and product == Product.LOG):
					menu_stack = storage[storage_index]
					menu_side = Side.STORAGE
	if menu_stack == null:
		return
	var rows := menu_actions(handsaw_ready).size()
	var size := Vector2(ITEM_MENU_WIDTH, ITEM_MENU_ROW_HEIGHT * rows)
	var anchor := (mouse + Vector2(6, 6)).clamp(viewport.position, viewport.end - size)
	menu_rect = Rect2(anchor, size)


func menu_actions(handsaw_ready := false) -> Array[int]:
	var actions: Array[int] = []
	var product := menu_stack.product
	if GUIDES.has(product):
		actions.append(ItemAction.CRAFT if read_fraction(menu_stack) >= 1.0 else ItemAction.READ)
	elif RECIPES.has(product):
		actions.append(ItemAction.INSTALL)
	elif is_leisure(product):
		actions.append(ItemAction.READ_LOCKED if reread_days_left(menu_stack) > 0 else ItemAction.READ)
	elif product == Product.BOOK:
		if read_fraction(menu_stack) < 1.0:
			actions.append(ItemAction.READ if meets_book_level(menu_stack) else ItemAction.READ_LOCKED)
	elif product == Product.FLASHLIGHT:
		actions.append(ItemAction.REPLACE_BATTERY)
	elif product == Product.RAGS:
		actions.append(ItemAction.TREAT)
	elif product == Product.MEDICAL_ALCOHOL:
		actions.append(ItemAction.APPLY_ALCOHOL)
	elif product == Product.PAN and menu_stack.variant == 0:
		actions.append(ItemAction.PREPARE_EGGS)
	elif is_sealed_bottle(menu_stack):
		actions.append(ItemAction.OPEN_BOTTLE)
	elif is_hand_item(product) or (is_food(product) and not needs_cooking(product)):
		actions.append(ItemAction.USE)
		if is_meal(product):
			if menu_stack.quarters > 2:
				actions.append(ItemAction.EAT_HALF)
			if menu_stack.quarters > 1:
				actions.append(ItemAction.EAT_QUARTER)
	elif product == Product.LOG and handsaw_ready:
		actions.append(ItemAction.SAW)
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
			if is_hand_item(menu_stack.product):
				return "Взять в руки"
			if is_meal(menu_stack.product) and menu_stack.quarters < 4:
				return "Доесть (%s)" % portion_label(menu_stack.quarters)
			return "Выпить" if item(menu_stack.product).drink else "Съесть"
		ItemAction.EAT_HALF: return "Съесть 1/2"
		ItemAction.EAT_QUARTER: return "Съесть 1/4"
		ItemAction.PREPARE_EGGS: return "Сделать яичницу"
		ItemAction.CRAFT: return "Изготовить"
		ItemAction.INSTALL: return "Установить"
		ItemAction.READ_LOCKED:
			if is_leisure(menu_stack.product):
				return reread_wait(menu_stack)
			return "Нужен уровень %d" % SkillLevels.minimum_reading_level(menu_stack.variant)
		ItemAction.READ:
			if read_fraction(menu_stack) >= 1.0:
				return "Перечитать"
			return "Продолжить чтение" if read_fraction(menu_stack) > 0 else "Читать"
		ItemAction.TREAT: return "К перевязкам"
		ItemAction.APPLY_ALCOHOL: return "Обработать рану"
		ItemAction.REPAIR: return "Починить"
		ItemAction.TEAR: return "Распороть на ткань" if menu_stack.product == Product.JEANS else "Порвать на тряпки"
		ItemAction.SAW: return "Распилить на доски"
		ItemAction.OPEN_BOTTLE: return "Открыть бутылку"
		ItemAction.REPLACE_BATTERY: return "Заменить батарейку"
	return "Выбросить стопку" if menu_stack.quantity > 1 else "Выбросить"


func drop(position: Vector2) -> int:
	if drag_side == Side.NONE:
		return Drop.CANCELLED
	for side in _visible_sides():
		var index := slot_at(side, position)
		if index < 0 and list_rect(side).has_point(position):
			if side == Side.PACK:
				index = pack.size()
			elif side == Side.STORAGE and storage_capacity > 0:
				index = storage.size()
		if index >= 0:
			var result := _transfer(side, index)
			cancel_drag()
			scroll_pack(0)
			_keep_storage_slot()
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
		if stack.quantity > 1 and is_food(stack.product):
			var limit := pack_room(stack)
			if limit <= 0:
				return Drop.TOO_HEAVY
			food_pickup = FoodPickup.new(stack, limit)
			return Drop.SELECT_AMOUNT
		return _take_storage_stack(drag_index, stack.quantity)

	if is_stackable(stack.product):
		for i in range(target.size()):
			if _can_merge(target[i], stack):
				index = i
				destination = target[i]
				break
	if not _can_merge(destination, stack):
		destination = null
		index = target.find(null)
		if index < 0:
			if storage_capacity <= 0:
				return Drop.CANCELLED
			index = target.size()
	var amount := stack.quantity
	if storage_capacity > 0:
		var grams := unit_weight(stack)
		amount = mini(amount, floori(float(storage_capacity - storage_weight()) / grams))
		if amount <= 0:
			return Drop.TOO_HEAVY
	if destination == null:
		var stored := stack if amount == stack.quantity else stack.copy_units(amount)
		_put(side, index, stored)
	else:
		destination.quantity += amount
	if amount < stack.quantity:
		stack.quantity -= amount
		return Drop.PARTIAL
	_put(drag_side, drag_index, null)
	return Drop.MOVED


func confirm_food_pickup() -> int:
	var choice := food_pickup
	food_pickup = null
	if choice == null or page != Page.PACK:
		return Drop.CANCELLED
	var index := storage.find(choice.stack)
	if index < 0 or choice.count > choice.stack.quantity:
		return Drop.CANCELLED
	var result := _take_storage_stack(index, choice.count)
	scroll_pack(0)
	_keep_storage_slot()
	if nearby_open:
		_rebuild_nearby_rows()
	return result


func _take_storage_stack(index: int, requested: int) -> int:
	var stack := storage[index]
	var moved := take_into_pack(stack, requested)
	if moved == 0:
		return Drop.TOO_HEAVY
	if stack.quantity == 0:
		if nearby_open:
			for group in _nearby_groups:
				if group.items.has(stack):
					group.items.erase(stack)
					break
			nearby_stack_removed.emit(stack)
		else:
			storage[index] = null
	return Drop.MOVED if moved == requested else Drop.PARTIAL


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
	if side == Side.EQUIPMENT and not fits_slot(stack.product, index):
		return Drop.CANCELLED
	if drag_side == Side.EQUIPMENT and destination != null and not fits_slot(destination.product, drag_index):
		return Drop.CANCELLED
	var change := stack_weight(stack) - stack_weight(destination)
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


func equipped_flashlight() -> Stack:
	var empty: Stack
	for index in range(ACCESSORY_START, equipment.size()):
		var stack := equipment[index]
		if stack != null and stack.product == Product.FLASHLIGHT:
			if stack.variant > 0:
				return stack
			empty = stack
	return empty


static func is_watch(product: int) -> bool:
	return product == Product.ANALOG_WATCH or product == Product.DIGITAL_WATCH


static func is_clothing(product: int) -> bool:
	return product == Product.SHIRT or product in NEW_TOPS or product in HATS or product == Product.JEANS


static func is_footwear(product: int) -> bool:
	return product in [Product.SNEAKERS, Product.DRESS_SHOES, Product.BOOTS]


static func fits_slot(product: int, index: int) -> bool:
	if product == Product.SHIRT or product in NEW_TOPS:
		return index == BODY_SLOT
	if product in HATS:
		return index == HEAD_SLOT
	if is_footwear(product):
		return index == FOOTWEAR_SLOT
	match product:
		Product.JEANS: return index == LEGS_SLOT
		_: return index >= ACCESSORY_START and (is_watch(product) or product == Product.FLASHLIGHT)


static func portion_label(quarters: int) -> String:
	return ["", "1/4", "1/2", "3/4", ""][quarters]


static func display_name(stack: Stack) -> String:
	if stack.product == Product.VHS:
		return Video.title(stack.variant)
	if is_leisure(stack.product):
		return Leisure.title(stack.variant, stack.product == Product.COMIC)
	if stack.product == Product.BOOK:
		return "%s · том %d" % [SkillLevels.title(stack.subject), stack.variant]
	var name: String = item(stack.product).name
	if stack.piece_grams > 0:
		name += " · %d г" % ceili(stack.piece_grams * stack.quarters / 4.0)
	if is_fabric(stack.product):
		if stack.variant == Fabric.DIRTY:
			return "Грязные тряпки" if stack.product == Product.RAGS else "Грязная джинсовая ткань"
		if stack.variant == Fabric.DISINFECTED:
			return "Дезинфицированные тряпки" if stack.product == Product.RAGS else "Дезинфицированная джинсовая ткань"
	if stack.product == Product.FLASHLIGHT:
		return "%s · %d%%" % [name, ceili(100.0 * stack.variant / FULL_FLASHLIGHT_CHARGE)]
	if stack.product == Product.PAN and stack.variant != 0:
		return "Заготовка яичницы · " + filling_label(stack.variant)
	if is_meal(stack.product):
		if is_egg_mix(stack.variant):
			name += " · " + filling_label(stack.variant)
		elif stack.variant != 0:
			name += " с " + str(item(stack.variant).cooking_name)
		return "%s · %s" % [portion_label(stack.quarters), name] if stack.quarters < 4 else name
	if is_bottle(stack.product) and not is_sealed_bottle(stack):
		return "%s · открыто" % name
	if stack.product == Product.SHIRT:
		return "%s · %s" % [name, Clothing.shirt_description(stack.variant)]
	if stack.product == Product.JEANS:
		return "%s · %s" % [name, Clothing.DENIM_NAMES[stack.variant]]
	if is_clothing(stack.product):
		return "%s · %s" % [name, Clothing.COLORS[stack.variant >> 2]]
	return name


static func item(product: int) -> Dictionary:
	match product:
		Product.CROWBAR: return GameData.section("weapon")
		Product.AXE: return GameData.section("weapon_axe")
		Product.HAMMER: return GameData.section("weapon_hammer")
	return GameData.section("item." + ITEM_KEYS[product])


static func is_weapon(product: int) -> bool:
	return product in [Product.CROWBAR, Product.AXE, Product.HAMMER]


static func is_hand_item(product: int) -> bool:
	return is_weapon(product) or product == Product.HANDSAW


static func is_food(product: int) -> bool:
	return (product >= 0 and product < Product.ANALOG_WATCH) or (product >= Product.POTATO and product <= Product.WINE) or is_meal(product) or product in [Product.APPLE, Product.PEAR]


static func is_meal(product: int) -> bool:
	return product >= Product.BOILED_POTATO and product <= Product.FRIED_PORK


# Store seven 4-bit counts in the saved 32-bit variant. The first field is eggs.
const MIX_TAG := 1 << 28
const EGG_MIX := MIX_TAG | 1
const MAX_PORTIONS := 15
const FILLINGS := [Product.TOMATO, Product.CABBAGE, Product.CARROT, Product.CHICKEN, Product.BEEF, Product.PORK]
const PORTION_GRAMS := {
	Product.TOMATO: 35, Product.CABBAGE: 50, Product.CARROT: 55,
	Product.CHICKEN: 50, Product.BEEF: 50, Product.PORK: 50,
}


static func portion_count(mix: int, product: int) -> int:
	if mix < MIX_TAG:
		# Earlier pans held one egg and a bit mask of whole vegetables and meat portions.
		if product == Product.EGGS:
			return 1
		return int((mix & (1 << FILLINGS.find(product))) != 0)
	var slot := 0 if product == Product.EGGS else FILLINGS.find(product) + 1
	return (mix >> (4 * slot)) & MAX_PORTIONS


static func adjust_portions(mix: int, product: int, delta: int) -> int:
	var slot := 0 if product == Product.EGGS else FILLINGS.find(product) + 1
	return mix + delta * (1 << (4 * slot))


static func filling_grams(mix: int, product: int) -> int:
	if mix < MIX_TAG and is_addition(product):
		return int(item(product).grams)
	return portion_count(mix, product) * int(PORTION_GRAMS[product])


func available_grams(product: int) -> int:
	var total := 0
	for stack in pack:
		if stack.product == product:
			total += stack_weight(stack)
	return total


func available_portions(product: int) -> int:
	if product == Product.EGGS:
		var count := 0
		for stack in pack:
			if stack.product == product:
				count += stack.quantity
		return count
	return floori(float(available_grams(product)) / PORTION_GRAMS[product])


# Called only after the entire recipe has been checked. Use cut pieces first.
func take_filling(product: int, remaining: int) -> void:
	while remaining > 0:
		var index := pack_item_index(product)
		for i in range(pack.size()):
			if pack[i].product == product and pack[i].piece_grams > 0:
				index = i
				break
		var piece := pack[index].copy_units(1)
		var grams := unit_weight(piece)
		take_one_from_pack(index)
		if grams > remaining:
			piece.piece_grams = grams - remaining
			_add_pack_units(piece, 1)
		remaining -= grams


static func is_egg_mix(value: int) -> bool:
	return (value >= 256 and value < 320) or (value >= MIX_TAG and value < MIX_TAG * 2 and portion_count(value, Product.EGGS) > 0)


static func fillings(value: int) -> Array[int]:
	var result: Array[int] = []
	if is_egg_mix(value):
		for product: int in FILLINGS:
			if portion_count(value, product) > 0:
				result.append(product)
	elif is_addition(value):
		result.append(value)
	return result


static func filling_label(value: int) -> String:
	var names := PackedStringArray()
	names.append("яйца ×%d" % portion_count(value, Product.EGGS))
	for product in fillings(value):
		names.append("%s %d г" % [str(item(product).name).to_lower(), filling_grams(value, product)])
	return ", ".join(names)


static func valid_meal_variant(product: int, value: int) -> bool:
	return is_addition(value) or (product == Product.FRIED_EGG and is_egg_mix(value))


static func is_addition(product: int) -> bool:
	return product == Product.TOMATO or product == Product.CARROT or product == Product.CABBAGE


static func food_effects(stack: Stack) -> Vector2:
	var recipe := item(stack.product)
	var effects := Vector2(recipe.food, recipe.water)
	if stack.product == Product.FRIED_EGG and is_egg_mix(stack.variant):
		effects *= portion_count(stack.variant, Product.EGGS)
	if stack.piece_grams > 0:
		effects *= float(stack.piece_grams) / recipe.grams
	if is_meal(stack.product) and stack.variant != 0:
		for product in fillings(stack.variant):
			var addition := item(product)
			var share := float(filling_grams(stack.variant, product)) / float(addition.grams)
			effects += Vector2(addition.food, addition.water) * share
	return effects * (stack.quarters / 4.0)


static func needs_cooking(product: int) -> bool:
	return is_food(product) and bool(item(product).get("raw", false))


static func is_bottle(product: int) -> bool:
	return product == Product.BEER or product == Product.WINE


static func is_sealed_bottle(stack: Stack) -> bool:
	return is_bottle(stack.product) and stack.variant == 0


static func is_fabric(product: int) -> bool:
	return product == Product.RAGS or product == Product.DENIM


static func is_sewing_supply(product: int) -> bool:
	return product >= Product.NEEDLE and product <= Product.DENIM


static func is_stackable(product: int) -> bool:
	return is_food(product) or is_sewing_supply(product) or is_wood(product) or product in [Product.SCRAP_WOOD, Product.NAILS, Product.DOOR_HINGE, Product.DOOR_HANDLE, Product.GLASS, Product.SHEET, Product.BATTERY, Product.MEDICAL_ALCOHOL, Product.PEN, Product.PENCIL]


static func is_wood(product: int) -> bool:
	return product in [Product.LOG, Product.SMALL_BRANCH, Product.LONG_BRANCH, Product.BOARD]


static func has_sewing_charge(product: int) -> bool:
	return product == Product.NEEDLE or product == Product.THREAD


static func _can_merge(destination: Stack, source: Stack) -> bool:
	return (destination != null and is_stackable(source.product) and destination.product == source.product
		and destination.piece_grams == source.piece_grams
		and destination.sewing_charge == source.sewing_charge and destination.quarters == source.quarters
		and (not (is_wood(source.product) or is_bottle(source.product) or is_meal(source.product) or is_fabric(source.product)) or destination.variant == source.variant))


static func garment_material(product: int) -> int:
	return Product.DENIM if product == Product.JEANS else Product.RAGS


func pack_item_index(product: int, variant := -1) -> int:
	for i in range(pack.size()):
		if pack[i].product == product and (variant < 0 or pack[i].variant == variant):
			return i
	return -1


func washable_items() -> Array[Stack]:
	var items: Array[Stack] = []
	for stack in equipment + pack:
		if stack == null:
			continue
		if (is_clothing(stack.product) or is_footwear(stack.product)) and stack.dirt > 0:
			items.append(stack)
		elif is_fabric(stack.product) and stack.variant == Fabric.DIRTY:
			items.append(stack)
	return items


func wash_one(stack: Stack) -> bool:
	if is_fabric(stack.product):
		var index := pack.find(stack)
		if index < 0 or stack.variant != Fabric.DIRTY:
			return false
		take_one_from_pack(index)
		_add_pack_units(Stack.new(stack.product, 1, Fabric.CLEAN), 1)
	elif stack.dirt > 0 and (equipment.has(stack) or pack.has(stack)):
		stack.dirt = 0
	else:
		return false
	return true


func fabric_to_boil() -> int:
	var count := 0
	for stack in pack:
		if is_fabric(stack.product) and stack.variant != Fabric.DISINFECTED:
			count += stack.quantity
	return count


func disinfect_fabric() -> int:
	var count := 0
	for i in range(pack.size() - 1, -1, -1):
		var stack := pack[i]
		if not is_fabric(stack.product) or stack.variant == Fabric.DISINFECTED:
			continue
		pack.remove_at(i)
		count += stack.quantity
		_add_pack_units(Stack.new(stack.product, stack.quantity, Fabric.DISINFECTED), stack.quantity)
	scroll_pack(0)
	return count


func _repair_material(product: int) -> int:
	var fallback := -1
	for i in range(pack.size()):
		if pack[i].product != garment_material(product):
			continue
		if pack[i].variant == Fabric.CLEAN:
			return i
		if pack[i].variant == Fabric.DISINFECTED:
			fallback = i
	return fallback


func can_repair_garment(garment: Stack, side: int, thread_use: int) -> bool:
	return is_clothing(garment.product) and garment.durability < 100 and _items(side).has(garment) \
		and _sewing_supply(Product.NEEDLE, 1) != null and _sewing_supply(Product.THREAD, thread_use) != null \
		and _repair_material(garment.product) >= 0


func repair_garment(garment: Stack, side: int, restored: int, needle_wear: int, thread_use: int) -> bool:
	if restored <= 0 or not can_repair_garment(garment, side, thread_use):
		return false
	var needle := _sewing_supply(Product.NEEDLE, 1)
	var thread := _sewing_supply(Product.THREAD, thread_use)
	take_one_from_pack(_repair_material(garment.product))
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


func can_tear_garment(garment: Stack, side: int, amount: int, original_storage: Array[Stack] = storage) -> bool:
	var source := original_storage if side == Side.STORAGE else _items(side)
	if not is_clothing(garment.product) or amount <= 0 or not source.has(garment):
		return false
	var freed := stack_weight(garment) if side == Side.PACK else 0
	var fabric_grams := int(item(garment_material(garment.product)).grams) * amount
	return weight() - freed + fabric_grams <= weight_limit()


func tear_garment(garment: Stack, side: int, amount: int, dirty: int, original_storage: Array[Stack] = storage, from_nearby := nearby_open) -> bool:
	if dirty < 0 or dirty > amount or not can_tear_garment(garment, side, amount, original_storage):
		return false
	if side == Side.STORAGE and from_nearby:
		nearby_stack_removed.emit(garment)
	elif side == Side.STORAGE:
		original_storage[original_storage.find(garment)] = null
	else:
		_put(side, _items(side).find(garment), null)
	var material := garment_material(garment.product)
	if dirty > 0:
		_add_pack_units(Stack.new(material, dirty, Fabric.DIRTY), dirty)
	if dirty < amount:
		_add_pack_units(Stack.new(material, amount - dirty), amount - dirty)
	scroll_pack(0)
	return true


static func base_weight_limit() -> int:
	return GameData.integer("survival.carry_limit")


static func weight_limit() -> int:
	return base_weight_limit() * 3


static func overload_level(grams: int) -> int:
	var base := base_weight_limit()
	if grams > base * 2:
		return 3
	if grams * 2 > base * 3:
		return 2
	return 1 if grams > base else 0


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


func exchange_for_dirty_rag(index: int) -> void:
	take_one_from_pack(index)
	_add_pack_units(Stack.new(Product.RAGS, 1, Fabric.DIRTY), 1)


func take_food(index: int, quarters: int) -> Stack:
	var stack := pack[index]
	var eaten := stack.copy_units(1)
	eaten.quarters = clampi(quarters, 1, stack.quarters) if is_meal(stack.product) else 4
	take_one_from_pack(index)
	if eaten.quarters < stack.quarters:
		var leftover := stack.copy_units(1)
		leftover.quarters -= eaten.quarters
		_add_pack_units(leftover, 1)
	return eaten


func open_pack_bottle(index: int) -> void:
	var bottle := pack[index]
	take_one_from_pack(index)
	_add_pack_units(Stack.new(bottle.product, 1, 1), 1)


func has_log(log: Stack, side: int) -> bool:
	return log != null and log.product == Product.LOG and log.quantity > 0 and side in [Side.PACK, Side.STORAGE] and _items(side).has(log)


func take_one_log(log: Stack, side: int) -> bool:
	if log.product != Product.LOG or log.quantity <= 0 or side not in [Side.PACK, Side.STORAGE]:
		return false
	var index := _items(side).find(log)
	if index < 0:
		return false
	if side == Side.PACK:
		take_one_from_pack(index)
	else:
		log.quantity -= 1
		if log.quantity == 0:
			if nearby_open:
				nearby_stack_removed.emit(log)
			else:
				_put(side, index, null)
	return true


func remove_pack_stack(index: int) -> Stack:
	var stack := pack[index]
	pack.remove_at(index)
	cancel_drag()
	scroll_pack(0)
	return stack


func pack_room(stack: Stack) -> int:
	return clampi(floori(float(weight_limit() - weight()) / unit_weight(stack)), 0, stack.quantity)


func take_into_pack(stack: Stack, requested := -1) -> int:
	var quantity := pack_room(stack)
	if requested >= 0:
		quantity = mini(requested, quantity)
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
	pack.append(stack.copy_units(quantity))


func weight() -> int:
	var grams := 0
	for stack in pack:
		grams += stack_weight(stack)
	return grams


static func unit_weight(stack: Stack) -> int:
	# Timber carries its actual grams per piece in the variant field.
	if is_wood(stack.product):
		return stack.variant
	var grams := stack.piece_grams if stack.piece_grams > 0 else int(item(stack.product).grams)
	if (is_meal(stack.product) or stack.product == Product.PAN) and stack.variant != 0:
		if stack.product == Product.PAN:
			grams += int(item(Product.EGGS).grams) * portion_count(stack.variant, Product.EGGS)
		elif stack.product == Product.FRIED_EGG and is_egg_mix(stack.variant):
			grams *= portion_count(stack.variant, Product.EGGS)
		for product in fillings(stack.variant):
			grams += filling_grams(stack.variant, product)
	return maxi(1, ceili(grams * stack.quarters / 4.0)) if stack.quarters < 4 else grams


static func stack_weight(stack: Stack) -> int:
	return stack.quantity * unit_weight(stack) if stack != null else 0


static func encode_slots(items: Array[Stack]) -> Array:
	var encoded := []
	for stack in items:
		if stack == null:
			encoded.append(Vector2i(-1, 0))
		elif is_leisure(stack.product) or stack.product == Product.VHS:
			encoded.append(Vector3i(stack.product, 1, stack.variant))
		elif stack.product == Product.BOOK:
			encoded.append({"book": stack.subject, "volume": stack.variant})
		elif stack.dirt > 0 and (is_clothing(stack.product) or is_footwear(stack.product)):
			encoded.append(PackedInt32Array([stack.product, stack.variant, stack.durability, stack.dirt]))
		elif stack.piece_grams > 0:
			encoded.append(PackedInt32Array([stack.product, stack.quantity, stack.variant, stack.quarters, stack.piece_grams]))
		elif is_meal(stack.product) and stack.quarters < 4:
			encoded.append(Vector4i(stack.product, stack.quantity, stack.variant, stack.quarters))
		elif is_clothing(stack.product):
			encoded.append(Vector4i(stack.product, stack.quantity, stack.variant, stack.durability))
		elif has_sewing_charge(stack.product):
			encoded.append(Vector3i(stack.product, stack.quantity, stack.sewing_charge))
		elif stack.product == Product.FLASHLIGHT or is_wood(stack.product) or is_fabric(stack.product) or ((is_weapon(stack.product) or is_bottle(stack.product) or is_meal(stack.product) or stack.product == Product.PAN) and stack.variant > 0):
			encoded.append(Vector3i(stack.product, stack.quantity, stack.variant))
		else:
			encoded.append(Vector2i(stack.product, stack.quantity))
	return encoded


static func decode_slots(encoded: Variant, size: int, weight_limit := 0) -> Array[Stack]:
	var items: Array[Stack] = []
	if not encoded is Array or encoded.size() != size:
		return items
	var grams := 0
	for entry in encoded:
		if entry is Dictionary and entry.get("book") is String and entry.get("volume") is int:
			if entry.volume < 1 or entry.volume > SkillLevels.VOLUMES or entry.book.is_empty():
				return []
			var volume := book(entry.book, entry.volume)
			items.append(volume)
			grams += stack_weight(volume)
			continue
		if entry is PackedInt32Array and entry.size() == 5:
			var raw := FILLINGS.has(entry[0])
			if not raw and entry[0] not in [Product.FRIED_CHICKEN, Product.FRIED_BEEF, Product.FRIED_PORK]:
				return []
			if entry[1] < 1 or entry[4] < 1 or entry[3] < 1 or entry[3] > 4:
				return []
			if (raw and entry[3] != 4) or (entry[2] != 0 and (raw or not is_addition(entry[2]))):
				return []
			var piece := Stack.new(entry[0], entry[1], entry[2])
			piece.quarters = entry[3]
			piece.piece_grams = entry[4]
			grams += stack_weight(piece)
			items.append(piece)
			continue
		var dirt := 0
		if entry is PackedInt32Array:
			if entry.size() != 4 or entry[3] < 1 or entry[3] > 100:
				return []
			dirt = entry[3]
			if is_clothing(entry[0]):
				entry = Vector4i(entry[0], 1, entry[1], entry[2])
			elif is_footwear(entry[0]) and entry[1] == 0 and entry[2] == 100:
				entry = Vector2i(entry[0], 1)
			else:
				return []
		if not (entry is Vector2i or entry is Vector3i or entry is Vector4i):
			return []
		if entry is Vector2i and entry == Vector2i(-1, 0):
			items.append(null)
		elif entry.x >= 0 and entry.x < ITEM_KEYS.size() and entry.x != Product.BOOK and entry.y > 0 and (is_stackable(entry.x) or entry.y == 1):
			if is_leisure(entry.x) or entry.x == Product.VHS:
				var count := Video.COUNT if entry.x == Product.VHS else Leisure.COUNT
				if not entry is Vector3i or entry.z < 1 or entry.z > count:
					return []
				var publication := Stack.new(entry.x, 1, entry.z)
				grams += stack_weight(publication)
				items.append(publication)
				continue
			if is_meal(entry.x) and entry is Vector4i:
				if entry.w < 1 or entry.w > 3 or (entry.z != 0 and not valid_meal_variant(entry.x, entry.z)):
					return []
				var meal := Stack.new(entry.x, entry.y, entry.z)
				meal.quarters = entry.w
				grams += stack_weight(meal)
				items.append(meal)
				continue
			var styled := is_clothing(entry.x)
			var charged := has_sewing_charge(entry.x)
			var worn_weapon: bool = is_weapon(entry.x) and entry is Vector3i
			var open_bottle: bool = is_bottle(entry.x) and entry is Vector3i and entry.z == 1
			var mixed_meal: bool = is_meal(entry.x) and entry is Vector3i and valid_meal_variant(entry.x, entry.z)
			var prepared: bool = entry.x == Product.PAN and entry is Vector3i and is_egg_mix(entry.z) and entry.y == 1
			var fabric: bool = is_fabric(entry.x) and entry is Vector3i and entry.z >= Fabric.CLEAN and entry.z <= Fabric.DISINFECTED
			var timber := is_wood(entry.x)
			var flashlight: bool = entry.x == Product.FLASHLIGHT
			if (styled and entry is Vector2i) or (not styled and entry is Vector4i) or (timber and not entry is Vector3i):
				return []
			if entry is Vector3i and not (styled or charged or worn_weapon or timber or open_bottle or mixed_meal or prepared or fabric or flashlight):
				return []
			var style: int = entry.z if styled else 0
			var limit := Clothing.DENIM_VARIANTS if entry.x == Product.JEANS else Clothing.SHIRT_VARIANTS
			var durability: int = entry.w if entry is Vector4i else 100
			var charge: int = entry.z if charged and entry is Vector3i else FULL_SEWING_SUPPLY
			if style < 0 or style >= limit or durability < 1 or durability > 100 or charge < 1 or charge > FULL_SEWING_SUPPLY:
				return []
			if worn_weapon or timber:
				if entry.z <= 0:
					return []
				style = entry.z
			if open_bottle or mixed_meal or prepared or fabric:
				style = entry.z
			if flashlight:
				style = entry.z if entry is Vector3i else FULL_FLASHLIGHT_CHARGE
				if style < 0 or style > FULL_FLASHLIGHT_CHARGE:
					return []
			var stack := Stack.new(entry.x, entry.y, style, durability, charge)
			stack.dirt = dirt
			grams += stack_weight(stack)
			items.append(stack)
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
		if items[i] != null and not fits_slot(items[i].product, i):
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
	if side not in _visible_sides():
		return -1
	if side == Side.EQUIPMENT:
		for i in range(equipment.size()):
			if slot_rect(side, i).has_point(position):
				return i
		return -1
	if not list_rect(side).has_point(position):
		return -1
	var index := floori((position.y - list_rect(side).position.y) / ROW_HEIGHT)
	index += _scroll_offset(side)
	return index if index < _items(side).size() else -1
