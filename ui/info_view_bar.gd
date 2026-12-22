class_name InfoViewBar
extends CanvasLayer
## "Views" button with the map views: colours the land by power, traffic, crime and so on.

const VIEWS: Array[Dictionary] = [
	{"label": "Normal", "mode": InfoViewOverlay.ViewMode.NONE, "text": ""},
	{"label": "Zones", "mode": InfoViewOverlay.ViewMode.ZONES, "text": "Green homes, blue shops, yellow industry"},
	{"label": "Power", "mode": InfoViewOverlay.ViewMode.POWER, "text": "Where electricity reaches"},
	{"label": "Water", "mode": InfoViewOverlay.ViewMode.WATER, "text": "Where water reaches"},
	{"label": "Land Value", "mode": InfoViewOverlay.ViewMode.LAND_VALUE, "text": "Brighter is worth more. Parks and services raise it"},
	{"label": "Pollution", "mode": InfoViewOverlay.ViewMode.POLLUTION, "text": "Smoke from industry, coal and traffic"},
	{"label": "Traffic", "mode": InfoViewOverlay.ViewMode.TRAFFIC, "text": "Red roads are too full. Use wider roads or a second way"},
	{"label": "Crime", "mode": InfoViewOverlay.ViewMode.CRIME, "text": "Police stations bring it down"},
	{"label": "Police", "mode": InfoViewOverlay.ViewMode.POLICE, "text": "How well police reach each place"},
	{"label": "Fire", "mode": InfoViewOverlay.ViewMode.FIRE, "text": "How well the fire service reaches each place"},
	{"label": "Health", "mode": InfoViewOverlay.ViewMode.HEALTH, "text": "How well clinics reach each place"},
	{"label": "Schools", "mode": InfoViewOverlay.ViewMode.EDUCATION, "text": "How well schools reach each place"},
]

var _overlay: InfoViewOverlay
var _buttons: Dictionary = {}
var _toggle: Button
var _list: PanelContainer
var _legend: Label


func setup(p_overlay: InfoViewOverlay) -> void:
	_overlay = p_overlay
	_build_ui()
	_select(VIEWS[0])


func toggle_list() -> void:
	_list.visible = not _list.visible


func _unhandled_key_input(event: InputEvent) -> void:
	var key: InputEventKey = event as InputEventKey
	if key != null and key.pressed and not key.echo and key.keycode == KEY_V and visible and _list != null:
		toggle_list()


func _build_ui() -> void:
	if _toggle != null:
		return
	layer = 3
	var box: VBoxContainer = VBoxContainer.new()
	box.theme = UiTheme.get_theme()
	box.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	box.offset_left = 10
	box.offset_bottom = -10
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(box)

	_list = PanelContainer.new()
	_list.visible = false
	_list.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	box.add_child(_list)
	var column: GridContainer = GridContainer.new()
	column.columns = 2
	_list.add_child(column)
	for view: Dictionary in VIEWS:
		var btn: Button = UiTheme.button(str(view["label"]), func() -> void:
			_select(view)
			_list.visible = false, str(view["text"]))
		btn.toggle_mode = true
		btn.custom_minimum_size = Vector2(116, 0)
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		column.add_child(btn)
		_buttons[int(view["mode"])] = btn

	var row: HBoxContainer = HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(row)
	_toggle = UiTheme.button("Views", toggle_list, "Colour the map by power, traffic, crime and more (V)")
	_toggle.custom_minimum_size = Vector2(84, 40)
	row.add_child(_toggle)
	_legend = UiTheme.label("", 13)
	_legend.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_legend.custom_minimum_size = Vector2(132, 0)
	_legend.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	_legend.add_theme_constant_override("outline_size", 5)
	row.add_child(_legend)


func _select(view: Dictionary) -> void:
	var mode: int = int(view["mode"])
	if _overlay != null:
		_overlay.set_mode(mode as InfoViewOverlay.ViewMode)
	for k: Variant in _buttons.keys():
		(_buttons[k] as Button).set_pressed_no_signal(int(k) == mode)
	_toggle.text = "Views" if mode == InfoViewOverlay.ViewMode.NONE else str(view["label"])
	_legend.text = str(view["text"])
