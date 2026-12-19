extends "res://fractional_skill.gd"

var _rules: Dictionary


func _init(rules: Dictionary) -> void:
	_rules = rules


func speed_multiplier() -> float:
	return 1.0 + (level - 1) * float(_rules.speed_bonus_per_level) / 100.0


func record_running(seconds: float) -> bool:
	return add_experience(seconds * float(_rules.xp_per_second))
