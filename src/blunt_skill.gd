extends RefCounted

const ProfileFile = preload("res://profile_file.gd")
const SkillLevels = preload("res://skill_levels.gd")
const SAVE_PATH := "user://blunt_skill.cfg"

var level := 1
var points := 0
var generation := 0
var _save_path: String


func _init(save_path := SAVE_PATH) -> void:
	_save_path = save_path


# Wear uses hundredths of one percentage point.
func wear_per_hit(rules: Dictionary) -> int:
	return maxi(0, int(rules.base_wear) - (level - 1) * int(rules.wear_step))


static func max_level() -> int:
	return SkillLevels.MAX_LEVEL


func next_goal() -> int:
	return SkillLevels.next_goal(level)


func record_hit(points_per_hit: int) -> bool:
	if level == SkillLevels.MAX_LEVEL:
		return false
	points += points_per_hit
	if points < next_goal():
		return false
	level += 1
	points = 0
	return true


func load_progress() -> void:
	var data := ConfigFile.new()
	if data.load(_save_path) != OK:
		return
	var saved_level: Variant = data.get_value("skill", "level", 1)
	var saved_points: Variant = data.get_value("skill", "points", 0)
	var saved_generation: Variant = data.get_value("skill", "generation", 0)
	restore_progress(saved_level, saved_points)
	generation = maxi(0, saved_generation) if saved_generation is int else 0


func restore_progress(saved_level: Variant, saved_points: Variant) -> void:
	if saved_level is int and saved_level >= 1 and saved_level <= SkillLevels.MAX_LEVEL:
		level = saved_level
	points = clampi(saved_points, 0, next_goal() - 1) if saved_points is int and level < SkillLevels.MAX_LEVEL else 0


func save_progress() -> Error:
	return ProfileFile.write(_save_path, "skill", {"level": level, "points": points, "generation": generation})


func reset_progress(new_world := true) -> Error:
	var next_generation := generation + int(new_world)
	var saved := ProfileFile.write(_save_path, "skill", {"level": 1, "points": 0, "generation": next_generation})
	if saved == OK:
		level = 1
		points = 0
		generation = next_generation
	return saved
