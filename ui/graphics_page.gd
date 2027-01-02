class_name GraphicsPage
extends VBoxContainer
## Settings, Graphics: ready-made levels (Low to Very high) and Custom, then every item with one plain sentence
## and what it costs in speed. Every choice counts at once, can be put back, and is remembered by the caller.

signal changed

const LEVELS: Array[String] = ["Low", "Medium", "High", "Very high", "Custom"]

var _settings: GameSettings
var _level_buttons: Array[Button] = []
var _pickers: Dictionary = {}
var _start_values: Dictionary = {}
var _start_level: int = 0
var _start_custom: bool = false
var _building: bool = false


func setup(settings: GameSettings) -> void:
	_settings = settings
	_start_values = settings.custom_values()
	_start_level = int(settings.quality_preset)
	_start_custom = settings.graphics_custom
	add_theme_constant_override("separation", UiTheme.ROW_GAP)
	add_child(UiTheme.label("Level", UiTheme.FONT_BODY, UiTheme.MUTED))
	var row: HFlowContainer = HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 8)
	row.add_theme_constant_override("v_separation", 8)
	add_child(row)
	for i: int in LEVELS.size():
		var b: Button = UiTheme.button(LEVELS[i], func() -> void: _pick_level(i))
		b.toggle_mode = true
		b.custom_minimum_size = Vector2(92, 34)
		b.name = "Level" + LEVELS[i].replace(" ", "")
		row.add_child(b)
		_level_buttons.append(b)
	var hint: Label = UiTheme.label("Change any item below and the level turns into Custom.", UiTheme.FONT_SMALL, UiTheme.MUTED)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(hint)
	for def: Dictionary in GraphicsItems.ITEMS:
		_add_item(def)
	var actions: HFlowContainer = HFlowContainer.new()
	actions.add_theme_constant_override("h_separation", 8)
	actions.add_theme_constant_override("v_separation", 8)
	add_child(actions)
	actions.add_child(UiTheme.button("Put back what it was", _put_back, "Returns every item to how it was when you opened this page"))
	_refresh()


func _add_item(def: Dictionary) -> void:
	var id: String = str(def["id"])
	var box: VBoxContainer = VBoxContainer.new()
	box.name = "Item_" + id
	box.add_theme_constant_override("separation", 4)
	add_child(box)
	var head: HBoxContainer = HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	box.add_child(head)
	var name_label: Label = UiTheme.label(str(def["name"]), UiTheme.FONT_BODY)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	head.add_child(name_label)
	var picker: OptionButton = OptionButton.new()
	picker.name = "WindowSizeChoice" if id == "window" else "Pick_" + id
	for text: Variant in def["options"]:
		picker.add_item(str(text))
	picker.custom_minimum_size.x = 140.0
	picker.item_selected.connect(func(index: int) -> void:
		if _building:
			return
		_settings.set_item(id, index)
		_refresh()
		changed.emit())
	head.add_child(picker)
	_pickers[id] = picker
	var note: Label = UiTheme.label("%s  ·  %s" % [str(def["note"]), GraphicsItems.COST_WORDS[int(def["cost"])]], UiTheme.FONT_SMALL, UiTheme.MUTED)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(note)


func _pick_level(index: int) -> void:
	if index < 4:
		var window: int = _settings.window_size_choice
		var full: bool = _settings.fullscreen
		_settings.apply_preset(index as GameSettings.QualityPreset)
		_settings.window_size_choice = window
		_settings.fullscreen = full
	else:
		_settings.graphics_custom = true
	_refresh()
	changed.emit()


func _put_back() -> void:
	_settings.apply_preset(_start_level as GameSettings.QualityPreset)
	_settings.restore_custom(_start_values, _start_custom)
	_refresh()
	changed.emit()


func _refresh() -> void:
	_building = true
	for id: String in _pickers:
		(_pickers[id] as OptionButton).selected = _settings.get_item(id)
	var current: int = 4 if _settings.graphics_custom else int(_settings.quality_preset)
	for i: int in _level_buttons.size():
		_level_buttons[i].button_pressed = i == current
	_building = false
