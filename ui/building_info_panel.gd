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
var _picture: CardPicture
var _rows: GridContainer
var _likes_box: VBoxContainer
var _dislikes_box: VBoxContainer
var _problem_label: Label
var _facts: VBoxContainer
var _improvement: VBoxContainer
var _scroll: ScrollContainer
var _scroll_body: VBoxContainer
var _extensions: ExtensionList
var _road_actions: RoadActions
var _details: Button
var _details_tile: Vector2i = Vector2i(-1, -1)
var _selected_tile: Vector2i = Vector2i(-1, -1)
var _controller: ToolController


func setup(p_world: SimWorld, p_controller: ToolController) -> void:
	_sim_world = p_world
	_controller = p_controller
	_build_ui()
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
	if not _sim_world.terrain.in_tile_bounds(tile.x, tile.y):
		_hide()
		return
	if _inspect_public_building(tile):
		return
	var q: Dictionary = Query.at(_sim_world, tile)
	if int(q["kind"]) == Query.Kind.NONE:
		_hide()
		return
	_show(tile, str(q["title"]))
	if int(q["kind"]) == Query.Kind.ROAD:
		_show_road(tile, q)
		return
	_picture.visible = int(q["kind"]) == Query.Kind.BUILDING
	if _picture.visible:
		_picture.show_id("zone_%d" % int(_sim_world.zone_layer.get_value(tile.x, tile.y)), bool(q["abandoned"]))
		_show_building_facts(q)
	_fill_rows(q["rows"] as Array, _picture.visible)
	_fill_factors(_likes_box, "What people like here", q["likes"] as Array, UiTheme.GOOD)
	_fill_factors(_dislikes_box, "What people dislike here", q["dislikes"] as Array, UiTheme.BAD)
	_problem_label.text = str(q["verdict"])
	_problem_label.visible = true
	_problem_label.add_theme_color_override("font_color", UiTheme.GOOD if bool(q["verdict_ok"]) else UiTheme.WARN)
	route_changed.emit(q["route"] as Array)


func _fill_rows(rows: Array, has_facts: bool = false) -> void:
	for c: Node in _rows.get_children():
		_rows.remove_child(c)
		c.queue_free()
	for r_v: Variant in rows:
		var r: Dictionary = r_v as Dictionary
		var name: String = str(r["label"])
		if has_facts and name in ["How good this place is", "Power", "Water", "School reach"]:
			continue
		var heading: Label = InspectionStyle.label(name, 13)
		heading.custom_minimum_size.x = 112
		heading.add_theme_color_override("font_color", UiTheme.MUTED)
		_rows.add_child(heading)
		var v: Label = UiTheme.label(str(r["value"]), 13, r["color"] as Color)
		v.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.custom_minimum_size = Vector2(140, 0)
		_rows.add_child(v)


func _fill_factors(box: VBoxContainer, heading: String, factors: Array, color: Color) -> void:
	for c: Node in box.get_children():
		box.remove_child(c)
		c.queue_free()
	box.visible = not factors.is_empty()
	if factors.is_empty():
		return
	box.add_child(UiTheme.label(heading, 13, color))
	for f_v: Variant in factors:
		var f: Dictionary = f_v as Dictionary
		var l: Label = UiTheme.label("%s %s  %s" % ["+" if float(f["points"]) > 0.0 else "-", str(f["text"]), "%+d" % roundi(float(f["points"]))], 13)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(264, 0)
		box.add_child(l)


func _show_building_facts(query: Dictionary) -> void:
	for section: VBoxContainer in [_facts, _improvement]:
		for child: Node in section.get_children():
			section.remove_child(child)
			child.queue_free()
	var origin: Vector2i = query["tile"]
	var building: Dictionary = _sim_world.get_building_at(origin.x, origin.y)
	var inspection: Dictionary = _sim_world.get_building_inspection(origin.x, origin.y)
	var scores: Array = [
		["How good this place is", float(inspection["desirability"]), UiTheme.GOOD],
		["Land value", _sim_world.land_value_layer.get_value(origin.x, origin.y), UiTheme.ACCENT],
	]
	for score: Array in scores:
		var track := VBoxContainer.new()
		track.add_child(InspectionStyle.label("%s · %d of 255" % [score[0], roundi(float(score[1]))], 13))
		var meter := ProgressBar.new()
		meter.max_value = 255.0
		meter.step = 0.0
		meter.value = float(score[1])
		meter.show_percentage = false
		meter.custom_minimum_size.y = 6
		meter.add_theme_stylebox_override("background", UiTheme.box(UiTheme.HAIRLINE, 3, 0))
		meter.add_theme_stylebox_override("fill", UiTheme.box(score[2], 3, 0))
		if score[0] == "How good this place is":
			for row: Dictionary in query["rows"]:
				if row["label"] == score[0]:
					meter.tooltip_text = str(row["value"])
					(track.get_child(0) as Label).tooltip_text = meter.tooltip_text
					break
		track.add_child(meter)
		_facts.add_child(track)
	var connected := VBoxContainer.new()
	connected.add_child(InspectionStyle.label("Connections and services", 16))
	for row: Dictionary in query["rows"]:
		if row["label"] in ["Power", "Water", "School reach"]:
			connected.add_child(InspectionStyle.label("%s: %s" % [row["label"], row["value"]], 13))
	_facts.add_child(connected)
	_facts.visible = true
	if not bool(inspection["has_power"]):
		_add_improvement("Connect a power line", "Power Line")
	if int(inspection["density"]) >= 2 and not bool(inspection["has_water"]):
		_add_improvement("Connect a water pipe", "Water Pipe")
	if int(building["zone_cat"]) != Zones.Category.RESIDENTIAL and _sim_world.parking.short_at(origin):
		_add_improvement("Add nearby parking", "Car Park")
	if _improvement.get_child_count() > 0:
		_improvement.visible = true
		var heading: Label = InspectionStyle.label("What would make it better", 16)
		_improvement.add_child(heading)
		_improvement.move_child(heading, 0)


func _add_improvement(words: String, tool: String) -> void:
	_improvement.add_child(InspectionStyle.action(words, func() -> void:
		_hide()
		tool_wanted.emit(tool)))


func _fit_height() -> void:
	var height: float = get_viewport().get_visible_rect().size.y if is_inside_tree() else 720.0
	var available: float = clampf(height - UiTheme.WINDOW_TOP - 192.0, 220.0, 540.0)
	_scroll.custom_minimum_size.y = minf(available, _scroll_body.get_combined_minimum_size().y)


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
	_body_label.visible = true
	_picture.show_id(def_id)
	_picture.visible = _picture.has_picture()
	_fill_rows([])
	_fill_factors(_likes_box, "", [], UiTheme.GOOD)
	_fill_factors(_dislikes_box, "", [], UiTheme.BAD)
	route_changed.emit([])
	var building: Dictionary = Extensions.building_at(_sim_world, tile)
	_body_label.text = _public_text(def, building)
	_problem_label.text = "Damaged by a disaster. A crew is repairing it." if building.has("broken") else ""
	_problem_label.add_theme_color_override("font_color", UiTheme.WARN)
	_problem_label.visible = not _problem_label.text.is_empty()
	_extensions.show_for(_sim_world, tile)
	if _controller != null:
		_controller.show_reach_of(tile)
	return true


## Running cost and what the building offers, with its extensions counted in.
func _public_text(def: Dictionary, building: Dictionary) -> String:
	var lines: PackedStringArray = ["Costs %s per month" % UiTheme.money(int(building.get("upkeep", def.get("upkeep", 0))))]
	var kind: String = str(def.get("kind", ""))
	if kind == "power_plant" or kind == "water_source":
		var all: Dictionary = _sim_world.utilities.get_balance(_sim_world, kind)
		lines.append("Makes %d" % int(building.get("capacity", def["capacity"])))
		if def.has("weather") and building.has("capacity"):
			lines.append("In this weather: %d" % _sim_world.utilities.plant_output(building, _sim_world))
		lines.append("Whole city: %d used of %d" % [int(all["use"]), int(all["supply"])])
		return "\n".join(lines)
	if kind == "extractor":
		var what: String = str(def["resource"])
		lines.append("Up to %d %s a month" % [int(building.get("capacity", def["capacity"])), String(ResourceSystem.PRODUCT[what])])
		var under: int = _sim_world.deposits.catchment_total(what, building["origin"] as Vector2i, building["size"] as Vector2i, roundi(Extensions.extra(building, "reach")))
		lines.append("%s left within reach" % UiTheme.number(under) if ResourceSystem.runs_out(_sim_world, what) else "The ground here never runs out")
		return "\n".join(lines)
	if kind == "processor":
		lines.append("Up to %d batches a month" % int(building.get("capacity", def["capacity"])))
		return "\n".join(lines)
	if def.has("burial_capacity"):
		lines.append("%d of %d burial places used" % [int(building.get("buried", 0)), int(def["burial_capacity"])])
	if def.has("cremation_per_month"):
		lines.append("Can serve up to %d deaths a month" % int(def["cremation_per_month"]))
	if str(def.get("id", "")) == "landfill":
		if not _sim_world.options.resources_run_out:
			lines.append("This landfill does not fill up while running out is off.")
			return "\n".join(lines)
		var full: float = _sim_world.services.landfill_fraction(building)
		var stored: int = int(building.get("landfill_fill", 0))
		var capacity: int = int(def.get("fill_capacity", 0))
		lines.append("Holds %s of %s rubbish (%d%% full)" % [UiTheme.number(stored), UiTheme.number(capacity), roundi(full * 100.0)])
		if full >= 1.0:
			lines.append("Full. Clearing this landfill costs %s." % UiTheme.money(int(def["full_clearance_cost"])))
		if full >= 0.75:
			lines.append("Build another landfill or a recycling centre.")
		return "\n".join(lines)
	if int(building.get("capacity", 0)) > 0:
		lines.append("Can look after %s people" % UiTheme.number(int(building["capacity"])))
	if int(building.get("radius_tiles", 0)) > 0:
		lines.append("Covers a circle reaching %d tiles" % int(building["radius_tiles"]))
	return "\n".join(lines)


func _show(tile: Vector2i, title: String) -> void:
	if _selected_tile != tile:
		_scroll.set_deferred("scroll_vertical", 0)
	_selected_tile = tile
	_clear_reach()
	_panel.visible = true
	_shrink_later()
	_body_label.visible = false
	_extensions.visible = false
	_road_actions.visible = false
	_details.visible = false
	_rows.visible = true
	_facts.visible = false
	_improvement.visible = false
	_title_label.text = title


## Old rows leave at the end of the frame, so the panel can only shrink to its new contents after that.
func _shrink_later() -> void:
	if not is_inside_tree():
		return
	await get_tree().process_frame
	_fit_height()
	_panel.size = Vector2.ZERO


func _hide() -> void:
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
	_panel = InspectionStyle.panel(360)
	_panel.visible = false
	add_child(_panel)
	var frame := VBoxContainer.new()
	frame.add_theme_constant_override("separation", 8)
	_panel.add_child(frame)
	_title_label = InspectionStyle.label("", 22)
	InspectionStyle.heading(frame, _title_label, _hide)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	if is_inside_tree():
		get_viewport().size_changed.connect(_fit_height)
	frame.add_child(_scroll)
	var room := MarginContainer.new()
	room.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	room.add_theme_constant_override("margin_right", 8)
	_scroll.add_child(room)
	var vbox := VBoxContainer.new()
	_scroll_body = vbox
	vbox.add_theme_constant_override("separation", 8)
	room.add_child(vbox)
	_picture = CardPicture.create("")
	_picture.custom_minimum_size = Vector2(0, 126)
	vbox.add_child(_picture)
	_problem_label = InspectionStyle.label("")
	vbox.add_child(_problem_label)
	_facts = VBoxContainer.new()
	_facts.add_theme_constant_override("separation", 6)
	vbox.add_child(_facts)
	_improvement = VBoxContainer.new()
	vbox.add_child(_improvement)
	_body_label = InspectionStyle.label("")
	vbox.add_child(_body_label)
	_fit_height()
	_rows = GridContainer.new()
	_rows.columns = 2
	_rows.add_theme_constant_override("h_separation", 12)
	_rows.add_theme_constant_override("v_separation", 2)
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
	_details = InspectionStyle.action("Road details", func() -> void:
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
	vbox.add_child(_extensions)

## The window that WindowKeeper opens and closes one at a time.
func get_window_control() -> Control:
	return _panel


func close() -> void:
	if _panel != null:
		_hide()
