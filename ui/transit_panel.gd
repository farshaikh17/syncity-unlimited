class_name TransitPanel
extends CanvasLayer
## Every transit line with its riders, how full it gets, what it earns and costs, and controls for buses and fares.

var _world: SimWorld
var _panel: PanelContainer
var _list: VBoxContainer
var _summary: Label
var _close_icon: ToolIcon
var _scroll: ScrollContainer
var _built_revision: int = -1
var _refresh_wait: float = 0.0
var _toolbar: BottomToolbar
var _last_height: float = -1.0
var _fare_task: Thread
var _fare_request: Dictionary = {}
var _fare_generation: int = 0
var _controller: ToolController
var _editing_id: int = -1
var _edit_stops: Array = []
var _edit_index: int = 0
var _pick_action: String = ""
var _edit_select: OptionButton
var _edit_status: Label
var _edit_apply: Button
var _edit_remove: Button


func setup(p_world: SimWorld, toolbar: BottomToolbar = null, controller: ToolController = null) -> void:
	_clear_edit()
	_controller = controller
	_fare_generation += 1
	_world = p_world
	if is_instance_valid(_toolbar) and _toolbar.cards_visibility_changed.is_connected(_on_cards_visibility):
		_toolbar.cards_visibility_changed.disconnect(_on_cards_visibility)
	_toolbar = toolbar
	if is_instance_valid(_toolbar):
		_toolbar.cards_visibility_changed.connect(_on_cards_visibility)
	_last_height = -1.0
	if _panel == null:
		_build_ui()
	_panel.visible = false
	_built_revision = -1


func toggle_visible() -> void:
	if _panel == null:
		return
	if _panel.visible:
		close()
		return
	if is_instance_valid(_toolbar):
		_toolbar.fold_tray()
	_panel.visible = true
	_rebuild()


## Opening a build menu always wins; the Lines card reopens the report.
func _on_cards_visibility(open: bool) -> void:
	if open:
		close()


func is_open() -> bool:
	return _panel != null and _panel.visible


func _process(delta: float) -> void:
	_poll_fare_forecast()
	if _world == null or _panel == null or not _panel.visible:
		return
	_fit_above_menu()
	_refresh_wait -= delta
	if _refresh_wait <= 0.0:
		_refresh_wait = 1.0
		if _world.transit.revision() != _built_revision:
			_rebuild()
		else:
			_update_numbers()


func _build_ui() -> void:
	_panel = PanelContainer.new()
	_panel.theme = UiTheme.get_theme()
	_panel.add_theme_stylebox_override("panel", UiTheme.window_box(UiTheme.SPACE_14))
	# Keep the demand and adviser controls on the left available.
	_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_panel.offset_top = UiTheme.WINDOW_TOP
	_panel.offset_left = -442.0
	_panel.offset_right = -12.0
	_panel.custom_minimum_size = Vector2(430, 0)
	add_child(_panel)
	_panel.visibility_changed.connect(func() -> void:
		if _panel.visible:
			_panel.add_theme_stylebox_override("panel", UiTheme.window_box(UiTheme.SPACE_14))
		else:
			_clear_edit())
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", UiTheme.SPACE_8)
	_panel.add_child(box)
	var head: HBoxContainer = HBoxContainer.new()
	box.add_child(head)
	var title: Label = UiTheme.label("Public transport", UiTheme.FONT_TITLE)
	title.remove_theme_color_override("font_color")
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var close_button: Button = UiTheme.close_button(close)
	head.add_child(close_button)
	_close_icon = close_button.get_child(0) as ToolIcon
	WheelStyle.band_header(head, title, close_button)
	UiTheme.add_listener(_restyle)
	_summary = UiTheme.label("", UiTheme.FONT_SMALL)
	_summary.remove_theme_color_override("font_color")
	_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_summary)
	var scroll: ScrollContainer = ScrollContainer.new()
	_scroll = scroll
	scroll.custom_minimum_size = Vector2(410, 360)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", UiTheme.SPACE_8)
	scroll.add_child(_list)


func _restyle() -> void:
	_panel.add_theme_stylebox_override("panel", UiTheme.window_box(UiTheme.SPACE_14))


## While a city has fewer lines than this, the panel explains why few people ride.
const FEW_LINES: int = 3


## Riders need a stop near their home and a stop near their job on lines that meet, so a town needs several lines before transit competes with cars.
static func coverage_tip(line_count: int) -> String:
	if line_count <= 0:
		return "Tip: build several lines. People ride when there is a stop near home and one near work. They change lines where two stops are at most 5 tiles apart."
	return "Tip: %d line%s so far. People change lines where two stops are at most 5 tiles apart, so let lines meet: buses through the homes, a metro or train between the parts of the city." % [line_count, "" if line_count == 1 else "s"]


func _rebuild(keep_edit: bool = false) -> void:
	if not keep_edit:
		_clear_edit()
	if _world == null or _list == null:
		return
	_fare_generation += 1
	_built_revision = _world.transit.revision()
	for child: Node in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	if _world.transit.lines.size() < FEW_LINES:
		var tip: Label = UiTheme.label(coverage_tip(_world.transit.lines.size()), UiTheme.FONT_SMALL, UiTheme.MUTED)
		tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tip.custom_minimum_size = Vector2(390, 0)
		_list.add_child(tip)
	if _world.transit.lines.is_empty():
		var hint: Label = UiTheme.label("No lines yet. In Transport, click Bus to place stops (the second makes a line). Choose Railway for tram, train or metro; choose Raised or Underground if needed. For Railway, High-speed train or Ferry, click stops then press Enter. Shift+click Bus to draw a line by hand.", UiTheme.FONT_SMALL, UiTheme.MUTED)
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		hint.custom_minimum_size = Vector2(390, 0)
		_list.add_child(hint)
	if _world.transit.lines_next_door(_world).is_empty() and _world.wide.empty_sides.size() < NeighbourSystem.SIDES.size():
		var next_door: Label = UiTheme.label("Put a stop within %d tiles of the map edge and the line runs on to the city next door. It brings visitors and riders." % int(_world.transit.cfg.get("next_door_tiles", 3)), UiTheme.FONT_SMALL, UiTheme.MUTED)
		next_door.name = "NextDoor"
		next_door.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		next_door.custom_minimum_size = Vector2(390, 0)
		_list.add_child(next_door)
	var ids: Array = _world.transit.lines.keys()
	ids.sort()
	for mode: String in TransitSystem.MODES:
		if mode != "skybridge" and ids.any(func(i: Variant) -> bool: return str(_world.transit.lines[i]["mode"]) == mode):
			_list.add_child(_ticket_row(mode))
	for id_v: Variant in ids:
		_list.add_child(_line_card(_world.transit.lines[id_v] as Dictionary))
	_update_numbers()
	_last_height = -1.0
	_fit_above_menu()


## A mode fare is a draft until Apply. The optional estimate uses the real
## traffic assignment on a copy; moving the slider never reroutes the city.
func _ticket_row(mode: String) -> Control:
	var box: VBoxContainer = VBoxContainer.new()
	box.name = "Tickets_" + mode
	var row: HBoxContainer = HBoxContainer.new()
	box.add_child(row)
	row.add_child(UiTheme.label("%s tickets:" % str(_world.transit.get_def(mode).get("name", mode)), UiTheme.FONT_BODY))
	var slider: HSlider = HSlider.new()
	slider.name = "ModeFare"
	slider.max_value = float(_world.transit.cfg.get("max_fare", 2.0))
	slider.step = 0.05
	slider.value = _world.transit.ticket_price(mode)
	slider.custom_minimum_size = Vector2(144, 20)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(slider)
	var price: Label = UiTheme.label("$%.2f" % slider.value, UiTheme.FONT_BODY)
	row.add_child(price)
	var preview: Label = UiTheme.label("", UiTheme.FONT_SMALL, UiTheme.MUTED)
	preview.name = "FarePreview"
	preview.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(preview)
	var actions: HBoxContainer = HBoxContainer.new()
	box.add_child(actions)
	var estimate: Button = UiTheme.button("Estimate riders", func() -> void: _start_fare_forecast(mode, slider.value), "Recalculate journeys on a copy of your current city")
	estimate.name = "EstimateFare"
	actions.add_child(estimate)
	var apply: Button = UiTheme.button("Apply fare", func() -> void: _apply_mode_fare(mode, slider.value), "Set this price for this kind of transport")
	apply.name = "ApplyFare"
	actions.add_child(apply)
	apply.disabled = true
	preview.text = _fare_baseline(mode, slider.value)
	slider.value_changed.connect(func(v: float) -> void:
		price.text = "$%.2f" % v
		apply.disabled = is_equal_approx(v, _world.transit.ticket_price(mode))
		preview.text = _fare_baseline(mode, v))
	# Mouse players get an estimate automatically after the drag; the button
	# remains available for keyboard input and to refresh an estimate.
	slider.drag_ended.connect(func(changed: bool) -> void:
		if changed and not is_equal_approx(slider.value, _world.transit.ticket_price(mode)):
			_start_fare_forecast(mode, slider.value))
	return box


func _fare_baseline(mode: String, fare: float) -> String:
	var data: Dictionary = _world.transit.fare_totals(mode, fare)
	return "%s boardings/day last count. At that count: %s/month. Estimate riders to check the new fare." % [UiTheme.number(roundi(float(data["daily"]))), UiTheme.money(int(data["income"]))]


func _start_fare_forecast(mode: String, fare: float) -> void:
	_poll_fare_forecast()
	var row: Node = _list.get_node_or_null("Tickets_" + mode)
	if row == null:
		return
	var preview: Label = row.find_child("FarePreview", true, false) as Label
	if _fare_task != null:
		preview.text = "Another fare estimate is running. Try again in a moment."
		return
	preview.text = "Estimating journeys… your current fare is unchanged."
	# Like the existing planning tool, use the game's save representation
	# at a consistent day boundary; all route work happens off the UI thread.
	var snapshot: Dictionary = SaveLoad.save_to_dict(_world)
	snapshot["fare_forecast_tuning"] = _world.tuning.duplicate(true)
	snapshot["fare_forecast_config"] = _world.transit.cfg.duplicate(true)
	_fare_request = {"mode": mode, "fare": fare, "generation": _fare_generation, "revision": _world.transit.revision(), "tick": _world.tick_count}
	_fare_task = Thread.new()
	if _fare_task.start(TransitSystem.forecast_ticket_price.bind(snapshot, mode, fare)) != OK:
		_fare_task = null
		_fare_request.clear()
		preview.text = "Could not estimate journeys. Try again."


func _poll_fare_forecast() -> void:
	if _fare_task == null or _fare_task.is_alive():
		return
	var data: Variant = _fare_task.wait_to_finish()
	_fare_task = null
	var q: Dictionary = _fare_request
	_fare_request = {}
	if not is_open() or _world == null or int(q.get("generation", -1)) != _fare_generation or int(q.get("revision", -1)) != _world.transit.revision():
		return
	var row: Node = _list.get_node_or_null("Tickets_" + str(q["mode"]))
	if row == null:
		return
	var slider: HSlider = row.find_child("ModeFare", true, false) as HSlider
	if not is_equal_approx(slider.value, float(q["fare"])):
		return
	var preview: Label = row.find_child("FarePreview", true, false) as Label
	if not (data is Dictionary) or data.is_empty():
		preview.text = "Could not estimate journeys. Try again."
		return
	preview.text = "Estimated: %s boardings/day · %s/month in fares. Current city, day %d; growth not predicted." % [UiTheme.number(roundi(float(data["daily"]))), UiTheme.money(int(data["income"])), int(q["tick"])]


func _apply_mode_fare(mode: String, fare: float) -> void:
	if not _world.command_bus.set_ticket_price(mode, fare):
		return
	_rebuild()


func _exit_tree() -> void:
	_clear_edit()
	# A detached job never reaches the live city or the scene tree.
	if _fare_task != null:
		_fare_task.wait_to_finish()
		_fare_task = null


func _line_card(line: Dictionary) -> Control:
	var id: int = int(line["id"])
	var def: Dictionary = _world.transit.get_def(str(line["mode"]))
	var card: PanelContainer = PanelContainer.new()
	card.name = "Line%d" % id
	card.add_theme_stylebox_override("panel", UiTheme.box(UiTheme.CARD, UiTheme.RADIUS_PANEL, 10))
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", UiTheme.SPACE_4)
	card.add_child(box)
	var top: HBoxContainer = HBoxContainer.new()
	box.add_child(top)
	var swatch: ColorRect = ColorRect.new()
	swatch.color = Color(str(def.get("color", "#ffffff")))
	swatch.custom_minimum_size = Vector2(10, 22)
	top.add_child(swatch)
	var name_lbl: Label = UiTheme.label("  %s" % str(line["name"]), UiTheme.FONT_SECTION)
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(name_lbl)
	top.add_child(UiTheme.button("Remove", func() -> void: _world.command_bus.remove_transit_line(id), "Closes the line. The money spent is not returned"))
	var stats: Label = UiTheme.label("", UiTheme.FONT_SMALL, UiTheme.MUTED)
	stats.name = "Stats"
	stats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(stats)
	var load_bar: ProgressBar = ProgressBar.new()
	load_bar.name = "Load"
	load_bar.min_value = 0.0
	load_bar.max_value = 1.5
	load_bar.show_percentage = false
	load_bar.custom_minimum_size = Vector2(380, 10)
	box.add_child(load_bar)
	var veh: HBoxContainer = HBoxContainer.new()
	box.add_child(veh)
	veh.add_child(UiTheme.label("%s:" % ("Buses" if str(line["mode"]) == "bus" else "Vehicles"), UiTheme.FONT_SMALL, UiTheme.MUTED))
	veh.add_child(UiTheme.button("-", func() -> void: _world.command_bus.set_transit_line(id, {"vehicles": int(line["vehicles"]) - 1})))
	var count: Label = UiTheme.label("", UiTheme.FONT_BODY)
	count.name = "Count"
	veh.add_child(count)
	veh.add_child(UiTheme.button("+", func() -> void: _world.command_bus.set_transit_line(id, {"vehicles": int(line["vehicles"]) + 1}), "Another vehicle costs %s" % UiTheme.money(int(def.get("vehicle_cost", 0)))))
	if str(line["mode"]) != "skybridge":
		var ups: HBoxContainer = HBoxContainer.new()
		ups.name = "Upgrades"
		box.add_child(ups)
		ups.add_child(UiTheme.label("Upgrade:", UiTheme.FONT_SMALL, UiTheme.MUTED))
		for key: String in TransitSystem.UPGRADES:
			var info: Dictionary = TransitSystem.UPGRADES[key] as Dictionary
			var problem: String = _world.transit.upgrade_problem(line, key)
			var tip: String = problem if not problem.is_empty() else "%s. Costs %s" % [info["text"], UiTheme.money(_world.transit.upgrade_cost(line, key))]
			var b: Button = UiTheme.button("%s %d/%d" % [info["label"], TransitSystem.upgrade_level(line, key), TransitSystem.MAX_UPGRADE], func() -> void: _world.command_bus.set_transit_line(id, {"upgrade": key}), tip)
			b.disabled = not problem.is_empty()
			ups.add_child(b)
	var fare_row: HBoxContainer = HBoxContainer.new()
	box.add_child(fare_row)
	fare_row.add_child(UiTheme.label("Fare:", UiTheme.FONT_SMALL, UiTheme.MUTED))
	var slider: HSlider = HSlider.new()
	slider.name = "Fare"
	slider.min_value = 0.0
	slider.max_value = float(_world.transit.cfg.get("max_fare", 2.0))
	slider.step = 0.05
	slider.value = float(line["fare"])
	slider.custom_minimum_size = Vector2(200, 20)
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	fare_row.add_child(slider)
	var fare_lbl: Label = UiTheme.label("$%.2f" % float(line["fare"]), UiTheme.FONT_BODY)
	fare_lbl.name = "FareText"
	fare_row.add_child(fare_lbl)
	slider.value_changed.connect(func(v: float) -> void:
		_world.command_bus.set_transit_line(id, {"fare": v})
		fare_lbl.text = "$%.2f" % v)
	if str(line["mode"]) != "skybridge" and is_instance_valid(_controller):
		var edit: Button = UiTheme.button("Edit stops", func() -> void: _open_editor(id), "Add, move or remove stops on this line")
		edit.name = "EditStops"
		box.add_child(edit)
		edit.disabled = id == _editing_id
		if id == _editing_id:
			box.add_child(_stop_editor(line))
	return card


func _open_editor(id: int) -> void:
	_clear_edit()
	_editing_id = id
	_edit_stops = (_world.transit.lines[id]["stops"] as Array).duplicate()
	_rebuild(true)
	if is_inside_tree() and is_instance_valid(_edit_select):
		_scroll.ensure_control_visible.call_deferred(_edit_apply)


func _stop_editor(line: Dictionary) -> Control:
	var box: VBoxContainer = VBoxContainer.new()
	box.name = "StopEditor"
	var help: Label = UiTheme.label("Choose a stop, then add after it, move it or remove it. Apply to change the line.", UiTheme.FONT_SMALL, UiTheme.MUTED)
	if bool(line.get("auto", false)):
		help.text += " Editing turns this automatic bus line into a manual route."
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(help)
	_edit_select = OptionButton.new()
	_edit_select.name = "StopSelect"
	_edit_select.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_child(_edit_select)
	_edit_select.item_selected.connect(func(index: int) -> void: _edit_index = index)
	var locate: Button = UiTheme.button("Find selected stop", func() -> void:
		if not _edit_stops.is_empty():
			_controller.move_to_tile(_edit_stops[_edit_index]))
	box.add_child(locate)
	var actions: HBoxContainer = HBoxContainer.new()
	box.add_child(actions)
	var add: Button = UiTheme.button("Add after", func() -> void: _begin_pick("add"))
	add.name = "AddStop"
	actions.add_child(add)
	var move: Button = UiTheme.button("Move", func() -> void: _begin_pick("move"))
	move.name = "MoveStop"
	actions.add_child(move)
	_edit_remove = UiTheme.button("Delete", _delete_stop)
	_edit_remove.name = "DeleteStop"
	actions.add_child(_edit_remove)
	_edit_status = UiTheme.label("", UiTheme.FONT_SMALL, UiTheme.MUTED)
	_edit_status.name = "StopEditStatus"
	_edit_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_edit_status)
	var confirm: HBoxContainer = HBoxContainer.new()
	box.add_child(confirm)
	_edit_apply = UiTheme.button("Apply", _apply_stops)
	_edit_apply.name = "ApplyStops"
	confirm.add_child(_edit_apply)
	var cancel: Button = UiTheme.button("Cancel", func() -> void: _rebuild())
	cancel.name = "CancelStops"
	confirm.add_child(cancel)
	_refresh_editor()
	return box


func _clear_pick() -> void:
	if is_instance_valid(_controller) and _controller.report_tile_pick == _accept_pick:
		_controller.report_tile_pick = Callable()
	_pick_action = ""


func _clear_edit() -> void:
	_clear_pick()
	_editing_id = -1
	_edit_stops.clear()
	_edit_index = 0
	_edit_select = null
	_edit_status = null
	_edit_apply = null
	_edit_remove = null


func _begin_pick(action: String) -> void:
	if not is_instance_valid(_controller) or _editing_id < 0:
		return
	if action == "move" and _edit_stops.is_empty():
		return
	if action == "add" and _edit_stops.size() >= TransitSystem.MAX_STOPS:
		_edit_status.text = "This line already has the maximum number of stops."
		return
	while _controller.put_tool_away():
		pass
	_pick_action = action
	_controller.report_tile_pick = _accept_pick
	_edit_status.text = "Click a tile on the map to %s the stop. Nothing is built until Apply." % ("add" if action == "add" else "move")
	_edit_apply.disabled = true


func _accept_pick(tile: Vector2i) -> void:
	if not is_open() or _editing_id < 0 or _pick_action.is_empty():
		_clear_pick()
		return
	if _pick_action == "add":
		_edit_index = mini(_edit_index + 1, _edit_stops.size())
		_edit_stops.insert(_edit_index, tile)
	else:
		_edit_stops[_edit_index] = tile
	_clear_pick()
	_refresh_editor()


func _delete_stop() -> void:
	_clear_pick()
	if not _edit_stops.is_empty():
		_edit_stops.remove_at(_edit_index)
		_edit_index = maxi(0, mini(_edit_index, _edit_stops.size() - 1))
	_refresh_editor()


func _refresh_editor() -> void:
	_edit_select.clear()
	for i: int in range(_edit_stops.size()):
		var tile: Vector2i = _edit_stops[i]
		_edit_select.add_item("Stop %d — (%d, %d)" % [i + 1, tile.x, tile.y])
	if not _edit_stops.is_empty():
		_edit_select.select(_edit_index)
	_edit_remove.disabled = _edit_stops.is_empty()
	var info: Dictionary = _world.transit.edit_plan(_world, _editing_id, _edit_stops)
	var changed: bool = _edit_stops != _world.transit.lines[_editing_id]["stops"]
	_edit_apply.disabled = not changed or not bool(info["ok"]) or _world.funds < int(info["cost"])
	if not bool(info["ok"]):
		_edit_status.text = str(info["problem"])
	elif not changed:
		_edit_status.text = "No changes yet."
	else:
		_edit_status.text = "Additional cost: %s. Removed stops are not refunded." % UiTheme.money(int(info["cost"]))
		if _world.funds < int(info["cost"]):
			_edit_status.text += " Not enough funds."


func _apply_stops() -> void:
	if _editing_id < 0 or not _pick_action.is_empty():
		return
	if _world.command_bus.edit_transit_stops(_editing_id, _edit_stops):
		_rebuild()
	else:
		_edit_status.text = _world.last_action_error


func _update_numbers() -> void:
	if _world == null or _list == null:
		return
	var net: int = _world.budget.last_transit_income - _world.transit.upkeep()
	_summary.text = "%d lines  ·  %s riders a day  ·  last month %s fares, %s costs  ·  %s" % [
		_world.transit.lines.size(), UiTheme.number(roundi(_world.transit.total_daily_riders)),
		UiTheme.money(_world.budget.last_transit_income), UiTheme.money(_world.transit.upkeep()),
		("profit " if net >= 0 else "loss ") + UiTheme.money(absi(net))]
	var links: Dictionary = _world.transit.lines_next_door(_world)
	for id_v: Variant in _world.transit.lines.keys():
		var line: Dictionary = _world.transit.lines[id_v] as Dictionary
		var card: Node = _list.get_node_or_null("Line%d" % int(id_v))
		if card == null:
			continue
		var load_pct: int = roundi(float(line["load"]) * 100.0)
		var profit: int = int(line["income"]) - int(line["cost"])
		var status: String = ""
		if bool(line.get("broken", false)):
			status = "  ·  BROKEN: a road on the route was cut"
		elif float(line["load"]) > 1.0:
			status = "  ·  crowded"
		var crowd: Dictionary = _world.transit.worst_crowd(line)
		if not crowd.is_empty():
			status += "\nStop %d is crowded: about %d waiting, %.0f min" % [int(crowd["stop"]) + 1, int(crowd["people_waiting"]), float(crowd["wait_minutes"])]
		if links.has(id_v):
			status += "\nRuns on to %s" % str(_world.neighbours.city_names.get((links[id_v] as Dictionary)["side"], "the city next door"))
		var stats: Label = card.find_child("Stats", true, false) as Label
		if stats != null:
			stats.text = "%d stops  ·  %s riders a day  ·  a vehicle every %.0f min\nFull in rush hour: %d%%  ·  last month %s fares, %s costs  →  %s%s" % [
				(line["stops"] as Array).size(), UiTheme.number(roundi(float(line["daily_riders"]))), float(line.get("headway", 0.0)), load_pct,
				UiTheme.money(int(line["income"])), UiTheme.money(int(line["cost"])), ("profit " if profit >= 0 else "loss ") + UiTheme.money(absi(profit)), status]
		var bar: ProgressBar = card.find_child("Load", true, false) as ProgressBar
		if bar != null:
			bar.value = minf(1.5, float(line["load"]))
			bar.modulate = UiTheme.GOOD if float(line["load"]) < 0.7 else (UiTheme.WARN if float(line["load"]) < 1.0 else UiTheme.BAD)
		var count: Label = card.find_child("Count", true, false) as Label
		if count != null:
			count.text = " %d " % int(line["vehicles"])

## The window that WindowKeeper opens and closes one at a time.
func get_window_control() -> Control:
	return _panel


func close() -> void:
	_clear_edit()
	if _panel != null:
		_panel.visible = false


## Leave the actual transport tray uncovered, including its rail options row.
func _fit_above_menu() -> void:
	if _panel == null or _scroll == null:
		return
	var screen_height: float = get_viewport().get_visible_rect().size.y if is_inside_tree() else 720.0
	var menu_edge: float = _toolbar.menu_top() if is_instance_valid(_toolbar) and _toolbar.is_inside_tree() else screen_height - UiTheme.DESK_HEIGHT
	var chrome: float = _panel.get_combined_minimum_size().y - _scroll.get_combined_minimum_size().y
	# Use available height instead of an arbitrary 200/360px cap. Container
	# minimums settle after wrapping, so _process rechecks when needed.
	var available: float = maxf(20.0, menu_edge - UiTheme.WINDOW_TOP - chrome - UiTheme.SCREEN_EDGE)
	var wanted: float = maxf(20.0, _list.get_combined_minimum_size().y)
	var height: float = minf(available, wanted) if is_inside_tree() else minf(available, 360.0)
	if not is_equal_approx(height, _last_height):
		_last_height = height
		_scroll.custom_minimum_size.y = height
		_panel.size = Vector2.ZERO
