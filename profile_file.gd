extends RefCounted


static func migrate_legacy(paths: PackedStringArray) -> void:
	var legacy_dir := ProjectSettings.globalize_path("user://").path_join("../Тихий квартал").simplify_path()
	for path in paths:
		var source := legacy_dir.path_join(path.get_file())
		if FileAccess.file_exists(path) or not FileAccess.file_exists(source):
			continue
		var temporary := "%s.%d.tmp" % [path, OS.get_process_id()]
		if DirAccess.copy_absolute(source, temporary) != OK or DirAccess.rename_absolute(temporary, path) != OK:
			DirAccess.remove_absolute(temporary)
			push_warning("Could not migrate %s from the previous profile." % path.get_file())


static func read(path: String, section: String, key: String, fallback: Variant) -> Variant:
	var data := ConfigFile.new()
	return data.get_value(section, key, fallback) if data.load(path) == OK else fallback


static func write(path: String, section: String, values: Dictionary) -> Error:
	var data := ConfigFile.new()
	for key in values:
		data.set_value(section, key, values[key])
	var temporary := "%s.%d.tmp" % [path, OS.get_process_id()]
	var saved := data.save(temporary)
	if saved != OK:
		return saved
	return DirAccess.rename_absolute(temporary, path)
