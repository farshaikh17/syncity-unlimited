class_name BottomToolbar
extends CanvasLayer
## Build menu: a row of categories at the bottom, and cards with price and explanation for whatever is inside each one.

const CATEGORIES: Array[Dictionary] = [
	{"id": "select", "label": "Select", "tip": "Click buildings to see how they are doing (1)", "color": Color(0.93, 0.95, 0.96)},
	{"id": "roads", "label": "Roads", "tip": "Roads also carry power and water (2)", "color": Color(0.78, 0.82, 0.86)},
	{"id": "homes", "label": "Homes", "tip": "Zones where people live (3)", "color": UiTheme.RESIDENTIAL},
	{"id": "shops", "label": "Shops", "tip": "Zones for shops and offices (4)", "color": UiTheme.COMMERCIAL},
	{"id": "industry", "label": "Industry", "tip": "Zones for factories. Keep them away from homes (5)", "color": UiTheme.INDUSTRIAL},
	{"id": "power", "label": "Power", "tip": "Power plants (6)", "color": Color(1.0, 0.86, 0.35)},
	{"id": "water", "label": "Water", "tip": "Water towers and pumps (7)", "color": Color(0.40, 0.76, 1.0)},
	{"id": "services", "label": "Services", "tip": "Police, fire, health, schools and parks (8)", "color": Color(1.0, 0.55, 0.50)},
	{"id": "bulldoze", "label": "Bulldoze", "tip": "Drag over anything to remove it (9)", "color": Color(1.0, 0.66, 0.30)},
]

const ITEMS: Dictionary = {
	"roads": [
		{"label": "Street", "road": "street", "text": "Cheap and slow. Good for homes."},
		{"label": "Road", "road": "road", "text": "Carries twice the traffic."},
		{"label": "Avenue", "road": "avenue", "text": "Wide and fast, with trees."},
	],
	"homes": [
		{"label": "Small Homes", "zone": Zones.Type.RESIDENTIAL_LOW, "text": "Houses. Needs power."},
		{"label": "Apartments", "zone": Zones.Type.RESIDENTIAL_MEDIUM, "text": "Needs water and services."},
		{"label": "Towers", "zone": Zones.Type.RESIDENTIAL_HIGH, "text": "Needs a very nice area."},
	],
	"shops": [
		{"label": "Small Shops", "zone": Zones.Type.COMMERCIAL_LOW, "text": "Corner shops. Needs power."},
		{"label": "Shopping Centre", "zone": Zones.Type.COMMERCIAL_MEDIUM, "text": "Needs water and customers."},
		{"label": "Offices", "zone": Zones.Type.COMMERCIAL_HIGH, "text": "Needs a very nice area."},
	],
	"industry": [
		{"label": "Workshops", "zone": Zones.Type.INDUSTRIAL_LOW, "text": "Jobs with a little smoke."},
		{"label": "Factories", "zone": Zones.Type.INDUSTRIAL_MEDIUM, "text": "Many jobs, dirty air."},
		{"label": "Heavy Industry", "zone": Zones.Type.INDUSTRIAL_HIGH, "text": "Most jobs. Needs cheap land."},
	],
	"power": [
		{"label": "Wind Turbine", "service": "wind_turbine", "text": "Clean, but small."},
		{"label": "Coal Plant", "service": "coal_plant", "text": "Cheap and very smoky."},
		{"label": "Gas Plant", "service": "gas_plant", "text": "Powers a big town."},
		{"label": "Power Line", "service": "power_line", "text": "Only for gaps without a road."},
	],
	"water": [
		{"label": "Water Tower", "service": "water_tower", "text": "Works anywhere."},
		{"label": "Water Pump", "service": "water_pump", "text": "Much more. Build at the shore."},
		{"label": "Water Pipe", "service": "water_pipe", "text": "Only for gaps without a road."},
	],
	"services": [
		{"label": "Park", "service": "park", "text": "Makes the area nicer."},
		{"label": "Police", "service": "police_station", "text": "Keeps crime down."},
		{"label": "Fire Station", "service": "fire_station", "text": "Raises land value."},
		{"label": "Clinic", "service": "health_clinic", "text": "Raises land value."},
		{"label": "School", "service": "elementary_school", "text": "Raises land value."},
	],
}

signal clicked()

var _tool_controller: ToolController
var _utility_view: UtilityView
var _category_buttons: Dictionary = {}
var _tray: PanelContainer
var _tray_row: HBoxContainer
var _cards: Dictionary = {} # Button -> item Dictionary
var _open_category: String = "select"
var _syncing: bool = false


func setup(p_controller: ToolController, p_utility_view: UtilityView = null) -> void:
	_tool_controller = p_controller
	_utility_view = p_utility_view
	_build_ui()
	if not _tool_controller.tool_state.mode_changed.is_connected(_on_mode_changed):
		_tool_controller.tool_state.mode_changed.connect(_on_mode_changed)
	var world: SimWorld = _tool_controller.sim_world
	if world != null and not world.milestones.milestone_unlocked.is_connected(_on_milestone):
		world.milestones.milestone_unlocked.connect(_on_milestone)
	open_category("select")


func has_button_label(label_text: String) -> bool:
	for items_v: Variant in ITEMS.values():
		for item: Dictionary in (items_v as Array):
			if str(item["label"]) == label_text:
				return true
	return false


func get_open_category() -> String:
	return _open_category


## Opens a category and picks its first unlocked tool, so one click is enough to start building.
func open_category(id: String) -> void:
	_open_category = id
	for key_v: Variant in _category_buttons.keys():
		(_category_buttons[key_v] as Button).set_pressed_no_signal(str(key_v) == id)
	_fill_tray(ITEMS.get(id, []) as Array)
	if _utility_view != null:
		_utility_view.set_underground_mode(id == "water")
	if id == "select":
		_set_mode(ToolState.Mode.NONE)
	elif id == "bulldoze":
		_set_mode(ToolState.Mode.BULLDOZE)
	else:
		for btn_v: Variant in _cards.keys():
			if not (btn_v as Button).disabled:
				_select_card(btn_v as Button)
				break


## Picks a specific tool by its road, zone or building id, for the guide's "Show me" buttons.
func open_tool(category: String, label_text: String) -> void:
	open_category(category)
	for btn_v: Variant in _cards.keys():
		if str((_cards[btn_v] as Dictionary)["label"]) == label_text and not (btn_v as Button).disabled:
			_select_card(btn_v as Button)


func _unhandled_key_input(event: InputEvent) -> void:
	var key: InputEventKey = event as InputEventKey
	if key == null or not key.pressed or key.echo or not visible or _category_buttons.is_empty():
		return
	var index: int = int(key.keycode) - int(KEY_1)
	if index >= 0 and index < CATEGORIES.size():
		open_category(str(CATEGORIES[index]["id"]))


func _build_ui() -> void:
	if _tray != null:
		return
	var root_box: VBoxContainer = VBoxContainer.new()
	root_box.theme = UiTheme.get_theme()
	root_box.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	root_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	root_box.offset_bottom = -10.0
	root_box.add_theme_constant_override("separation", 6)
	root_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root_box)

	_tray = PanelContainer.new()
	_tray.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	root_box.add_child(_tray)
	_tray_row = HBoxContainer.new()
	_tray_row.add_theme_constant_override("separation", 8)
	_tray.add_child(_tray_row)

	var bar: PanelContainer = PanelContainer.new()
	bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	root_box.add_child(bar)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	bar.add_child(row)
	for cat: Dictionary in CATEGORIES:
		var id: String = str(cat["id"])
		var btn: Button = UiTheme.button("", func() -> void:
			clicked.emit()
			open_category(id), str(cat["tip"]))
		btn.toggle_mode = true
		btn.custom_minimum_size = Vector2(80, 60)
		var box: VBoxContainer = _fill_box(btn, 5)
		box.alignment = BoxContainer.ALIGNMENT_CENTER
		box.add_child(ToolIcon.create(id, 28.0, cat["color"] as Color))
		var lbl: Label = UiTheme.label(str(cat["label"]), 13)
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(lbl)
		row.add_child(btn)
		_category_buttons[id] = btn


func _fill_box(btn: Button, margin: int) -> VBoxContainer:
	var box: VBoxContainer = VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, margin)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 1)
	btn.add_child(box)
	return box


func _fill_tray(items: Array) -> void:
	for btn_v: Variant in _cards.keys():
		(btn_v as Button).queue_free()
	_cards.clear()
	_tray.visible = not items.is_empty()
	for item: Dictionary in items:
		var btn: Button = Button.new()
		btn.toggle_mode = true
		btn.focus_mode = Control.FOCUS_NONE
		btn.custom_minimum_size = Vector2(212, 82)
		var lock_text: String = _lock_reason(item)
		btn.disabled = not lock_text.is_empty()
		var box: VBoxContainer = _fill_box(btn, 9)
		var head: HBoxContainer = HBoxContainer.new()
		head.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(head)
		if btn.disabled:
			head.add_child(ToolIcon.create("lock", 14.0, UiTheme.MUTED))
		var name_lbl: Label = UiTheme.label(str(item["label"]), 15, UiTheme.MUTED if btn.disabled else UiTheme.TEXT)
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		head.add_child(name_lbl)
		head.add_child(UiTheme.label(_price_text(item), 14, UiTheme.MUTED if btn.disabled else UiTheme.GOOD))
		var info: Label = UiTheme.label(lock_text if btn.disabled else _detail_text(item), 12, UiTheme.WARN if btn.disabled else UiTheme.MUTED)
		info.mouse_filter = Control.MOUSE_FILTER_IGNORE
		info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(info)
		btn.pressed.connect(func() -> void:
			clicked.emit()
			_select_card(btn))
		_tray_row.add_child(btn)
		_cards[btn] = item


func _select_card(btn: Button) -> void:
	for other_v: Variant in _cards.keys():
		(other_v as Button).set_pressed_no_signal(other_v == btn)
	if _tool_controller == null:
		return
	var item: Dictionary = _cards[btn] as Dictionary
	var state: ToolState = _tool_controller.tool_state
	if item.has("road"):
		state.road_type = str(item["road"])
		_set_mode(ToolState.Mode.ROAD)
	elif item.has("zone"):
		state.zone_type = int(item["zone"])
		_set_mode(ToolState.Mode.ZONE)
	else:
		state.service_id = str(item["service"])
		_set_mode(ToolState.Mode.SERVICE if _open_category == "services" else ToolState.Mode.UTILITY)


func _set_mode(mode: ToolState.Mode) -> void:
	if _tool_controller == null:
		return
	_syncing = true
	_tool_controller.tool_state.set_mode(mode)
	_syncing = false


## Escape or a right click puts the tool away; the menu follows.
func _on_mode_changed(new_mode: ToolState.Mode) -> void:
	if not _syncing and new_mode == ToolState.Mode.NONE and _open_category != "select":
		open_category("select")


func _on_milestone(_id: String, _title: String) -> void:
	_refresh_open_tray.call_deferred()


func _refresh_open_tray() -> void:
	var selected: String = ""
	for btn_v: Variant in _cards.keys():
		if (btn_v as Button).button_pressed:
			selected = str((_cards[btn_v] as Dictionary)["label"])
	_fill_tray(ITEMS.get(_open_category, []) as Array)
	for btn_v: Variant in _cards.keys():
		(btn_v as Button).set_pressed_no_signal(str((_cards[btn_v] as Dictionary)["label"]) == selected)


func _get_def(item: Dictionary) -> Dictionary:
	var world: SimWorld = _tool_controller.sim_world if _tool_controller != null else null
	if world == null:
		return {}
	if item.has("road"):
		return world.road_graph.get_road_def(str(item["road"]))
	if item.has("service"):
		var id: String = str(item["service"])
		return world.utilities.get_def(id) if world.utilities.has_def(id) else world.services.get_def(id)
	return {}


func _price_text(item: Dictionary) -> String:
	if item.has("zone"):
		return "Free"
	var def: Dictionary = _get_def(item)
	if def.is_empty():
		return ""
	return UiTheme.money(int(def.get("cost", 0))) + ("/tile" if item.has("road") or str(item.get("service", "")) in ["power_line", "water_pipe"] else "")


func _detail_text(item: Dictionary) -> String:
	var def: Dictionary = _get_def(item)
	var text: String = str(item["text"])
	if item.has("service") and int(def.get("upkeep", 0)) > 0:
		text += "\n%s/month" % UiTheme.money(int(def["upkeep"]))
		if str(def.get("kind", "")) in ["power_plant", "water_source"]:
			text += "  ·  makes %d" % int(def["capacity"])
	return text


func _lock_reason(item: Dictionary) -> String:
	var world: SimWorld = _tool_controller.sim_world if _tool_controller != null else null
	if world == null:
		return ""
	var key: String = str(item.get("road", item.get("service", "")))
	if item.has("zone"):
		if world.milestones.is_zone_unlocked(int(item["zone"])):
			return ""
		key = ["", "zone_low", "zone_medium", "zone_high"][Zones.density_of(int(item["zone"]))]
	elif world.milestones.is_unlocked(key):
		return ""
	for m: Dictionary in world.milestones.milestones:
		if (m.get("unlocks", []) as Array).has(key):
			return "Opens at %s people" % UiTheme.number(int(m["population"]))
	return "Locked"
