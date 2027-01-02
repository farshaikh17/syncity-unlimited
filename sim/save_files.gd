class_name SaveFiles
extends RefCounted
## Where cities are kept on this computer, and the list the Load screen shows.

const DIR: String = "user://saves"
const NAMED_DIR: String = DIR + "/named"
const SLOT_NAME_LIMIT: int = 60
const SLOT_PREFIX: String = "slot-"
const LAST_PLAYED: String = "user://last_played_city.cfg"
const RESIDENTIAL_SAMPLE: String = "res://assets/showcase/sample_residential.city"
const SAMPLE_CITIES: Dictionary = {
	"Small": RESIDENTIAL_SAMPLE,
	# The farming town and the industrial city of the region map (tools/make_region_samples.gd); listed by size of the city.
	"Farming Town": "res://assets/showcase/grown_harvest_vale.city",
	"Medium": "res://assets/showcase/sample_medium.city",
	"Large": "res://assets/showcase/sample_large.city",
	"Industrial City": "res://assets/showcase/grown_ironworks.city",
	# Grown by 20 years of tools/long_play.gd (see tools/save_grown_samples.gd), in order of size.
	"Town": "res://assets/showcase/grown_eldermark.city",
	"Large Town": "res://assets/showcase/grown_kesar_nagar.city",
	"City": "res://assets/showcase/grown_crystal_reach.city",
	"Big City": "res://assets/showcase/grown_union_harbor.city",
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


## A slot is a snapshot of the city, so its name never changes the city name
## or competes for a path with the city's regular and automatic saves.
static func named_path(slot: String) -> String:
	var label: String = slot.strip_edges()
	if label.is_empty() or label.length() > SLOT_NAME_LIMIT or label != label.validate_filename():
		return ""
	return NAMED_DIR.path_join(SLOT_PREFIX + label + ".city")


## Remember the save that the player actually opened or wrote. A recovery copy
## of the city they just left can otherwise be newer than the city they entered.
## This is separate optional metadata; older saves and the save format are unchanged.
static func remember_played(world: SimWorld, path: String, marker: String = LAST_PLAYED, source: Dictionary = {}) -> bool:
	if not path.begins_with("user://") or not path.ends_with(".city") or not FileAccess.file_exists(path):
		return false
	var cfg: ConfigFile = ConfigFile.new()
	cfg.set_value("city", "path", path)
	cfg.set_value("city", "name", world.city_name)
	cfg.set_value("city", "region", world.wide.region_seed)
	cfg.set_value("city", "plot", world.wide.plot_id)
	cfg.set_value("city", "source_region", int(source.get("region", world.wide.region_seed)))
	cfg.set_value("city", "source_plot", int(source.get("plot", world.wide.plot_id)))
	cfg.set_value("city", "opened_at", Time.get_unix_time_from_system())
	var temp: String = marker + ".tmp"
	if cfg.save(temp) != OK:
		return false
	var ok: bool = DirAccess.rename_absolute(temp, marker) == OK
	if not ok:
		# A locked marker must not leave a misleading recovery file behind.
		DirAccess.remove_absolute(temp)
	return ok


## Prefer the selected save, except a newer normal/automatic save of that same
## city written after the selection. Never prefer a newer unrelated recovery.
## When the marker or selected files are gone, use the legacy newest-save rule.
static func load_last_played(marker: String = LAST_PLAYED, dir: String = DIR) -> SimWorld:
	SaveLoad.wait_for_write()
	var cfg: ConfigFile = ConfigFile.new()
	if cfg.load(marker) == OK:
		var chosen: String = str(cfg.get_value("city", "path", ""))
		var name: String = str(cfg.get_value("city", "name", ""))
		var opened_at: float = float(cfg.get_value("city", "opened_at", 0.0))
		if chosen.begins_with(dir.trim_suffix("/") + "/") and chosen.ends_with(".city") and not name.is_empty() and opened_at > 0.0:
			var candidates: Array[String] = []
			for entry: Dictionary in list(dir):
				var path: String = str(entry["path"])
				# Do not select a before-load or debt recovery just because it was
				# written after the player switched cities.
				if path.get_base_dir() == dir and str(entry.get("name", "")) == name and float(entry.get("saved_at", 0.0)) >= opened_at:
					candidates.append(path)
			if not candidates.has(chosen):
				candidates.append(chosen)
			for path: String in candidates:
				var city: SimWorld = SaveLoad.load_from_file(path)
				if city == null or city.city_name != name:
					continue
				var region: int = int(cfg.get_value("city", "region", -1))
				var plot: int = int(cfg.get_value("city", "plot", -2))
				var same: bool = city.wide.region_seed == region and city.wide.plot_id == plot
				# An old save may gain its first region/plot on bind; its
				# original selected file still has the old identity.
				var original: bool = path == chosen and city.wide.region_seed == int(cfg.get_value("city", "source_region", region)) and city.wide.plot_id == int(cfg.get_value("city", "source_plot", plot))
				if same or original:
					return city
	for entry: Dictionary in list(dir):
		var path: String = str(entry["path"])
		if path.ends_with(".city"):
			var city: SimWorld = SaveLoad.load_from_file(path)
			if city != null:
				return city
	return null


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
	for candidate: String in newest_paths(path):
		var world: SimWorld = SaveLoad.load_from_file(candidate)
		if world != null:
			return world
	return null


## Shared ordering for actual city travel and read-only region previews.
static func newest_paths(path: String) -> Array[String]:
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
	return order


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
	DirAccess.make_dir_recursive_absolute(NAMED_DIR)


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
		if dir == NAMED_DIR:
			entry["slot"] = file_name.trim_prefix(SLOT_PREFIX).trim_suffix(".city")
		entry["is_auto"] = dir != NAMED_DIR and (file_name == "autosave.city" or file_name.ends_with(AUTO_ENDING))
		out.append(entry)
	if dir == DIR:
		out.append_array(list(NAMED_DIR))
		out.append_array(list(BEFORE_LOAD_DIR))
		out.append_array(list(DIR.path_join(AUTOSAVE_HISTORY_FOLDER)))
		for old_path: String in OLD_FILES:
			if FileAccess.file_exists(old_path):
				out.append({"path": old_path, "name": OLD_FILES[old_path], "saved_at": float(FileAccess.get_modified_time(old_path)), "is_auto": false})
	if dir == DIR:
		out.append_array(list(DEBT_RECOVERY_DIR))
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.get("saved_at", 0.0)) > float(b.get("saved_at", 0.0)))
	return out
