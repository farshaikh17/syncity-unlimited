class_name InfoViewBar
extends CanvasLayer
## "Views" button with the map views: colours the land by power, traffic, crime and so on.

const VIEWS: Array[Dictionary] = [
	{"label": "Normal", "mode": InfoViewOverlay.ViewMode.NONE, "text": ""},
	{"label": "Zones", "mode": InfoViewOverlay.ViewMode.ZONES, "text": "What each block is planned for", "key": [[UiTheme.LIGHT_HOME, "Homes"], [UiTheme.LIGHT_SHOP, "Shops"], [UiTheme.LIGHT_IND, "Industry"], [InfoViewOverlay.MISSING, "No power"]]},
	{"label": "Power", "mode": InfoViewOverlay.ViewMode.POWER, "text": "Where electricity reaches", "key": [[Color(0.20, 0.90, 0.30), "Has power"], [InfoViewOverlay.MISSING, "Needs power"]]},
	{"label": "Water", "mode": InfoViewOverlay.ViewMode.WATER, "text": "Where water reaches", "key": [[Color(0.20, 0.70, 0.95), "Has water"], [InfoViewOverlay.MISSING, "Needs water"]]},
	{"label": "Homes", "mode": InfoViewOverlay.ViewMode.HOMES, "text": "Room for each person, and where people lost their home", "key": [[InfoViewOverlay.CRAMPED, "Cramped"], [InfoViewOverlay.ROOMY, "Roomy"], [InfoViewOverlay.HOMELESS, "Homes lost, slums"]]},
	{"label": "Land Value", "mode": InfoViewOverlay.ViewMode.LAND_VALUE, "text": "Brighter is worth more. Parks and services raise it", "key": [[InfoViewOverlay.VALUE_LOW, "Low"], [InfoViewOverlay.VALUE_HIGH, "High"]]},
	{"label": "Pollution", "mode": InfoViewOverlay.ViewMode.POLLUTION, "text": "Smoke from industry, coal and traffic", "key": [[Color(0.2, 0.8, 0.3), "Clean"], [Color(0.65, 0.20, 0.10), "Dirty"]]},
	{"label": "Noise", "mode": InfoViewOverlay.ViewMode.NOISE, "text": "Roads, industry, the airport and events; quieter near parks and trees", "key": [[Color(0.2, 0.6, 0.95), "Quiet"], [Color(0.95, 0.2, 0.2), "Loud"]]},
	{"label": "Traffic", "mode": InfoViewOverlay.ViewMode.TRAFFIC, "text": "Red roads are too full. Use wider roads or a second way", "key": [[Color(0.2, 0.85, 0.3), "Free"], [Color(0.95, 0.15, 0.15), "Full"]]},
	{"label": "Walking", "mode": InfoViewOverlay.ViewMode.FOOT, "text": "Where people walk to shops, schools, parks and stops", "key": [[Color(0.75, 0.75, 0.75), "Quiet"], [Color(0.62, 0.16, 0.85), "Busy"]]},
	{"label": "Crime", "mode": InfoViewOverlay.ViewMode.CRIME, "text": "Police stations bring it down", "key": [[Color(0.2, 0.5, 0.85), "Safe"], [Color(0.95, 0.15, 0.15), "High crime"]]},
	{"label": "Police", "mode": InfoViewOverlay.ViewMode.POLICE, "text": "Police reach. Buildings show why help is weak", "key": [[InfoViewOverlay.REASON_COLORS[ServiceGaps.Reason.COVERED], "Covered"], [InfoViewOverlay.REASON_COLORS[ServiceGaps.Reason.TOO_FAR], "Too far"], [InfoViewOverlay.REASON_COLORS[ServiceGaps.Reason.JAM], "Jam"], [InfoViewOverlay.REASON_COLORS[ServiceGaps.Reason.FULL], "Full"], [InfoViewOverlay.REASON_COLORS[ServiceGaps.Reason.SHORT_STAFF], "Short of staff"], [InfoViewOverlay.REASON_COLORS[ServiceGaps.Reason.NO_ROAD], "Station has no road"], [Color(0.15, 0.45, 0.98), "Reach on open ground"]]},
	{"label": "Fire", "mode": InfoViewOverlay.ViewMode.FIRE, "text": "Fire reach. Buildings show why help is weak", "key": [[InfoViewOverlay.REASON_COLORS[ServiceGaps.Reason.COVERED], "Covered"], [InfoViewOverlay.REASON_COLORS[ServiceGaps.Reason.TOO_FAR], "Too far"], [InfoViewOverlay.REASON_COLORS[ServiceGaps.Reason.JAM], "Jam"], [InfoViewOverlay.REASON_COLORS[ServiceGaps.Reason.FULL], "Full"], [InfoViewOverlay.REASON_COLORS[ServiceGaps.Reason.SHORT_STAFF], "Short of staff"], [InfoViewOverlay.REASON_COLORS[ServiceGaps.Reason.NO_ROAD], "Station has no road"], [Color(0.98, 0.35, 0.15), "Reach on open ground"]]},
	{"label": "Health", "mode": InfoViewOverlay.ViewMode.HEALTH, "text": "Clinic and hospital reach. Buildings show why help is weak", "key": [[InfoViewOverlay.REASON_COLORS[ServiceGaps.Reason.COVERED], "Covered"], [InfoViewOverlay.REASON_COLORS[ServiceGaps.Reason.TOO_FAR], "Too far"], [InfoViewOverlay.REASON_COLORS[ServiceGaps.Reason.JAM], "Jam"], [InfoViewOverlay.REASON_COLORS[ServiceGaps.Reason.FULL], "Full"], [InfoViewOverlay.REASON_COLORS[ServiceGaps.Reason.SHORT_STAFF], "Short of staff"], [InfoViewOverlay.REASON_COLORS[ServiceGaps.Reason.NO_ROAD], "Station has no road"], [Color(0.95, 0.95, 0.95), "Reach on open ground"]]},
	{"label": "Schools", "mode": InfoViewOverlay.ViewMode.EDUCATION, "text": "School reach. Buildings show why help is weak", "key": [[InfoViewOverlay.REASON_COLORS[ServiceGaps.Reason.COVERED], "Covered"], [InfoViewOverlay.REASON_COLORS[ServiceGaps.Reason.TOO_FAR], "Too far"], [InfoViewOverlay.REASON_COLORS[ServiceGaps.Reason.FULL], "Full"], [InfoViewOverlay.REASON_COLORS[ServiceGaps.Reason.SHORT_STAFF], "Short of staff"], [InfoViewOverlay.REASON_COLORS[ServiceGaps.Reason.NO_ROAD], "Station has no road"], [Color(0.98, 0.72, 0.15), "Reach on open ground"]]},
	{"label": "Parking", "mode": InfoViewOverlay.ViewMode.PARKING, "text": "Shops and industry need parking spaces; switch Parking on in City Options", "key": [[InfoViewOverlay.PARKING_OFF, "Parking off"], [InfoViewOverlay.PARKING_SHORT, "Short"], [InfoViewOverlay.PARKING_OK, "Enough"]]},
	{"label": "Garbage", "mode": InfoViewOverlay.ViewMode.RUBBISH, "text": "Green to red as garbage piles up where there is not enough room to take it away", "key": [[Color(0.2, 0.8, 0.3), "Clear"], [Color(0.95, 0.15, 0.15), "Piled up"]]},
	{"label": "Sewage", "mode": InfoViewOverlay.ViewMode.SEWAGE, "text": "Buildings that produce sewage, red when treatment capacity is full", "key": [[Color(0.2, 0.8, 0.3), "Treated"], [Color(0.95, 0.15, 0.15), "Overflow"]]},
	{"label": "Water Pollution", "mode": InfoViewOverlay.ViewMode.WATER_POLLUTION, "text": "Water pollution from industry, sewage outlets and landfills", "key": [[Color(0.2, 0.8, 0.3), "Clean"], [Color(0.65, 0.20, 0.10), "Polluted"]]},
]

var _overlay: InfoViewOverlay
var _buttons: Dictionary = {}
var _toggle: Button
var _list: PanelContainer
var _legend: Label
var _legend_box: PanelContainer
var _legend_key: HFlowContainer
var _legend_band: PanelContainer
var map_toggle: Callable


func setup(p_overlay: InfoViewOverlay) -> void:
	_overlay = p_overlay
	_build_ui()
	_select(VIEWS[0])


func toggle_list() -> void:
	if map_toggle.is_valid():
		map_toggle.call()
		return
	_list.visible = not _list.visible
	_toggle.set_pressed_no_signal(_list.visible or (_overlay != null and _overlay.current_mode != InfoViewOverlay.ViewMode.NONE))
	_show_legend()


func _unhandled_key_input(event: InputEvent) -> void:
	var key: InputEventKey = event as InputEventKey
	if key != null and key.pressed and not key.echo and GameSettings.logical_shortcut(key) == KEY_V and visible and _list != null:
		toggle_list()


func _build_ui() -> void:
	if _toggle != null:
		return
	layer = 3
	var box: VBoxContainer = VBoxContainer.new()
	box.theme = UiTheme.get_theme()
	box.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	box.offset_left = UiTheme.SCREEN_EDGE
	box.offset_bottom = -UiTheme.SCREEN_EDGE - 70.0
	box.add_theme_constant_override("separation", UiTheme.SPACE_8)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(box)

	_list = PanelContainer.new()
	_list.visible = false
	_list.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_list.add_theme_stylebox_override("panel", UiTheme.dock_box(UiTheme.RADIUS_PANEL, UiTheme.SPACE_12))
	UiTheme.apply_frost(_list, UiTheme.RADIUS_PANEL, false)
	box.add_child(_list)
	var column: GridContainer = GridContainer.new()
	column.columns = 2
	column.add_theme_constant_override("h_separation", 6)
	column.add_theme_constant_override("v_separation", 6)
	var list_box: VBoxContainer = VBoxContainer.new()
	list_box.add_theme_constant_override("separation", UiTheme.SPACE_8)
	_list.add_child(list_box)
	list_box.add_child(WheelStyle.title_band("Map views", func() -> void: _list.visible = false, UiTheme.FONT_SECTION))
	list_box.add_child(column)
	for view: Dictionary in VIEWS:
		var btn: Button = UiTheme.button(str(view["label"]), func() -> void:
			_list.visible = false
			_select(view), str(view["text"]))
		btn.toggle_mode = true
		btn.custom_minimum_size = Vector2(124, 34)
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		column.add_child(btn)
		_buttons[int(view["mode"])] = btn

	_legend_box = PanelContainer.new()
	_legend_box.visible = false
	_legend_box.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_legend_box.add_theme_stylebox_override("panel", UiTheme.dock_box(UiTheme.RADIUS_PANEL, UiTheme.SPACE_12))
	UiTheme.apply_frost(_legend_box, UiTheme.RADIUS_PANEL, false)
	box.add_child(_legend_box)
	var legend_column: VBoxContainer = VBoxContainer.new()
	legend_column.add_theme_constant_override("separation", UiTheme.SPACE_8)
	_legend_box.add_child(legend_column)
	_legend_band = WheelStyle.title_band("Map view", func() -> void: _select(VIEWS[0]), UiTheme.FONT_SECTION)
	legend_column.add_child(_legend_band)
	_legend = UiTheme.label("", UiTheme.FONT_SMALL)
	_legend.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_legend.custom_minimum_size = Vector2(230, 0)
	legend_column.add_child(_legend)
	_legend_key = HFlowContainer.new()
	_legend_key.add_theme_constant_override("h_separation", 14)
	legend_column.add_child(_legend_key)

	_toggle = UiTheme.button("Map views", toggle_list, "Colour the map by power, traffic, crime and more")
	_toggle.custom_minimum_size = Vector2(0, 32)
	_toggle.visible = false
	_toggle.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_toggle.toggle_mode = true
	box.add_child(_toggle)


func _select(view: Dictionary) -> void:
	var mode: int = int(view["mode"])
	if _overlay != null:
		_overlay.set_mode(mode as InfoViewOverlay.ViewMode)
	for k: Variant in _buttons.keys():
		(_buttons[k] as Button).set_pressed_no_signal(int(k) == mode)
	_toggle.set_pressed_no_signal(mode != InfoViewOverlay.ViewMode.NONE)
	_toggle.text = "Map views" if mode == InfoViewOverlay.ViewMode.NONE else str(view["label"])
	_legend.text = str(view["text"])
	if _legend_band != null:
		(_legend_band.get_meta("title") as Label).text = str(view["label"])
	for child: Node in _legend_key.get_children():
		_legend_key.remove_child(child)
		child.queue_free()
	for entry_v: Variant in view.get("key", []) as Array:
		var entry: Array = entry_v as Array
		var pair: HBoxContainer = HBoxContainer.new()
		var swatch: ColorRect = ColorRect.new()
		swatch.color = Color(entry[0] as Color, 1.0)
		swatch.custom_minimum_size = Vector2(14, 14)
		swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pair.add_child(swatch)
		pair.add_child(UiTheme.label(str(entry[1]), UiTheme.FONT_SMALL))
		_legend_key.add_child(pair)
	_show_legend()


## What the colours mean, in its own box above the button; the list of views takes the same place while it is open.
func _show_legend() -> void:
	_legend_box.visible = not map_toggle.is_valid() and _legend.text != "" and not _list.visible
