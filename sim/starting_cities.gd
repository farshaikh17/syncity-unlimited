class_name StartingCities
extends RefCounted
## Twelve starting cities to choose from (data/starting_cities.json). The New City screen does not offer them yet, and
## their "special_rule" has no effect in the game yet, so do not show the rule to players before it does.

const PATH: String = "res://data/starting_cities.json"


static func all() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var file: FileAccess = FileAccess.open(PATH, FileAccess.READ)
	if file != null:
		var parsed: Variant = JSON.parse_string(file.get_as_text())
		if parsed is Array:
			for c_v: Variant in (parsed as Array):
				out.append(c_v as Dictionary)
	return out


static func find(id: String) -> Dictionary:
	for c: Dictionary in all():
		if str(c["id"]) == id:
			return c
	return {}
