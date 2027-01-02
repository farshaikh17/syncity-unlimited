class_name ModelCatalogue
extends RefCounted
## Finds the building models by looking through the model folders: a model is its GLB files plus a small description file
## "<id>.model.json" next to them. Nothing else lists the models. Broken entries are left out and the reason is kept.
## How to write a description: docs/MODEL-CATALOGUE.md.

const ROOT: String = "res://assets/models/owner"
const SUFFIX: String = ".model.json"
const TYPES: Dictionary = {"homes": 1, "shops": 2, "industry": 3}
const KEYS: Array[String] = ["type", "density", "wealth", "weight", "corner", "height", "size", "kinds", "order"]
## Entries without an "order" come after those with one, by id.
const NO_ORDER: int = 1000000000


## Looks through every folder under root. "exists" says whether a model file is there (the game asks Godot; tests pass their own).
## Returns {"rows": Array (in picking order), "folders": {id: folder path}, "problems": Array[String]}.
static func scan(root: String = ROOT, exists: Callable = Callable()) -> Dictionary:
	var files: Array[String] = []
	_find(root, files)
	files.sort()
	var rows: Array = []
	var folders: Dictionary = {}
	var problems: Array[String] = []
	for path: String in files:
		var id: String = path.get_file().trim_suffix(SUFFIX)
		if folders.has(id):
			problems.append("%s: the id \"%s\" is already used in %s" % [path, id, folders[id]])
			continue
		var read: Dictionary = read_description(path)
		var problem: String = str(read.get("problem", ""))
		if problem.is_empty():
			problem = missing_files(path.get_base_dir(), id, exists)
		if not problem.is_empty():
			problems.append("%s: %s" % [path, problem])
			continue
		folders[id] = path.get_base_dir()
		var n: int = 0
		for row_v: Variant in read["rows"] as Array:
			var row: Dictionary = row_v as Dictionary
			row["id"] = id
			row["sort"] = [int(row.get("order", NO_ORDER)), id, n]
			rows.append(row)
			n += 1
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return (a["sort"] as Array) < (b["sort"] as Array))
	return {"rows": rows, "folders": folders, "problems": problems}


static func _find(dir: String, out: Array[String]) -> void:
	var access: DirAccess = DirAccess.open(dir)
	if access == null:
		return
	for f: String in access.get_files():
		if f.ends_with(SUFFIX):
			out.append(dir.path_join(f))
	for d: String in access.get_directories():
		_find(dir.path_join(d), out)


## "" when the near and far model files are there (the middle one is optional).
static func missing_files(folder: String, id: String, exists: Callable = Callable()) -> String:
	for level: String in ["near", "far"]:
		var file: String = folder.path_join("%s_%s.glb" % [id, level])
		var there: bool = bool(exists.call(file)) if exists.is_valid() else ResourceLoader.exists(file)
		if not there:
			return "%s is missing (or Godot has not imported it yet: open the project once)" % file.get_file()
	return ""


## {"rows": Array of rows as the picker reads them} or {"problem": why the file was refused}.
static func read_description(path: String) -> Dictionary:
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {"problem": "cannot be opened"}
	var json: JSON = JSON.new()
	if json.parse(file.get_as_text()) != OK:
		return {"problem": "is not valid JSON (line %d: %s)" % [json.get_error_line() + 1, json.get_error_message()]}
	if not (json.data is Dictionary):
		return {"problem": "must be a JSON object, { ... }"}
	var data: Dictionary = json.data as Dictionary
	var list: Array = [data]
	if data.has("rows"):
		if data.size() > 1 or not (data["rows"] is Array) or (data["rows"] as Array).is_empty():
			return {"problem": "\"rows\" must be a non-empty list, with nothing beside it"}
		list = data["rows"] as Array
	var rows: Array = []
	for entry: Variant in list:
		if not (entry is Dictionary):
			return {"problem": "every row must be a JSON object"}
		var row: Dictionary = _row(entry as Dictionary)
		if row.has("problem"):
			return row
		rows.append(row)
	return {"rows": rows}


static func _row(d: Dictionary) -> Dictionary:
	for k: Variant in d.keys():
		if not KEYS.has(str(k)):
			return {"problem": "unknown word \"%s\" (known: %s)" % [k, ", ".join(KEYS)]}
	if not d.has("type") or not d.has("density"):
		return {"problem": "\"type\" and \"density\" are required"}
	var zones: Array = []
	var types: Array = d["type"] as Array if d["type"] is Array else [d["type"]]
	for t: Variant in types:
		if not (t is String) or not TYPES.has(t):
			return {"problem": "\"type\" must be homes, shops or industry"}
		zones.append(TYPES[t])
	if zones.is_empty():
		return {"problem": "\"type\" must be homes, shops or industry"}
	var out: Dictionary = {"zone": zones}
	for pair: Array in [["density", "density"], ["wealth", "tier"]]:
		var r: Array = _range(d.get(pair[0], [1, 3]), 1.0, 3.0, true)
		if r.is_empty():
			return {"problem": "\"%s\" must be 1, 2 or 3, or a range such as [1, 2]" % pair[0]}
		out[pair[1]] = r
	var weight: Variant = d.get("weight", 3)
	if not (weight is float or weight is int) or float(weight) <= 0.0 or float(weight) > 100.0:
		return {"problem": "\"weight\" must be a number above 0, at most 100"}
	out["weight"] = float(weight)
	if not (d.get("corner", false) is bool):
		return {"problem": "\"corner\" must be true or false"}
	out["corner"] = bool(d.get("corner", false))
	for pair2: Array in [["height", 0.0, 1000.0, false], ["size", 1.0, 6.0, true]]:
		if d.has(pair2[0]):
			var r2: Array = _range(d[pair2[0]], pair2[1], pair2[2], pair2[3])
			if r2.is_empty():
				return {"problem": "\"%s\" must be a number or [lowest, highest] from %d to %d" % [pair2[0], int(pair2[1]), int(pair2[2])]}
			out[pair2[0]] = r2
	if d.has("kinds"):
		if not (d["kinds"] is Array) or not (d["kinds"] as Array).all(func(k: Variant) -> bool: return k is String):
			return {"problem": "\"kinds\" must be a list of words"}
		out["kinds"] = d["kinds"]
	if d.has("order"):
		if not (d["order"] is float or d["order"] is int):
			return {"problem": "\"order\" must be a number"}
		out["order"] = int(d["order"])
	return out


## [lowest, highest] from a number or a pair, or [] when it is not inside the limits.
static func _range(v: Variant, low: float, high: float, whole: bool) -> Array:
	var pair: Array = v as Array if v is Array else [v, v]
	if pair.size() != 2:
		return []
	for x: Variant in pair:
		if not (x is float or x is int) or float(x) < low or float(x) > high or (whole and float(x) != floorf(float(x))):
			return []
	if float(pair[0]) > float(pair[1]):
		return []
	return [float(pair[0]), float(pair[1])]


## The ids a city uses when the folders hold more than "limit": a fair share of every kind of plot, chosen by the city's seed.
## Loading and drawing thousands of models at once is not possible, so one city shows at most "limit" of them.
static func active_ids(rows: Array, limit: int, city_seed: int, required_ids: Array = []) -> Dictionary:
	var buckets: Dictionary = {}
	var all: Dictionary = {}
	for row_v: Variant in rows:
		var row: Dictionary = row_v as Dictionary
		all[row["id"]] = true
		for z: Variant in row["zone"] as Array:
			for d: int in range(int(row["density"][0]), int(row["density"][1]) + 1):
				for t: int in range(int(row["tier"][0]), int(row["tier"][1]) + 1):
					var key: int = int(z) * 1000 + d * 100 + t * 10 + int(row["corner"])
					if not buckets.has(key):
						buckets[key] = {}
					buckets[key][row["id"]] = true
	if limit <= 0 or all.size() <= limit:
		return all
	var queues: Array = []
	var keys: Array = buckets.keys()
	keys.sort()
	for key_v: Variant in keys:
		var ids: Array = (buckets[key_v] as Dictionary).keys()
		# md5, because Godot's quick string hash keeps the same order when only the seed changes.
		var mixed: Dictionary = {}
		for id: String in ids:
			mixed[id] = ("%d|%s" % [city_seed, id]).md5_text()
		ids.sort_custom(func(a: String, b: String) -> bool: return str(mixed[a]) < str(mixed[b]))
		queues.append(ids)
	var chosen: Dictionary = {}
	# Retain explicitly configured baseline models, if their descriptions and files passed scanning.
	# These count toward the same cap; the remaining places still vary by city seed.
	for id: String in required_ids:
		if all.has(id) and chosen.size() < limit:
			chosen[id] = true
	var round_no: int = 0
	var more: bool = true
	while more and chosen.size() < limit:
		more = false
		for ids_v: Variant in queues:
			var ids2: Array = ids_v as Array
			if round_no < ids2.size():
				more = true
				chosen[ids2[round_no]] = true
				if chosen.size() >= limit:
					break
		round_no += 1
	return chosen
