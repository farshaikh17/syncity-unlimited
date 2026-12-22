class_name GameSettings
extends RefCounted
## Persistent game graphics/gameplay settings and key bindings reference.

enum QualityPreset { LOW = 0, MEDIUM = 1, HIGH = 2 }

const DEFAULT_PATH: String = "user://settings.json"

var quality_preset: QualityPreset = QualityPreset.MEDIUM
var day_night_enabled: bool = true
var time_of_day_mode: String = "cycle"
var ssao_enabled: bool = true
var shadows_enabled: bool = true


func apply_preset(preset: QualityPreset) -> void:
	quality_preset = preset
	match preset:
		QualityPreset.LOW:
			ssao_enabled = false
			shadows_enabled = false
		QualityPreset.MEDIUM:
			ssao_enabled = true
			shadows_enabled = true
		QualityPreset.HIGH:
			ssao_enabled = true
			shadows_enabled = true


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
	quality_preset = clampi(int(d.get("quality_preset", 1)), 0, 2) as QualityPreset
	day_night_enabled = bool(d.get("day_night_enabled", true))
	time_of_day_mode = str(d.get("time_of_day_mode", "cycle"))
	ssao_enabled = bool(d.get("ssao_enabled", true))
	shadows_enabled = bool(d.get("shadows_enabled", true))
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
