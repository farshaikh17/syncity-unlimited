class_name GameSettings
extends RefCounted
## Persistent game graphics/gameplay settings (Low, Medium, High, Very high) and key bindings reference.

enum QualityPreset { LOW = 0, MEDIUM = 1, HIGH = 2, ULTRA = 3 }

const DEFAULT_PATH: String = "user://settings.json"
## Goes up when the normal camera changes.
const CAMERA_VERSION: int = 2
## Files without this version were written before presets changed anything, so their preset is ignored.
const GRAPHICS_VERSION: int = 2

# Rebindable actions use their original keys as stable logical identifiers.
# Restrict choices to keys not already used by other city controls.
const REBINDABLE: Dictionary = {
	KEY_SPACE: "Pause / continue",
	KEY_COMMA: "Slower speed",
	KEY_PERIOD: "Faster speed",
	KEY_X: "Bulldoze",
	KEY_Q: "Turn camera left",
	KEY_E: "Turn camera right",
	KEY_R: "Turn interchange / change tree brush",
	KEY_V: "Map views",
}
const SPARE_KEYS: Array[Key] = [KEY_I, KEY_K, KEY_L, KEY_M, KEY_U, KEY_F1, KEY_F2, KEY_F4, KEY_F11]
var shortcuts: Dictionary = {}
static var _live_shortcuts: Dictionary = {}


func shortcut_options(action: Key) -> Array[Key]:
	var choices: Array[Key] = [action]
	for key: Key in SPARE_KEYS:
		if not shortcuts.values().has(key) or int(shortcuts.get(str(action), action)) == key:
			choices.append(key)
	return choices


func rebind_shortcut(action: Key, key: Key) -> bool:
	if not REBINDABLE.has(action) or not shortcut_options(action).has(key):
		return false
	if action == key:
		shortcuts.erase(str(action))
	else:
		shortcuts[str(action)] = key
	return true


func apply_shortcuts() -> void:
	_live_shortcuts = shortcuts.duplicate()


static func shortcut_label(action: Key) -> String:
	return OS.get_keycode_string(int(_live_shortcuts.get(str(action), action)) as Key)


## Translate only these actions, leaving unrelated controls untouched.
static func logical_shortcut(event: InputEventKey) -> Key:
	var code: Key = event.keycode
	for action: Key in REBINDABLE:
		if int(_live_shortcuts.get(str(action), action)) == code:
			return KEY_NONE if event.ctrl_pressed or event.alt_pressed or event.meta_pressed or event.shift_pressed else action
	if REBINDABLE.has(code):
		return KEY_NONE
	return code


var quality_preset: QualityPreset = QualityPreset.MEDIUM
var auto_performance: bool = true
var day_night_enabled: bool = true
var time_of_day_mode: String = "cycle"
var edge_pan: bool = true
## Keyboard and edge-scroll movement, relative to the map's own camera tuning.
const CAMERA_PAN_PERCENTS: Array[int] = [50, 75, 100, 125, 150, 200]
var camera_pan_percent: int = 100
## The fixed city view with four directions and six zoom steps; off, the normal choice, gives the free 3D camera.
var city_view: bool = false
var fullscreen: bool = false
## Zero selects the existing maximized window; other choices apply when leaving full screen.
const WINDOW_SIZES: Array[Vector2i] = [Vector2i.ZERO, Vector2i(1280, 720), Vector2i(1366, 768), Vector2i(1920, 1080), Vector2i(2560, 1440)]
var window_size_choice: int = 0

var show_guide: bool = true
## Blue and orange instead of green and red for good and bad.
var colour_blind: bool = false
## Menu colour mode: "auto" (follows day/night), "light", or "dark".
var menu_colours: String = "dark" # the approved wheel look is dark
## Frosted glass blur behind floating panels (off on lowest graphics quality).
var frosted_panels: bool = true
## Turns off interface movement and money counting animations.
var reduce_motion: bool = false
## Chosen physical interface size: Small (75), Medium (100), Big (125); legacy 150 still loads.
var ui_scale_percent: int = 100
## Which edge the complete build rail and drawer use.
var build_dock_right: bool = false
var sound: bool = true
var master_volume: float = 0.8
var music_volume: float = 0.6
var ambience_volume: float = 0.8
var effects_volume: float = 0.8
var music_on: bool = true
## Which kind of music plays: MusicLibrary.ALL or one of its moods.
var music_choice: String = "all"
## Tracks the player switched off.
var music_skipped: Array[String] = []

# Derived from the preset, never saved, so retuning a preset reaches every player.
var ssao_enabled: bool = true
var ssao_half_res: bool = true
var shadows_enabled: bool = true
var shadow_splits: int = 4
var shadow_map_size: int = 4096
var shadow_filter: int = 2
var shadow_distance_scale: float = 1.0
var reflections_enabled: bool = true
var glow_enabled: bool = true
var render_scale: float = 1.0
var msaa_mode: int = 1 # 0 = off, 1 = 2x, 2 = 4x
var tree_lod_scale: float = 1.0
var building_lod_full: float = 340.0
var building_lod_cull: float = 1600.0
## True when the player set single items by hand; quality_preset then only says which level they started from.
var graphics_custom: bool = false
var frame_limit: int = 0
var vsync: bool = true
## Index into GraphicsItems.TEXTURE_BIAS, WEATHER and CROWD_SCALES.
var texture_level: int = 2
var weather_level: int = 2
var crowd_level: int = 2


func _init() -> void:
	apply_preset(quality_preset)


func apply_preset(preset: QualityPreset) -> void:
	quality_preset = preset
	graphics_custom = false
	var level: int = int(preset)
	frame_limit = GraphicsItems.FRAME_LIMITS[GraphicsItems.LEVEL_DEFAULTS["frame_limit"][level]]
	vsync = GraphicsItems.LEVEL_DEFAULTS["vsync"][level] == 1
	texture_level = GraphicsItems.LEVEL_DEFAULTS["textures"][level]
	weather_level = GraphicsItems.LEVEL_DEFAULTS["weather"][level]
	crowd_level = GraphicsItems.LEVEL_DEFAULTS["crowd"][level]
	ssao_enabled = preset >= QualityPreset.HIGH
	ssao_half_res = preset < QualityPreset.ULTRA
	shadows_enabled = preset >= QualityPreset.MEDIUM
	shadow_splits = 4 if preset >= QualityPreset.HIGH else 2
	reflections_enabled = preset >= QualityPreset.MEDIUM
	glow_enabled = preset >= QualityPreset.HIGH
	match preset:
		QualityPreset.LOW:
			_set_scales(0.6, 0, 0.5, 180.0, 1000.0)
			_set_shadows(1024, 0, 0.5)
		QualityPreset.MEDIUM:
			_set_scales(0.67, 0, 0.75, 260.0, 1300.0)
			_set_shadows(2048, 1, 0.6)
		QualityPreset.HIGH:
			_set_scales(1.0, 1, 1.0, 340.0, 1600.0)
			_set_shadows(4096, 2, 1.0)
		QualityPreset.ULTRA:
			_set_scales(1.0, 2, 1.35, 520.0, 2200.0)
			_set_shadows(8192, 3, 1.4)


## The choice (an index into the item's options) that is in force now.
func get_item(id: String) -> int:
	match id:
		"window": return window_size_choice
		"fullscreen": return int(fullscreen)
		"render_scale": return GraphicsItems.nearest(GraphicsItems.RENDER_SCALES, render_scale)
		"frame_limit": return maxi(0, GraphicsItems.FRAME_LIMITS.find(frame_limit))
		"vsync": return int(vsync)
		"shadows":
			if not shadows_enabled:
				return 0
			for i: int in range(1, GraphicsItems.SHADOW_SETS.size()):
				if GraphicsItems.SHADOW_SETS[i]["size"] == shadow_map_size:
					return i
			return 3
		"building_detail": return GraphicsItems.nearest(GraphicsItems.DETAIL_FULL, building_lod_full)
		"view_distance": return GraphicsItems.nearest(GraphicsItems.VIEW_CULL, building_lod_cull)
		"textures": return texture_level
		"trees": return GraphicsItems.nearest(GraphicsItems.TREE_SCALES, tree_lod_scale)
		"lighting":
			if ssao_enabled:
				return 2 if ssao_half_res else 3
			return 1 if glow_enabled else 0
		"reflections": return int(reflections_enabled)
		"weather": return weather_level
		"crowd": return crowd_level
		"smoothing": return msaa_mode
	return 0


## Sets one item. Items that are part of a level turn the level into Custom; screen setup choices do not.
func set_item(id: String, index: int) -> void:
	var def: Dictionary = GraphicsItems.item(id)
	if def.is_empty():
		return
	index = clampi(index, 0, (def["options"] as Array).size() - 1)
	match id:
		"window": window_size_choice = index
		"fullscreen": fullscreen = index == 1
		"render_scale": render_scale = GraphicsItems.RENDER_SCALES[index]
		"frame_limit": frame_limit = GraphicsItems.FRAME_LIMITS[index]
		"vsync": vsync = index == 1
		"shadows":
			var set: Dictionary = GraphicsItems.SHADOW_SETS[index]
			shadows_enabled = set["on"]
			_set_shadows(set["size"], set["filter"], set["dist"])
			shadow_splits = set["splits"]
		"building_detail": building_lod_full = GraphicsItems.DETAIL_FULL[index]
		"view_distance": building_lod_cull = GraphicsItems.VIEW_CULL[index]
		"textures": texture_level = index
		"trees": tree_lod_scale = GraphicsItems.TREE_SCALES[index]
		"lighting":
			var light: Dictionary = GraphicsItems.LIGHTING_SETS[index]
			ssao_enabled = light["ssao"]
			ssao_half_res = light["half"]
			glow_enabled = light["glow"]
		"reflections": reflections_enabled = index == 1
		"weather": weather_level = index
		"crowd": crowd_level = index
		"smoothing": msaa_mode = index
	if def.get("level", true):
		graphics_custom = true


## Every item of a level, to keep with the file or to put back later.
func custom_values() -> Dictionary:
	var out: Dictionary = {}
	for id: String in GraphicsItems.level_items():
		out[id] = get_item(id)
	return out


func restore_custom(values: Dictionary, was_custom: bool) -> void:
	for id: String in values:
		set_item(id, int(values[id]))
	graphics_custom = was_custom


func _set_scales(p_render: float, p_msaa: int, p_trees: float, p_lod_full: float, p_lod_cull: float) -> void:
	render_scale = p_render
	msaa_mode = p_msaa
	tree_lod_scale = p_trees
	building_lod_full = p_lod_full
	building_lod_cull = p_lod_cull


func _set_shadows(p_size: int, p_filter: int, p_distance: float) -> void:
	shadow_map_size = p_size
	shadow_filter = p_filter
	shadow_distance_scale = p_distance


func save_to_file(path: String = DEFAULT_PATH) -> bool:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify({
		"graphics_version": GRAPHICS_VERSION,
		"quality_preset": int(quality_preset),
		"auto_performance": auto_performance,
		"graphics_custom": custom_values() if graphics_custom else {},
		"day_night_enabled": day_night_enabled,
		"time_of_day_mode": time_of_day_mode,
		"edge_pan": edge_pan,
		"camera_pan_percent": camera_pan_percent,
		"camera_version": CAMERA_VERSION,
		"city_view": city_view,
		"fullscreen": fullscreen,
		"window_size_choice": window_size_choice,
		"show_guide": show_guide,
		"colour_blind": colour_blind,
		"menu_colours": menu_colours,
		"wheel_look": true,
		"frosted_panels": frosted_panels,
		"reduce_motion": reduce_motion,
		"ui_scale_percent": ui_scale_percent,
		"build_dock_right": build_dock_right,
		"shortcuts": shortcuts,
		"sound": sound,
		"master_volume": master_volume,
		"music_volume": music_volume,
		"ambience_volume": ambience_volume,
		"effects_volume": effects_volume,
		"music_on": music_on,
		"music_choice": music_choice,
		"music_skipped": music_skipped,
	}))
	return true


## Returns false when there is no usable graphics choice yet, so the caller can pick one for this computer.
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
	day_night_enabled = bool(d.get("day_night_enabled", true))
	time_of_day_mode = str(d.get("time_of_day_mode", "cycle"))
	edge_pan = bool(d.get("edge_pan", true))
	camera_pan_percent = int(d.get("camera_pan_percent", 100))
	if not CAMERA_PAN_PERCENTS.has(camera_pan_percent):
		camera_pan_percent = 100
	# A choice saved while the fixed views were the normal camera was mostly never made by the player, so it is dropped once.
	city_view = bool(d.get("city_view", false)) and int(d.get("camera_version", 1)) >= CAMERA_VERSION
	fullscreen = bool(d.get("fullscreen", false))
	window_size_choice = int(d.get("window_size_choice", 0))
	if window_size_choice < 0 or window_size_choice >= WINDOW_SIZES.size():
		window_size_choice = 0
	show_guide = bool(d.get("show_guide", true))
	colour_blind = bool(d.get("colour_blind", false))
	var mc: String = str(d.get("menu_colours", "auto"))
	menu_colours = mc if mc in ["auto", "light", "dark"] else "auto"
	# "auto" saved before the wheel look was the old default, not a choice: it becomes dark once.
	if menu_colours == "auto" and not d.has("wheel_look"):
		menu_colours = "dark"
	frosted_panels = bool(d.get("frosted_panels", true))
	reduce_motion = bool(d.get("reduce_motion", false))
	ui_scale_percent = clampi(int(d.get("ui_scale_percent", 100)), 75, 150)
	build_dock_right = bool(d.get("build_dock_right", false))
	shortcuts.clear()
	var stored_keys: Variant = d.get("shortcuts", {})
	if stored_keys is Dictionary:
		for action: Key in REBINDABLE:
			var stored: Variant = stored_keys.get(str(action), action)
			if stored is int or stored is float:
				rebind_shortcut(action, int(stored) as Key)
	sound = bool(d.get("sound", true))
	master_volume = clampf(float(d.get("master_volume", 0.8)), 0.0, 1.0)
	music_volume = clampf(float(d.get("music_volume", 0.6)), 0.0, 1.0)
	ambience_volume = clampf(float(d.get("ambience_volume", 0.8)), 0.0, 1.0)
	effects_volume = clampf(float(d.get("effects_volume", 0.8)), 0.0, 1.0)
	music_on = bool(d.get("music_on", true))
	music_choice = str(d.get("music_choice", "all"))
	music_skipped.clear()
	var skipped: Variant = d.get("music_skipped", [])
	if skipped is Array:
		for id: Variant in skipped as Array:
			music_skipped.append(str(id))
	if int(d.get("graphics_version", 1)) < GRAPHICS_VERSION:
		return false
	auto_performance = bool(d.get("auto_performance", true))
	apply_preset(clampi(int(d.get("quality_preset", 1)), 0, 3) as QualityPreset)
	var custom: Variant = d.get("graphics_custom", {})
	if custom is Dictionary and not (custom as Dictionary).is_empty():
		restore_custom(custom as Dictionary, true)
	return true


static func preset_for_adapter(adapter_type: RenderingDevice.DeviceType) -> QualityPreset:
	return QualityPreset.HIGH if adapter_type == RenderingDevice.DEVICE_TYPE_DISCRETE_GPU else QualityPreset.MEDIUM


## Constrain the requested client area to the usable monitor, including room for decorations.
static func fitted_window_size(choice: int, usable: Vector2i) -> Vector2i:
	var wanted: Vector2i = WINDOW_SIZES[clampi(choice, 1, WINDOW_SIZES.size() - 1)]
	var available := Vector2i(maxi(1, usable.x - 32), maxi(1, usable.y - 80))
	var ratio: float = minf(1.0, minf(float(available.x) / wanted.x, float(available.y) / wanted.y))
	return Vector2i(maxi(1, floori(wanted.x * ratio)), maxi(1, floori(wanted.y * ratio)))


## The biggest interface size (percent) a window of this size can hold. The screens are laid out for 1280 x 720 at least,
## so 125% needs 1600 x 900 and 150% needs 1920 x 1080.
static func max_ui_scale(window_size: Vector2) -> int:
	var fit: float = minf(window_size.x / 1280.0, window_size.y / 720.0)
	if fit >= 1.5:
		return 150
	if fit >= 1.25:
		return 125
	return 100


## The project already stretches its 1280x720 canvas to fit the window. Divide out
## that stretch so Medium does not become 150% on a 1920x1080 screen. Leave room
## between Medium and Big on laptop windows, and never reduce the logical canvas
## below its original dimensions.
static func interface_content_scale(window_size: Vector2, percent: int) -> float:
	var fit: float = maxf(0.01, minf(window_size.x / 1280.0, window_size.y / 720.0))
	var wanted: float = float(clampi(percent, 75, 150)) / 100.0
	if percent <= 75:
		wanted = minf(wanted, fit * 0.75)
	elif percent <= 100:
		wanted = minf(wanted, fit * 0.99)
	return minf(wanted / fit, 1.0)


static func key_bindings() -> Array[Dictionary]:
	return [
		{"keys": "W A S D / Arrows", "action": "Move the camera"},
		{"keys": "Middle mouse drag", "action": "Grab and move the map"},
		{"keys": "Right mouse drag", "action": "Move the map (free: turn)"},
		{"keys": "%s / %s" % [shortcut_label(KEY_Q), shortcut_label(KEY_E)], "action": "Turn the city"},
		{"keys": "Page Up / Page Down", "action": "Zoom one step"},
		{"keys": "C", "action": "Free camera or four fixed views"},
		{"keys": "Mouse wheel", "action": "Zoom toward the mouse"},
		{"keys": "1 to 9 / 0", "action": "Open a building menu"},
		{"keys": "Right click / Esc", "action": "Put the tool away"},
		{"keys": shortcut_label(KEY_SPACE), "action": "Pause or continue"},
		{"keys": "%s / %s" % [shortcut_label(KEY_COMMA), shortcut_label(KEY_PERIOD)], "action": "Slower or faster"},
		{"keys": "B / %s" % shortcut_label(KEY_V), "action": "City Hall / map views"},
		{"keys": "G", "action": "Graphs"},
		{"keys": "N", "action": "What the city wants"},
		{"keys": "T / %s" % shortcut_label(KEY_X), "action": "Open Transit / Bulldoze"},
		{"keys": "Ctrl+Z / Ctrl+Y", "action": "Undo / redo"},
		{"keys": "F / O / %s" % shortcut_label(KEY_R), "action": "Curve flip / one-way / turn"},
		{"keys": "J / P", "action": "Traffic controls / planning mode"},
		{"keys": "F6-F9 / Ctrl+F6-F9", "action": "Go to / save a camera place"},
		{"keys": "H", "action": "Photo mode: hide or restore the interface"},
		{"keys": "F12", "action": "Take a photo of the city"},
		{"keys": "F5", "action": "Save the city"},
		{"keys": "F3", "action": "Show frames per second"},
		{"keys": "Esc / F10", "action": "Menu"},
	]
