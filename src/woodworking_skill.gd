extends "res://fractional_skill.gd"

var _rules: Dictionary


func _init(rules: Dictionary) -> void:
	_rules = rules


func speed_multiplier() -> float:
	return pow(1.0 + float(_rules.speed_increase_per_level) / 100.0, level - 1)


func joinery_time(base_seconds: float) -> float:
	return base_seconds / pow(1.0 + float(_rules.speed_increase_per_level) / 100.0, maxi(0, level - 2))


func record_joinery() -> bool:
	return add_experience(3.0 * pow(1.0 - float(_rules.xp_reduction_per_level) / 100.0, maxi(0, level - 2)))


func cut_time(diameter_decimeters: float) -> float:
	return diameter_decimeters * float(_rules.seconds_per_decimeter) / speed_multiplier()


func saw_time(diameter_decimeters: float) -> float:
	return maxf(0.25, diameter_decimeters * float(_rules.saw_seconds_per_decimeter)) / speed_multiplier()


func experience_per_decimeter() -> float:
	return reduced_experience(_rules.xp_per_decimeter, _rules.xp_reduction_per_level)


func record_wood(diameter_decimeters: float) -> bool:
	return add_experience(diameter_decimeters * experience_per_decimeter())
