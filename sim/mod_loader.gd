class_name ModLoader
extends RefCounted
## P6-6 Mod support. A mod is a folder holding mod.json and any of buildings.json, policies.json, scenarios.json, achievements.json,
## maps.json and styles.json. Mods are read from res://mods (shipped) and from the mods folder next to the player's saves
## (user://mods). docs/MODDING.md explains every field. Bad entries are skipped and listed in `errors`, they never crash the game.

const ROOTS: Array[String] = ["res://mods", "user://mods"]
const REQUIRED_BUILDING_FIELDS: Array[String] = ["id", "name", "zone", "size"]
const ZONES: Array[String] = ["residential", "commercial", "industrial"]

static var errors: Array[String] = []
static var _cache: Dictionary = {}
static var disabled_ids: Array[String] = []


static func reload() -> void:
	_cache.clear()
	errors.clear()


## Every valid mod: {id, name, version, author, description, dir, enabled}.
static func list_mods() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for root: String in ROOTS:
		if not DirAccess.dir_exists_absolute(root):
			continue
		for dir_name: String in DirAccess.get_directories_at(root):
			var dir: String = root.path_join(dir_name)
			var info: Dictionary = _read_json(dir.path_join("mod.json"))
			if info.is_empty() or not info.has("id"):
				continue
			out.append({
				"id": str(info["id"]), "name": str(info.get("name", info["id"])), "version": str(info.get("version", "1.0")),
				"author": str(info.get("author", "")), "description": str(info.get("description", "")), "dir": dir,
				"enabled": bool(info.get("enabled", true)) and not disabled_ids.has(str(info["id"])),
			})
	return out


static func _read_json(path: String) -> Variant:
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if parsed == null:
		errors.append("%s is not valid JSON" % path)
		return {}
	return parsed


static func _items(mod: Dictionary, file_name: String) -> Array:
	var parsed: Variant = _read_json(str(mod["dir"]).path_join(file_name))
	return parsed as Array if parsed is Array else []


## Building definitions from all enabled mods, checked. `taken` holds ids that already exist.
static func buildings(taken: Dictionary = {}) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var ids: Dictionary = taken.duplicate()
	for mod: Dictionary in list_mods():
		if not bool(mod["enabled"]):
			continue
		for item_v: Variant in _items(mod, "buildings.json"):
			if typeof(item_v) != TYPE_DICTIONARY:
				continue
			var def: Dictionary = (item_v as Dictionary).duplicate(true)
			var problem: String = check_building(def, ids)
			if not problem.is_empty():
				errors.append("%s: building %s skipped: %s" % [mod["id"], str(def.get("id", "?")), problem])
				continue
			ids[str(def["id"])] = true
			def["mod"] = str(mod["id"])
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
	if not (sz is Array) or (sz as Array).size() != 2 or int((sz as Array)[0]) < 1 or int((sz as Array)[1]) < 1 or int((sz as Array)[0]) > 6 or int((sz as Array)[1]) > 6:
		return "size must be [width, height] between 1 and 6"
	for key: String in ["residents", "jobs", "density", "tier"]:
		if def.has(key) and (typeof(def[key]) != TYPE_FLOAT and typeof(def[key]) != TYPE_INT or float(def[key]) < 0.0):
			return "'%s' must be a number of 0 or more" % key
	if def.has("density") and (int(def["density"]) < 1 or int(def["density"]) > 3):
		return "density must be 1, 2 or 3"
	if def.has("tier") and (int(def["tier"]) < 1 or int(def["tier"]) > 3):
		return "tier must be 1, 2 or 3"
	if def.has("model_path") and not str(def["model_path"]).is_empty() and not ResourceLoader.exists(str(def["model_path"])):
		return "model_path not found"
	return ""


static func policies(taken: Dictionary = {}) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var ids: Dictionary = taken.duplicate()
	for mod: Dictionary in list_mods():
		if not bool(mod["enabled"]):
			continue
		for item_v: Variant in _items(mod, "policies.json"):
			if typeof(item_v) != TYPE_DICTIONARY:
				continue
			var def: Dictionary = item_v as Dictionary
			if not def.has("id") or not def.has("name") or not (def.get("effects", null) is Dictionary) or ids.has(str(def["id"])):
				errors.append("%s: policy %s skipped" % [mod["id"], str(def.get("id", "?"))])
				continue
			ids[str(def["id"])] = true
			out.append(def.duplicate(true))
	return out


static func scenarios() -> Array[Dictionary]:
	return _collect("scenarios.json", ["id", "name", "goals"])


static func achievements() -> Array[Dictionary]:
	return _collect("achievements.json", ["id", "name", "stat", "op", "value"])


## Starting maps the New City screen offers: {id, name, seed, size, text}.
static func maps() -> Array[Dictionary]:
	return _collect("maps.json", ["id", "name", "seed"])


## City themes a mod adds: {id, name, palettes}. They reuse the built-in shapes with the mod's colours.
static func themes() -> Dictionary:
	var out: Dictionary = {}
	for d: Dictionary in _collect("themes.json", ["id", "name", "palettes"]):
		out[str(d["id"])] = d
	return out


static func _collect(file_name: String, required: Array[String]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for mod: Dictionary in list_mods():
		if not bool(mod["enabled"]):
			continue
		for item_v: Variant in _items(mod, file_name):
			if typeof(item_v) != TYPE_DICTIONARY:
				continue
			var ok: bool = true
			for f: String in required:
				ok = ok and (item_v as Dictionary).has(f)
			if ok:
				out.append((item_v as Dictionary).duplicate(true))
			else:
				errors.append("%s: entry in %s skipped, needs %s" % [mod["id"], file_name, ", ".join(required)])
	return out


## Extra colours for the building looks: {"brick": ["#aabbcc"]} adds to the base palette group of that name.
static func palettes() -> Dictionary:
	var out: Dictionary = {}
	for mod: Dictionary in list_mods():
		if not bool(mod["enabled"]):
			continue
		var parsed: Variant = _read_json(str(mod["dir"]).path_join("styles.json"))
		if parsed is Dictionary:
			var pal: Dictionary = (parsed as Dictionary).get("palettes", {}) as Dictionary
			for group: Variant in pal.keys():
				if not out.has(group):
					out[group] = []
				for col_v: Variant in (pal[group] as Array):
					if str(col_v).is_valid_html_color():
						(out[group] as Array).append(str(col_v))
	return out
