extends RefCounted

const SkillLevels = preload("res://skill_levels.gd")
# Keep fractional experience exact at the default awards on every level.
const XP_SCALE := 1_000_000_000

var level := 1
var _experience_units := 0
var _rules: Dictionary


func _init(rules: Dictionary) -> void:
	_rules = rules


func next_goal() -> int:
	return SkillLevels.next_goal(level)


func experience() -> float:
	return float(_experience_units) / XP_SCALE


func experience_per_repair() -> float:
	if level >= SkillLevels.MAX_LEVEL:
		return 0.0
	var multiplier := 1.0 - float(_rules.xp_reduction_per_level) / 100.0
	return float(_rules.xp_per_repair) * pow(multiplier, level - 1)


func mean_repair() -> int:
	return int(_rules.repair_points) + (level - 1) * int(_rules.repair_bonus_per_level)


func repair_time() -> float:
	var multiplier := 1.0 - float(_rules.repair_time_reduction_per_level) / 100.0
	return float(_rules.repair_seconds) * pow(multiplier, level - 1)


func record_repair() -> bool:
	var goal := next_goal()
	if goal == 0:
		return false
	_experience_units += roundi(experience_per_repair() * XP_SCALE)
	if _experience_units < goal * XP_SCALE:
		return false
	level += 1
	_experience_units = 0
	return true


func reset() -> void:
	level = 1
	_experience_units = 0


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
