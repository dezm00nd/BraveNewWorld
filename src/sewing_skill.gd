extends "res://fractional_skill.gd"

var _rules: Dictionary


func _init(rules: Dictionary) -> void:
	_rules = rules


func experience_per_repair() -> float:
	return reduced_experience(_rules.xp_per_repair, _rules.xp_reduction_per_level)


func mean_repair() -> int:
	return int(_rules.repair_points) + (level - 1) * int(_rules.repair_bonus_per_level)


func repair_time() -> float:
	var multiplier := 1.0 - float(_rules.repair_time_reduction_per_level) / 100.0
	return float(_rules.repair_seconds) * pow(multiplier, level - 1)


func record_repair() -> bool:
	return add_experience(experience_per_repair())
