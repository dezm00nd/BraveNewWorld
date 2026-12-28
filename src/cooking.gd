extends RefCounted

const Inventory = preload("res://inventory.gd")
const P = Inventory.Product

const RECIPES := [
	[P.POTATO, P.POT_WATER, P.BOILED_POTATO, "cooking.potato_seconds"],
	[P.EGGS, P.POT_WATER, P.BOILED_EGG, "cooking.boiled_egg_seconds"],
	[P.EGGS, P.PAN, P.FRIED_EGG, "cooking.fried_egg_seconds"],
	[P.CHICKEN, P.PAN, P.FRIED_CHICKEN, "cooking.chicken_seconds"],
	[P.BEEF, P.PAN, P.FRIED_BEEF, "cooking.beef_seconds"],
	[P.PORK, P.PAN, P.FRIED_PORK, "cooking.pork_seconds"],
]
const EGG_RECIPE := 2
const EXPAND := Rect2(307, 281, 585, 40)
const CONFIRM := Rect2(307, 616, 585, 46)
const ADDITIONS := [0, P.TOMATO, P.CARROT, P.CABBAGE]
const PANEL := Rect2(288, 166, 624, 520)
const CLOSE := Rect2(859, 179, 36, 34)
const ADDITION := Rect2(307, 522, 585, 34)
const BOIL_FABRIC := Rect2(307, 620, 585, 42)
const START := Rect2(307, 568, 585, 42)


class Stove:
	var rect: Rect2

	func _init(bounds: Rect2) -> void:
		rect = bounds


static func filling_rect(index: int) -> Rect2:
	return Rect2(307 + 296 * (index % 2), 335 + 60 * floori(index / 2.0), 289, 52)


static func portion_rect(index: int, delta: int) -> Rect2:
	var row := Rect2(307, 222, 585, 48) if index == -1 else filling_rect(index)
	return Rect2(row.end.x - (118 if delta < 0 else 42), row.get_center().y - 17, 35, 34)


static func can_adjust(pack: Inventory, mix: int, product: int, delta: int) -> bool:
	var count := Inventory.portion_count(mix, product)
	if delta < 0:
		return count > (1 if product == P.EGGS else 0)
	return count < mini(Inventory.MAX_PORTIONS, pack.available_portions(product))


static func prepared_options(pack: Inventory) -> Array[int]:
	var options: Array[int] = []
	for stack in pack.pack:
		if stack.product == P.PAN and stack.variant != 0 and not options.has(stack.variant):
			options.append(stack.variant)
	return options


static func prep_missing(pack: Inventory, mix: int) -> String:
	if pack.available_portions(P.EGGS) < Inventory.portion_count(mix, P.EGGS):
		return Inventory.item(P.EGGS).name
	for product in Inventory.fillings(mix):
		if pack.available_grams(product) < Inventory.filling_grams(mix, product):
			return Inventory.item(product).name
		if Inventory.item(product).get("requires_knife", false) and pack.pack_item_index(P.KNIFE) < 0:
			return Inventory.item(P.KNIFE).name
	return ""


static func prepare(pack: Inventory, pan: Inventory.Stack, mix: int) -> bool:
	if not pack.pack.has(pan) or pan.product != P.PAN or pan.variant != 0 or not Inventory.is_egg_mix(mix):
		return false
	if not prep_missing(pack, mix).is_empty():
		return false
	for i in range(Inventory.portion_count(mix, P.EGGS)):
		pack.take_one_from_pack(pack.pack_item_index(P.EGGS))
	for product in Inventory.fillings(mix):
		pack.take_filling(product, Inventory.filling_grams(mix, product))
	pan.variant = mix
	return true


static func recipe_rect(index: int) -> Rect2:
	return Rect2(307, 251 + 43 * index, 585, 37)


static func label(index: int, addition := 0) -> String:
	return Inventory.display_name(Inventory.Stack.new(RECIPES[index][2], 1, addition))


static func seconds(index: int, addition := 0) -> float:
	var extra := 0 if addition == 0 else 1
	if Inventory.is_egg_mix(addition):
		extra = Inventory.portion_count(addition, P.EGGS) - 1
		for product in Inventory.fillings(addition):
			extra += Inventory.portion_count(addition, product)
	return GameData.number(RECIPES[index][3]) + GameData.number("cooking.addition_seconds") * extra


static func needs_knife(index: int, addition: int) -> bool:
	if index == EGG_RECIPE:
		return false
	for product: int in [RECIPES[index][0], addition]:
		if product != 0 and Inventory.item(product).get("requires_knife", false):
			return true
	return false


static func missing(pack: Inventory, index: int, addition: int) -> String:
	if index == EGG_RECIPE:
		if Inventory.is_egg_mix(addition) and pack.pack_item_index(P.PAN, addition) >= 0:
			return ""
		return "заготовка яичницы"
	var recipe: Array = RECIPES[index]
	if recipe[1] == P.PAN and pack.pack_item_index(P.PAN, 0) < 0:
		return "пустая сковородка"
	if addition != 0 and pack.available_grams(addition) < int(Inventory.item(addition).grams):
		return "%s · %d г" % [Inventory.item(addition).name, Inventory.item(addition).grams]
	for product: int in [recipe[1], recipe[0]]:
		if product != 0 and pack.pack_item_index(product) < 0:
			return Inventory.item(product).name
	if needs_knife(index, addition) and pack.pack_item_index(P.KNIFE) < 0:
		return Inventory.item(P.KNIFE).name
	return ""
