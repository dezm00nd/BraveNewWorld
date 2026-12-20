extends "res://fractional_skill.gd"

var _rules: Dictionary


func _init(rules: Dictionary) -> void:
	_rules = rules


func speed_multiplier() -> float:
	return pow(1.0 + float(_rules.speed_increase_per_level) / 100.0, level - 1)


func experience_per_meal() -> float:
	return reduced_experience(_rules.xp_per_meal, _rules.xp_reduction_per_level)


func record_meal() -> bool:
	return add_experience(experience_per_meal())
