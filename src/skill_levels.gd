extends RefCounted

const MAX_LEVEL := 10


static func next_goal(level: int) -> int:
	return GameData.integer("skill.level_%d" % (level + 1)) if level < MAX_LEVEL else 0
