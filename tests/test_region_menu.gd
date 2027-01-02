extends RefCounted
## Start menu region and real city plan: no placeholder city written on first launch.

static func run(assert_fn: Callable) -> void:
	_test_highway_spans(assert_fn)
	_test_plot_save_identity(assert_fn)
	_test_city_footprint_detail(assert_fn)
	_test_region_reopen_cache(assert_fn)
	_test_road_entry_info(assert_fn)
	_test_starter_routes(assert_fn)
	_test_title_rendering(assert_fn)
	_test_region_save_guards(assert_fn)
	var mumbai: RegionMap = RegionMap.new()
	mumbai.generate(RegionLand.MUMBAI_SEED)
	var named: PackedStringArray = []
	for p: Dictionary in mumbai.plots:
		named.append(str(p["name"]))
	var all_names: String = " ".join(named)
	assert_fn.call(mumbai.land_version == RegionLand.MUMBAI_VERSION and all_names.contains("Andheri") and all_names.contains("Malad") and all_names.contains("Borivali"), "Mumbai region: real named geographic plots")
	var coast: RegionLand = RegionLand.new(mumbai.seed_value, mumbai.land_version)
	var dem: MumbaiLand = MumbaiLand.shared()
	assert_fn.call(coast.height(512, 0) == dem.height(256, 0) and coast.height(512, 768) == dem.height(256, 960), "Mumbai region: real DEM from north to south")
	var wet: int = 0
	var dry: int = 0
	for y: int in range(0, 768, 32):
		for x: int in range(0, 1024, 32):
			if coast.height(x, y) < 0.0:
				wet += 1
			else:
				dry += 1
	assert_fn.call(wet > 0 and dry > 0, "Mumbai region: real sea and land")
	var old_region: RegionMap = RegionMap.new()
	old_region.from_dict(mumbai.to_dict())
	assert_fn.call(old_region.land_version == RegionLand.MUMBAI_VERSION and old_region.plots == mumbai.plots, "Mumbai region: landscape version and named plots survive saving")
	var mumbai_screen: RegionScreen = RegionScreen.new()
	mumbai_screen.open(mumbai, null, true)
	assert_fn.call(mumbai_screen._title.text == "Mumbai region", "Mumbai region: menu identifies the real region")
	assert_fn.call(mumbai_screen._region_stats.text == "0 saved cities · 0 people", "Mumbai region: no fictional real-world population in the title")
	var water_id: int = -1
	var dry_id: int = -1
	var profiles_match: bool = true
	for plot_id: int in mumbai_screen._site_profiles:
		var profile: Dictionary = mumbai_screen._site_profiles[plot_id]
		profiles_match = profiles_match and is_equal_approx(float(profile["buildable"]), coast.buildable_share(mumbai.plot_origin(plot_id), mumbai.plot_dims(plot_id), RegionScreen.SITE_SAMPLE_STEP))
		if profile["dry"] == 0.0:
			water_id = plot_id
		elif profile["buildable"] > 0.0:
			dry_id = plot_id
	assert_fn.call(profiles_match and water_id >= 0 and dry_id >= 0, "Mumbai region: actual plot samples distinguish open water and buildable terrain")
	if water_id >= 0:
		mumbai_screen._selected = water_id
		mumbai_screen._update_buttons()
		assert_fn.call(mumbai_screen._info.text.contains("0.0% dry") and mumbai_screen._info.text.contains("Raise land before building") and mumbai_screen._found.visible, "Mumbai region: water plot warns before building while retaining terraforming start")
		assert_fn.call(mumbai_screen._plot_choice.get_item_text(mumbai_screen._plot_choice.selected).ends_with("Water"), "Mumbai region: plot list identifies water without clicking each plot")
		var water_pick: Array[int] = []
		mumbai_screen.found_requested.connect(func(id: int, _name: String) -> void: water_pick.append(id))
		mumbai_screen._travel()
		assert_fn.call(water_pick == [water_id], "Mumbai region: water plot remains selectable")
	if dry_id >= 0:
		mumbai_screen._selected = dry_id
		mumbai_screen._update_buttons()
		assert_fn.call(mumbai_screen._info.text.contains("Terrain estimate:") and mumbai_screen._info.text.contains("buildable") and not mumbai_screen._info.text.contains("No dry ground"), "Mumbai region: available dry land shows a sampled estimate")
	mumbai_screen.free()
	var region: RegionMap = RegionMap.new()
	region.generate(97)
	var world: SimWorld = SimWorld.new(19, 128, 128)
	world.wide.region_seed = region.seed_value
	world.wide.plot_id = 0
	world.terrain.heights.fill(2.0)
	world.terrain.set_corner_height(0, 0, -20.0)
	world.road_graph.road_tiles[Vector2i(32, 32)] = "highway"
	world.road_graph.road_tiles[Vector2i(64, 64)] = "road"
	world.transit.tracks["train"] = {Vector2i(96, 96): 1, Vector2i(32, 32): 1}
	world.road_graph.road_tiles[Vector2i(48, 48)] = "highway"
	world.buildings[1] = {"origin": Vector2i(16, 16), "size": Vector2i(4, 4), "floors": 2}
	var plan: PackedByteArray = RegionMap.plan_from_world(world)
	assert_fn.call(plan.size() == RegionMap.PLAN_SIZE * RegionMap.PLAN_SIZE, "Region menu: bounded painted city plan")
	assert_fn.call(plan[0] == 1 and plan[12 * RegionMap.PLAN_SIZE + 12] == 3, "Region menu: actual water and building footprint")
	assert_fn.call(plan[36 * RegionMap.PLAN_SIZE + 36] == 4 and plan[48 * RegionMap.PLAN_SIZE + 48] == 5 and plan[72 * RegionMap.PLAN_SIZE + 72] == 6, "Region menu: actual highway, road and railway")
	assert_fn.call(plan[24 * RegionMap.PLAN_SIZE + 24] == RegionMap.PLAN_HIGHWAY_RAIL, "Region menu: highway and rail survive in the same sample")
	var normal: Image = RegionScreen._plan_texture(plan).get_image()
	var highlighted: Image = RegionScreen._plan_texture(plan, true).get_image()
	assert_fn.call(normal.get_pixel(48, 24) != normal.get_pixel(49, 24), "Region menu: shared map cell displays both route colours")
	assert_fn.call(highlighted.get_pixel(48, 24) == normal.get_pixel(48, 24) and highlighted.get_pixel(49, 24) == normal.get_pixel(49, 24) and highlighted.get_pixel(0, 0).v < normal.get_pixel(0, 0).v, "Region menu: highlighting dims surroundings but preserves each route")
	# Decode the same actual saved layers, not a second running simulation.
	world.road_graph.tile_layer.set_value(32, 32, float(world.road_graph.get_road_def("highway")["id"]))
	world.road_graph.tile_layer.set_value(48, 48, float(world.road_graph.get_road_def("highway")["id"]))
	world.road_graph.tile_layer.set_value(64, 64, float(world.road_graph.get_road_def("road")["id"]))
	var data: Dictionary = {
		"city_name": "Legacy plan", "width": world.width, "height": world.height,
		"layers": {"terrain": world.terrain.to_bytes(), "roads": world.road_graph.tile_layer.to_bytes()},
		"buildings": world.buildings.duplicate(true),
		"runtime": {"wide": world.wide.to_dict(), "transit": {"tracks": world.transit.tracks.duplicate(true)}},
	}
	assert_fn.call(RegionMap.plan_from_saved_data(data) == plan, "Region menu: saved layers produce exactly the live city's plan")
	var dir: String = "user://region-plan-test-%d" % Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(dir)
	var path: String = dir.path_join("Legacy.city")
	var auto_path: String = dir.path_join("Legacy.auto.city")
	var saved: bool = SaveLoad._write_and_swap({"name": "Legacy plan", "saved_at": 1.0}, data, path)
	# A newer unrelated autosave must never replace this plot's actual plan.
	var wrong: Dictionary = data.duplicate(true)
	wrong["runtime"]["wide"]["plot_id"] = 1
	SaveLoad._write_and_swap({"name": "Legacy plan", "saved_at": 2.0}, wrong, auto_path)
	var hash: String = FileAccess.get_sha256(path)
	region.plots[0]["status"] = "player"
	region.plots[0]["name"] = "Legacy plan"
	region.plots[0]["save"] = path
	var legacy_screen: RegionScreen = RegionScreen.new()
	legacy_screen.open(region, null, true)
	assert_fn.call(legacy_screen._legacy_plans == [0], "Region menu: old plot preview queued without loading the city")
	legacy_screen._process(0.0)
	assert_fn.call(saved and region.plots[0].get("plan") == plan and legacy_screen._plans.has(0), "Region menu: old plot shows newest matching saved layout")
	assert_fn.call(FileAccess.get_sha256(path) == hash and region.plots[0]["save"] == path, "Region menu: backfill never rewrites saved city or its link")
	legacy_screen.free()
	# A valid existing map must refresh when the actual saved city changes.
	var newer: Dictionary = data.duplicate(true)
	newer["runtime"]["transit"]["tracks"]["train"][Vector2i(80, 80)] = 1
	SaveLoad._write_and_swap({"name": "Legacy plan", "saved_at": 3.0, "population": 120}, newer, auto_path)
	var newer_plan: PackedByteArray = RegionMap.plan_from_saved_data(newer)
	var auto_hash: String = FileAccess.get_sha256(auto_path)
	var original_pop: int = int(region.plots[0]["pop"])
	var fresh_screen := RegionScreen.new()
	fresh_screen.open(region, null, true)
	assert_fn.call(fresh_screen._plans.has(0) and fresh_screen._legacy_plans.has(0), "Region menu: existing map stays visible while newer saved layout is checked")
	fresh_screen._selected = 0
	fresh_screen._update_buttons()
	fresh_screen._process(0.0)
	assert_fn.call(newer_plan != plan and region.plots[0]["plan"] == newer_plan, "Region menu: newer matching autosave refreshes a previously painted city")
	assert_fn.call(fresh_screen._info.text.contains("120 people") and int(region.plots[0]["pop"]) == original_pop, "Region menu: preview uses saved population without changing simulation population")
	assert_fn.call(FileAccess.get_sha256(path) == hash and FileAccess.get_sha256(auto_path) == auto_hash, "Region menu: refreshing an existing plan does not modify either city save")
	assert_fn.call(not region.backfill_plot_plan(0), "Region menu: current preview need not decode the same saved snapshot again")
	# An old painting can be refreshed from its exact same source snapshot
	# without treating an older saved city as if it were newer.
	region.plots[0]["plan_version"] = 1
	region.plots[0]["plan"] = plan
	assert_fn.call(region.backfill_plot_plan(0) and region.plots[0]["plan"] == newer_plan and region.plots[0]["plan_version"] == RegionMap.PLAN_PAINT_VERSION, "Region menu: older painting version refreshes the same snapshot without changing its date")
	fresh_screen.free()
	var refreshed: RegionMap = RegionMap.new()
	refreshed.from_dict(region.to_dict())
	assert_fn.call(refreshed.plots[0]["plan_saved_at"] == 3.0 and refreshed.plots[0]["plan_population"] == 120, "Region menu: optional preview timestamp and population survive region save/load")
	# A more recent recorded live city must not rewind to the saved snapshot.
	region.plots[0]["plan"] = plan
	region.plots[0]["plan_saved_at"] = 4.0
	region.plots[0].erase("plan_population")
	assert_fn.call(not region.backfill_plot_plan(0) and region.plots[0]["plan"] == plan, "Region menu: older autosave cannot replace a newer live preview")
	region.current_plot = 0
	var live_screen := RegionScreen.new()
	live_screen.open(region, world, true)
	assert_fn.call(not live_screen._legacy_plans.has(0), "Region menu: the current live city is not queued for a saved preview")
	live_screen.free()
	DirAccess.remove_absolute(auto_path)
	DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(dir)
	region.plots[0]["save"] = ""
	region.plots[0]["plan"] = plan
	region.plots[0]["status"] = "player"
	region.current_plot = 0
	var restored: RegionMap = RegionMap.new()
	restored.from_dict(region.to_dict())
	assert_fn.call(restored.plots[0].get("plan") == plan, "Region menu: compact plan survives region save/load")
	restored.plots[0].erase("plan")
	var old: RegionMap = RegionMap.new()
	old.from_dict(restored.to_dict())
	assert_fn.call(not old.plots[0].has("plan"), "Region menu: old region files without a plan still load")
	var screen: RegionScreen = RegionScreen.new()
	screen.open(region, null, true)
	assert_fn.call(screen._route_toggle.visible and screen._route_legend.visible and screen._route_plans.has(0), "Region menu: route highlighting and legend are available before selecting a plot")
	screen._route_toggle.button_pressed = true
	assert_fn.call(screen._route_toggle.button_pressed and screen._route_summary[0]["highway"] and screen._route_summary[0]["rail"], "Region menu: highlight control and recorded route summary include both kinds")
	assert_fn.call(not screen._site_profiles.has(0), "Region menu: saved city uses its own terraformed preview, not original site estimates")
	assert_fn.call(screen._region_stats.text == "1 saved cities · %s people" % UiTheme.number(RegionScreen._display_population(restored.plots[0])), "Region menu: title reports actual saved-city population")
	assert_fn.call(screen._selected == -1 and not screen._back.visible and not screen._fund.visible, "Region menu: new player has no fake active city or funding action")
	assert_fn.call(screen._canvas.offset_left == RegionScreen.TITLE_LEFT and screen._canvas.offset_top == RegionScreen.TITLE_TOP, "Region menu: title map begins beside the approved left card")
	assert_fn.call(screen._canvas.offset_bottom == -16.0 and screen._canvas.offset_right == -RegionScreen.TITLE_DETAILS_WIDTH and screen._actions.vertical, "Region menu: map uses full height with details beside it, not covering it")
	var plot: int = 1
	while str(region.plots[plot]["status"]) == "player":
		plot += 1
	var choice_index: int = -1
	for i: int in range(1, screen._plot_choice.item_count):
		if screen._plot_choice.get_item_id(i) == plot:
			choice_index = i
			break
	assert_fn.call(choice_index > 0, "Region menu: named plot choices available for keyboard navigation")
	screen._plot_choice.item_selected.emit(choice_index)
	assert_fn.call(screen._selected == plot, "Region menu: named plot choice selects the matching plot")
	var picked: Array[int] = []
	screen.found_requested.connect(func(id: int, _name: String) -> void: picked.append(id))
	screen._travel()
	assert_fn.call(picked == [plot], "Region menu: choosing empty land requests new city options")
	screen._selected = 0
	screen._update_buttons()
	assert_fn.call(screen._info.text.contains("Recorded routes: highways and railways"), "Region menu: saved plot details say which transport is recorded")
	var opened: Array[int] = []
	screen.travel_requested.connect(func(id: int) -> void: opened.append(id))
	screen._travel()
	assert_fn.call(opened == [0], "Region menu: selecting saved city requests travel even if its plot was current")
	screen.hide_title()
	assert_fn.call(not screen.visible, "Region menu: leaving title closes map layer")
	screen.free()
	var menu: MainMenu = MainMenu.new()
	menu.setup(GameSettings.new())
	menu.region_home = true
	menu.region_provider = func() -> RegionMap: return region
	menu.show_start(false)
	assert_fn.call(not menu._shade.visible and menu._root.mouse_filter == Control.MOUSE_FILTER_IGNORE, "Region menu: main page permits map input outside buttons")
	assert_fn.call(menu._panel.anchor_right == 0.0 and menu._panel.anchor_bottom == 0.5 and menu._panel.custom_minimum_size.x == MainMenu.REGION_CARD_WIDTH, "Region menu: home controls anchored in the left card")
	var actions: Dictionary = {}
	var bar: VBoxContainer = menu._body.get_child(0) as VBoxContainer
	for child: Node in bar.get_children():
		if child is Button:
			actions[(child as Button).text] = child
	assert_fn.call(actions.has("New City") and actions.has("Load City") and actions.has("Settings") and actions.has("Quit") and actions.has("More"), "Region menu: all primary actions visible with secondary features accessible")
	if FileAccess.file_exists(SaveFiles.RESIDENTIAL_SAMPLE):
		assert_fn.call(actions.has("Alder Vale") and menu._sample_preview != null, "Region menu: actual bundled sample is named and has a preview")
		var samples: Array[String] = []
		menu.load_city_requested.connect(func(path: String) -> void: samples.append(path))
		if actions.has("Alder Vale"):
			(actions["Alder Vale"] as Button).pressed.emit()
		assert_fn.call(samples == [SaveFiles.RESIDENTIAL_SAMPLE], "Region menu: sample card opens the real bundled city")
	if actions.has("Load City"):
		(actions["Load City"] as Button).pressed.emit()
		assert_fn.call(menu._page == "load" and menu._shade.visible and menu._panel.anchor_bottom == 1.0, "Region menu: Load opens its normal page")
		menu._open("home")
	if actions.has("More"):
		# The previous page is rebuilt on return, so obtain the current menu button.
		for child: Node in menu._body.get_child(0).get_children():
			if child is MenuButton:
				var popup: PopupMenu = (child as MenuButton).get_popup()
				# The AI Player page is hidden while FeatureAvailability.AI_PLAYER_MENU_VISIBLE is false.
				var expected: int = 4 if FeatureAvailability.AI_PLAYER_MENU_VISIBLE else 3
				assert_fn.call(popup.item_count == expected, "Region menu: Mods, Help and Controls retained (AI Player only when SHOW_AI_MENU)")
				popup.id_pressed.emit(expected - 1)
				assert_fn.call(menu._page == "controls", "Region menu: More opens Controls")
				break
		menu._open("home")
	menu.show_new_on_plot(plot, "Test Plot")
	assert_fn.call(MainMenu.new_city_plot == plot and menu._page == "new" and menu._shade.visible, "Region menu: chosen plot stays selected on New City settings")
	menu._open("home")
	assert_fn.call(not menu._shade.visible, "Region menu: back from New City reveals the region")
	menu.close()
	menu.toggle_visible()
	var returns: Array[bool] = []
	menu.region_requested.connect(func() -> void: returns.append(true))
	for child: Node in menu._body.get_children():
		if child is Button and (child as Button).text == "Return to Region":
			(child as Button).pressed.emit()
	assert_fn.call(returns == [true], "Region menu: pause page has direct Return to Region action")
	menu.free()
	MainMenu.new_city_plot = -1
	MainMenu.new_city_land = ""
	MainMenu.new_city_own_land = false


## Real command bus crossings keep the high-speed route in the map even when the
## street owns the ground tile. Save decoding uses the same RoadGraph query.
static func _test_highway_spans(assert_fn: Callable) -> void:
	for level: String in ["bridge", "tunnel"]:
		var world: SimWorld = SimWorld.new(5, 64, 64)
		world.milestones.unlock_all()
		world.terrain.heights.fill(2.0)
		world.funds = 10000000
		var route: bool = world.command_bus.place_shaped_road(Vector2i(25, 10), Vector2i(25, 30), "highway", "straight", false, level)
		var crossing: bool = world.command_bus.place_road(Vector2i(5, 20), Vector2i(50, 20), "street")
		var tile: Vector2i = Vector2i(25, 20)
		assert_fn.call(route and crossing and world.road_graph.get_road_type(tile) == "street" and not world.road_graph.span_flanks(tile).is_empty(), "Region menu: real highway %s crosses a ground street" % level)
		var plan: PackedByteArray = RegionMap.plan_from_world(world)
		var at: int = (tile.y * RegionMap.PLAN_SIZE / 64) * RegionMap.PLAN_SIZE + tile.x * RegionMap.PLAN_SIZE / 64
		assert_fn.call(plan[at] == 4, "Region menu: highway %s keeps the crossing cell gold" % level)
		var data: Dictionary = SaveLoad.save_to_dict(world)
		assert_fn.call(RegionMap.plan_from_saved_data(data) == plan, "Region menu: saved highway %s paints exactly like the live route" % level)
		# A broken or legacy missing span is not guessed from adjacent roads.
		data["runtime"]["road_extras"]["span"] = {}
		assert_fn.call(RegionMap.plan_from_saved_data(data)[at] == 5, "Region menu: no invented highway without a recorded %s span" % level)


## The map and its travel action must agree on which save belongs to this plot.
static func _test_plot_save_identity(assert_fn: Callable) -> void:
	var region: RegionMap = RegionMap.new()
	region.generate(97)
	var dims: Vector2i = region.plot_dims(0)
	var city: SimWorld = SimWorld.new(42, dims.x, dims.y)
	city.city_name = "Crossing town"
	city.wide.region_seed = region.seed_value
	city.wide.plot_id = 0
	city.terrain.heights.fill(2.0)
	city.milestones.unlock_all()
	city.funds = 1000000
	city.command_bus.place_road(Vector2i(8, 12), Vector2i(20, 12), "highway")
	var data: Dictionary = SaveLoad.save_to_dict(city)
	var dir: String = "user://region-identity-%d" % Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(dir)
	var path: String = dir.path_join("Crossing town.city")
	var auto_path: String = dir.path_join("Crossing town.auto.city")
	region.record_world(city, path)
	SaveLoad._write_and_swap({"name": city.city_name, "saved_at": 1.0}, data, path)
	var wrong: Dictionary = data.duplicate(true)
	wrong["funds"] = 76543
	wrong["runtime"]["wide"]["plot_id"] = 1
	SaveLoad._write_and_swap({"name": city.city_name, "saved_at": 2.0}, wrong, auto_path)
	var opened: SimWorld = region.load_plot_city(0)
	assert_fn.call(opened != null and opened.wide.plot_id == 0 and opened.funds == int(data["funds"]), "Region travel: a newer save from a different plot cannot replace the chosen city")
	wrong["runtime"]["wide"]["plot_id"] = 0
	wrong["runtime"]["wide"]["region_seed"] = 98
	SaveLoad._write_and_swap({"name": city.city_name, "saved_at": 3.0}, wrong, auto_path)
	opened = region.load_plot_city(0)
	assert_fn.call(opened != null and opened.wide.region_seed == 97 and opened.funds == int(data["funds"]), "Region travel: a different region with the same plot and name is rejected")
	wrong["runtime"]["wide"]["region_seed"] = 97
	wrong["city_name"] = "Other town"
	SaveLoad._write_and_swap({"name": city.city_name, "saved_at": 4.0}, wrong, auto_path)
	opened = region.load_plot_city(0)
	assert_fn.call(opened != null and opened.city_name == city.city_name and opened.funds == int(data["funds"]), "Region travel: a different city name cannot override the recorded city")
	wrong["city_name"] = city.city_name
	SaveLoad._write_and_swap({"name": city.city_name, "saved_at": 5.0}, wrong, auto_path)
	opened = region.load_plot_city(0)
	assert_fn.call(opened != null and opened.funds == 76543, "Region travel: the newest matching autosave is still used")
	# An old save linked to a region before IDs were stored keeps the chosen plot.
	wrong["runtime"]["wide"]["plot_id"] = -1
	wrong["runtime"]["wide"]["region_seed"] = 0
	SaveLoad._write_and_swap({"name": city.city_name, "saved_at": 6.0}, wrong, auto_path)
	var hash: String = FileAccess.get_sha256(auto_path)
	opened = region.load_plot_city(0)
	assert_fn.call(opened != null and opened.wide.plot_id == 0 and opened.wide.region_seed == 97 and FileAccess.get_sha256(auto_path) == hash, "Region travel: linked legacy saves keep the chosen plot without rewriting their file")
	DirAccess.remove_absolute(path)
	wrong["runtime"]["wide"]["plot_id"] = 1
	SaveLoad._write_and_swap({"name": city.city_name, "saved_at": 7.0}, wrong, auto_path)
	assert_fn.call(region.load_plot_city(0) == null and region.load_plot_city(-1) == null and region.load_plot_city(1) == null, "Region travel: no matching save means no replacement city")
	DirAccess.remove_absolute(auto_path)
	DirAccess.remove_absolute(dir)


## The height shades are derived from the actual building definitions placed in
## the world; a public park is not painted as a block of buildings.
static func _test_city_footprint_detail(assert_fn: Callable) -> void:
	var city: SimWorld = SimWorld.new(42, 128, 128)
	city.terrain.heights.fill(2.0)
	city.milestones.unlock_all()
	city.funds = 1000000
	var sites: Array[Vector2i] = [Vector2i(12, 17), Vector2i(32, 17), Vector2i(52, 17)]
	var zones: Array[int] = [Zones.Type.RESIDENTIAL_LOW, Zones.Type.RESIDENTIAL_MEDIUM, Zones.Type.RESIDENTIAL_HIGH]
	var defs: Array[String] = ["res_l_t1_2x2", "res_m_t1_2x2", "res_h_t2_2x2"]
	var shades: Array[int] = [3, RegionMap.PLAN_MIDRISE, RegionMap.PLAN_HIGHRISE]
	var cells: Array[int] = []
	var placed: bool = true
	for n: int in range(sites.size()):
		var t: Vector2i = sites[n]
		# Create isolated lot fixtures as in test_art_assets, then let the
		# simulation instantiate the actual registered building definition.
		var lid: int = n + 1
		city.lot_subdivider.lots[lid] = {"id": lid, "origin": t, "size": Vector2i(2, 2), "zone_type": zones[n], "road_tile": t - Vector2i(0, 1), "facing": Vector2i(0, -1), "building_id": -1}
		var id: int = city.spawn_building(lid, city.building_registry.get_def(defs[n]), false)
		if id < 0:
			placed = false
			continue
		var origin: Vector2i = city.buildings[id]["origin"]
		cells.append((origin.y * RegionMap.PLAN_SIZE / city.height) * RegionMap.PLAN_SIZE + origin.x * RegionMap.PLAN_SIZE / city.width)
	var park_at: Vector2i = Vector2i(72, 17)
	var park: bool = city.services.place_service(park_at, "large_park", city) >= 0
	var park_cell: int = (park_at.y * RegionMap.PLAN_SIZE / city.height) * RegionMap.PLAN_SIZE + park_at.x * RegionMap.PLAN_SIZE / city.width
	var plan: PackedByteArray = RegionMap.plan_from_world(city)
	assert_fn.call(placed and cells.size() == 3 and plan[cells[0]] == shades[0] and plan[cells[1]] == shades[1] and plan[cells[2]] == shades[2], "Region menu: actual low, middle and taller buildings retain their footprint heights")
	assert_fn.call(park and plan[park_cell] == RegionMap.PLAN_OPEN_SPACE, "Region menu: actual public park has its own painted footprint")
	assert_fn.call(RegionMap.plan_from_saved_data(SaveLoad.save_to_dict(city)) == plan, "Region menu: height and park detail is identical in real saved and live cities")
	if cells.size() == 3:
		var tex: Image = RegionScreen._plan_texture(plan).get_image()
		var low: Color = tex.get_pixel((cells[0] % RegionMap.PLAN_SIZE) * 2, cells[0] / RegionMap.PLAN_SIZE)
		var mid: Color = tex.get_pixel((cells[1] % RegionMap.PLAN_SIZE) * 2, cells[1] / RegionMap.PLAN_SIZE)
		var high: Color = tex.get_pixel((cells[2] % RegionMap.PLAN_SIZE) * 2, cells[2] / RegionMap.PLAN_SIZE)
		assert_fn.call(low.v < mid.v and mid.v < high.v, "Region menu: height levels produce distinct lighter map shades")
	# The route palette and legacy byte codes must not change. A shared sample
	# keeps a taller footprint even if an adjacent lower footprint is visited last.
	city.buildings[99999] = {"origin": sites[2], "size": Vector2i.ONE, "height_m": 6.0}
	assert_fn.call(cells.size() == 3 and RegionMap.plan_from_world(city)[cells[2]] == RegionMap.PLAN_HIGHRISE, "Region menu: lower neighbouring footprint cannot hide taller sampled building")

## Opening the same region again must not redraw unmodified terrain or recreate
## unchanged city textures, but actual new snapshots and changed plots still win.
static func _test_region_reopen_cache(assert_fn: Callable) -> void:
	var region: RegionMap = RegionMap.new()
	region.generate(97)
	var dims: Vector2i = region.plot_dims(0)
	var city: SimWorld = SimWorld.new(42, dims.x, dims.y)
	city.terrain.heights.fill(2.0)
	city.wide.region_seed = region.seed_value
	city.wide.plot_id = 0
	city.milestones.unlock_all()
	city.funds = 1000000
	region.record_world(city, "")
	var screen: RegionScreen = RegionScreen.new()
	screen.open(region, null, true)
	var landscape: ImageTexture = screen._landscape
	var city_texture: ImageTexture = screen._plans[0]
	var route_texture: ImageTexture = screen._route_plans[0]
	var original_profiles: Dictionary = screen._site_profiles.duplicate(true)
	screen.hide_title()
	screen.open(region, null, true)
	assert_fn.call(screen._landscape == landscape and screen._plans[0] == city_texture and screen._route_plans[0] == route_texture, "Region reopen: identical terrain and city snapshots reuse both textures")
	assert_fn.call(screen._site_profiles == original_profiles, "Region reopen: unchanged starting-site samples are retained")
	var built: bool = city.command_bus.place_road(Vector2i(8, 16), Vector2i(24, 16), "highway")
	region.record_world(city, "")
	screen.open(region, null, true)
	assert_fn.call(built and screen._landscape == landscape and screen._plans[0] != city_texture and screen._route_summary[0]["highway"], "Region reopen: new actual highway repaints just the changed city")
	var changed_texture: ImageTexture = screen._plans[0]
	region.plots[0]["plan_population"] = 123
	screen.open(region, null, true)
	screen._selected = 0
	screen._update_buttons()
	assert_fn.call(screen._plans[0] == changed_texture and screen._info.text.contains("123 people"), "Region reopen: same snapshot picture still refreshes population text")
	var changed_site: int = -1
	for p: Dictionary in region.plots:
		var r: Rect2i = p["rect"]
		if int(p["id"]) != 0 and r.size.x > 1:
			changed_site = int(p["id"])
			region._set_rect(p, Rect2i(r.position, Vector2i(1, r.size.y)))
			break
	assert_fn.call(changed_site >= 0, "Region reopen: test region has a wider available plot")
	if changed_site >= 0:
		screen.open(region, null, true)
		var expected: Dictionary = RegionScreen._site_profile(RegionLand.new(region.seed_value, region.land_version), region.plot_origin(changed_site), region.plot_dims(changed_site))
		assert_fn.call(screen._site_profiles[changed_site] == expected, "Region reopen: changed plot dimensions resample the actual terrain")
	region.plots[0].erase("plan")
	screen.open(region, null, true)
	assert_fn.call(not screen._plans.has(0) and not screen._route_plans.has(0) and not screen._route_summary.has(0), "Region reopen: missing plan cannot retain a stale city picture")
	region.land_version = 1
	screen.open(region, null, true)
	assert_fn.call(screen._landscape != landscape and screen._land_source.version == 1, "Region reopen: changed landscape version invalidates the base texture")
	var old: ImageTexture = screen._landscape
	var new_region: RegionMap = RegionMap.new()
	new_region.generate(RegionLand.MUMBAI_SEED)
	screen.open(new_region, null, true)
	assert_fn.call(screen._landscape != old and screen._land_source.region_seed == new_region.seed_value and screen._plans.is_empty(), "Region reopen: a different region never inherits the previous region's pictures")
	screen.free()


## The menu may show real incoming roads, never infer historic through-routes.
static func _test_road_entry_info(assert_fn: Callable) -> void:
	var region: RegionMap = RegionMap.new()
	region.generate(7)
	var source: int = -1
	var target: int = -1
	for p: Dictionary in region.plots:
		var id: int = int(p["id"])
		for nb: Dictionary in region.neighbours_of(id):
			if nb["side"] == "east" and region.plot_origin(id).y == region.plot_origin(int(nb["id"])).y:
				source = id
				target = int(nb["id"])
				break
		if source >= 0:
			break
	assert_fn.call(source >= 0, "Region menu: adjacent source and destination for road-entry check")
	if source < 0:
		return
	region.plots[source]["status"] = "player"
	region.plots[target]["status"] = "free"
	var screen: RegionScreen = RegionScreen.new()
	screen.open(region, null, true)
	screen._selected = target
	screen._update_buttons()
	assert_fn.call(not screen._info.text.contains("Neighbour road entry") and screen._entry_tiles.is_empty(), "Region menu: absent crossing does not invent a road")
	var dims: Vector2i = region.plot_dims(source)
	var city: SimWorld = SimWorld.new(7, dims.x, dims.y)
	city.terrain.heights.fill(2.0)
	city.funds = 2000000
	city.milestones.unlock_all()
	var placed: bool = city.command_bus.place_road(Vector2i(dims.x - 8, 40), Vector2i(dims.x - 1, 40), "road")
	region.set_ports(source, region.collect_ports(city, source))
	screen.refresh()
	assert_fn.call(placed and region.ports_into(target)["road"].has(Vector2i(0, 40)), "Region menu: actual road reaches neighbour plot")
	assert_fn.call(screen._info.text.contains("Neighbour road entry: 1 recorded border tile") and screen._info.text.contains("No recorded routes for this plot"), "Region menu: incoming road opportunity distinguished from a through-route")
	assert_fn.call(screen._entry_plot == target and screen._entry_tiles == [Vector2i(0, 40)], "Region menu: marker uses exact actual incoming tile")
	var rect: Rect2 = Rect2(100, 200, 256, 128)
	var points: PackedVector2Array = RegionScreen._entry_points(rect, Vector2i(256, 128), [Vector2i(0, 40), Vector2i(255, 64), Vector2i(80, 0), Vector2i(90, 127)])
	assert_fn.call(points == PackedVector2Array([Vector2(100.5, 240.5), Vector2(355.5, 264.5), Vector2(180.5, 200.5), Vector2(190.5, 327.5)]), "Region menu: markers project tile centres to map rectangle for all four edges")
	screen._selected = source
	screen._update_buttons()
	assert_fn.call(screen._entry_tiles.is_empty(), "Region menu: selecting a built city clears the empty-plot markers")
	screen._selected = target
	screen._update_buttons()
	region.set_ports(source, {"road": [], "power": [region.plot_origin(source) + Vector2i(dims.x - 1, 40)], "water": []})
	screen.refresh()
	assert_fn.call(not screen._info.text.contains("Neighbour road entry") and screen._entry_tiles.is_empty(), "Region menu: removing recorded roads updates info and markers; power crossing is not a road")
	# A real route built to the border is represented by its exact local tile,
	# not by a guessed line through the next city or a downsampled pixel.
	city.city_name = "Neighbour route test"
	city.wide.region_seed = region.seed_value
	city.wide.plot_id = source
	city.wide.land_rect = region.plots[source]["rect"]
	city.wide.land_from_region = true
	city.funds = 10000000
	var highway: bool = city.command_bus.place_road(Vector2i(dims.x - 40, 60), Vector2i(dims.x - 1, 60), "highway")
	var rail: bool = city.command_bus.build_transit_line("train", [Vector2i(dims.x - 40, 80), Vector2i(dims.x - 1, 80)], 1)
	assert_fn.call(highway and rail, "Region menu: real highway and railway built to border")
	var path: String = "user://route-preview-%d.city" % Time.get_ticks_usec()
	assert_fn.call(SaveLoad.save_to_file(city, path), "Region menu: save with real highway and railway edges")
	region.record_world(city, path)
	screen.refresh()
	assert_fn.call(screen._highway_entries == [Vector2i(0, 60)] and screen._rail_entries == [Vector2i(0, 80)], "Region menu: actual highway/rail ends project to neighbour's exact border tile")
	assert_fn.call(screen._info.text.contains("Not confirmed connections") and screen._info.text.contains("1 highway, 1 railway"), "Region menu: endpoints explicitly do not claim a connected regional route")
	var restored: RegionMap = RegionMap.new()
	restored.from_dict(region.to_dict())
	assert_fn.call(restored.preview_route_entries(target) == region.preview_route_entries(target), "Region menu: exact route-end metadata survives region save/load")
	# Old region save lacking preview metadata decodes it from the actual saved city.
	restored.plots[source].erase("plan")
	restored.plots[source].erase("plan_route_edges")
	restored.plots[source].erase("plan_route_rect")
	var hash: String = FileAccess.get_sha256(path)
	assert_fn.call(restored.backfill_plot_plan(source) and restored.preview_route_entries(target) == region.preview_route_entries(target) and FileAccess.get_sha256(path) == hash, "Region menu: exact route ends backfill without changing city save")
	# A moved or standalone plot cannot project its route ends to geographic borders.
	restored.plots[source]["plan_route_rect"] = Rect2i(0, 0, 1, 1)
	assert_fn.call(restored.preview_route_entries(target)["rail"].is_empty(), "Region menu: outdated plot geometry suppresses route ends")
	city.wide.land_from_region = false
	region.record_world(city, path)
	screen.refresh()
	assert_fn.call(screen._highway_entries.is_empty() and screen._rail_entries.is_empty(), "Region menu: standalone map routes never imply geographical entries")
	DirAccess.remove_absolute(path)
	screen.free()


## An opaque map must not render a whole hidden 3D city on each frame.
static func _test_title_rendering(assert_fn: Callable) -> void:
	var region: RegionMap = RegionMap.new()
	region.generate(97)
	var viewport: SubViewport = SubViewport.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(viewport)
	var screen: RegionScreen = RegionScreen.new()
	viewport.add_child(screen)
	screen.open(region, null, true)
	assert_fn.call(viewport.disable_3d and screen.visible, "Region title: opaque map suspends hidden 3D rendering")
	screen.open(region, null, false)
	assert_fn.call(not viewport.disable_3d, "Region title: switching to the in-game region view restores rendering")
	screen.open(region, null, true)
	screen.visible = false
	assert_fn.call(not viewport.disable_3d, "Region title: direct hide on travel restores rendering")
	screen.visible = true
	assert_fn.call(viewport.disable_3d, "Region title: showing the same title again suspends rendering")
	screen.hide_title()
	assert_fn.call(not viewport.disable_3d, "Region title: Continue restores rendering")
	viewport.disable_3d = true
	screen.open(region, null, true)
	screen.close()
	assert_fn.call(viewport.disable_3d, "Region title: preserves an independently disabled 3D viewport")
	viewport.disable_3d = false
	screen.open(region, null, true)
	screen.free()
	assert_fn.call(not viewport.disable_3d, "Region title: removing an open screen releases rendering suspension")
	viewport.free()


class RegionSaveNotice extends Notices:
	var last_title: String = ""
	var last_text: String = ""
	func show_notice(title: String, message: String, _color: Color = UiTheme.ACCENT.lightened(0.3), _category: String = "") -> void:
		last_title = title
		last_text = message


class RegionSaveHost extends WorldHost:
	var recorded: Array[int] = []
	func _record_current() -> void:
		recorded.append(world.wide.plot_id)


class RegionSaveMain extends Node:
	var notices: RegionSaveNotice = RegionSaveNotice.new()
	var main_menu: MainMenu = MainMenu.new()
	var _is_players_city: bool = true
	var save_results: Array[bool] = []
	var host: RegionSaveHost
	func save_city() -> bool:
		return save_results.pop_front() if not save_results.is_empty() else false
	func bind_world(next: SimWorld) -> void:
		host.world = next


## Both the World panel and travel path must not advertise a save that failed.
static func _test_region_save_guards(assert_fn: Callable) -> void:
	var app: RegionSaveMain = RegionSaveMain.new()
	app.main_menu.setup(GameSettings.new())
	var host: RegionSaveHost = RegionSaveHost.new()
	app.host = host
	host.main = app
	host.region = RegionMap.new()
	host.region.generate(97)
	host.world = SimWorld.new(97, 128, 128)
	host.world.wide.region_seed = 97
	host.world.wide.plot_id = 0
	host.region.current_plot = 0
	host.region_screen = RegionWorld.new()
	host.region_screen.visible = false
	app.save_results = [false]
	host.open_region()
	assert_fn.call(host.recorded.is_empty() and not host.region_screen.visible and app.notices.last_title == "Saving failed", "Region: failed World-panel save leaves the city open with a warning and no false record")
	app.save_results = [true]
	host.open_region()
	assert_fn.call(host.recorded == [0] and host.region_screen.visible, "Region: successful World-panel save records and opens the map")
	var target: int = 1
	host.region.plots[target]["status"] = "free"
	host.recorded.clear()
	app.notices.last_title = ""
	app.save_results = [true, false]
	host.travel_to_plot(target)
	assert_fn.call(host.world.wide.plot_id == target and app._is_players_city and not host.region_screen.visible, "Region: after travel the destination remains open if its first save fails")
	assert_fn.call(host.recorded == [0] and app.notices.last_title == "Saving failed", "Region: a failed destination save is not recorded as a saved city")
	app.save_results = [false]
	assert_fn.call(not host.save_and_record_current() and host.recorded == [0], "Region: first-save guard used by the title founding action does not record on failure")
	app.save_results = [true]
	host.open_region()
	assert_fn.call(host.recorded == [0, target] and host.region_screen.visible, "Region: retry can successfully record the same destination and open the map")
	host.region_screen.free()
	app.main_menu.free()
	app.notices.free()
	host.free()
	app.free()


## Exact path projection and save precedence, independent of the optional
## city-start dependency; additionally exercise its real worker once present.
static func _test_starter_routes(assert_fn: Callable) -> void:
	var points: PackedVector2Array = RegionScreen._starter_polyline(
		[Vector2i(4, 0), Vector2i(4, 1), Vector2i(4, 2), Vector2i(5, 2), Vector2i(5, 3)], Vector2i(8, 4))
	assert_fn.call(points == PackedVector2Array([Vector2(4.5 / 8, 0), Vector2(4.5 / 8, 2.5 / 4), Vector2(5.5 / 8, 2.5 / 4), Vector2(5.5 / 8, 1)]), "Starter preview: exact turns and shared border points")
	var region: RegionMap = RegionMap.new()
	region.generate(RegionLand.MUMBAI_SEED)
	var screen: RegionScreen = RegionScreen.new()
	screen.open(region, null, true)
	if not ResourceLoader.exists(RegionScreen.CORRIDOR_PROVIDER):
		assert_fn.call(screen._starter_queue.is_empty() and screen._route_legend.text.contains("Only recorded routes"), "Starter preview: missing dependency shows honest recorded-only fallback")
	else:
		assert_fn.call(not screen._starter_queue.is_empty() and screen._starter_paths.is_empty(), "Starter preview: paths queued without blocking menu opening")
		var id: int = screen._starter_queue.front()
		var key: Array = screen._starter_keys[id]
		screen._selected = id
		screen._step_starter_routes()
		assert_fn.call(screen._starter_thread != null, "Starter preview: selected plot starts on worker")
		if screen._starter_thread != null:
			var deadline: int = Time.get_ticks_msec() + 15000
			while screen._starter_thread.is_alive() and Time.get_ticks_msec() < deadline:
				OS.delay_msec(10)
			assert_fn.call(not screen._starter_thread.is_alive(), "Starter preview: worker finishes")
			screen._starter_queue.clear()
			screen._step_starter_routes()
			assert_fn.call(screen._starter_paths.has(key), "Starter preview: worker publishes exact plot key")
			var provider: GDScript = load(RegionScreen.CORRIDOR_PROVIDER) as GDScript
			var expected: Dictionary = provider.call("preview_plot", region, id)
			var actual: Dictionary = screen._starter_paths.get(key, {})
			var matches: bool = not actual.is_empty()
			for kind: String in ["highways", "rails"]:
				var projected: Array[PackedVector2Array] = []
				for path: Array in expected[kind]:
					projected.append(RegionScreen._starter_polyline(path, region.plot_dims(id)))
				matches = matches and actual.get(kind) == projected
			assert_fn.call(matches, "Starter preview: same real paths as new-city provider")
			screen.open(region, null, true)
			assert_fn.call(screen._starter_paths.has(key) and not screen._starter_queue.has(id), "Starter preview: same land and geometry reuse calculation")
			region.plots[id]["status"] = "player"
			screen.open(region, null, true)
			assert_fn.call(not screen._starter_keys.has(id) and not screen._starter_paths.has(key), "Starter preview: saved cities always suppress planned routes")
	screen._exit_tree()
	screen.free()
