extends RefCounted

const SkillLevels = preload("res://skill_levels.gd")
const XP_SCALE := 1_000_000_000

var level := 1
var _experience_units := 0
var _rounding_remainder := 0.0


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
	var units := amount * XP_SCALE + _rounding_remainder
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
	level = 1
	_experience_units = 0
	_rounding_remainder = 0.0


func snapshot() -> Dictionary:
	return {"level": level, "experience_units": _experience_units}


func restore(saved: Variant) -> void:
	reset()
	if not saved is Dictionary:
		return
	var saved_level: Variant = saved.get("level")
	if saved_level is int and saved_level >= 1 and saved_level <= SkillLevels.MAX_LEVEL:
		level = saved_level
	var saved_units: Variant = saved.get("experience_units")
	var goal := next_goal()
	if goal > 0 and saved_units is int:
		_experience_units = clampi(saved_units, 0, goal * XP_SCALE - 1)
