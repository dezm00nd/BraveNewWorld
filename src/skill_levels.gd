extends RefCounted

const MAX_LEVEL := 10
const VOLUMES := 5
const TITLES := {
	"blunt_skill": "Дробящее оружие", "edged_skill": "Рубящее оружие",
	"sewing_skill": "Шитьё", "woodworking_skill": "Работа с деревом",
	"running_skill": "Бег", "strength_skill": "Сила",
	"medicine_skill": "Медицина", "cooking_skill": "Кулинария",
}


static func minimum_reading_level(volume: int) -> int:
	return volume * 2 - 1


static func title(key: String) -> String:
	return TITLES.get(key, key.trim_suffix("_skill").capitalize())


static func next_goal(level: int) -> int:
	return GameData.integer("skill.level_%d" % (level + 1)) if level < MAX_LEVEL else 0
