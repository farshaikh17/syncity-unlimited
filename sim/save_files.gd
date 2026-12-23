class_name SaveFiles
extends RefCounted
## Where cities are kept on this computer, and the list the Load screen shows.

const DIR: String = "user://saves"
const AUTOSAVE: String = "user://saves/autosave.city"
## Saves from the first versions of the game.
const OLD_FILES: Dictionary = {"user://quicksave.json": "Old quick save", "user://autosave.json": "Old automatic save"}


static func path_for(city_name: String) -> String:
	var file_name: String = city_name.strip_edges().validate_filename().strip_edges()
	if file_name.is_empty() or file_name.to_lower() == "autosave":
		file_name = "city " + file_name
	return DIR.path_join(file_name.strip_edges() + ".city")


## A copy made when the state first complains about the money, so that there is always a way back.
static func rescue_path(city_name: String) -> String:
	return path_for(city_name + " (before the debt)")


## A new city never overwrites an older one with the same name.
static func unique_name(city_name: String) -> String:
	var base: String = city_name.strip_edges() if not city_name.strip_edges().is_empty() else "New City"
	var out: String = base
	var n: int = 2
	while FileAccess.file_exists(path_for(out)):
		out = "%s %d" % [base, n]
		n += 1
	return out


static func ensure_dir() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)


## Newest first. Every entry has path, name, population, funds, month, saved_at and is_auto.
static func list(dir: String = DIR) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for file_name: String in (DirAccess.get_files_at(dir) if DirAccess.dir_exists_absolute(dir) else PackedStringArray()):
		if not file_name.ends_with(".city"):
			continue
		var path: String = dir.path_join(file_name)
		var entry: Dictionary = SaveLoad.read_header(path)
		if entry.is_empty():
			continue
		entry["path"] = path
		entry["is_auto"] = file_name == "autosave.city"
		out.append(entry)
	if dir == DIR:
		for old_path: String in OLD_FILES:
			if FileAccess.file_exists(old_path):
				out.append({"path": old_path, "name": OLD_FILES[old_path], "saved_at": float(FileAccess.get_modified_time(old_path)), "is_auto": false})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.get("saved_at", 0.0)) > float(b.get("saved_at", 0.0)))
	return out
