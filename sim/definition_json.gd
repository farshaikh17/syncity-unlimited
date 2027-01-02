class_name DefinitionJson
extends RefCounted
## Read optional simulation catalogues without casting malformed JSON or malformed rows.
## A corrupt catalogue is unavailable rather than supplying invented definitions.

static func read(path: String) -> Variant:
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_warning("Cannot open simulation data: " + path)
		return null
	var parser: JSON = JSON.new()
	if parser.parse(file.get_as_text()) != OK:
		push_warning("Invalid simulation JSON: " + path)
		return null
	return parser.data


static func fields(value: Variant, shape: Dictionary) -> bool:
	if not value is Dictionary:
		return false
	for key: String in shape:
		if not value.has(key):
			return false
		var kind: int = int(shape[key])
		var actual: int = typeof(value[key])
		if kind == TYPE_FLOAT:
			if actual != TYPE_FLOAT and actual != TYPE_INT:
				return false
		elif actual != kind:
			return false
	return true


static func numeric_values(value: Dictionary) -> bool:
	for v: Variant in value.values():
		if not (v is int or v is float):
			return false
	return true


static func rows(raw: Variant, shape: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not raw is Array:
		return out
	for value: Variant in raw:
		if fields(value, shape) and not str(value.get("id", "")).is_empty():
			out.append(value as Dictionary)
	return out
