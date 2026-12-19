extends Node

const DATABASES := ["balance", "items", "world", "audio"]
const READER := "BraveNewWorldData.exe"
const MACOS_SQLITE := "/usr/bin/sqlite3"
const SQLITE_ROWS := "SELECT key, kind, coalesce(minimum, 'null'), coalesce(maximum, 'null'), hex(value) FROM parameters;"

var _values := {}
var _defaults := {}
var _sections := {}
var loaded_databases: Array[String] = []


func _enter_tree() -> void:
	_ensure_loaded()


func _ensure_loaded() -> void:
	if not _values.is_empty():
		return
	var fallback: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/defaults.json"))
	for database in DATABASES:
		_defaults.merge(fallback[database])
	_values = _defaults.duplicate(true)

	if OS.get_name() == "macOS":
		_load_macos_databases(fallback)
		return

	var directory := OS.get_executable_path().get_base_dir().path_join("data")
	var reader := directory.path_join(READER)
	if OS.has_feature("editor"):
		directory = ProjectSettings.globalize_path("res://data")
		reader = ProjectSettings.globalize_path("res://../build/Windows/data").path_join(READER).simplify_path()
	if not FileAccess.file_exists(reader):
		return
	for database in DATABASES:
		var output := []
		var result := OS.execute(reader, PackedStringArray(["--read", database, directory]), output, true)
		if result != 0 or output.is_empty():
			push_warning("Could not read gameplay data from %s.sqlite." % database)
			continue
		var rows = JSON.parse_string(output[0])
		if rows is Dictionary:
			_apply_rows(database, rows, fallback[database])
			loaded_databases.append(database)


func _load_macos_databases(fallback: Dictionary) -> void:
	if not FileAccess.file_exists(MACOS_SQLITE):
		return
	var directory := "res://data" if OS.has_feature("editor") else "user://data"
	if directory.begins_with("user://"):
		if DirAccess.make_dir_recursive_absolute(directory) != OK:
			push_warning("Could not create the gameplay data directory.")
			return
	for database in DATABASES:
		var filename := "%s.sqlite" % database
		var path := directory.path_join(filename)
		if directory.begins_with("user://") and not FileAccess.file_exists(path):
			if DirAccess.copy_absolute("res://data".path_join(filename), path) != OK:
				push_warning("Could not copy gameplay data for %s." % filename)
				continue
		var output := []
		var args := PackedStringArray(["-batch", "-readonly", "-init", "/dev/null", "-noheader", "-tabs",
			ProjectSettings.globalize_path(path), SQLITE_ROWS])
		if OS.execute(MACOS_SQLITE, args, output, true) != 0 or output.is_empty():
			push_warning("Could not read gameplay data from %s." % filename)
			continue
		_apply_rows(database, _parse_sqlite_rows(output[0]), fallback[database])
		loaded_databases.append(database)


func _parse_sqlite_rows(output: String) -> Dictionary:
	var rows := {}
	for line in output.split("\n", false):
		var fields := line.strip_edges().split("\t")
		if fields.size() != 5:
			continue
		rows[fields[0]] = {
			"kind": fields[1],
			"low": JSON.parse_string(fields[2]),
			"high": JSON.parse_string(fields[3]),
			"value": JSON.parse_string(fields[4].hex_decode().get_string_from_utf8()),
		}
	return rows


func _apply_rows(database: String, rows: Dictionary, defaults: Dictionary) -> void:
	for key in defaults:
		var row = rows.get(key)
		if not row is Dictionary or not row.has("value"):
			continue
		var candidate = row.value
		if key == "audio.effects" and candidate is Dictionary:
			candidate = candidate.duplicate()
			for sound in ["zombie_moan", "zombie_growl", "glass_break", "cloth_tear", "handsaw", "weather_rain", "weather_thunder"]:
				if not candidate.has(sound):
					candidate[sound] = defaults[key][sound]
		if not _same_shape(defaults[key], candidate, key in ["audio.effects", "audio.playlist"]):
			push_warning("Invalid value in %s.sqlite: %s" % [database, key])
			continue
		if candidate is float:
			if (row.get("kind") == "int" and candidate != floorf(candidate)) or (row.get("low") != null and candidate < row.low) or (row.get("high") != null and candidate > row.high):
				push_warning("Out-of-range value in %s.sqlite: %s" % [database, key])
				continue
		_values[key] = candidate


func _same_shape(example: Variant, value: Variant, flexible: bool) -> bool:
	if example is Array:
		if not value is Array or value.is_empty() or (not flexible and example.size() != value.size()):
			return false
		for i in range(value.size()):
			if not _same_shape(example[mini(i, example.size() - 1)], value[i], flexible):
				return false
		return true
	if example is Dictionary:
		if not value is Dictionary or value.size() != example.size():
			return false
		for key in example:
			if not value.has(key) or not _same_shape(example[key], value[key], flexible):
				return false
		return true
	if example is float or example is int:
		return (value is float or value is int) and is_finite(float(value))
	return typeof(example) == typeof(value)


func read(key: String) -> Variant:
	_ensure_loaded()
	return _values[key]


func number(key: String) -> float:
	return float(read(key))


func integer(key: String) -> int:
	return int(read(key))


func section(prefix: String) -> Dictionary:
	_ensure_loaded()
	if _sections.has(prefix):
		return _sections[prefix]
	var result := {}
	for key in _values:
		if key.begins_with(prefix + "."):
			result[key.trim_prefix(prefix + ".")] = _values[key]
	_sections[prefix] = result
	return result


func rectangle(key: String) -> Rect2:
	var rect := _rect_from(read(key))
	if rect.size.x <= 0.0 or rect.size.y <= 0.0 or rect.size.x > 16000.0 or rect.size.y > 16000.0:
		return _rect_from(_defaults[key])
	return rect


func rectangles(key: String) -> Array[Rect2]:
	var list: Array[Rect2] = []
	for coordinates in read(key):
		var rect := _rect_from(coordinates)
		if rect.size.x <= 0.0 or rect.size.y <= 0.0 or rect.size.x > 16000.0 or rect.size.y > 16000.0:
			list.clear()
			for original in _defaults[key]:
				list.append(_rect_from(original))
			return list
		list.append(rect)
	return list


func _rect_from(coordinates: Array) -> Rect2:
	return Rect2(coordinates[0], coordinates[1], coordinates[2], coordinates[3])
