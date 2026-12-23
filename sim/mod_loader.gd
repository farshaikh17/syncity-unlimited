class_name ModLoader
extends RefCounted
## V3-220 Outside mods. A mod is a folder with mod.json and any of the files in docs/MODDING.md. Mods are read from the mods folder
## next to the player's saves (user://mods) and from res://mods (shipped with the game).
##
## Safety rules, please keep them:
## - A mod is only data: JSON text with names, numbers and colours. Nothing in a mod is ever run, and no path from a mod is given
##   to load(), because Godot scenes and resources can contain scripts.
## - Every mod is off until the player switches it on. The choice counts from the next start of the game.
## - Everything is checked before the game sees it. What is wrong is skipped and listed in `errors`.

const PLAYER_DIR: String = "user://mods"
const SHIPPED_DIR: String = "res://mods"
const ROOTS: Array[String] = [PLAYER_DIR, SHIPPED_DIR]
const CHOICE_PATH: String = "user://mods.json"
## There while a game with mods is starting. Still there at the next start: that start failed, so the mods stay off once.
const STARTING_PATH: String = "user://mods_starting.flag"
const MAX_FILE_BYTES: int = 2_000_000
const MAX_ENTRIES: int = 500
const REQUIRED_BUILDING_FIELDS: Array[String] = ["id", "name", "zone", "size"]
const ZONES: Array[String] = ["residential", "commercial", "industrial"]
const OPS: Array[String] = [">=", "<=", ">", "<", "=="]
## The highest value a new building may have. About five times the biggest one in the game.
const BUILDING_LIMITS: Dictionary = {"residents": 5000.0, "jobs": 6000.0, "power_use": 1000.0, "water_use": 1000.0, "height_m": 500.0, "stage": 8.0}

## What changes.json may touch: data file -> parts of it, where an empty list means everything.
const CHANGEABLE: Dictionary = {
	"tuning": ["demand", "desirability", "land_value", "pollution", "crime", "economy", "disasters", "moving_out", "traffic", "limits"],
	"buildings": [], "services": [], "utilities": [], "roads": [], "policies": [], "transit": [], "civics": [], "extensions": [],
}
const NEVER_CHANGED: Array[String] = ["id", "size", "stage", "min_stops", "max_vehicles"]
const TEXT_KEYS: Array[String] = ["name", "text"]
## These may also be set to 0, everything else only within 10 times smaller or bigger, so that a number can't break the sums.
const MAY_BE_ZERO: Array[String] = ["cost", "upkeep", "pollution", "population", "cost_per_1000"]

static var errors: Array[String] = []
## The mods that count in this run of the game. Filled once, by start().
static var active_ids: Array[String] = []
## True when the last start with mods failed and this one left them all off.
static var skipped_after_crash: bool = false
static var _changes: Dictionary = {}
static var _changes_read: bool = false


## Forgets what was read. Not named reload(): Godot has its own reload() for scripts, which would empty active_ids too.
static func read_again() -> void:
	errors.clear()
	_changes.clear()
	_changes_read = false


## Called once, before the first city is opened.
static func start() -> void:
	read_again()
	active_ids = read_choice()
	skipped_after_crash = not active_ids.is_empty() and FileAccess.file_exists(STARTING_PATH)
	if skipped_after_crash:
		active_ids.clear()
	elif not active_ids.is_empty():
		var flag: FileAccess = FileAccess.open(STARTING_PATH, FileAccess.WRITE)
		if flag != null:
			flag.store_string("starting")


## The start menu is on screen, so the mods did not stop the game from starting.
static func started() -> void:
	if FileAccess.file_exists(STARTING_PATH):
		DirAccess.remove_absolute(STARTING_PATH)


## The mods the player has switched on, for the next start of the game.
static func read_choice(path: String = CHOICE_PATH) -> Array[String]:
	var out: Array[String] = []
	if not FileAccess.file_exists(path):
		return out
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if parsed is Dictionary and (parsed as Dictionary).get("on") is Array:
		for id_v: Variant in ((parsed as Dictionary)["on"] as Array):
			out.append(str(id_v))
	return out


static func choose(id: String, on: bool, path: String = CHOICE_PATH) -> void:
	var ids: Array[String] = read_choice(path)
	ids.erase(id)
	if on:
		ids.append(id)
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify({"on": ids}))


## True when the player's choice differs from what runs now.
static func needs_restart(path: String = CHOICE_PATH) -> bool:
	var chosen: Array[String] = []
	for mod: Dictionary in list_mods():
		if read_choice(path).has(str(mod["id"])):
			chosen.append(str(mod["id"]))
	var running: Array[String] = active_ids.duplicate()
	chosen.sort()
	running.sort()
	return chosen != running


## Makes the mods folder and puts a copy of the example in it, so there is something to look at and change.
static func prepare_player_folder() -> void:
	DirAccess.make_dir_recursive_absolute(PLAYER_DIR)
	var to: String = PLAYER_DIR.path_join("example_mod")
	if DirAccess.dir_exists_absolute(to):
		return
	DirAccess.make_dir_recursive_absolute(to)
	var from: String = SHIPPED_DIR.path_join("example_mod")
	for file_name: String in DirAccess.get_files_at(from):
		if file_name.ends_with(".json"):
			var copy: FileAccess = FileAccess.open(to.path_join(file_name), FileAccess.WRITE)
			if copy != null:
				copy.store_string(FileAccess.get_file_as_string(from.path_join(file_name)))


## Every mod found: {id, name, version, author, description, dir, enabled}. With two mods of one id, the player's own folder wins.
static func list_mods() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var seen: Dictionary = {}
	for root: String in ROOTS:
		if not DirAccess.dir_exists_absolute(root):
			continue
		for dir_name: String in DirAccess.get_directories_at(root):
			var dir: String = root.path_join(dir_name)
			var parsed: Variant = _read_json(dir.path_join("mod.json"))
			if not (parsed is Dictionary) or str((parsed as Dictionary).get("id", "")).is_empty():
				_note("%s: no mod.json with an id, so this folder is not used" % dir_name)
				continue
			var info: Dictionary = parsed as Dictionary
			var id: String = str(info["id"])
			if seen.has(id):
				continue
			seen[id] = true
			out.append({
				"id": id, "name": _short(info.get("name", id), 60), "version": _short(info.get("version", "1.0"), 20),
				"author": _short(info.get("author", ""), 60), "description": _short(info.get("description", ""), 400), "dir": dir,
				"enabled": active_ids.has(id),
			})
	return out


## Building definitions from all enabled mods, checked. `taken` holds ids that already exist.
static func buildings(taken: Dictionary = {}) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var ids: Dictionary = taken.duplicate()
	for pair: Array in _entries("buildings.json"):
		var def: Dictionary = pair[1] as Dictionary
		var problem: String = check_building(def, ids)
		if not problem.is_empty():
			_note("%s: building %s skipped: %s" % [pair[0], str(def.get("id", "?")), problem])
			continue
		ids[str(def["id"])] = true
		def["mod"] = str(pair[0])
		out.append(def)
	return out


static func check_building(def: Dictionary, taken: Dictionary) -> String:
	for f: String in REQUIRED_BUILDING_FIELDS:
		if not def.has(f):
			return "missing field '%s'" % f
	if taken.has(str(def["id"])):
		return "id already used"
	if not ZONES.has(str(def["zone"]).to_lower()):
		return "zone must be residential, commercial or industrial"
	var sz: Variant = def["size"]
	if not (sz is Array) or (sz as Array).size() != 2 or not _in_range((sz as Array)[0], 1.0, 6.0) or not _in_range((sz as Array)[1], 1.0, 6.0):
		return "size must be [width, height] between 1 and 6"
	for key: String in BUILDING_LIMITS:
		if def.has(key) and not _in_range(def[key], 0.0, float(BUILDING_LIMITS[key])):
			return "'%s' must be a number from 0 to %d" % [key, int(BUILDING_LIMITS[key])]
	for key: String in ["density", "tier", "stage"]:
		if def.has(key) and not _in_range(def[key], 1.0, 8.0 if key == "stage" else 3.0):
			return "%s must be %s" % [key, "from 1 to 8" if key == "stage" else "1, 2 or 3"]
	var model: Variant = def.get("model_path", "")
	if not (model is String) or not (model as String).is_empty():
		return "model_path is not supported: a mod can't bring its own 3D models yet, so leave it empty"
	return ""


static func policies(taken: Dictionary = {}) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var ids: Dictionary = taken.duplicate()
	for pair: Array in _entries("policies.json"):
		var def: Dictionary = pair[1] as Dictionary
		var problem: String = _check_policy(def, ids)
		if not problem.is_empty():
			_note("%s: policy %s skipped: %s" % [pair[0], str(def.get("id", "?")), problem])
			continue
		ids[str(def["id"])] = true
		out.append(def)
	return out


static func _check_policy(def: Dictionary, taken: Dictionary) -> String:
	if not def.has("id") or not def.has("name") or not (def.get("effects") is Dictionary):
		return "it needs id, name and effects"
	if taken.has(str(def["id"])):
		return "id already used"
	for key: String in ["cost_per_1000", "population"]:
		if not _in_range(def.get(key, 0), -1000.0 if key == "cost_per_1000" else 0.0, 1000.0 if key == "cost_per_1000" else 1_000_000.0):
			return "'%s' is out of range" % key
	for key_v: Variant in (def["effects"] as Dictionary).keys():
		# Health, education and rating count in points, everything else as a share.
		var most: float = 20.0 if str(key_v) in ["health", "education", "rating"] else 1.0
		if not _in_range((def["effects"] as Dictionary)[key_v], -most, most):
			return "effect '%s' must be a number from -%d to %d" % [str(key_v), int(most), int(most)]
	return ""


static func scenarios() -> Array[Dictionary]:
	return _collect("scenarios.json", ["id", "name", "goals"], _check_scenario)


static func _check_scenario(def: Dictionary) -> String:
	if not (def["goals"] is Array) or (def["goals"] as Array).is_empty():
		return "goals must be a list"
	for g_v: Variant in (def["goals"] as Array):
		if not (g_v is Dictionary) or not (g_v as Dictionary).has_all(["stat", "op", "value", "label"]):
			return "every goal needs stat, op, value and label"
		if not OPS.has(str((g_v as Dictionary)["op"])) or not _in_range((g_v as Dictionary)["value"], -1e12, 1e12):
			return "a goal has a wrong op or value"
	var size: Variant = def.get("map_size", 192)
	if not _in_range(size, 64.0, 256.0) or int(size) % 32 != 0:
		return "map_size must be 64 to 256 in steps of 32"
	for key: String in ["seed", "start_funds", "time_limit_months", "disasters"]:
		if not _in_range(def.get(key, 0), 0.0, 3.0 if key == "disasters" else 1e9):
			return "'%s' is out of range" % key
	return ""


static func achievements() -> Array[Dictionary]:
	return _collect("achievements.json", ["id", "name", "text", "stat", "op", "value"], func(def: Dictionary) -> String:
		return "" if OPS.has(str(def["op"])) and _in_range(def["value"], -1e12, 1e12) else "wrong op or value")


## Starting maps the New City screen can offer: {id, name, seed, size, text}.
static func maps() -> Array[Dictionary]:
	return _collect("maps.json", ["id", "name", "seed"], func(def: Dictionary) -> String:
		return "" if _in_range(def["seed"], 0.0, 1e9) and _in_range(def.get("size", 192), 64.0, 256.0) and int(def.get("size", 192)) % 32 == 0 else "wrong seed or size")


## City themes a mod adds: {id, name, palettes}. They reuse the built-in shapes with the mod's colours.
static func themes() -> Dictionary:
	var out: Dictionary = {}
	for d: Dictionary in _collect("themes.json", ["id", "name", "palettes"], func(def: Dictionary) -> String:
			return "" if def["palettes"] is Dictionary else "palettes must be groups of colours"):
		d["palettes"] = _colours(d["palettes"])
		out[str(d["id"])] = d
	return out


## Extra colours for the building looks: {"brick": ["#aabbcc"]} adds to the base palette group of that name.
static func palettes() -> Dictionary:
	var out: Dictionary = {}
	for mod: Dictionary in _enabled():
		var parsed: Variant = _read_json(str(mod["dir"]).path_join("styles.json"))
		if parsed is Dictionary:
			var groups: Dictionary = _colours((parsed as Dictionary).get("palettes"))
			for group: Variant in groups.keys():
				out[group] = (out.get(group, []) as Array) + (groups[group] as Array)
	return out


## The game's own data with the changes of all enabled mods. `file` is a name from CHANGEABLE. Only what already exists can change,
## and only to a value of the same kind.
static func changed(file: String, base: Variant) -> Variant:
	if active_ids.is_empty():
		return base
	_read_changes()
	for pair: Array in (_changes.get(file, []) as Array):
		var who: String = "%s: changes.json: %s" % [str(pair[0]), file]
		if base is Array:
			var by_id: Dictionary = {}
			for item_v: Variant in (base as Array):
				by_id[str((item_v as Dictionary).get("id", ""))] = item_v
			_merge(by_id, pair[1] as Dictionary, who)
		elif base is Dictionary:
			var parts: Array = CHANGEABLE[file] as Array
			for key_v: Variant in (pair[1] as Dictionary).keys():
				if parts.is_empty() or parts.has(str(key_v)):
					_merge(base as Dictionary, {key_v: (pair[1] as Dictionary)[key_v]}, who)
				else:
					_note("%s: '%s' can't be changed by a mod" % [who, str(key_v)])
	return base


static func _merge(into: Dictionary, from: Dictionary, who: String) -> void:
	for key_v: Variant in from.keys():
		var key: String = str(key_v)
		var path: String = who + " > " + key
		if not into.has(key):
			_note("%s does not exist in the game" % path)
			continue
		var old: Variant = into[key]
		var new: Variant = from[key_v]
		if old is Dictionary and new is Dictionary:
			_merge(old as Dictionary, new as Dictionary, path)
		elif NEVER_CHANGED.has(key):
			_note("%s can't be changed by a mod" % path)
		elif old is String and new is String and TEXT_KEYS.has(key):
			into[key] = _short(new, 400)
		elif old is bool and new is bool:
			into[key] = new
		elif _is_number(old) and _is_number(new):
			if _is_safe_change(key, float(old), float(new)):
				into[key] = new
			else:
				_note("%s: %s is too far from the game's own %s" % [path, str(new), str(old)])
		else:
			_note("%s can't be changed to that" % path)


static func _is_safe_change(key: String, old: float, new: float) -> bool:
	if not is_finite(new):
		return false
	if new == 0.0 and MAY_BE_ZERO.has(key):
		return true
	if old == 0.0:
		return absf(new) <= 1000.0
	# A whole number may be a count the game divides by, so it never drops below 1.
	if absf(old) >= 1.0 and old == roundf(old) and absf(new) < 1.0:
		return false
	var times: float = new / old
	return times >= 0.1 and times <= (3.0 if key.contains("radius") else 10.0)


static func _read_changes() -> void:
	if _changes_read:
		return
	_changes_read = true
	for mod: Dictionary in _enabled():
		var parsed: Variant = _read_json(str(mod["dir"]).path_join("changes.json"))
		if not (parsed is Dictionary):
			continue
		for file_v: Variant in (parsed as Dictionary).keys():
			var part: Variant = (parsed as Dictionary)[file_v]
			if not CHANGEABLE.has(str(file_v)) or not (part is Dictionary):
				_note("%s: changes.json: '%s' can't be changed by a mod" % [mod["id"], str(file_v)])
				continue
			if not _changes.has(str(file_v)):
				_changes[str(file_v)] = []
			(_changes[str(file_v)] as Array).append([str(mod["id"]), part])


static func _enabled() -> Array[Dictionary]:
	if active_ids.is_empty():
		return []
	return list_mods().filter(func(m: Dictionary) -> bool: return bool(m["enabled"]))


## [mod id, entry] for every entry in this file of every enabled mod.
static func _entries(file_name: String) -> Array[Array]:
	var out: Array[Array] = []
	for mod: Dictionary in _enabled():
		var parsed: Variant = _read_json(str(mod["dir"]).path_join(file_name))
		if parsed == null:
			continue
		if not (parsed is Array):
			_note("%s: %s must be a list" % [mod["id"], file_name])
			continue
		for item_v: Variant in (parsed as Array).slice(0, MAX_ENTRIES):
			if item_v is Dictionary:
				out.append([str(mod["id"]), item_v])
	return out


static func _collect(file_name: String, required: Array[String], check: Callable) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for pair: Array in _entries(file_name):
		var def: Dictionary = pair[1] as Dictionary
		var problem: String = str(check.call(def)) if def.has_all(required) else "it needs %s" % ", ".join(required)
		if problem.is_empty():
			out.append(def)
		else:
			_note("%s: entry in %s skipped: %s" % [pair[0], file_name, problem])
	return out


## Null when there is no such file, or when it can't be read.
static func _read_json(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		return null
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return null
	if file.get_length() > MAX_FILE_BYTES:
		_note("%s is too big" % path)
		return null
	var json: JSON = JSON.new()
	if json.parse(file.get_as_text()) != OK:
		_note("%s is not valid JSON: line %d: %s" % [path, json.get_error_line() + 1, json.get_error_message()])
		return null
	return json.data


## Only the groups and colours that are real colours.
static func _colours(groups: Variant) -> Dictionary:
	var out: Dictionary = {}
	if not (groups is Dictionary):
		return out
	for group: Variant in (groups as Dictionary).keys():
		var list: Array = []
		if (groups as Dictionary)[group] is Array:
			for col_v: Variant in ((groups as Dictionary)[group] as Array):
				if col_v is String and (col_v as String).is_valid_html_color():
					list.append(col_v)
		if not list.is_empty():
			out[str(group)] = list
	return out


static func _is_number(v: Variant) -> bool:
	return typeof(v) == TYPE_FLOAT or typeof(v) == TYPE_INT


static func _in_range(v: Variant, low: float, high: float) -> bool:
	return _is_number(v) and is_finite(float(v)) and float(v) >= low and float(v) <= high


static func _short(v: Variant, most: int) -> String:
	return str(v).strip_edges().left(most)


## The same file is read for every new city, so each message is kept once.
static func _note(text: String) -> void:
	if not errors.has(text) and errors.size() < 200:
		errors.append(text)
