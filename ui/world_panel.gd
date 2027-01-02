class_name WorldPanel
extends CanvasLayer
## The "World" button (bottom right) and its window: terrain tools, districts, weather and disasters, scenarios, region, trophies,
## mods. Also the small scenario goal list and a weather line that stay on screen.

signal scenario_requested(def: Dictionary)
signal region_requested()
signal opened()
var rename_city: Callable
## A line about the weather, and a warning ("" when there is none).
signal weather_changed(text: String, alarm: String)

const TABS: Array[String] = ["Land", "Districts", "Look", "Sky", "Disasters", "Resources", "Trade", "Research", "Scenarios", "Region", "Trophies", "Mods"]

var _world: SimWorld
var _tools: WorldTools
var _district_view: DistrictView
var _weather_view: WeatherView
var _panel: PanelContainer
var _tabs: TabContainer
var _page_buttons: Array[Button] = []
var _page_title: Label
var _close_icon: ToolIcon
var _goal_box: PanelContainer
var _goal_label: Label
var _hint: Label
var _timer: float = 0.0
var _selected_district: int = 0
var _district_feedback: Dictionary = {}
var _radius: int = 3
var _rebuild_districts: bool = true
var _tab_boxes: Dictionary = {}
var _suspend: bool = false
var _disaster_kind: String = "meteor"
var _disaster_sizes: Dictionary = {"meteor": DisasterSystem.METEOR_RADIUS, "earthquake": 12, "fire": DisasterSystem.FIRE_RADIUS}
var _disaster_magnitude: float = 6.0
var _disaster_notice: Label


func setup(p_world: SimWorld, p_tools: WorldTools, p_district_view: DistrictView, p_weather_view: WeatherView) -> void:
	_world = p_world
	_selected_district = 0
	_district_feedback.clear()
	_tools = p_tools
	_district_view = p_district_view
	_weather_view = p_weather_view
	layer = 6
	if _panel == null:
		_build()
	_world.month_passed.connect(func(_month: int, _tick: int) -> void:
		if _panel.visible and _tabs.current_tab == TABS.find("Research"):
			_fill_research()
		elif _panel.visible and _tabs.current_tab == TABS.find("Trade"):
			_fill_trade())
	_world.wide.districts.districts_changed.connect(func() -> void: _rebuild_districts = true)
	_world.wide.disasters.disaster_warning.connect(func(_kind: String, _days: int, _message: String) -> void: _refresh_disasters_if_open())
	_world.wide.disasters.disaster_started.connect(func(_kind: String, _tile: Vector2i) -> void: _refresh_disasters_if_open())
	_world.wide.disasters.disaster_ended.connect(func(_kind: String, _report: Dictionary) -> void: _refresh_disasters_if_open())
	if not _tools.hint_changed.is_connected(_on_hint):
		_tools.hint_changed.connect(_on_hint)
		_tools.tool_changed.connect(func(active: bool) -> void:
			_hint.visible = active
			if not active:
				_district_view.set_overlay(_overlay_check.button_pressed if _overlay_check != null else false))
		_tools.acted.connect(func() -> void: _rebuild_districts = true)
	_rebuild_districts = true
	_refresh_all()


var _overlay_check: CheckBox
var resource_view: ResourceView


func _build() -> void:
	var theme: Theme = UiTheme.get_theme()
	var root: Control = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = theme
	add_child(root)
	_hint = UiTheme.label("", UiTheme.FONT_EMPHASIS, UiTheme.TEXT)
	_hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_hint.position = Vector2(-200, -140)
	_hint.size = Vector2(400, 40)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.visible = false
	root.add_child(_hint)
	_panel = PanelContainer.new()
	_panel.anchor_left = 1.0
	_panel.anchor_right = 1.0
	_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_panel.custom_minimum_size = Vector2(536, 470)
	_panel.add_theme_stylebox_override("panel", UiTheme.window_box(UiTheme.SPACE_14))
	_panel.offset_left = -546.0
	_panel.offset_right = -10.0
	_panel.offset_top = UiTheme.WINDOW_TOP
	_panel.offset_bottom = 540.0
	_panel.visible = false
	root.add_child(_panel)
	if is_inside_tree():
		get_viewport().size_changed.connect(_resize_page)
	var halves: HBoxContainer = HBoxContainer.new()
	halves.add_theme_constant_override("separation", UiTheme.SPACE_14)
	_panel.add_child(halves)
	# The list of pages down the left side, as in City Hall.
	var side: VBoxContainer = VBoxContainer.new()
	side.custom_minimum_size = Vector2(108, 0)
	side.add_theme_constant_override("separation", UiTheme.SPACE_2)
	halves.add_child(side)
	var title: Label = UiTheme.label("World", UiTheme.FONT_TITLE_SMALL)
	title.remove_theme_color_override("font_color")
	title.custom_minimum_size = Vector2(0, 34)
	side.add_child(title)
	halves.add_child(VSeparator.new())
	var right: VBoxContainer = VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	halves.add_child(right)
	var head: HBoxContainer = HBoxContainer.new()
	right.add_child(head)
	_page_title = UiTheme.label("", UiTheme.FONT_HEADING)
	_page_title.remove_theme_color_override("font_color")
	_page_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_page_title)
	var close_button: Button = UiTheme.close_button(toggle)
	head.add_child(close_button)
	_close_icon = close_button.get_child(0) as ToolIcon
	WheelStyle.band_header(head, _page_title, close_button)
	UiTheme.add_listener(_restyle)
	_tabs = TabContainer.new()
	_tabs.tabs_visible = false
	_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(_tabs)
	for tab_name: String in TABS:
		var scroll: ScrollContainer = ScrollContainer.new()
		scroll.name = tab_name
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		var box: VBoxContainer = VBoxContainer.new()
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		box.add_theme_constant_override("separation", UiTheme.SPACE_6)
		scroll.add_child(box)
		_tabs.add_child(scroll)
		_tab_boxes[tab_name] = box
		var index: int = _page_buttons.size()
		var btn: Button = UiTheme.button(tab_name, func() -> void:
			_tabs.current_tab = index
			_refresh_all())
		btn.toggle_mode = true
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.custom_minimum_size = Vector2(0, 32)
		UiTheme.flat(btn, 9)
		side.add_child(btn)
		_page_buttons.append(btn)
	_tabs.tab_changed.connect(func(i: int) -> void:
		if _tools != null and _tools.kind == WorldTools.Kind.DISASTER and TABS[i] != "Disasters":
			_tools.set_none()
		_refresh_all())
	_goal_box = PanelContainer.new()
	_goal_box.position = Vector2(66, UiTheme.WINDOW_TOP)
	_goal_box.visible = false
	_goal_label = UiTheme.label("", UiTheme.FONT_BODY)
	_goal_box.add_child(_goal_label)
	root.add_child(_goal_box)


## A method Callable becomes invalid when this panel is freed. A lambda
## capturing self can remain spuriously valid in Godot's listener list.
func _restyle() -> void:
	_panel.add_theme_stylebox_override("panel", UiTheme.window_box(UiTheme.SPACE_14))


func toggle() -> void:
	if _panel.visible:
		close()
		return
	_panel.visible = true
	opened.emit()
	_refresh_all()


## Opens the window on one of its pages, such as "Land".
func show_page(page_name: String) -> void:
	_tabs.current_tab = TABS.find(page_name)
	if not _panel.visible:
		toggle()
	else:
		_refresh_all()


func close() -> void:
	_panel.visible = false
	if _tools != null and _tools.is_active():
		_tools.set_none()
	_sync_overlay()


func _sync_overlay() -> void:
	if resource_view != null:
		resource_view.forced_on = _panel.visible and _tabs.current_tab == TABS.find("Resources")


func _process(delta: float) -> void:
	if _world == null:
		return
	_timer -= delta
	if _timer > 0.0:
		return
	_timer = 0.5
	var w: WeatherSystem = _world.wide.weather
	var alarm: String = ""
	var ev: Dictionary = _world.wide.disasters.active_event()
	if not ev.is_empty():
		var kind: String = str(DisasterSystem.KIND_NAMES[ev["kind"]])
		alarm = ("WARNING: %s in %d day(s)" % [kind, int(ev["warn_days"])]) if str(ev["phase"]) == "warning" else ("%s!" % kind)
	weather_changed.emit("%s, %s %d°C" % [w.season_name(), w.state_name().to_lower(), roundi(w.temperature)], alarm)
	_update_goals()
	if _rebuild_districts and _tabs.current_tab == TABS.find("Districts") and _panel.visible and not _district_name_has_focus():
		_rebuild_districts = false
		_fill_districts()


## A simulation refresh must not destroy a name field while the player is typing.
func _district_name_has_focus() -> bool:
	if not is_inside_tree():
		return false
	var focus: Control = get_viewport().gui_get_focus_owner()
	return focus is LineEdit and (_tab_boxes["Districts"] as Node).is_ancestor_of(focus)


func _update_goals() -> void:
	var sc: ScenarioSystem = _world.wide.scenario
	_goal_box.visible = sc.status == "playing" or sc.status == "won" or sc.status == "lost"
	if not _goal_box.visible:
		return
	var lines: PackedStringArray = PackedStringArray()
	lines.append("%s" % str(_world.wide.scenario_def.get("name", "Scenario")))
	if sc.status == "won":
		lines.append("YOU WON!")
	elif sc.status == "lost":
		lines.append("Time is up or the city went broke.")
	else:
		var left: int = sc.months_left(_world)
		lines.append("Time left: %d years %d months" % [left / 12, left % 12])
	for g: Dictionary in sc.goal_progress(_world):
		lines.append("%s %s  (%s of %s)" % ["[x]" if bool(g["done"]) else "[ ]", str(g["label"]), UiTheme.number(roundi(float(g["value"]))), UiTheme.number(roundi(float(g["target"])))])
	_goal_label.text = "\n".join(lines)


func _on_hint(text: String, ok: bool) -> void:
	_hint.text = text
	_hint.add_theme_color_override("font_color", UiTheme.TEXT if ok else UiTheme.BAD)


func _refresh_all() -> void:
	for i: int in range(_page_buttons.size()):
		_page_buttons[i].set_pressed_no_signal(i == _tabs.current_tab)
	_page_title.text = TABS[_tabs.current_tab]
	_resize_page()
	if _world == null:
		return
	_sync_overlay()
	for tab_name: String in TABS:
		match tab_name:
			"Land":
				_fill_land()
			"Districts":
				_fill_districts()
			"Look":
				_fill_look()
			"Sky":
				_fill_sky()
			"Disasters":
				_fill_disasters()
			"Resources":
				_fill_resources()
			"Trade":
				if _tabs.current_tab == TABS.find("Trade"):
					_fill_trade()
			"Research":
				if _tabs.current_tab == TABS.find("Research"):
					_fill_research()
			"Scenarios":
				_fill_scenarios()
			"Region":
				_fill_region()
			"Trophies":
				_fill_trophies()
			"Mods":
				_fill_mods()


func _fill_research() -> void:
	var box: VBoxContainer = _tab_boxes["Research"]
	_clear(box)
	var research: ResearchSystem = _world.research
	for branch: String in research.branches:
		var definition: Dictionary = research.branch_def(branch)
		_text(box, str(definition["name"]), UiTheme.TEXT, 16)
		_text(box, str(definition["text"]))
		if research.current_branch == branch:
			_text(box, "%d months left" % research.research_months_left, UiTheme.GOOD)
			var pause_reason: String = research.facility_problem(_world, branch)
			if not pause_reason.is_empty():
				_text(box, pause_reason, UiTheme.WARN)
		else:
			var problem: String = research.start_problem(_world, branch)
			var label: String = "Start research · %s · %d months · %d power" % [
				UiTheme.money(int(definition["cost"])), int(definition["months"]), research.power_needed(branch)]
			var button: Button = UiTheme.button(label if problem.is_empty() else problem, _start_research.bind(branch))
			button.disabled = not problem.is_empty()
			box.add_child(button)
		box.add_child(HSeparator.new())


func _start_research(branch: String) -> void:
	_world.command_bus.start_research(branch)
	_fill_research()


func _fill_look() -> void:
	var box: VBoxContainer = _tab_boxes["Look"] as VBoxContainer
	_clear(box)
	ThemePanel.fill(box, _world, _fill_look)


func _clear(box: VBoxContainer) -> void:
	for c: Node in box.get_children():
		box.remove_child(c)
		c.queue_free()


static func _price_note(drift: float) -> String:
	var percent: int = roundi((drift - 1.0) * 100.0)
	return "" if percent == 0 else " (%s %d%%)" % ["up" if percent > 0 else "down", absi(percent)]


func _text(box: VBoxContainer, text: String, color: Color = UiTheme.MUTED, size: int = 14) -> Label:
	var l: Label = UiTheme.label(text, size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(380, 0)
	box.add_child(l)
	return l


# ---------------------------------------------------------------- Land

func _fill_land() -> void:
	var box: VBoxContainer = _tab_boxes["Land"] as VBoxContainer
	_clear(box)
	_text(box, "Shape the land. It is free until you found the city (first road or zone), and costs money after that. Built-up land stays as it is.")
	var grid: GridContainer = GridContainer.new()
	grid.columns = 2
	box.add_child(grid)
	for i: int in range(TerrainTools.TOOL_NAMES.size()):
		var b: Button = UiTheme.button(TerrainTools.TOOL_NAMES[i], _pick_terrain.bind(i))
		b.custom_minimum_size = Vector2(185, 38)
		grid.add_child(b)
	var row: HBoxContainer = HBoxContainer.new()
	box.add_child(row)
	row.add_child(UiTheme.label("Brush size", UiTheme.FONT_BODY))
	var s: HSlider = HSlider.new()
	s.min_value = 1
	s.max_value = 8
	s.step = 1
	s.value = _radius
	s.custom_minimum_size = Vector2(200, 24)
	s.value_changed.connect(func(v: float) -> void:
		_radius = int(v)
		if _tools.kind == WorldTools.Kind.TERRAIN:
			_tools.use_terrain(_tools.terrain_tool, _radius))
	row.add_child(s)
	_text(box, "Rivers and slopes: press at one point, drag, and let go at the other. Press Esc or right-click to put the tool away.")
	_text(box, "Founded: %s" % ("yes, work costs money" if TerrainTools.is_founded(_world) else "not yet, work is free"), UiTheme.WARN if TerrainTools.is_founded(_world) else UiTheme.GOOD)
	box.add_child(UiTheme.button("Paint nature sanctuary", _tools.use_sanctuary.bind(true)))
	box.add_child(UiTheme.button("Remove sanctuary protection", _tools.use_sanctuary.bind(false)))



func _pick_terrain(tool_id: int) -> void:
	_tools.use_terrain(tool_id, _radius)


# ---------------------------------------------------------------- Districts

func _fill_districts() -> void:
	var box: VBoxContainer = _tab_boxes["Districts"] as VBoxContainer
	_clear(box)
	var d: DistrictsSystem = _world.wide.districts
	if rename_city.is_valid():
		_text(box, "City name", UiTheme.TEXT)
		var city_row: HBoxContainer = HBoxContainer.new()
		box.add_child(city_row)
		var city_edit: LineEdit = LineEdit.new()
		city_edit.name = "CityName"
		city_edit.text = _world.city_name
		city_edit.max_length = 48
		city_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		city_row.add_child(city_edit)
		var result: Label = _text(box, "Renaming saves the city under the new name; older saves are kept.", UiTheme.MUTED, 12)
		var apply_name: Callable = func() -> void:
			result.text = str(rename_city.call(city_edit.text))
			city_edit.text = _world.city_name
		var rename_button: Button = UiTheme.button("Rename city", apply_name)
		UiTheme.enable_keyboard(rename_button)
		city_row.add_child(rename_button)
		city_edit.text_submitted.connect(func(_words: String) -> void: apply_name.call())
		box.add_child(HSeparator.new())
	_text(box, "Create a district, then drag on the city map to mark its area. To change a name, type it and press Rename or Enter.")
	var create_row := HBoxContainer.new()
	box.add_child(create_row)
	var district_name := LineEdit.new()
	district_name.placeholder_text = "District name (optional)"
	district_name.add_theme_color_override("font_placeholder_color", UiTheme.MUTED)
	district_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	create_row.add_child(district_name)
	var create_and_paint := func() -> void:
		var id: int = d.create(district_name.text.strip_edges())
		if id <= 0:
			return
		_selected_district = id
		_district_view.set_overlay(true)
		_overlay_check.set_pressed_no_signal(true)
		_tools.use_district(id)
		_fill_districts()
	var create: Button = UiTheme.button("Create and paint", create_and_paint)
	create_row.add_child(create)
	district_name.text_submitted.connect(func(_text_value: String) -> void: create_and_paint.call())
	_overlay_check = CheckBox.new()
	_overlay_check.text = "Show district colours on the map"
	_overlay_check.button_pressed = _district_view.overlay_on
	_overlay_check.toggled.connect(func(on: bool) -> void: _district_view.set_overlay(on))
	box.add_child(_overlay_check)
	box.add_child(HSeparator.new())
	for id_v: Variant in d.districts.keys():
		var id: int = int(id_v)
		var info: Dictionary = d.districts[id] as Dictionary
		var row: HBoxContainer = HBoxContainer.new()
		var sw: ColorRect = ColorRect.new()
		sw.color = Color.from_string(str(info["color"]), Color.WHITE)
		sw.custom_minimum_size = Vector2(14, 14)
		row.add_child(sw)
		var name_edit: LineEdit = LineEdit.new()
		name_edit.name = "DistrictName%d" % id
		name_edit.text = str(info["name"])
		name_edit.custom_minimum_size = Vector2(100, 0)
		name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(name_edit)
		var rename: Button = UiTheme.button("Rename", func() -> void: _rename_district(id, name_edit))
		rename.name = "RenameDistrict%d" % id
		UiTheme.enable_keyboard(rename)
		row.add_child(rename)
		name_edit.text_submitted.connect(func(_text_value: String) -> void: _rename_district(id, name_edit))
		row.add_child(UiTheme.button("Paint", func() -> void:
			_selected_district = id
			_district_view.set_overlay(true)
			_tools.use_district(id)))
		row.add_child(UiTheme.button("Edit", func() -> void:
			_selected_district = id
			_fill_districts()))
		row.add_child(UiTheme.button("X", func() -> void:
			d.remove(id)
			_district_feedback.erase(id)
			if _selected_district == id:
				_selected_district = 0
			_fill_districts(), "Delete this district"))
		box.add_child(row)
		var feedback: Label = _text(box, _district_feedback_text(id), UiTheme.MUTED, 12)
		feedback.name = "DistrictFeedback%d" % id
	box.add_child(UiTheme.button("Erase paint", func() -> void: _tools.use_district(0)))
	if d.districts.has(_selected_district):
		_fill_district_editor(box, _selected_district)


func _district_feedback_text(id: int) -> String:
	var tiles: int = _world.wide.districts.tile_count(id)
	return "%d tiles%s" % [tiles, " · " + str(_district_feedback[id]) if _district_feedback.has(id) else ""]


func _rename_district(id: int, edit: LineEdit) -> void:
	var d: DistrictsSystem = _world.wide.districts
	if not d.districts.has(id):
		return
	if not d.rename(id, edit.text):
		_district_feedback[id] = "Enter a non-empty name."
	else:
		edit.text = str(d.districts[id]["name"])
		_district_feedback[id] = "Name saved."
		if id == _selected_district:
			var title: Label = _tab_boxes["Districts"].find_child("SelectedDistrictTitle", true, false) as Label
			if title != null:
				title.text = "Settings for %s" % edit.text
	var feedback: Label = _tab_boxes["Districts"].find_child("DistrictFeedback%d" % id, true, false) as Label
	if feedback != null:
		feedback.text = _district_feedback_text(id)


func _fill_district_editor(box: VBoxContainer, id: int) -> void:
	var d: DistrictsSystem = _world.wide.districts
	var info: Dictionary = d.districts[id] as Dictionary
	box.add_child(HSeparator.new())
	var title: Label = _text(box, "Settings for %s" % str(info["name"]), UiTheme.TEXT, 15)
	title.name = "SelectedDistrictTitle"
	d.update_areas(_world)
	var kind: OptionButton = OptionButton.new()
	for name: String in ["Ordinary", "Campus", "Park", "Industry area"]:
		kind.add_item(name)
	kind.select(DistrictsSystem.KINDS.find(str(info.get("kind", "ordinary"))))
	kind.item_selected.connect(func(i: int) -> void: d.set_kind(id, DistrictsSystem.KINDS[i]))
	var kind_row: HBoxContainer = HBoxContainer.new()
	kind_row.add_child(UiTheme.label("Area kind", UiTheme.FONT_BODY))
	kind_row.add_child(kind)
	box.add_child(kind_row)
	_text(box, d.area_description(id))
	var style: OptionButton = OptionButton.new()
	for s: String in DistrictsSystem.STYLES:
		style.add_item(CityThemes.theme_name(s) if CityThemes.is_theme(s) else s.capitalize())
	style.select(DistrictsSystem.STYLES.find(str(info["style"])))
	style.item_selected.connect(func(i: int) -> void: d.set_style(id, DistrictsSystem.STYLES[i]))
	var r1: HBoxContainer = HBoxContainer.new()
	r1.add_child(UiTheme.label("Building look  ", UiTheme.FONT_BODY))
	r1.add_child(style)
	box.add_child(r1)
	var dens: OptionButton = OptionButton.new()
	for n: String in ["Low only", "Up to medium", "Any height"]:
		dens.add_item(n)
	dens.select(int(info["max_density"]) - 1)
	dens.item_selected.connect(func(i: int) -> void: d.set_max_density(id, i + 1))
	var r2: HBoxContainer = HBoxContainer.new()
	r2.add_child(UiTheme.label("Height limit  ", UiTheme.FONT_BODY))
	r2.add_child(dens)
	box.add_child(r2)
	var tax: HSlider = HSlider.new()
	tax.min_value = -5
	tax.max_value = 5
	tax.step = 1
	tax.value = float(info["tax_mod"])
	tax.custom_minimum_size = Vector2(150, 20)
	var tax_label: Label = UiTheme.label("Tax %+d%%" % int(info["tax_mod"]), UiTheme.FONT_BODY)
	tax.value_changed.connect(func(v: float) -> void:
		d.set_tax_mod(id, v)
		tax_label.text = "Tax %+d%%" % int(v))
	var r3: HBoxContainer = HBoxContainer.new()
	r3.add_child(tax_label)
	r3.add_child(tax)
	box.add_child(r3)
	for pid: String in DistrictsSystem.POLICIES.keys():
		var p: Dictionary = DistrictsSystem.POLICIES[pid] as Dictionary
		var cb: CheckBox = CheckBox.new()
		cb.text = "%s ($%d/month): %s" % [str(p["name"]), int(p["cost"]), str(p["text"])]
		cb.button_pressed = d.has_policy(id, pid)
		cb.toggled.connect(func(_on: bool) -> void: d.toggle_policy(id, pid))
		box.add_child(cb)


# ---------------------------------------------------------------- Sky

func _fill_resources() -> void:
	var box: VBoxContainer = _tab_boxes["Resources"] as VBoxContainer
	_clear(box)
	var dep: ResourceSystem = _world.deposits
	var outlets: int = _world.neighbours.roads_out + _world.wide.region_bonus
	_text(box, "Coal, oil, ore and fertile land lie in the ground (shown while this tab is open). Find mines and wells under Utilities → Mines & Wells, and farms under Zones → Industry. Coal and oil plants burn your own stock; whatever they are short of is bought at once at a higher price. Steel mills, plastics plants and electronics factories turn the stock into goods, and the futuristic buildings are built from them.", UiTheme.MUTED, 13)
	_text(box, "Roads to neighbours and partner towns: %d. Selling is %s." % [outlets, "poor: nobody to ship to" if outlets <= 0 else "better the more you have"], UiTheme.TEXT, 14)
	for k: String in ResourceSystem.STOCKS:
		var kind: String = k
		box.add_child(HSeparator.new())
		var title: String = String(ResourceSystem.PRODUCT[kind]).capitalize()
		var ground: String = ("   (%s)" % (UiTheme.number(dep.total(kind)) + " left in the ground" if ResourceSystem.runs_out(_world, kind) else "never runs out")) if ResourceSystem.KINDS.has(kind) else ("   (made in plants)" if ResourceSystem.GOODS.has(kind) else "   (from oil wells)")
		var room: int = dep.market_room(_world, kind)
		if room < (1 << 30):
			_text(box, "The towns next door buy up to %s %s a month." % [UiTheme.number(room), String(ResourceSystem.PRODUCT[kind]).to_lower()], UiTheme.MUTED, 13)
		_text(box, "%s: %s in stock, %+d last month, worth %s each%s" % [title, UiTheme.number(int(dep.stock[kind])), int(dep.made_last[kind]) - int(dep.sold_last[kind]), UiTheme.money(roundi(dep.price(_world, kind))) + _price_note(dep.price_drift(kind)), ground], UiTheme.TEXT, 14)
		var row: HBoxContainer = HBoxContainer.new()
		var mode: OptionButton = OptionButton.new()
		mode.add_item("Do not sell")
		mode.add_item("Sell extra, keep %d" % ResourceSystem.RESERVE)
		mode.add_item("Sell everything")
		mode.select(ResourceSystem.SELL_MODES.find(str(dep.sell_mode[kind])))
		mode.item_selected.connect(func(i: int) -> void: dep.set_sell_mode(kind, ResourceSystem.SELL_MODES[i]))
		row.add_child(mode)
		var now_btn: Button = UiTheme.button("Sell all now", func() -> void:
			dep.sell(_world, kind, int(dep.stock[kind]))
			_fill_resources(), "Sell the whole stock at today's price")
		row.add_child(now_btn)
		box.add_child(row)
	box.add_child(HSeparator.new())
	_text(box, "Last month: sales %s, fuel bought %s, mines and farms cost %s to run, fuel from your own stock was worth %s." % [UiTheme.money(dep.income_last), UiTheme.money(dep.fuel_bought_last), UiTheme.money(dep.upkeep_last), UiTheme.money(dep.fuel_saved_last)], UiTheme.TEXT, 13)


## Find the busiest recorded road segment actually used by a freight trip.
## Rail delays and individual goods arrival counts are not simulated.
static func freight_bottleneck(world: SimWorld) -> Dictionary:
	var graph: RoadGraph = world.road_graph
	var best: Dictionary = {}
	var seen: Dictionary = {}
	var ratio: float = 1.0
	for trip: Dictionary in world.traffic.trip_paths:
		if not bool(trip.get("truck", false)):
			continue
		for tile: Vector2i in trip["tiles"]:
			var edge: int = graph.get_edge_for_tile(tile)
			if edge < 0 or edge >= graph.edges.size() or seen.has(edge):
				continue
			seen[edge] = true
			var capacity: float = float(graph.edges[edge].get("capacity", 0.0)) * graph.capacity_mult
			if capacity <= 0.0:
				continue
			var load_ratio: float = float(world.traffic.edge_volumes.get(edge, 0.0)) / capacity
			if load_ratio > ratio:
				ratio = load_ratio
				best = {"tile": tile, "ratio": ratio}
	return best


func _fill_trade() -> void:
	var box: VBoxContainer = _tab_boxes["Trade"] as VBoxContainer
	_clear(box)
	var dep: ResourceSystem = _world.deposits
	_text(box, "Exports and imports", UiTheme.TEXT, 17)
	_text(box, "Recorded sales and plant fuel purchases; prices are today's market rates.", UiTheme.MUTED, 13)
	_text(box, "Sales: %s  •  Fuel purchases: %s" % [UiTheme.money(dep.income_last), UiTheme.money(dep.fuel_bought_last)], UiTheme.TEXT)
	for kind: String in ResourceSystem.STOCKS:
		var name_text: String = str(ResourceSystem.PRODUCT[kind]).capitalize()
		_text(box, "%s: %s sold • %s each today" % [name_text, UiTheme.number(int(dep.sold_last.get(kind, 0))), UiTheme.money(roundi(dep.price(_world, kind)))], UiTheme.TEXT, 13)
		if int(dep.fuel_units_last.get(kind, 0)) > 0:
			_text(box, "  Bought and consumed: %s • paid %s" % [UiTheme.number(int(dep.fuel_units_last[kind])), UiTheme.money(int(dep.fuel_cost_last.get(kind, 0)))], UiTheme.MUTED, 13)
	if not dep.fuel_records_available:
		_text(box, "Fuel quantities will be recorded after the next monthly settlement.", UiTheme.MUTED, 13)
	_text(box, "Industry input arrivals are not counted separately. Sold units are transactions, not measured deliveries.", UiTheme.MUTED, 13)
	box.add_child(UiTheme.button("Manage resource sales", func() -> void: show_page("Resources")))
	box.add_child(HSeparator.new())
	_text(box, "Neighbour contracts (current)", UiTheme.TEXT, 17)
	for kind: String in NeighbourSystem.DEALS:
		var deal: Dictionary = NeighbourSystem.DEALS[kind]
		_text(box, "%s: %s units • %s per %d" % [deal["label"], UiTheme.number(_world.neighbours.units(kind)), UiTheme.money(absi(int(deal["price"]))), int(deal["unit"])], UiTheme.TEXT, 13)
	box.add_child(UiTheme.button("Manage neighbour contracts", func() -> void: show_page("Region")))
	_text(box, "Resource contracts: last recorded settlement", UiTheme.TEXT, 17)
	var deliveries: Array[Dictionary] = _world.neighbours.resource_delivery_rows()
	if deliveries.is_empty():
		_text(box, "No resource contract deliveries recorded yet. Run a month with active contracts.", UiTheme.MUTED, 13)
	for row: Dictionary in deliveries:
		_text(box, "%s %s · %s: %s of %s delivered · %s per unit (%s) · %s %s" % [
			str(row["direction"]), str(row["good"]).capitalize(), row["neighbour"],
			UiTheme.number(int(row["delivered"])), UiTheme.number(int(row["contracted"])),
			UiTheme.money(int(row["unit_cost"])), "fixed" if int(row["locked_price"]) > 0 else "market",
			"received" if row["direction"] == "Export" else "paid", UiTheme.money(int(row["paid"]))], UiTheme.TEXT, 13)
	for blocker_v: Variant in _world.neighbours.last_trade_traffic_report.get("blockers", []):
		if blocker_v is Dictionary:
			var sentence: String = str((blocker_v as Dictionary).get("sentence", ""))
			if not sentence.is_empty():
				_text(box, sentence, UiTheme.MUTED, 13)
	box.add_child(HSeparator.new())
	_text(box, "Freight connections", UiTheme.TEXT, 17)
	_text(box, "Road exits: %d • Truck trips/day: %s" % [_world.neighbours.roads_out, UiTheme.number(roundi(_world.traffic.truck_trips))], UiTheme.TEXT, 13)
	_text(box, "Road freight delay index: %d%%" % roundi(_world.traffic.freight_late * 100.0), UiTheme.TEXT, 13)
	var busiest: Dictionary = freight_bottleneck(_world)
	if busiest.is_empty():
		_text(box, "No overloaded segment on recorded freight routes.", UiTheme.MUTED, 13)
	else:
		var tile: Vector2i = busiest["tile"]
		_text(box, "Busiest freight road: tile %d, %d (%d%% of capacity)." % [tile.x, tile.y, roundi(float(busiest["ratio"]) * 100.0)], UiTheme.TEXT, 13)
	_text(box, "Rail freight: %s. Rail delivery delay is not measured." % ("connected to a neighbour" if Freight.road_share(_world) < 1.0 else "no neighbour train line"), UiTheme.MUTED, 13)


func _fill_sky() -> void:
	var box: VBoxContainer = _tab_boxes["Sky"] as VBoxContainer
	_clear(box)
	var w: WeatherSystem = _world.wide.weather
	_text(box, "%s, %s, %d°C. Snow on the ground: %d%%." % [w.season_name(), w.state_name(), roundi(w.temperature), roundi(w.snow_cover * 100.0)], UiTheme.TEXT, 16)
	var cb: CheckBox = CheckBox.new()
	cb.text = "Weather and seasons"
	cb.button_pressed = w.enabled
	cb.toggled.connect(func(on: bool) -> void:
		w.enabled = on
		_weather_view.enabled = on)
	box.add_child(cb)
	var rain_q: CheckBox = CheckBox.new()
	rain_q.text = "Fewer raindrops (for slower computers)"
	rain_q.button_pressed = _weather_view.particle_quality < 2
	rain_q.toggled.connect(func(on: bool) -> void: _weather_view.particle_quality = 1 if on else 2)
	box.add_child(rain_q)
	box.add_child(HSeparator.new())
	box.add_child(UiTheme.button("Disasters · frequency and practice", show_page.bind("Disasters")))


## Keep the main choices above the fold where there is room, without covering the build dock.
func _resize_page() -> void:
	if _tabs == null or _panel == null:
		return
	var height: float = get_viewport().get_visible_rect().size.y if is_inside_tree() else 720.0
	# The long trade report should show transactions and freight information
	# together on large screens; on laptops its existing scroll remains.
	var limit: float = height - UiTheme.DESK_HEIGHT - UiTheme.SCREEN_EDGE
	var page: String = TABS[_tabs.current_tab]
	var bottom: float = 540.0
	if page == "Disasters":
		bottom = minf(limit, 720.0)
	elif page == "Trade":
		bottom = limit
	_panel.offset_bottom = maxf(540.0, bottom)


func _refresh_disasters_if_open() -> void:
	if _panel.visible and _tabs.current_tab == TABS.find("Disasters"):
		_fill_disasters()


func _fill_disasters() -> void:
	var box: VBoxContainer = _tab_boxes["Disasters"] as VBoxContainer
	_clear(box)
	var system: DisasterSystem = _world.wide.disasters
	_text(box, "Natural disasters", UiTheme.TEXT, 16)
	_text(box, "Random disasters need at least 250 people. Fire stations and hospitals lower the damage; crews and relief help afterwards.")

	var freq: OptionButton = OptionButton.new()
	for n: String in DisasterSystem.FREQUENCY_NAMES:
		freq.add_item(n)
	freq.select(system.frequency)
	freq.item_selected.connect(func(i: int) -> void: _world.wide.disasters.frequency = i)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_child(UiTheme.label("How often  ", UiTheme.FONT_BODY))
	row.add_child(freq)
	box.add_child(row)
	box.add_child(HSeparator.new())
	_text(box, "Start a disaster", UiTheme.TEXT, 16)
	_text(box, "Practice affects this real city. Select a disaster and its size, then choose a place on the map or let the game pick one.", UiTheme.WARN)
	var picker: OptionButton = OptionButton.new()
	for kind: String in DisasterSystem.KINDS:
		picker.add_item(str(DisasterSystem.KIND_NAMES[kind]))
	picker.select(DisasterSystem.KINDS.find(_disaster_kind))
	picker.custom_minimum_size.y = 36
	picker.item_selected.connect(func(index: int) -> void:
		_tools.set_none()
		_disaster_kind = DisasterSystem.KINDS[index]
		_fill_disasters())
	box.add_child(picker)
	if _disaster_sizes.has(_disaster_kind):
		var size_name: String = "Crater radius" if _disaster_kind == "meteor" else ("Initial fire radius" if _disaster_kind == "fire" else "Affected radius")
		var size_label: Label = _text(box, "%s: %d tiles" % [size_name, int(_disaster_sizes[_disaster_kind])], UiTheme.TEXT)
		var size: HSlider = HSlider.new()
		size.min_value = 1
		size.max_value = DisasterSystem.MAX_RADIUS
		size.step = 1
		size.value = float(_disaster_sizes[_disaster_kind])
		size.custom_minimum_size.y = 28
		size.value_changed.connect(func(value: float) -> void:
			_tools.set_none()
			_disaster_sizes[_disaster_kind] = int(value)
			size_label.text = "%s: %d tiles" % [size_name, int(value)])
		box.add_child(size)
		if _disaster_kind in ["meteor", "fire"]:
			_text(box, "Fire can spread beyond the initial area.", UiTheme.MUTED, 13)
	if _disaster_kind == "earthquake":
		var magnitude_label: Label = _text(box, "Strength: %.1f" % _disaster_magnitude, UiTheme.TEXT)
		var magnitude: HSlider = HSlider.new()
		magnitude.min_value = DisasterSystem.MIN_MAGNITUDE
		magnitude.max_value = DisasterSystem.MAX_MAGNITUDE
		magnitude.step = 0.5
		magnitude.value = _disaster_magnitude
		magnitude.custom_minimum_size.y = 28
		magnitude.value_changed.connect(func(value: float) -> void:
			_tools.set_none()
			_disaster_magnitude = value
			magnitude_label.text = "Strength: %.1f" % value)
		box.add_child(magnitude)
	var busy: bool = not system.events.is_empty()
	if _disaster_kind != "flood":
		var target: Button = UiTheme.button("Choose place on map", _pick_disaster)
		target.disabled = busy
		box.add_child(target)
	else:
		_text(box, "Floods spread from the water across low land; they do not have a chosen impact point.")
	var random: Button = UiTheme.button("Start at random place" if _disaster_kind != "flood" else "Start flood now", _start_random_disaster)
	random.disabled = busy or _world.buildings.is_empty()
	box.add_child(random)
	var cancel: Button = UiTheme.button("Cancel map selection", func() -> void:
		_tools.set_none()
		if is_instance_valid(_disaster_notice):
			_disaster_notice.text = "Selection cancelled. No disaster started.")
	box.add_child(cancel)
	_disaster_notice = _text(box, "A disaster is already underway." if busy else "Choose a place, then click the highlighted land to start. Esc or right-click cancels.", UiTheme.MUTED)
	var hist: Array[Dictionary] = _world.wide.disasters.history
	if not hist.is_empty():
		box.add_child(HSeparator.new())
		for i: int in range(hist.size() - 1, maxi(-1, hist.size() - 6), -1):
			var h: Dictionary = hist[i]
			_text(box, "%s: %d lost, %d damaged, cost the city %s" % [str(h["name"]), int(h["lost"]), int(h["damaged"]), UiTheme.money(maxi(0, int(h.get("cost", 0)) - int(h["relief"])) + int(h.get("repairs", 0)))], UiTheme.MUTED, 13)


func _pick_disaster() -> void:
	_tools.use_disaster(_disaster_kind, int(_disaster_sizes.get(_disaster_kind, 1)), _disaster_magnitude)
	_disaster_notice.text = "Click the highlighted land to start. Esc or right-click cancels."


func _start_random_disaster() -> void:
	_tools.set_none()
	_world.command_bus.schedule_disaster(_disaster_kind, Vector2i(-1, -1), int(_disaster_sizes.get(_disaster_kind, -1)), _disaster_magnitude)
	_fill_disasters()


# ---------------------------------------------------------------- Scenarios

func _fill_scenarios() -> void:
	var box: VBoxContainer = _tab_boxes["Scenarios"] as VBoxContainer
	_clear(box)
	var sc: ScenarioSystem = _world.wide.scenario
	if not sc.active_id.is_empty():
		_text(box, "Playing: %s (%s)" % [str(_world.wide.scenario_def.get("name", "")), sc.status], UiTheme.GOOD, 15)
	_text(box, "A scenario starts a new city with goals and a time limit. Your current city is saved first.")
	var all: Array[Dictionary] = ScenarioSystem.load_all()
	for extra: Dictionary in ModLoader.scenarios():
		all.append(extra)
	for def: Dictionary in all:
		box.add_child(HSeparator.new())
		_text(box, "%s  ·  %s" % [str(def["name"]), str(def.get("difficulty", ""))], UiTheme.TEXT, 15)
		_text(box, str(def.get("text", "")), UiTheme.MUTED, 13)
		for g_v: Variant in (def["goals"] as Array):
			_text(box, "• " + str((g_v as Dictionary)["label"]), UiTheme.MUTED, 13)
		_text(box, "Time: %d years" % (int(def.get("time_limit_months", 0)) / 12), UiTheme.MUTED, 13)
		box.add_child(UiTheme.button("Start this scenario", func() -> void: scenario_requested.emit(def)))


# ---------------------------------------------------------------- Region

func _fill_region() -> void:
	var box: VBoxContainer = _tab_boxes["Region" ] as VBoxContainer
	_clear(box)
	_text(box, "Your city is one of many on a shared landscape. Open the map to see them and move between them.")
	box.add_child(UiTheme.button("Open the region map", func() -> void:
		close()
		region_requested.emit()))
	box.add_child(HSeparator.new())
	var n: NeighbourSystem = _world.neighbours
	if n.connected.is_empty():
		_text(box, "No neighbour is connected yet. Build a road to the edge of the map to trade with the city next door.", UiTheme.WARN)
		_fill_buy_connections(box)
		return
	_text(box, "Connected by road: %s" % ", ".join(n.connected.map(func(s: String) -> String: return "%s (%s)" % [str(n.city_names.get(s, s)), s])), UiTheme.GOOD)
	var wide: WideWorld = _world.wide
	_text(box, "Commuter contracts: each unit is %d workers. Send workers out when you have no jobs for them; take workers in when companies need more. Last month: %s" % [WideWorld.COMMUTE_UNIT, UiTheme.money(wide.last_commute_net)])
	var out_spin: SpinBox = SpinBox.new()
	out_spin.min_value = 0
	out_spin.max_value = WideWorld.MAX_COMMUTE
	out_spin.value = wide.commute_out
	out_spin.prefix = "Send out  "
	var in_spin: SpinBox = SpinBox.new()
	in_spin.min_value = 0
	in_spin.max_value = WideWorld.MAX_COMMUTE
	in_spin.value = wide.commute_in
	in_spin.prefix = "Take in  "
	out_spin.value_changed.connect(func(v: float) -> void: wide.set_commuters(_world, int(v), wide.commute_in))
	in_spin.value_changed.connect(func(v: float) -> void: wide.set_commuters(_world, wide.commute_out, int(v)))
	box.add_child(out_spin)
	box.add_child(in_spin)
	_text(box, "Power, water and garbage deals are in City Hall.", UiTheme.MUTED, 13)
	box.add_child(HSeparator.new())
	_text(box, "Who trades with whom", UiTheme.ACCENT, 15)
	var lines: Array[String] = wide.trade_lines(_world)
	if lines.is_empty():
		_text(box, "Nothing is traded yet. Deals, commuters, sales of coal and oil and visitors show up here.", UiTheme.MUTED, 13)
	for line: String in lines:
		_text(box, "·  " + line, UiTheme.TEXT, 13)
	_fill_buy_connections(box)


var _conn_kind: String = "highway"
var _conn_side: String = ""


func _fill_buy_connections(box: VBoxContainer) -> void:
	box.add_child(HSeparator.new())
	_text(box, "Buy another connection", UiTheme.ACCENT, 15)
	_text(box, "Pick a highway or railway and a map edge to see the route and price before you pay.", UiTheme.MUTED, 13)
	var kind_row: HBoxContainer = HBoxContainer.new()
	for k: String in NeighbourSystem.CONNECTION_KINDS:
		var chosen_k: String = k
		var label: String = "Highway" if k == "highway" else "Railway"
		var kb: Button = UiTheme.button(label, func() -> void:
			_conn_kind = chosen_k
			_fill_region())
		kb.toggle_mode = true
		kb.button_pressed = _conn_kind == k
		kind_row.add_child(kb)
	box.add_child(kind_row)
	var edge_row: HBoxContainer = HBoxContainer.new()
	for s: String in NeighbourSystem.SIDES:
		var chosen_s: String = s
		var eb: Button = UiTheme.button(s.capitalize(), func() -> void:
			_conn_side = chosen_s
			_fill_region())
		eb.toggle_mode = true
		eb.button_pressed = _conn_side == s
		edge_row.add_child(eb)
	box.add_child(edge_row)
	if _conn_side.is_empty():
		return
	var plan: Dictionary = _world.neighbours.preview_connection(_world, _conn_kind, _conn_side)
	var path: Array = plan.get("path", []) as Array
	var price: int = int(plan.get("price", 0))
	var bridges: int = int(plan.get("bridges", 0))
	var problem: String = str(plan.get("problem", ""))
	if not path.is_empty():
		var start_t: Vector2i = path[0] as Vector2i
		var end_t: Vector2i = path[path.size() - 1] as Vector2i
		var bridge_note: String = " (%d bridge tiles)" % bridges if bridges > 0 else ""
		_text(box, "Route: %s edge (%d,%d) to (%d,%d), %d tiles%s. Price: %s." % [_conn_side, start_t.x, start_t.y, end_t.x, end_t.y, path.size(), bridge_note, UiTheme.money(price)], UiTheme.TEXT, 13)
	if not problem.is_empty():
		_text(box, problem, UiTheme.WARN, 13)
	var pay_btn: Button = UiTheme.button("Pay %s and build" % UiTheme.money(price), func() -> void:
		if _world.command_bus.buy_connection(_conn_kind, _conn_side):
			_conn_side = ""
		_fill_region())
	pay_btn.disabled = not bool(plan.get("ok", false))
	box.add_child(pay_btn)


# ---------------------------------------------------------------- Trophies

func _fill_trophies() -> void:
	var box: VBoxContainer = _tab_boxes["Trophies"] as VBoxContainer
	_clear(box)
	var a: AchievementSystem = _world.wide.achievements
	if _world.cheats.has_used():
		_text(box, "New achievements are permanently disabled in this city because a cheat was used. Previously earned trophies stay.", UiTheme.WARN)
	var have: int = 0
	for d: Dictionary in a.defs:
		have += 1 if a.is_unlocked(str(d["id"])) else 0
	_text(box, "%d of %d earned" % [have, a.defs.size()], UiTheme.TEXT, 16)
	for d: Dictionary in a.defs:
		var got: bool = a.is_unlocked(str(d["id"]))
		_text(box, "%s %s: %s" % ["[x]" if got else "[ ]", str(d["name"]), str(d["text"])], UiTheme.GOOD if got else UiTheme.MUTED, 13)


# ---------------------------------------------------------------- Mods

func _fill_mods() -> void:
	var box: VBoxContainer = _tab_boxes["Mods"] as VBoxContainer
	_clear(box)
	_text(box, "Mods add buildings, rules, colours and scenarios. Switch them on or off in the start menu, under Mods.")
	var on: Array[Dictionary] = ModLoader.list_mods().filter(func(m: Dictionary) -> bool: return bool(m["enabled"]))
	if on.is_empty():
		_text(box, "No mod is on.", UiTheme.MUTED, 13)
	for m: Dictionary in on:
		_text(box, "%s %s by %s: %s" % [str(m["name"]), str(m["version"]), str(m["author"]), str(m["description"])], UiTheme.TEXT, 13)
	for e: String in ModLoader.errors:
		_text(box, e, UiTheme.BAD, 12)

## The window that WindowKeeper opens and closes one at a time.
func get_window_control() -> Control:
	return _panel
