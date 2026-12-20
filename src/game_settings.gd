extends RefCounted

const ProfileFile = preload("res://profile_file.gd")
const SAVE_PATH := "user://settings.cfg"
const LEGACY_SPAWN_SECONDS := 20

const AUDIO_SETTINGS := ["volume", "player_steps", "zombie_steps", "hits", "music"]
const RESOLUTIONS := {
	"auto": Vector2i.ZERO,
	"2560x1440": Vector2i(2560, 1440),
	"1920x1080": Vector2i(1920, 1080),
	"1280x720": Vector2i(1280, 720),
}

var values := defaults()
var _path: String


func _init(path := SAVE_PATH) -> void:
	_path = path


static func min_spawn() -> int:
	return mini(GameData.integer("session.spawn_min"), GameData.integer("session.spawn_max"))


static func max_spawn() -> int:
	return maxi(GameData.integer("session.spawn_min"), GameData.integer("session.spawn_max"))


static func resolve_resolution(option: String, monitor: Vector2i) -> Vector2i:
	var preset: Vector2i = RESOLUTIONS.get(option, Vector2i.ZERO)
	if preset != Vector2i.ZERO:
		return preset
	for size: Vector2i in RESOLUTIONS.values():
		if size != Vector2i.ZERO and size.x <= monitor.x and size.y <= monitor.y:
			return size
	return RESOLUTIONS["1280x720"]


static func defaults() -> Dictionary:
	var resolution := str(GameData.read("session.resolution"))
	var settings := {
		"fullscreen": bool(GameData.read("session.fullscreen")),
		"resolution": resolution if RESOLUTIONS.has(resolution) else "auto",
		"details": bool(GameData.read("session.details")),
		"spawn_seconds": clampi(GameData.integer("session.spawn_seconds"), min_spawn(), max_spawn()),
	}
	for channel in AUDIO_SETTINGS:
		settings[channel] = GameData.integer("session." + channel)
	return settings


func load_settings() -> void:
	var current_defaults := defaults()
	var stored: Variant = ProfileFile.read(_path, "game", "settings", current_defaults)
	if stored is Dictionary:
		if stored.get("spawn_seconds") == stored.get("default_spawn_seconds", LEGACY_SPAWN_SECONDS):
			stored.spawn_seconds = current_defaults.spawn_seconds
		set_values(stored)


func set_values(next: Dictionary) -> void:
	values = defaults()
	for option in ["fullscreen", "details"]:
		if next.get(option) is bool:
			values[option] = next[option]
	if RESOLUTIONS.has(next.get("resolution")):
		values.resolution = next.resolution
	for channel in AUDIO_SETTINGS:
		if next.get(channel) is int:
			values[channel] = clampi(next[channel], 0, 100)
	if next.get("spawn_seconds") is int:
		values.spawn_seconds = clampi(next.spawn_seconds, min_spawn(), max_spawn())


func save_settings() -> Error:
	var stored := values.duplicate()
	stored.default_spawn_seconds = defaults().spawn_seconds
	return ProfileFile.write(_path, "game", {"settings": stored})
