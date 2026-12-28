extends RefCounted

const SkillLevels = preload("res://skill_levels.gd")
const XP_SCALE := 1_000_000_000

var _experience_units := 0
var _rounding_remainder := 0.0
var level := 1
var reading := _empty_volumes()


static func _empty_volumes() -> PackedFloat64Array:
	var volumes := PackedFloat64Array()
	volumes.resize(SkillLevels.VOLUMES)
	return volumes


func book_multiplier() -> float:
	return 1.0 + 2.0 * reading[(level - 1) >> 1]


func next_goal() -> int:
	return SkillLevels.next_goal(level)


func experience() -> float:
	return float(_experience_units) / XP_SCALE


func reduced_experience(base_award: float, reduction_percent: float) -> float:
	if level >= SkillLevels.MAX_LEVEL:
		return 0.0
	return base_award * pow(1.0 - reduction_percent / 100.0, level - 1)


func add_experience(amount: float) -> bool:
	var goal := next_goal()
	if goal == 0:
		return false
	var units := amount * book_multiplier() * XP_SCALE + _rounding_remainder
	var rounded := roundi(units)
	_rounding_remainder = units - rounded
	_experience_units += rounded
	if _experience_units < goal * XP_SCALE:
		return false
	level += 1
	_experience_units = 0
	_rounding_remainder = 0.0
	return true


func reset() -> void:
	reading.fill(0.0)
	level = 1
	_experience_units = 0
	_rounding_remainder = 0.0


func snapshot() -> Dictionary:
	return {"level": level, "experience_units": _experience_units, "reading": reading.duplicate()}


func restore(saved: Variant) -> void:
	reset()
	if not saved is Dictionary:
		return
	var pages: Variant = saved.get("reading")
	if pages is PackedFloat64Array and pages.size() == SkillLevels.VOLUMES:
		for i in range(pages.size()):
			if is_finite(pages[i]):
				reading[i] = clampf(pages[i], 0.0, 1.0)
	var saved_level: Variant = saved.get("level")
	if saved_level is int and saved_level >= 1 and saved_level <= SkillLevels.MAX_LEVEL:
		level = saved_level
	var saved_units: Variant = saved.get("experience_units")
	var goal := next_goal()
	if goal > 0 and saved_units is int:
		_experience_units = clampi(saved_units, 0, goal * XP_SCALE - 1)
