extends RefCounted

static func run(check: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 32, 32)
	world.milestones.unlock_all()
	world.terrain.heights.fill(12.0)
	world.funds = 100000
	world.options.resources_run_out = true
	check.call(world.command_bus.place_service(Vector2i(8, 8), "landfill"), "Warning fixture has a real landfill")
	var landfill: Dictionary = world.services.active_landfills()[0] if not world.services.active_landfills().is_empty() else {}
	if landfill.is_empty():
		check.call(false, "Landfill is active")
		return
	landfill["landfill_fill"] = float(world.services.get_def("landfill")["fill_capacity"]) * 0.9
	var notice: Notices = Notices.new()
	notice.setup(world)
	notice._on_month(1, 0)
	var recorded: Array = world.history.warnings.filter(func(row: Dictionary) -> bool: return row["id"] == "landfill_full")
	check.call(recorded.size() == 1 and recorded[0]["tile"] == landfill["origin"], "Full landfill warning records the actual site")
	notice._on_month(20, 0)
	check.call(world.history.warnings.filter(func(row: Dictionary) -> bool: return row["id"] == "landfill_full").size() == 1, "Ongoing warning never repeats after the former cooldown")
	var restored: SimWorld = SaveLoad.load_from_dict(SaveLoad.save_to_dict(world))
	check.call(restored.history.warnings == world.history.warnings and restored.history.active_warning_ids.has("landfill_full"), "Warnings and active episodes survive reload")
	var again: Notices = Notices.new()
	again.setup(restored)
	again._on_month(21, 0)
	check.call(restored.history.warnings.filter(func(row: Dictionary) -> bool: return row["id"] == "landfill_full").size() == 1, "Reload does not repeat an ongoing issue")
	var restored_site: Dictionary = restored.services.active_landfills()[0]
	restored_site["landfill_fill"] = 0.0
	again._on_month(22, 0)
	restored_site["landfill_fill"] = float(restored.services.get_def("landfill")["fill_capacity"]) * 0.9
	again._on_month(23, 0)
	check.call(restored.history.warnings.filter(func(row: Dictionary) -> bool: return row["id"] == "landfill_full").size() == 2, "A genuinely resolved then recurring problem is a new warning")
	var site: Vector2i = Vector2i(5, 9)
	again.show_warning_at("Fire!", "Fire engines are on their way.", UiTheme.WARN, site)
	again.show_warning_at("Fire!", "Fire engines are on their way.", UiTheme.WARN, site)
	check.call(restored.history.warnings.filter(func(row: Dictionary) -> bool: return row["title"] == "Fire!").size() == 1, "Duplicate event warnings do not spam")
	var toast_tiles: Array[Vector2i] = []
	again.warning_location_requested.connect(func(tile: Vector2i) -> void: toast_tiles.append(tile))
	var fire_toast: Node = again._box.get_child(-1)
	var fire_action: Button = fire_toast.find_child("WarningLocation", true, false) as Button
	check.call(fire_action != null and fire_action.text == "Go to location" and fire_action.focus_mode == Control.FOCUS_ALL, "Fire toast offers a keyboard-accessible location action")
	if fire_action != null:
		fire_action.pressed.emit()
		check.call(toast_tiles == [site] and not (fire_toast as Control).visible, "Fire toast requests the exact tile and dismisses itself")
	var graph: GraphPanel = GraphPanel.new()
	graph.setup(restored)
	var ticker: NewsTicker = NewsTicker.new()
	ticker.setup(restored, null)
	ticker.warnings_requested.connect(graph.open_warnings)
	var warnings_button: Button = ticker.find_child("Warnings", true, false) as Button
	check.call(warnings_button != null, "Warnings button is available directly on the news strip")
	warnings_button.pressed.emit()
	check.call(graph.is_open() and graph._warnings_only, "Warnings opens the actual archive")
	var seen: Array[Vector2i] = []
	graph.warning_location_requested.connect(func(tile: Vector2i) -> void: seen.append(tile))
	var locate: Button = graph.find_child("WarningLocation%d" % (restored.history.warnings.size() - 1), true, false) as Button
	check.call(locate != null and locate.text == "Go to location", "Local warning has a named location button")
	locate.pressed.emit()
	check.call(seen == [site] and not graph.is_open(), "Warning button sends the real tile and closes the archive")
	again.show_notice("Citywide issue", "A citywide problem", UiTheme.WARN)
	var city_action: Button = again._box.get_child(-1).find_child("WarningLocation", true, false) as Button
	check.call(city_action != null and city_action.text == "City-wide overview", "Citywide toast labels the overview action")
	if city_action != null:
		city_action.pressed.emit()
		check.call(toast_tiles.back() == CityHistory.NO_WARNING_TILE, "Citywide toast requests the overview")
	graph.open_warnings()
	var overview: Button = graph.find_child("WarningLocation%d" % (restored.history.warnings.size() - 1), true, false) as Button
	check.call(overview.text == "City-wide overview", "Citywide warnings are honestly labelled")
	overview.pressed.emit()
	check.call(seen.back() == CityHistory.NO_WARNING_TILE, "Citywide warnings request overview rather than fabricated coordinates")
	var old: Dictionary = SaveLoad.save_to_dict(restored)
	old["runtime"]["history"].erase("warnings")
	old["runtime"]["history"].erase("active_warning_ids")
	var old_city: SimWorld = SaveLoad.load_from_dict(old)
	check.call(old_city.history.warnings.is_empty() and old_city.history.active_warning_ids.is_empty(), "Old saves without history fields load")
	graph.free()
	ticker.free()
	notice.free()
	again.free()
