class_name ScreenTexts
extends RefCounted
## Shared, read-only player explanations. Screens can opt in without depending on each other.
const PATH: String = "res://data/SCREEN_TEXTS.json"
static var _catalog: Dictionary = {}
static var _loaded: bool = false


static func _load_catalog() -> void:
	if _loaded:
		return
	_loaded = true
	if not FileAccess.file_exists(PATH):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if parsed is Dictionary:
		_catalog = parsed as Dictionary


## Categories are the top-level keys in SCREEN_TEXTS.json. Buttons also need a group.
## Unknown IDs return an empty dictionary so callers can keep their own existing text.
static func entry(category: String, id: String, group: String = "") -> Dictionary:
	_load_catalog()
	var entries: Variant = _catalog.get(category, {})
	if not entries is Dictionary:
		return {}
	if category == "buttons":
		entries = (entries as Dictionary).get(group, {})
	if not entries is Dictionary:
		return {}
	var value: Variant = (entries as Dictionary).get(id, {})
	return (value as Dictionary).duplicate(true) if value is Dictionary else {}


static func tooltip(category: String, id: String, group: String = "", fallback: String = "") -> String:
	return str(entry(category, id, group).get("tooltip", fallback))


## Any building screen can use its actual definition ID without knowing which catalog owns it.
static func building(id: String) -> Dictionary:
	for category: String in ["utilities", "services_and_landmarks", "zoned_buildings"]:
		var found: Dictionary = entry(category, id)
		if not found.is_empty():
			return found
	return {}
