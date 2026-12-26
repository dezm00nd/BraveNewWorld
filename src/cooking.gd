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


static func recipe_rect(index: int) -> Rect2:
	return Rect2(307, 251 + 43 * index, 585, 37)


static func label(index: int, addition := 0) -> String:
	return Inventory.display_name(Inventory.Stack.new(RECIPES[index][2], 1, addition))


static func seconds(index: int, addition := 0) -> float:
	return GameData.number(RECIPES[index][3]) + (GameData.number("cooking.addition_seconds") if addition != 0 else 0.0)


static func needs_knife(index: int, addition: int) -> bool:
	for product: int in [RECIPES[index][0], addition]:
		if product != 0 and Inventory.item(product).get("requires_knife", false):
			return true
	return false


static func missing(pack: Inventory, index: int, addition: int) -> String:
	var recipe: Array = RECIPES[index]
	for product: int in [recipe[1], recipe[0], addition]:
		if product != 0 and pack.pack_item_index(product) < 0:
			return Inventory.item(product).name
	if needs_knife(index, addition) and pack.pack_item_index(P.KNIFE) < 0:
		return Inventory.item(P.KNIFE).name
	return ""
