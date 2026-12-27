class_name NamePools
extends RefCounted
## Name lists for streets, districts, shops, parks and stations (data/name_pools.json).

const PATH: String = "res://data/name_pools.json"

static var _pools: Dictionary = {}


static func pool(kind: String) -> Array:
	if _pools.is_empty():
		var file: FileAccess = FileAccess.open(PATH, FileAccess.READ)
		if file != null:
			var parsed: Variant = JSON.parse_string(file.get_as_text())
			if parsed is Dictionary:
				_pools = parsed as Dictionary
	return _pools.get(kind, []) as Array


## The same number in the same city always gets the same name. "" when there is no such list.
static func pick(kind: String, number: int, city_seed: int = 0) -> String:
	var names: Array = pool(kind)
	if names.is_empty():
		return ""
	# 37 shares no factor with the list sizes, so neighbouring numbers get different names without repeats.
	return str(names[posmod(city_seed * 101 + number * 37, names.size())])
