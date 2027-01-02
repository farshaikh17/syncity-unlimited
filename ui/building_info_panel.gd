class_name BuildingInfoPanel
extends CanvasLayer
## Details of the building that was clicked: who uses it, how good the place is, what is wrong and what to do about it.

signal route_changed(tiles: Array)
signal tool_wanted(label: String)
signal lanes_wanted(node: Vector2i)

var _sim_world: SimWorld
var _panel: PanelContainer
var _title_label: Label
var _body_label: Label
var _facts: GridContainer
var _width: float = 320.0
var _farm_options: VBoxContainer
var _farm_choice: OptionButton
var _farm_stage: Label
var _stop_label: Label
var _picture: CardPicture
var _rows: GridContainer
var _likes_box: VBoxContainer
var _dislikes_box: VBoxContainer
var _problem_label: Label
var _growth_box: VBoxContainer
var _growth_reason: Label
var _growth_action: Label
var _detail_scroll: ScrollContainer
var _detail_content: VBoxContainer
var _header: HBoxContainer
var _extensions: ExtensionList
var _extension_view: ExtensionView
var _road_actions: RoadActions
var _details: Button
var _details_tile: Vector2i = Vector2i(-1, -1)
var _selected_tile: Vector2i = Vector2i(-1, -1)
var _controller: ToolController


func setup(p_world: SimWorld, p_controller: ToolController, p_extension_view: ExtensionView = null) -> void:
	_extension_view = p_extension_view
	_sim_world = p_world
	_controller = p_controller
	_build_ui()
	if is_instance_valid(_extension_view):
		_extension_view.preview_avoid = _panel
	_hide()
	if not p_controller.tile_clicked.is_connected(inspect_tile):
		p_controller.tile_clicked.connect(inspect_tile)
	_sim_world.month_passed.connect(func(_m: int, _t: int) -> void:
		if _panel.visible and _selected_tile.x >= 0:
			inspect_tile(_selected_tile)
	)


func inspect_tile(tile: Vector2i) -> void:
	if _sim_world == null or _panel == null:
		return
	if _inspect_public_building(tile):
		_show_stop(tile)
		return
	var q: Dictionary = Query.at(_sim_world, tile)
	if int(q["kind"]) == Query.Kind.NONE:
		if not _sim_world.transit.stop_report(_sim_world, tile).is_empty() or _sim_world.transit.pending_stops.has(tile):
			_show(tile, "Transport stop")
			_picture.visible = false
			_problem_label.visible = false
			_fill_rows([])
			_fill_factors(_likes_box, "", [], UiTheme.GOOD)
			_fill_factors(_dislikes_box, "", [], UiTheme.BAD)
			_show_stop(tile)
			route_changed.emit([])
		else:
			_hide()
		return
	_show(tile, str(q["title"]))
	_show_farm(tile)
	_show_stop(tile)
	if int(q["kind"]) == Query.Kind.ROAD:
		_show_road(tile, q)
		return
	_picture.visible = int(q["kind"]) == Query.Kind.BUILDING
	if _picture.visible:
		_picture.show_id("zone_%d" % int(_sim_world.zone_layer.get_value(tile.x, tile.y)), bool(q["abandoned"]))
	_fill_rows(q["rows"] as Array)
	_fill_factors(_likes_box, "What people like here", q["likes"] as Array, UiTheme.GOOD)
	_fill_factors(_dislikes_box, "What people dislike here", q["dislikes"] as Array, UiTheme.BAD)
	_problem_label.text = str(q["verdict"])
	_problem_label.visible = true
	_problem_label.add_theme_color_override("font_color", UiTheme.GOOD if bool(q["verdict_ok"]) else UiTheme.WARN)
	var growth: Dictionary = q.get("growth", {})
	_growth_box.visible = not growth.is_empty()
	if _growth_box.visible:
		# The old generic all-clear was less specific than the real growth gates.
		if _problem_label.text.begins_with("Everything needed is here"):
			_problem_label.visible = false
		_growth_reason.text = str(growth["reason"])
		_growth_reason.add_theme_color_override("font_color", UiTheme.GOOD if bool(growth["ok"]) else UiTheme.WARN)
		_growth_action.text = "What you can do: " + str(growth["action"])
	route_changed.emit(q["route"] as Array)


func _fill_rows(rows: Array) -> void:
	_clear_rows(_rows)
	for r_v: Variant in rows:
		var r: Dictionary = r_v as Dictionary
		_add_fact(_rows, str(r["label"]), str(r["value"]), r["color"] as Color)


func _fill_factors(box: VBoxContainer, heading: String, factors: Array, color: Color) -> void:
	for c: Node in box.get_children():
		box.remove_child(c)
		c.queue_free()
	box.visible = not factors.is_empty()
	if factors.is_empty():
		return
	box.add_child(UiTheme.label(heading, UiTheme.FONT_SMALL, color))
	for f_v: Variant in factors:
		var f: Dictionary = f_v as Dictionary
		var row: HBoxContainer = HBoxContainer.new()
		var l: Label = UiTheme.label(str(f["text"]), UiTheme.FONT_BODY)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.custom_minimum_size = Vector2(220, 0)
		row.add_child(l)
		var points: Label = UiTheme.label("%+d" % roundi(float(f["points"])), UiTheme.FONT_BODY, color)
		points.theme_type_variation = &"PremiumNumbers"
		points.add_theme_color_override("font_color", color)
		row.add_child(points)
		box.add_child(row)


## A road offers its changes first; the numbers wait behind "Road details".
func _show_road(tile: Vector2i, q: Dictionary) -> void:
	_picture.visible = false
	_fill_rows(q["rows"] as Array)
	_fill_factors(_likes_box, "", [], UiTheme.GOOD)
	_fill_factors(_dislikes_box, "", [], UiTheme.BAD)
	_problem_label.text = str(q["verdict"])
	_problem_label.visible = true
	_problem_label.add_theme_color_override("font_color", UiTheme.GOOD if bool(q["verdict_ok"]) else UiTheme.WARN)
	_rows.visible = _details_tile == tile
	_details.visible = not _rows.visible
	_road_actions.show_for(_sim_world, tile)
	route_changed.emit(q["route"] as Array)


## "Label: value" lines become rows with the value on the right; sentences stay as text above them.
func _show_facts(text: String) -> void:
	var sentences: PackedStringArray = []
	var rows: Array[PackedStringArray] = []
	for line: String in text.split("\n", false):
		var at: int = line.find(": ")
		if at > 0 and at <= 24:
			rows.append(PackedStringArray([line.left(at), line.substr(at + 2)]))
		else:
			sentences.append(line)
	_body_label.text = "\n".join(sentences)
	_body_label.visible = not sentences.is_empty()
	for row: PackedStringArray in rows:
		_add_fact(_facts, row[0], row[1], UiTheme.TEXT)
	_facts.visible = not rows.is_empty()


## One aligned row: a quiet name on the left, its value on the right.
func _add_fact(grid: GridContainer, title: String, value: String, color: Color) -> void:
	var name_label: Label = UiTheme.label(title, UiTheme.FONT_BODY, UiTheme.MUTED)
	name_label.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	grid.add_child(name_label)
	var value_label: Label = UiTheme.label(value, UiTheme.FONT_BODY, color)
	value_label.theme_type_variation = &"PremiumNumbers"
	value_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	value_label.custom_minimum_size = Vector2(120, 0)
	grid.add_child(value_label)


func _clear_rows(grid: GridContainer) -> void:
	for c: Node in grid.get_children():
		grid.remove_child(c)
		c.queue_free()


## Plants and services have running costs instead of residents.
func _inspect_public_building(tile: Vector2i) -> bool:
	var i: int = tile.y * _sim_world.width + tile.x
	if i < 0 or i >= _sim_world.tile_to_building.size():
		return false
	var uid: int = _sim_world.utilities.tile_to_utility[i]
	var sid: int = _sim_world.services.tile_to_service[i]
	var def: Dictionary = {}
	var def_id: String = ""
	if uid >= 0:
		def_id = str((_sim_world.utilities.utility_buildings[uid] as Dictionary)["def_id"])
		def = _sim_world.utilities.get_def(def_id)
	elif sid >= 0:
		def_id = str((_sim_world.services.service_buildings[sid] as Dictionary)["def_id"])
		def = _sim_world.services.get_def(def_id)
	else:
		return false
	_show(tile, str(def.get("name", "")))
	_show_farm(tile)
	_body_label.visible = true
	_picture.show_id(def_id)
	_picture.visible = _picture.has_picture()
	_fill_rows([])
	_fill_factors(_likes_box, "", [], UiTheme.GOOD)
	_fill_factors(_dislikes_box, "", [], UiTheme.BAD)
	route_changed.emit([])
	var building: Dictionary = Extensions.building_at(_sim_world, tile)
	_show_facts(_public_text(def, building))
	_problem_label.text = "Damaged by a disaster. Repairs are pending." if building.has("broken") else ""
	_problem_label.add_theme_color_override("font_color", UiTheme.WARN)
	_problem_label.visible = not _problem_label.text.is_empty()
	_extensions.show_for(_sim_world, tile)
	if _controller != null:
		_controller.show_reach_of(tile)
	return true


func _show_farm(tile: Vector2i) -> void:
	var site: Dictionary = LivingFarms.farm_at(_sim_world, tile)
	if site.is_empty():
		return
	_farm_options.visible = true
	var type: String = str(site.get("farm_type", ""))
	_farm_choice.select(0)
	for index: int in range(1, _farm_choice.item_count):
		if str(_farm_choice.get_item_metadata(index)) == type:
			_farm_choice.select(index)
			break
	_farm_stage.text = "Season: %s. Farms use the shared crop market." % LivingFarms.stage_name(LivingFarms.stage_for_type(_sim_world, type)).capitalize()
	if type in ["vineyard", "dairy"]:
		_farm_stage.text += " This type uses the general farm season for now."


## Public buildings don't grow like zoned lots. Report purchased upgrades, construction
## status and the economic values the simulation actually knows, before any type-specific rows.
static func public_summary(world: SimWorld, def: Dictionary, building: Dictionary) -> PackedStringArray:
	var lines: PackedStringArray = []
	var kind: String = str(def.get("kind", ""))
	var category: String = str(def.get("category", ""))
	var purposes: Dictionary = {
		"power_plant": "Supplies electricity", "water_source": "Supplies water",
		"extractor": "Extracts resources", "processor": "Processes resources",
		"treatment": "Treats wastewater", "outlet": "Discharges sewage",
		"police": "Provides police coverage", "fire": "Provides fire coverage",
		"education": "Provides education", "health": "Provides health services",
		"garbage": "Handles garbage", "park": "Improves nearby land",
		"landmark": "Special city facility",
	}
	var purpose: String = str(def.get("text", def.get("description", "")))
	if purpose.is_empty():
		for items: Array in BottomToolbar.ITEMS.values():
			for item: Dictionary in items:
				if str(item.get("service", "")) == str(def.get("id", "")):
					purpose = str(item.get("text", ""))
					break
			if not purpose.is_empty():
				break
	if purpose.is_empty():
		purpose = str(purposes.get(kind if not kind.is_empty() else category, def.get("name", "Public facility")))
	lines.append(purpose)
	if def.has("cost"):
		lines.append("Build price now: %s" % UiTheme.money(int(def["cost"]) + world.deposits.materials_bill(world, def)))
	lines.append("Monthly upkeep: %s per month (full funding)" % UiTheme.money(int(building.get("upkeep", def.get("upkeep", 0)))))
	var jobs: int = roundi(float(def.get("landmark_jobs", 0)) + Extensions.extra(building, "landmark_jobs"))
	if jobs > 0:
		lines.append("Job capacity: %s%s" % [UiTheme.number(jobs), " (not open yet)" if building.has("unfinished") else ""])
	elif int(def.get("jobs", 0)) > 0:
		lines.append("Listed jobs: %s" % UiTheme.number(int(def["jobs"])))
	lines.append("Workers on site: not tracked")
	var upgrades: int = (building.get("extensions", []) as Array).size()
	if str(def.get("id", "")) == "skyspire":
		lines.append("Tower levels added: %d" % Extensions.levels(building))
	else:
		lines.append("Upgrades added: %d" % upgrades)
	if building.has("unfinished"):
		var stage: int = int(building.get("stage", 0))
		var months: int = int(building.get("months_left", 0))
		lines.append("Construction: %d of %d stages complete" % [stage, (def.get("stages", []) as Array).size()])
		lines.append("%d months left this stage" % months if months > 0 else "Waiting for the next stage to be funded")
	elif building.has("broken"):
		lines.append("Damaged: awaiting repairs")
	else:
		lines.append("Built; can be upgraded" if not Extensions.options_for(str(def.get("id", ""))).is_empty() else "Built; no growth stages")
	return lines


## Running cost and what the building offers, with its extensions counted in.
func _public_text(def: Dictionary, building: Dictionary) -> String:
	var lines: PackedStringArray = public_summary(_sim_world, def, building)
	var kind: String = str(def.get("kind", ""))
	if building.has("unfinished"):
		return "\n".join(lines)
	if kind == "power_plant" or kind == "water_source":
		var all: Dictionary = _sim_world.utilities.get_balance(_sim_world, kind)
		lines.append("Rated capacity: %d" % int(building.get("capacity", def["capacity"])))
		if def.has("weather") and building.has("capacity"):
			lines.append("In this weather: %d" % _sim_world.utilities.plant_output(building, _sim_world))
		_add_staff_lines(building, lines)
		lines.append("Whole city: %d used of %d" % [int(all["use"]), int(all["supply"])])
		return "\n".join(lines)
	if kind == "extractor":
		var what: String = str(def["resource"])
		_add_staff_lines(building, lines)
		lines.append("Up to %d %s a month" % [int(building.get("capacity", def["capacity"])), String(ResourceSystem.PRODUCT[what])])
		var under: int = _sim_world.deposits.catchment_total(what, building["origin"] as Vector2i, building["size"] as Vector2i, roundi(Extensions.extra(building, "reach")))
		lines.append("%s left within reach" % UiTheme.number(under) if ResourceSystem.runs_out(_sim_world, what) else "The ground here never runs out")
		return "\n".join(lines)
	if kind == "processor":
		_add_staff_lines(building, lines)
		lines.append("Up to %d batches a month" % int(building.get("capacity", def["capacity"])))
		return "\n".join(lines)
	if def.has("burial_capacity"):
		lines.append("%d of %d burial places used" % [int(building.get("buried", 0)), int(def["burial_capacity"])])
	if def.has("cremation_per_month"):
		lines.append("Can serve up to %d deaths a month" % int(def["cremation_per_month"]))
	if str(def.get("id", "")) == "landfill":
		_add_staff_lines(building, lines)
		if not _sim_world.options.resources_run_out:
			lines.append("This landfill does not fill up while running out is off.")
			return "\n".join(lines)
		var full: float = _sim_world.services.landfill_fraction(building)
		var stored: int = int(building.get("landfill_fill", 0))
		var capacity: int = int(def.get("fill_capacity", 0))
		lines.append("Holds %s of %s garbage (%d%% full)" % [UiTheme.number(stored), UiTheme.number(capacity), roundi(full * 100.0)])
		if full >= 1.0:
			lines.append("Full. Clearing this landfill costs %s." % UiTheme.money(int(def["full_clearance_cost"])))
		if full >= 0.75:
			lines.append("Build another landfill or a recycling centre.")
		return "\n".join(lines)
	if int(def.get("jobs", def.get("landmark_jobs", 0))) > 0:
		lines.append("Jobs: %s" % UiTheme.number(int(def.get("jobs", def.get("landmark_jobs", 0)))))
	if int(building.get("capacity", 0)) > 0:
		lines.append("Can look after %s people" % UiTheme.number(int(building["capacity"])))
	if int(building.get("radius_tiles", 0)) > 0:
		lines.append("Covers a circle reaching %d tiles" % int(building["radius_tiles"]))
	_add_staff_lines(building, lines)
	if building.has("origin") and ResponseTimes.KINDS.has(str(building.get("category", ""))):
		var minutes: float = ServiceGaps.typical_minutes(_sim_world, building)
		if minutes >= 0.0:
			lines.append("Typical drive to homes: %.1f min" % minutes)
	return "\n".join(lines)


func _add_staff_lines(building: Dictionary, lines: PackedStringArray) -> void:
	var posts: int = ServicesSystem.staff_needed(building, _sim_world.demand_model.pop_total)
	if posts <= 0:
		return
	var share: float = float(building.get("staffed", 1.0))
	lines.append("Staff: %d of %d" % [roundi(share * float(posts)), posts])
	if share < 1.0:
		lines.append("Short of staff: working at %d%% strength" % roundi(ServicesSystem.strength(building) * 100.0))


func _show(tile: Vector2i, title: String) -> void:
	if _selected_tile != tile:
		_detail_scroll.scroll_vertical = 0
	_selected_tile = tile
	_growth_box.visible = false
	_clear_reach()
	_panel.visible = true
	_shrink_later()
	_body_label.visible = false
	_clear_rows(_facts)
	_facts.visible = false
	_farm_options.visible = false
	_stop_label.visible = false
	_extensions.visible = false
	_clear_upgrade_preview()
	_road_actions.visible = false
	_details.visible = false
	_rows.visible = true
	_title_label.text = title


## Old rows leave at the end of the frame, so the panel can only shrink to its new contents after that.
func _shrink_later() -> void:
	if not is_inside_tree():
		return
	await get_tree().process_frame
	if not is_instance_valid(_panel) or not _panel.visible:
		return
	var viewport_height: float = get_viewport().get_visible_rect().size.y
	var outer: float = float(UiTheme.metrics_for_window()["outer"])
	var remaining: float = viewport_height - UiTheme.WINDOW_TOP - 110.0 - 2.0 * outer - 24.0 - _header.get_combined_minimum_size().y
	if _growth_box.visible:
		remaining -= _growth_box.get_combined_minimum_size().y + 8.0
	_detail_scroll.custom_minimum_size = Vector2(maxf(_width, _detail_content.get_combined_minimum_size().x + 12.0),
		minf(_detail_content.get_combined_minimum_size().y, maxf(80.0, remaining)))
	_panel.size = Vector2.ZERO


func _hide() -> void:
	_clear_upgrade_preview()
	_clear_reach()
	_panel.visible = false
	route_changed.emit([])
	_selected_tile = Vector2i(-1, -1)


func _clear_reach() -> void:
	if _controller != null:
		_controller.reach_ring.clear()


func _zone_label(cat: int) -> String:
	match cat:
		Zones.Category.RESIDENTIAL:
			return "homes"
		Zones.Category.COMMERCIAL:
			return "shops"
		_:
			return "industry"


func _build_ui() -> void:
	if _panel != null:
		return
	_panel = PanelContainer.new()
	_panel.theme = UiTheme.get_theme()
	_panel.visible = false
	var metrics: Dictionary = UiTheme.metrics_for_window()
	_width = float(metrics["drawer_width"]) + 60.0
	_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_panel.offset_right = -float(metrics["outer"])
	_panel.offset_top = UiTheme.WINDOW_TOP
	add_child(_panel)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.custom_minimum_size = Vector2(_width, 0)
	_panel.add_child(vbox)
	var header: HBoxContainer = HBoxContainer.new()
	_header = header
	vbox.add_child(header)
	_title_label = UiTheme.label("", int(metrics["panel_title"]) + 4)
	_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_title_label.uppercase = true
	_title_label.add_theme_font_override("font", WheelStyle.title_font())
	var band: PanelContainer = PanelContainer.new()
	band.name = "TitleBand"
	vbox.add_child(band)
	vbox.remove_child(header)
	band.add_child(header)
	header.add_child(_title_label)
	var close_button: Button = UiTheme.close_button(_hide)
	header.add_child(close_button)
	var paint: Callable = func() -> void:
		var surface: StyleBoxFlat = WheelStyle.box(WheelStyle.ground(), 8, float(metrics["padding"]), true)
		surface.shadow_color = Color(0, 0, 0, 0.35)
		surface.shadow_size = 14
		_panel.add_theme_stylebox_override("panel", surface)
		var strip: StyleBoxFlat = WheelStyle.box(WheelStyle.accent(), 6, 6.0)
		strip.content_margin_left = 12.0
		strip.corner_radius_top_right = WheelStyle.CORNER_BIG - 6
		band.add_theme_stylebox_override("panel", strip)
		_title_label.add_theme_color_override("font_color", WheelStyle.on_accent())
		(close_button.get_child(0) as ToolIcon).set_tint(WheelStyle.on_accent())
	paint.call()
	UiTheme.add_listener(paint)
	# Keep the main diagnosis above the scrolling facts, even on a laptop.
	_growth_box = VBoxContainer.new()
	_growth_box.add_theme_constant_override("separation", UiTheme.SPACE_5)
	_growth_box.visible = false
	vbox.add_child(_growth_box)
	var ask: HBoxContainer = HBoxContainer.new()
	ask.add_theme_constant_override("separation", UiTheme.ICON_LABEL_GAP)
	var dot: Panel = Panel.new()
	dot.custom_minimum_size = Vector2.ONE * UiTheme.WARNING_DOT_SIZE
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dot.add_theme_stylebox_override("panel", UiTheme.box(UiTheme.WARN, UiTheme.RADIUS_BADGE, 0))
	ask.add_child(dot)
	ask.add_child(UiTheme.label("Why isn't this growing?", int(metrics["section"])))
	_growth_box.add_child(ask)
	_growth_reason = UiTheme.label("", UiTheme.FONT_BODY)
	_growth_reason.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_growth_box.add_child(_growth_reason)
	_growth_action = UiTheme.label("", UiTheme.FONT_BODY)
	_growth_action.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_growth_box.add_child(_growth_action)
	_growth_box.add_child(HSeparator.new())
	_detail_scroll = ScrollContainer.new()
	_detail_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_detail_scroll.custom_minimum_size = Vector2(_width, 200)
	vbox.add_child(_detail_scroll)
	_detail_content = VBoxContainer.new()
	_detail_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail_scroll.add_child(_detail_content)
	vbox = _detail_content
	_stop_label = UiTheme.label("", UiTheme.FONT_BODY)
	_stop_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_stop_label.visible = false
	vbox.add_child(_stop_label)
	_problem_label = UiTheme.label("", UiTheme.FONT_BODY)
	_problem_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(_problem_label)
	_picture = CardPicture.create("")
	_picture.custom_minimum_size = Vector2(0, 128)
	vbox.add_child(_picture)
	_body_label = UiTheme.label("", UiTheme.FONT_BODY)
	_body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(_body_label)
	_facts = GridContainer.new()
	_facts.columns = 2
	_facts.add_theme_constant_override("h_separation", 12)
	_facts.add_theme_constant_override("v_separation", 8)
	_facts.visible = false
	vbox.add_child(_facts)
	_farm_options = VBoxContainer.new()
	_farm_options.add_child(UiTheme.label("Farm type", UiTheme.FONT_SMALL, UiTheme.MUTED))
	_farm_choice = OptionButton.new()
	_farm_choice.add_item("Existing mixed farm")
	_farm_choice.set_item_metadata(0, "")
	_farm_choice.set_item_disabled(0, true)
	for id: String in LivingFarms.TYPES:
		_farm_choice.add_item(str(LivingFarms.TYPES[id]))
		_farm_choice.set_item_metadata(_farm_choice.item_count - 1, id)
	_farm_choice.item_selected.connect(func(index: int) -> void:
		if _sim_world.command_bus.set_farm_type(_selected_tile, str(_farm_choice.get_item_metadata(index))):
			inspect_tile(_selected_tile))
	_farm_options.add_child(_farm_choice)
	_farm_stage = UiTheme.label("", UiTheme.FONT_SMALL, UiTheme.MUTED)
	_farm_stage.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_farm_options.add_child(_farm_stage)
	_farm_options.visible = false
	vbox.add_child(_farm_options)
	_rows = GridContainer.new()
	_rows.columns = 2
	_rows.add_theme_constant_override("h_separation", 12)
	_rows.add_theme_constant_override("v_separation", 8)
	vbox.add_child(_rows)
	_road_actions = RoadActions.new()
	_road_actions.visible = false
	_road_actions.changed.connect(inspect_tile)
	_road_actions.tool_wanted.connect(func(label: String) -> void:
		_hide()
		tool_wanted.emit(label)
	)
	_road_actions.lanes_wanted.connect(func(node: Vector2i) -> void:
		_hide()
		lanes_wanted.emit(node)
	)
	vbox.add_child(_road_actions)
	vbox.move_child(_road_actions, _rows.get_index())
	_details = UiTheme.button("Road details", func() -> void:
		_details_tile = _selected_tile
		_rows.visible = true
		_details.visible = false
		_shrink_later()
	)
	_details.visible = false
	vbox.add_child(_details)
	vbox.move_child(_details, _rows.get_index())
	_likes_box = VBoxContainer.new()
	vbox.add_child(_likes_box)
	_dislikes_box = VBoxContainer.new()
	vbox.add_child(_dislikes_box)
	_extensions = ExtensionList.new()
	_extensions.visible = false
	_extensions.added.connect(inspect_tile)
	_extensions.preview_requested.connect(func(tile: Vector2i, id: String, spot: Vector2i) -> void:
		if is_instance_valid(_extension_view):
			_extension_view.show_preview(tile, id, spot)
	)
	_extensions.preview_cleared.connect(_clear_upgrade_preview)
	_panel.visibility_changed.connect(func() -> void:
		if not _panel.is_visible_in_tree():
			_clear_upgrade_preview()
	)
	vbox.add_child(_extensions)
	if is_inside_tree():
		get_viewport().size_changed.connect(_shrink_later)

## The window that WindowKeeper opens and closes one at a time.
func get_window_control() -> Control:
	return _panel


func close() -> void:
	if _panel != null:
		_hide()


func _clear_upgrade_preview() -> void:
	if is_instance_valid(_extension_view):
		_extension_view.clear_preview()


## Persistent, click-open stop facts, without hiding the clicked road or building's existing controls.
func _show_stop(tile: Vector2i) -> void:
	var report: Dictionary = _sim_world.transit.stop_report(_sim_world, tile)
	if not report.is_empty():
		_stop_label.text = "Transport stop\n%s\n%s riders/day · %s residents within walking distance\nCapacity: %s people/hour" % [", ".join(report["names"] as Array), UiTheme.number(int(report["users"])), UiTheme.number(int(report["walkers"])), UiTheme.number(int(report["capacity"]))]
		_stop_label.visible = true
	elif _sim_world.transit.pending_stops.has(tile):
		_stop_label.text = "Bus stop\nWaiting for another stop on a connected road."
		_stop_label.visible = true
