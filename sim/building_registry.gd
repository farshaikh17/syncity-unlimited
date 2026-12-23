class_name BuildingRegistry
extends RefCounted
## Loads data-driven building definitions and matches definitions to lots by zone, density, tier, and size.

const DEFAULT_PATH: String = "res://data/buildings.json"

var definitions: Dictionary = {} # String id -> Dictionary
var ordered_defs: Array[Dictionary] = []


func _init(path: String = DEFAULT_PATH) -> void:
	load_from_file(path)


func load_from_file(path: String = DEFAULT_PATH) -> void:
	definitions.clear()
	ordered_defs.clear()
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("Failed to open buildings data: %s" % path)
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_ARRAY:
		push_error("Invalid buildings JSON array in: %s" % path)
		return
	if path == DEFAULT_PATH:
		ModLoader.changed("buildings", parsed)
	for item_v: Variant in (parsed as Array):
		if typeof(item_v) != TYPE_DICTIONARY:
			continue
		var def: Dictionary = (item_v as Dictionary).duplicate(true)
		def["zone_cat"] = _parse_zone_cat(str(def.get("zone", "")))
		var bid: String = str(def.get("id", ""))
		if not bid.is_empty():
			definitions[bid] = def
			ordered_defs.append(def)
	if path == DEFAULT_PATH:
		for mod_def: Dictionary in ModLoader.buildings(definitions):
			mod_def["zone_cat"] = _parse_zone_cat(str(mod_def.get("zone", "")))
			definitions[str(mod_def["id"])] = mod_def
			ordered_defs.append(mod_def)


func get_def(def_id: String) -> Dictionary:
	return definitions.get(def_id, {}) as Dictionary


func find_best_match(zone_cat: int, density: int, tier: int, max_size: Vector2i, rng: RandomNumberGenerator = null, kind: String = "", max_stage: int = 8) -> Dictionary:
	# Try requested tier down to 1, and requested density down to 1 if no exact footprint fits.
	for t: int in range(tier, 0, -1):
		var found: Dictionary = _pick_fitting(zone_cat, density, t, max_size, rng, kind, max_stage)
		if not found.is_empty():
			return found
	for d: int in range(density - 1, 0, -1):
		for t: int in range(tier, 0, -1):
			var found: Dictionary = _pick_fitting(zone_cat, d, t, max_size, rng, kind, max_stage)
			if not found.is_empty():
				return found
	return {}


func _pick_fitting(zone_cat: int, density: int, tier: int, max_size: Vector2i, rng: RandomNumberGenerator, kind: String, max_stage: int) -> Dictionary:
	var best_area: int = -1
	var candidates: Array[Dictionary] = []
	for def: Dictionary in ordered_defs:
		if int(def["zone_cat"]) != zone_cat or int(def.get("density", 1)) != density or int(def.get("tier", 1)) != tier:
			continue
		if bool(def.get("hotel_only", false)):
			continue # opened by Hotels, where visitors need beds
		if int(def.get("stage", 1)) > max_stage or (not kind.is_empty() and DemandModel.kind_of(def, zone_cat) != kind):
			continue
		var sz_arr: Array = def.get("size", [1, 1]) as Array
		var sx: int = int(sz_arr[0])
		var sy: int = int(sz_arr[1])
		if sx > max_size.x or sy > max_size.y:
			continue
		var area: int = sx * sy
		if area > best_area:
			best_area = area
			candidates = [def]
		elif area == best_area:
			candidates.append(def)
	if candidates.is_empty():
		return {}
	if rng != null and candidates.size() > 1:
		return candidates[rng.randi_range(0, candidates.size() - 1)]
	return candidates[0]


static func _parse_zone_cat(zone_str: String) -> int:
	match zone_str.to_lower():
		"residential":
			return Zones.Category.RESIDENTIAL
		"commercial":
			return Zones.Category.COMMERCIAL
		"industrial":
			return Zones.Category.INDUSTRIAL
		_:
			return Zones.Category.NONE
