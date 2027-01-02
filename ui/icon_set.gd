class_name IconSet
extends RefCounted
## Manager and resolution helper for the unified 100-icon set in assets/icons/icon_set/.
## Provides high-DPI resolution tier selection (24px, 48px, 96px, SVG) and alias mapping.

const MANIFEST_PATH: String = "res://assets/icons/icon_set/ICON_SET_MANIFEST.json"
const PNG_24_DIR: String = "res://assets/icons/icon_set/png_24/"
const PNG_48_DIR: String = "res://assets/icons/icon_set/png_48/"
const PNG_96_DIR: String = "res://assets/icons/icon_set/png_96/"
const SVG_DIR: String = "res://assets/icons/icon_set/svg/"

const ALIASES: Dictionary = {
	"sun": "theme_day",
	"moon": "theme_night",
	"bulb": "guide",
	"adviser": "people",
	"advisers": "people",
	"money": "treasury",
	"budget": "treasury",
	"tax": "treasury",
	"time": "calendar",
	"date": "calendar",
	"speed0": "pause",
	"speed1": "play1",
	"speed2": "play2",
	"speed3": "play3",
	"traffic": "view_traffic",
	"bus": "transit_bus",
	"tram": "transit_tram",
	"metro": "transit_metro",
	"train": "transit_train",
	"ferry": "transit_ferry",
	"airport": "transit_airport",
	"food": "res_food",
	"coal": "res_coal",
	"ore": "res_ore",
	"oil": "res_oil",
	"steel": "res_steel",
	"plastics": "res_plastics",
	"goods": "res_goods",
	"warning": "notice_warning",
	"info": "notice_info",
	"news": "notice_news",
	"goal": "notice_goal",
	"debt": "notice_debt",
	"utilities": "power",
	"transport": "transit",
	"next": "plan_check",
}

static var _manifest_cache: Dictionary = {}
static var _icon_ids: Array[String] = []
static var _texture_cache: Dictionary = {}


## Resolves an icon name or alias to its canonical manifest ID.
static func canonical_id(p_id: String) -> String:
	var clean: String = p_id.strip_edges().to_lower()
	if ALIASES.has(clean):
		return str(ALIASES[clean])
	return clean


## Returns true if the icon ID or alias is part of the 100-icon set.
static func has_icon(p_id: String) -> bool:
	var c_id: String = canonical_id(p_id)
	_ensure_manifest_loaded()
	return _manifest_cache.has(c_id)


## Returns the resource path to the best-matching PNG texture for the requested size.
static func get_icon_path(p_id: String, target_size: float = 24.0) -> String:
	var c_id: String = canonical_id(p_id)
	if c_id.is_empty():
		return ""
	var tier: String = "48"
	if target_size <= 28.0:
		tier = "24"
	elif target_size > 56.0:
		tier = "96"
	return "res://assets/icons/icon_set/png_%s/%s_%s.png" % [tier, c_id, tier]


## Returns the resource path to the SVG vector file.
static func get_svg_path(p_id: String) -> String:
	var c_id: String = canonical_id(p_id)
	if c_id.is_empty():
		return ""
	return "res://assets/icons/icon_set/svg/%s.svg" % c_id


## Returns the loaded Texture2D, or null if not found.
static func get_texture(p_id: String, target_size: float = 24.0) -> Texture2D:
	var path: String = get_icon_path(p_id, target_size)
	if path.is_empty():
		return null
	if _texture_cache.has(path):
		return _texture_cache[path] as Texture2D
	if ResourceLoader.exists(path, "Texture2D"):
		var tex: Texture2D = load(path) as Texture2D
		if tex != null:
			_texture_cache[path] = tex
			return tex
	return null


## Returns the full manifest dictionary (mapping ID -> metadata).
static func get_manifest() -> Dictionary:
	_ensure_manifest_loaded()
	return _manifest_cache


## Returns a list of all 100 canonical icon IDs.
static func get_all_ids() -> Array[String]:
	_ensure_manifest_loaded()
	return _icon_ids


static func _ensure_manifest_loaded() -> void:
	if not _manifest_cache.is_empty():
		return
	if not FileAccess.file_exists(MANIFEST_PATH):
		return
	var file: FileAccess = FileAccess.open(MANIFEST_PATH, FileAccess.READ)
	if file == null:
		return
	var text: String = file.get_as_text()
	file.close()
	var json: JSON = JSON.new()
	if json.parse(text) != OK:
		return
	var data: Variant = json.data
	if not (data is Dictionary):
		return
	var dict: Dictionary = data as Dictionary
	var icons_val: Variant = dict.get("icons", [])
	if icons_val is Array:
		for item: Variant in icons_val as Array:
			if item is Dictionary:
				var icon_dict: Dictionary = item as Dictionary
				var id: String = str(icon_dict.get("id", ""))
				if not id.is_empty():
					_manifest_cache[id] = icon_dict
					_icon_ids.append(id)
