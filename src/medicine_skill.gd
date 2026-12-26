extends "res://fractional_skill.gd"

var _rules := GameData.section("injury")


func healing_multiplier() -> float:
	return pow(1.0 + float(_rules.medicine_healing_per_level) / 100.0, level - 1)


func experience_per_dressing() -> float:
	return reduced_experience(_rules.xp_per_dressing, _rules.medicine_xp_reduction_per_level)


func record_dressing() -> bool:
	return add_experience(experience_per_dressing())
