class_name GameSettings
extends RefCounted
## Persistent game graphics/gameplay settings (Low/Medium/High/Ultra) and key bindings reference.

enum QualityPreset { LOW = 0, MEDIUM = 1, HIGH = 2, ULTRA = 3 }

const DEFAULT_PATH: String = "user://settings.json"

var quality_preset: QualityPreset = QualityPreset.MEDIUM
var day_night_enabled: bool = true
var time_of_day_mode: String = "cycle"
var ssao_enabled: bool = true
var shadows_enabled: bool = true
var reflections_enabled: bool = true
var shadow_distance_scale: float = 1.0
var tree_lod_scale: float = 1.0
var building_lod_full: float = 340.0
var building_lod_cull: float = 1600.0
var msaa_mode: int = 2 # 0=disabled, 1=2x, 2=4x


func apply_preset(preset: QualityPreset) -> void:
	quality_preset = preset
	match preset:
		QualityPreset.LOW:
			ssao_enabled = false
			shadows_enabled = false
			reflections_enabled = false
			shadow_distance_scale = 0.0
			tree_lod_scale = 0.55
			building_lod_full = 180.0
			building_lod_cull = 900.0
			msaa_mode = 0
		QualityPreset.MEDIUM:
			ssao_enabled = true
			shadows_enabled = true
			reflections_enabled = true
			shadow_distance_scale = 0.78
			tree_lod_scale = 0.85
			building_lod_full = 280.0
			building_lod_cull = 1300.0
			msaa_mode = 1
		QualityPreset.HIGH:
			ssao_enabled = true
			shadows_enabled = true
			reflections_enabled = true
			shadow_distance_scale = 1.0
			tree_lod_scale = 1.0
			building_lod_full = 340.0
			building_lod_cull = 1600.0
			msaa_mode = 2
		QualityPreset.ULTRA:
			ssao_enabled = true
			shadows_enabled = true
			reflections_enabled = true
			shadow_distance_scale = 1.4
			tree_lod_scale = 1.35
			building_lod_full = 520.0
			building_lod_cull = 2200.0
			msaa_mode = 2


func save_to_file(path: String = DEFAULT_PATH) -> bool:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify({
		"quality_preset": int(quality_preset),
		"day_night_enabled": day_night_enabled,
		"time_of_day_mode": time_of_day_mode,
		"ssao_enabled": ssao_enabled,
		"shadows_enabled": shadows_enabled,
		"reflections_enabled": reflections_enabled,
		"shadow_distance_scale": shadow_distance_scale,
		"tree_lod_scale": tree_lod_scale,
		"building_lod_full": building_lod_full,
		"building_lod_cull": building_lod_cull,
		"msaa_mode": msaa_mode,
	}))
	return true


func load_from_file(path: String = DEFAULT_PATH) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return false
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		return false
	var d: Dictionary = parsed as Dictionary
	var p: int = clampi(int(d.get("quality_preset", 1)), 0, 3)
	apply_preset(p as QualityPreset)
	day_night_enabled = bool(d.get("day_night_enabled", true))
	time_of_day_mode = str(d.get("time_of_day_mode", "cycle"))
	ssao_enabled = bool(d.get("ssao_enabled", ssao_enabled))
	shadows_enabled = bool(d.get("shadows_enabled", shadows_enabled))
	reflections_enabled = bool(d.get("reflections_enabled", reflections_enabled))
	shadow_distance_scale = float(d.get("shadow_distance_scale", shadow_distance_scale))
	tree_lod_scale = float(d.get("tree_lod_scale", tree_lod_scale))
	building_lod_full = float(d.get("building_lod_full", building_lod_full))
	building_lod_cull = float(d.get("building_lod_cull", building_lod_cull))
	msaa_mode = clampi(int(d.get("msaa_mode", msaa_mode)), 0, 2)
	return true


static func key_bindings() -> Array[Dictionary]:
	return [
		{"keys": "WASD / Arrows", "action": "Pan camera"},
		{"keys": "Right Mouse Drag", "action": "Orbit camera"},
		{"keys": "Q / E", "action": "Rotate 45 degrees"},
		{"keys": "Mouse Wheel", "action": "Zoom in / out"},
		{"keys": "1 / 2 / 3 / 4", "action": "Inspect / Road / Zone / Bulldoze"},
		{"keys": "Esc", "action": "Cancel drag or return to Inspect"},
		{"keys": "F10", "action": "Toggle Main Menu & Settings"},
	]
