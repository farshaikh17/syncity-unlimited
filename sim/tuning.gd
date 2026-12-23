class_name Tuning
extends RefCounted
## Loads simulation tuning values from JSON so constants stay out of sim code.

const DEFAULT_PATH: String = "res://data/tuning.json"


static func load_from_file(path: String = DEFAULT_PATH) -> Dictionary:
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("Failed to open tuning file: %s" % path)
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("Invalid tuning JSON root in: %s" % path)
		return {}
	return ModLoader.changed("tuning", parsed) as Dictionary if path == DEFAULT_PATH else parsed as Dictionary
