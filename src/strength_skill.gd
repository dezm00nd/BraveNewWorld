extends "res://fractional_skill.gd"

var _rules: Dictionary


func _init(rules: Dictionary) -> void:
	_rules = rules


func overload_penalty_multiplier() -> float:
	return pow(1.0 - float(_rules.penalty_reduction_per_level) / 100.0, level - 1)


func record_loaded_movement(seconds: float, load_level: int, running: bool) -> bool:
	if load_level == 0:
		return false
	var points_per_minute := float(_rules.xp_per_minute_heavy if load_level == 3 else _rules.xp_per_minute)
	if running:
		points_per_minute *= float(_rules.run_xp_multiplier)
	return add_experience(points_per_minute * seconds / 60.0)
