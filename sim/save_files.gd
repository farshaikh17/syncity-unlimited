class_name SaveFiles
extends RefCounted
## Where cities are kept on this computer, and the list the Load screen shows.

const DIR: String = "user://saves"
const RESIDENTIAL_SAMPLE: String = "res://assets/showcase/sample_residential.city"
const SAMPLE_CITIES: Dictionary = {
	"Small": RESIDENTIAL_SAMPLE,
	"Medium": "res://assets/showcase/sample_medium.city",
	"Large": "res://assets/showcase/sample_large.city",
}

const DEBT_RECOVERY_DIR: String = DIR + "/debt-recovery"
const BEFORE_LOAD_DIR: String = DIR + "/before-load"
## Moments the player, or the game every few minutes, set aside to go back to. One folder per city.
const CHECKPOINT_DIR: String = DIR + "/checkpoints"
## How many of the game's own checkpoints are kept per city. The player's own ones stay until removed.
const HISTORY_KEPT: int = 6
const BEFORE_LOAD_NOTE: String = " (before loading)"
## The one automatic save all cities shared in earlier versions. It is still listed, but no longer written.
const AUTOSAVE: String = "user://saves/autosave.city"
const AUTO_ENDING: String = ".auto.city"
const AUTOSAVE_HISTORY_KEPT: int = 3
const AUTOSAVE_HISTORY_FOLDER: String = "automatic-history"
## Saves from the first versions of the game.
const OLD_FILES: Dictionary = {"user://quicksave.json": "Old quick save", "user://autosave.json": "Old automatic save"}


static func path_for(city_name: String) -> String:
	var file_name: String = city_name.strip_edges().validate_filename().strip_edges()
	if file_name.is_empty() or file_name.to_lower() == "autosave":
		file_name = "city " + file_name
	if file_name.to_lower().ends_with(".auto"):
		file_name += " city"
	return DIR.path_join(file_name.strip_edges() + ".city")


## Every city has its own automatic save, so playing one city never costs another its copy.
static func auto_path(city_name: String) -> String:
	return path_for(city_name).trim_suffix(".city") + AUTO_ENDING


## Older automatic copies are separate from named saves and player checkpoints.
## Use the existing latest filename as the identity (including sanitized names).
static func _auto_history_dir(latest: String) -> String:
	return latest.get_base_dir().path_join(AUTOSAVE_HISTORY_FOLDER)


static func _auto_history_prefix(latest: String) -> String:
	return latest.get_file().sha256_text() + "-"


static func auto_history(latest: String) -> Array[Dictionary]:
	var prefix: String = _auto_history_prefix(latest)
	return list(_auto_history_dir(latest)).filter(func(entry: Dictionary) -> bool:
		return str(entry["path"]).get_file().begins_with(prefix))


## Copy, rather than rename, so a failed write never loses the latest good save.
## Publish the archive atomically; readers never see half a copied file.
static func archive_auto(latest: String) -> Dictionary:
	if not FileAccess.file_exists(latest) or SaveLoad.read_header(latest).is_empty():
		return {"ok": true, "path": ""}
	var dir: String = _auto_history_dir(latest)
	if DirAccess.make_dir_recursive_absolute(dir) != OK:
		return {"ok": false, "path": ""}
	var stamp: int = int(Time.get_unix_time_from_system() * 1000.0)
	var path: String = dir.path_join(_auto_history_prefix(latest) + str(stamp) + AUTO_ENDING)
	while FileAccess.file_exists(path):
		stamp += 1
		path = dir.path_join(_auto_history_prefix(latest) + str(stamp) + AUTO_ENDING)
	var temp: String = path + ".tmp"
	var ok: bool = DirAccess.copy_absolute(latest, temp) == OK and DirAccess.rename_absolute(temp, path) == OK
	if not ok:
		DirAccess.remove_absolute(temp)
	return {"ok": ok, "path": path if ok else ""}


static func trim_auto_history(latest: String) -> void:
	var copies: Array[Dictionary] = auto_history(latest)
	for i: int in range(AUTOSAVE_HISTORY_KEPT - 1, copies.size()):
		DirAccess.remove_absolute(str(copies[i]["path"]))


## A distinct slot for the city being left when opening another save.
## Do not overwrite a previous recovery, including the one being opened.
static func before_load_path(city_name: String, selected_path: String) -> String:
	DirAccess.make_dir_recursive_absolute(BEFORE_LOAD_DIR)
	var base: String = path_for(city_name).get_file()
	var path: String = BEFORE_LOAD_DIR.path_join(base)
	var stem: String = base.trim_suffix(".city")
	var n: int = 2
	while FileAccess.file_exists(path) or path.to_lower() == selected_path.to_lower():
		path = BEFORE_LOAD_DIR.path_join("%s %d.city" % [stem, n])
		n += 1
	return path


## The city as it was last left: the newest of its save, its automatic copy and what was kept when another save was loaded
## while it was open. An older one is used when the newest is damaged.
static func load_newest(path: String) -> SimWorld:
	SaveLoad.wait_for_write()
	var latest: String = path.trim_suffix(".city") + AUTO_ENDING
	var order: Array[String] = [path, latest]
	for entry: Dictionary in auto_history(latest):
		order.append(str(entry["path"]))
	for entry: Dictionary in list(path.get_base_dir().path_join(BEFORE_LOAD_DIR.get_file())):
		var city_name: String = str(entry.get("name", "")).trim_suffix(BEFORE_LOAD_NOTE)
		if path_for(city_name).get_file() == path.get_file():
			order.append(str(entry["path"]))
	var saved_at: Dictionary = {}
	for candidate: String in order:
		saved_at[candidate] = float(SaveLoad.read_header(candidate).get("saved_at", 0.0))
	order.sort_custom(func(a: String, b: String) -> bool: return float(saved_at[a]) > float(saved_at[b]))
	for candidate: String in order:
		var world: SimWorld = SaveLoad.load_from_file(candidate)
		if world != null:
			return world
	return null


## A copy made when the state first complains about the money, so that there is always a way back.
static func rescue_path(city_name: String) -> String:
	# A separate directory prevents clashes with any player-chosen name.
	# Hash the full name so filename sanitization cannot alias recovery copies.
	return DEBT_RECOVERY_DIR.path_join(city_name.sha256_text() + ".city")


## Earlier versions put recovery files alongside named cities. Use one of those
## only if the header identifies it as the original city's recovery.
static func find_rescue_path(city_name: String) -> String:
	var path: String = rescue_path(city_name)
	if str(SaveLoad.read_header(path).get("name", "")) == city_name:
		return path
	var old_path: String = path_for(city_name + " (before the debt)")
	if str(SaveLoad.read_header(old_path).get("name", "")) == city_name:
		return old_path
	return ""


## A new city never overwrites an older one with the same name.
static func unique_name(city_name: String) -> String:
	var base: String = city_name.strip_edges() if not city_name.strip_edges().is_empty() else "New City"
	var out: String = base
	var n: int = 2
	while FileAccess.file_exists(path_for(out)) or FileAccess.file_exists(auto_path(out)) or not auto_history(auto_path(out)).is_empty():
		out = "%s %d" % [base, n]
		n += 1
	return out


static func checkpoint_dir(city_name: String) -> String:
	return CHECKPOINT_DIR.path_join(path_for(city_name).get_file().trim_suffix(".city"))


## A file name that is not in use yet, for the player's own checkpoint or one of the game's.
static func new_checkpoint_path(city_name: String, automatic: bool) -> String:
	var dir: String = checkpoint_dir(city_name)
	DirAccess.make_dir_recursive_absolute(dir)
	var stamp: int = int(Time.get_unix_time_from_system() * 1000.0)
	var kind: String = "auto" if automatic else "kept"
	while FileAccess.file_exists(dir.path_join("%s-%d.city" % [kind, stamp])):
		stamp += 1
	return dir.path_join("%s-%d.city" % [kind, stamp])


## Newest first, like list().
static func checkpoints(city_name: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = list(checkpoint_dir(city_name))
	for entry: Dictionary in out:
		entry["is_auto"] = str(entry["path"]).get_file().begins_with("auto-")
	return out


## Lets the oldest of the game's own checkpoints go.
static func trim_history(city_name: String) -> void:
	var seen: int = 0
	for entry: Dictionary in checkpoints(city_name):
		if bool(entry["is_auto"]):
			seen += 1
			if seen > HISTORY_KEPT:
				DirAccess.remove_absolute(str(entry["path"]))


static func ensure_dir() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	DirAccess.make_dir_recursive_absolute(DEBT_RECOVERY_DIR)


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
		if dir == DEBT_RECOVERY_DIR:
			entry["name"] = str(entry.get("name", "City")) + " (before the debt)"
		entry["is_auto"] = file_name == "autosave.city" or file_name.ends_with(AUTO_ENDING)
		out.append(entry)
	if dir == DIR:
		out.append_array(list(BEFORE_LOAD_DIR))
		out.append_array(list(DIR.path_join(AUTOSAVE_HISTORY_FOLDER)))
		for old_path: String in OLD_FILES:
			if FileAccess.file_exists(old_path):
				out.append({"path": old_path, "name": OLD_FILES[old_path], "saved_at": float(FileAccess.get_modified_time(old_path)), "is_auto": false})
	if dir == DIR:
		out.append_array(list(DEBT_RECOVERY_DIR))
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.get("saved_at", 0.0)) > float(b.get("saved_at", 0.0)))
	return out
