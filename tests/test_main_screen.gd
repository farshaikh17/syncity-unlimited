extends RefCounted
## The main screen: every build card has a picture, every menu has a button on the desk, and the small map shows the city.


static func run(assert_fn: Callable) -> void:
	_test_pictures(assert_fn)
	_test_shared_screen_texts(assert_fn)
	_test_shortcut_translation(assert_fn)
	_test_groups(assert_fn)
	_test_city_header(assert_fn)
	_test_city_map(assert_fn)
	_test_repeated_message(assert_fn)
	_test_place_names(assert_fn)


static func _test_pictures(assert_fn: Callable) -> void:
	var missing: PackedStringArray = PackedStringArray()
	for items_v: Variant in BottomToolbar.ITEMS.values():
		for item: Dictionary in (items_v as Array):
			var picture: CardPicture = CardPicture.create(CardPicture.id_of(item))
			if not picture.has_picture():
				missing.append(str(item["label"]))
			picture.free()
	assert_fn.call(missing.is_empty(), "Every build card has a picture (missing: %s)" % ", ".join(missing))


static func _test_groups(assert_fn: Callable) -> void:
	var seen: Array = []
	for group: Array in BottomToolbar.GROUPS:
		seen.append_array(group)
	var complete: bool = seen.size() == BottomToolbar.CATEGORIES.size()
	for cat: Dictionary in BottomToolbar.CATEGORIES:
		complete = complete and seen.count(cat["id"]) == 1
	assert_fn.call(complete, "Every build menu has exactly one button on the desk")


static func _test_city_map(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 48, 48)
	world.terrain.heights.fill(2.0)
	world.funds = 100000
	world.command_bus.place_road(Vector2i(5, 10), Vector2i(20, 10), "street")
	world.command_bus.zone_area(Rect2i(6, 11, 6, 2), Zones.Type.RESIDENTIAL_LOW)
	assert_fn.call(CityMap.tile_color(world, Vector2i(10, 10)) == CityMap.ROAD, "The small map shows roads")
	assert_fn.call(CityMap.tile_color(world, Vector2i(8, 11)) == UiTheme.RESIDENTIAL, "The small map shows homes in their own colour")
	assert_fn.call(CityMap.view_color(world, Vector2i(8, 11), InfoViewOverlay.ViewMode.ZONES) == Color(InfoViewOverlay.MISSING, 1.0), "Zones minimap highlights missing power")
	world.utilities.power_layer.set_value(8, 11, 1.0)
	assert_fn.call(CityMap.view_color(world, Vector2i(8, 11), InfoViewOverlay.ViewMode.ZONES) == UiTheme.LIGHT_HOME, "Zones minimap uses its residential legend colour")
	var map: CityMap = CityMap.new()
	var overlay: InfoViewOverlay = InfoViewOverlay.new()
	overlay.setup(world)
	map.setup(world, null, overlay)
	map._map_btn.pressed.emit()
	assert_fn.call(map.is_map_open() and map._views.item_count == InfoViewBar.VIEWS.size(), "Map button opens all map views beside the minimap")
	for i: int in range(map._views.item_count):
		map._views.item_selected.emit(i)
		var mode: InfoViewOverlay.ViewMode = map._views.get_item_id(i) as InfoViewOverlay.ViewMode
		assert_fn.call(overlay.current_mode == mode and map._mode == mode, "Minimap and ground share the %s view" % map._views.get_item_text(i))
		if mode not in [InfoViewOverlay.ViewMode.NONE, InfoViewOverlay.ViewMode.ZONES]:
			var heat: Color = InfoViewOverlay.color_for_mode(mode, world, 8, 11)
			assert_fn.call(CityMap.view_color(world, Vector2i(8, 11), mode) == Color(heat, 1.0), "Minimap uses the %s heatmap colour" % map._views.get_item_text(i))
	overlay.set_mode(InfoViewOverlay.ViewMode.POWER)
	assert_fn.call(map._views.get_selected_id() == InfoViewOverlay.ViewMode.POWER and map._row == 0, "External view change restarts a complete minimap paint")
	var requested: Array[String] = []
	map.time_mode_requested.connect(func(mode: String) -> void: requested.append(mode))
	for mode: String in ["noon", "night", "cycle"]:
		(map._time_buttons[mode] as Button).pressed.emit()
		assert_fn.call(requested.back() == mode and (map._time_buttons[mode] as Button).button_pressed, "Minimap time control requests %s" % mode)
	map.free()
	overlay.free()
	world.terrain.heights.fill(-5.0)
	assert_fn.call(CityMap.tile_color(world, Vector2i(40, 40)) == CityMap.WATER, "The small map shows water")


static func _test_repeated_message(assert_fn: Callable) -> void:
	var notices: Notices = Notices.new()
	notices.setup(SimWorld.new(42, 48, 48))
	notices.show_notice("Fire!", "One")
	notices.show_notice("Fire!", "Two")
	assert_fn.call(notices._box.get_child_count() == 1, "The same message is shown once, not twice")
	notices.free()


static func _test_place_names(assert_fn: Callable) -> void:
	assert_fn.call(PlaceNames.side_of(Vector2(0, -3)) == "North" and PlaceNames.side_of(Vector2(5, 0)) == "East" and PlaceNames.side_of(Vector2(-4, 4)) == "South-west", "Places are named by the right compass side")
	var world: SimWorld = SimWorld.new(42, 64, 64)
	assert_fn.call(PlaceNames.of(world, Vector2i(5, 32)) == "West side of the map", "Without a public building nearby, the side of the map is named")

## Even an unusually rich city and a long weather description must leave all controls on screen.
static func _test_city_header(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 48, 48)
	world.city_name = "A very long city name at the edge of the region"
	world.funds = 987654321012345
	var bar: TopBar = TopBar.new()
	bar.setup(world)
	bar.set_weather("Late winter: heavy snowfall and very strong winds across the city", "")
	assert_fn.call(bar._weather_label.clip_text and bar._weather_label.text_overrun_behavior == TextServer.OVERRUN_TRIM_ELLIPSIS, "Long weather descriptions cannot push the main-screen buttons off the bar")
	assert_fn.call(bar._funds_label.clip_text and bar._funds_label.tooltip_text == UiTheme.money(world.funds), "Large balances fit their column and retain the exact amount on hover")
	assert_fn.call(bar._weather_label.tooltip_text == bar._weather_label.text and bar._weather_label.mouse_filter != Control.MOUSE_FILTER_IGNORE, "A shortened weather status retains its full text on hover")
	assert_fn.call(bar._city_label.tooltip_text == world.city_name and bar._city_label.mouse_filter != Control.MOUSE_FILTER_IGNORE, "A shortened city name retains its full text on hover")
	assert_fn.call(bar._funds_label.text == "$987.7T" and TopBar._compact_money(-1234567890) == "-$1.2B" and TopBar._compact_money(123456) == "$123,456", "Treasury notation stays compact for large positive and negative amounts, exact for normal balances")
	assert_fn.call(bar._approval_label.text == "%d%% approval" % roundi(world.civics.rating), "Header uses the real mayor approval, not a made-up happiness score")
	var calls: Array[String] = []
	bar.region_requested.connect(func() -> void: calls.append("region"))
	bar.settings_requested.connect(func() -> void: calls.append("settings"))
	bar._region_button.pressed.emit()
	bar._settings_button.pressed.emit()
	assert_fn.call(calls == ["region", "settings"] and bar._region_button.focus_mode == Control.FOCUS_ALL and bar._settings_button.focus_mode == Control.FOCUS_ALL, "Direct region and settings buttons emit real actions and are keyboard accessible")
	bar.free()


static func _test_shared_screen_texts(check: Callable) -> void:
	var catalog: Variant = JSON.parse_string(FileAccess.get_file_as_string(ScreenTexts.PATH))
	check.call(catalog is Dictionary, "Shared screen text catalog is valid JSON")
	check.call(not FileAccess.get_file_as_string(ScreenTexts.PATH).to_lower().contains("rubbish"), "Shared player-facing explanations use garbage consistently")
	if not catalog is Dictionary:
		return
	var missing: Array[String] = []
	for path: String in ["res://data/services.json", "res://data/utilities.json", "res://data/buildings.json"]:
		var defs: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		var rows: Array = (defs as Dictionary).values() if defs is Dictionary else (defs as Array)
		for row_v: Variant in rows:
			var id: String = str((row_v as Dictionary).get("id", ""))
			if str(ScreenTexts.building(id).get("tooltip", "")).strip_edges().is_empty():
				missing.append(id)
	check.call(missing.is_empty(), "Every stock building has an explanation: %s" % str(missing))
	for group: String in (catalog as Dictionary)["buttons"]:
		for id: String in (catalog as Dictionary)["buttons"][group]:
			check.call(not ScreenTexts.tooltip("buttons", id, group).strip_edges().is_empty(), "Button explanation: " + group + "/" + id)
	check.call(ScreenTexts.tooltip("buttons", "missing", "top_bar", "fallback") == "fallback", "Unknown control uses its caller fallback")
	var copy: Dictionary = ScreenTexts.building("cruise_port")
	copy["tooltip"] = "changed"
	check.call(ScreenTexts.building("cruise_port").get("tooltip") != "changed", "Screens cannot mutate the shared explanations")


static func _test_shortcut_translation(check: Callable) -> void:
	var old: Dictionary = GameSettings._live_shortcuts.duplicate()
	var settings := GameSettings.new()
	check.call(settings.rebind_shortcut(KEY_X, KEY_I), "An unused shortcut key can be assigned")
	check.call(not settings.rebind_shortcut(KEY_Q, KEY_I), "One key cannot bind two actions")
	settings.apply_shortcuts()
	var key := InputEventKey.new()
	key.keycode = KEY_I
	check.call(GameSettings.logical_shortcut(key) == KEY_X and GameSettings.shortcut_label(KEY_X) == OS.get_keycode_string(KEY_I), "Controls list and actual action use the same rebound key")
	key.keycode = KEY_X
	check.call(GameSettings.logical_shortcut(key) == KEY_NONE, "Previous key no longer invokes rebound action")
	GameSettings._live_shortcuts = old
