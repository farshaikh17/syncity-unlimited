class_name WorldHost
extends Node
## Owns everything about the wider world in the running game: the tools, views and windows for land, districts, weather,
## disasters, scenarios and the region, and moving between city plots. main.gd only creates it, calls bind() for each city and
## asks it to show or hide with the other windows.

var main: Node
var world: SimWorld
var tools: WorldTools
var district_view: DistrictView
var weather_view: WeatherView
var disaster_view: DisasterView
var resource_view: ResourceView
var panel: WorldPanel
var region_screen: RegionWorld
var region: RegionMap

const DEFAULT_REGION_SEED: int = 1


func attach(p_main: Node) -> void:
	main = p_main
	tools = WorldTools.new()
	tools.name = "WorldTools"
	main.add_child(tools)
	district_view = DistrictView.new()
	district_view.name = "DistrictView"
	main.add_child(district_view)
	weather_view = WeatherView.new()
	weather_view.name = "WeatherView"
	main.add_child(weather_view)
	disaster_view = DisasterView.new()
	disaster_view.name = "DisasterView"
	main.add_child(disaster_view)
	resource_view = ResourceView.new()
	resource_view.name = "ResourceView"
	main.add_child(resource_view)
	resource_view.tool_service = func() -> String:
		var tc: Object = main.get("tool_controller") as Object
		if tc == null:
			return ""
		var ts: ToolState = tc.get("tool_state") as ToolState
		return ts.service_id if ts.mode == ToolState.Mode.SERVICE or ts.mode == ToolState.Mode.UTILITY else ""
	panel = WorldPanel.new()
	panel.name = "WorldPanel"
	main.add_child(panel)
	region_screen = RegionWorld.new()
	region_screen.name = "RegionScreen"
	region_screen.visible = false
	main.add_child(region_screen)
	if RenderingServer.get_video_adapter_type() == RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU:
		weather_view.particle_quality = 1
	tools.tool_changed.connect(_on_tool_changed)
	panel.scenario_requested.connect(start_scenario)
	panel.region_requested.connect(open_region)
	panel.opened.connect(func() -> void: main.get("tool_controller").call("put_tool_away"))
	region_screen.travel_requested.connect(travel_to_plot)
	region_screen.sample_requested.connect(open_sample)
	region_screen.fund_requested.connect(fund_airport)
	region_screen.exit_requested.connect(buy_exit)
	region_screen.towns_toggled.connect(set_computer_towns)


func set_playing(on: bool) -> void:
	panel.visible = on
	if not on:
		panel.close()
		tools.set_none()


## Called for every new, loaded or switched city.
func bind(p_world: SimWorld) -> void:
	world = p_world
	var cam: CameraRig = main.get("camera_rig") as CameraRig
	var day_night: DayNightController = main.get("day_night") as DayNightController
	var notices: Notices = main.get("notices") as Notices
	var sfx: Sfx = main.get("sfx") as Sfx
	var map_view: MapView = main.get("map_view") as MapView
	tools.setup(world, cam)
	district_view.setup(world)
	weather_view.setup(world, cam, day_night)
	disaster_view.setup(world, cam)
	resource_view.setup(world)
	panel.resource_view = resource_view
	panel.setup(world, tools, district_view, weather_view)
	world.wide.terrain_changed.connect(map_view.refresh_region)
	_load_region()
	_load_trophies()
	world.wide.resources.warning.connect(func(_key: String, text: String) -> void: notices.show_notice("Resources", text, UiTheme.WARN))
	var d: DisasterSystem = world.wide.disasters
	d.disaster_warning.connect(func(_kind: String, _days: int, text: String) -> void:
		notices.show_warning_at("Warning!", text, UiTheme.BAD, d.events.back().get("target", CityHistory.NO_WARNING_TILE) if not d.events.is_empty() else CityHistory.NO_WARNING_TILE)
		sfx.play("error"))
	d.disaster_started.connect(func(kind: String, tile: Vector2i) -> void:
		notices.show_warning_at(str(DisasterSystem.KIND_NAMES[kind]) + "!", "Emergency crews are out. Fire stations and hospitals near the area reduce the damage.", UiTheme.BAD, tile))
	d.disaster_ended.connect(func(_kind: String, report: Dictionary) -> void:
		notices.show_notice("%s is over" % str(report["name"]), disaster_text(report), UiTheme.WARN))
	world.wide.achievements.achievement_unlocked.connect(func(_id: String, aname: String) -> void:
		notices.show_notice("Trophy: " + aname, "See all of them in World, Trophies.", UiTheme.GOOD)
		sfx.play("goal")
		AchievementSystem.save_store(world.wide.achievements.unlocked))
	var sc: ScenarioSystem = world.wide.scenario
	sc.scenario_won.connect(func(id: String) -> void:
		var practice_only: bool = world.cheats.has_used()
		notices.show_notice("Scenario won!", "You reached every goal. No new trophy: this city has used cheats." if practice_only else "You reached every goal. Well done, mayor!", UiTheme.GOOD)
		sfx.play("goal")
		if world.wide.achievements.award_scenario(world, id):
			world.wide.scenarios_won_total += 1
			AchievementSystem.save_store(world.wide.achievements.unlocked))
	sc.scenario_lost.connect(func(_id: String) -> void:
		notices.show_notice("Scenario over", "The time ran out or the city went broke. You can keep playing, or start again from World, Scenarios.", UiTheme.BAD)
		sfx.play("error"))
	world.month_passed.connect(func(_m: int, _t: int) -> void:
		if region != null:
			region.step_month()
			region.settle_trade(world)
			world.wide.regional_airport = region.project_done())


## What a disaster did and what it costs, for the notice when it is over.
static func disaster_text(report: Dictionary) -> String:
	var text: String = "%d buildings lost, %d damaged." % [int(report["lost"]), int(report["damaged"])]
	if int(report.get("roads", 0)) + int(report.get("public", 0)) > 0:
		text += " %d road pieces and %d plants or public buildings are broken. Crews repair them within weeks for %s." % [int(report.get("roads", 0)), int(report.get("public", 0)), UiTheme.money(int(report.get("repairs", 0)))]
	if int(report.get("cost", 0)) > 0:
		text += " Clearing up costs %s, and the country pays %s of it." % [UiTheme.money(int(report["cost"])), UiTheme.money(int(report["relief"]))]
	return text


func _on_tool_changed(active: bool) -> void:
	var tc: Object = main.get("tool_controller") as Object
	if active:
		tc.call("put_tool_away")
	tc.call("set_process_unhandled_input", not active)


## Trophies earned in other cities carry over; scenario wins are stored as "scenario:<id>".
func _load_trophies() -> void:
	var stored: Array[String] = AchievementSystem.load_store()
	for id: String in stored:
		if not world.wide.achievements.unlocked.has(id):
			world.wide.achievements.unlocked.append(id)
	world.wide.scenarios_won_total = 0
	for id: String in world.wide.achievements.unlocked:
		if id.begins_with("scenario:"):
			world.wide.scenarios_won_total += 1


func _load_region() -> void:
	if world.wide.region_seed == 0:
		world.wide.region_seed = DEFAULT_REGION_SEED
	region = RegionMap.load_or_create(world.wide.region_seed)
	if world.wide.plot_id < 0 or world.wide.plot_id >= region.plots.size():
		world.wide.plot_id = _pick_free_plot()
	region.current_plot = world.wide.plot_id
	_apply_region_to_world()
	_collect_owed()
	world.wide.region_cities = maxi(1, region.player_cities())


func _pick_free_plot() -> int:
	var wanted: Vector2i = Vector2i(world.width, world.height)
	for p: Dictionary in region.plots:
		if str(p["status"]) != "player" and region.plot_dims(int(p["id"])) == wanted:
			return int(p["id"])
	for p: Dictionary in region.plots:
		if str(p["status"]) != "player" and (p["rect"] as Rect2i).has_area():
			return int(p["id"])
	return 0


## Names of the cities next door follow the plots around this one, and busy neighbours bring trade.
func _apply_region_to_world() -> void:
	region.apply_to_world(world)
	var mv: MapView = main.get("map_view") as MapView
	if mv != null:
		if world.wide.land_from_region:
			mv.set_region_land(RegionLand.new(world.wide.region_seed, world.wide.region_land_version), region.plot_origin(world.wide.plot_id))
		# In the nine-plot region the cities are far apart: from inside one you never see another.
		mv.set_neighbour_skylines(_neighbour_skyline_blocks() if world.wide.land_from_region and not region.has_corridors() else [])


## What the city view needs to draw the cities next door: where each is, how big, and its recorded skyline.
func _neighbour_skyline_blocks() -> Array:
	var out: Array = []
	var here: Vector2i = region.plot_origin(world.wide.plot_id)
	for nb: Dictionary in region.neighbours_of(world.wide.plot_id):
		var id: int = int(nb["id"])
		var p: Dictionary = region.plots[id]
		var sky: PackedFloat32Array = p.get("skyline", PackedFloat32Array()) as PackedFloat32Array
		if int(p["pop"]) < 300 or sky.is_empty():
			continue
		out.append({"offset": region.plot_origin(id) - here, "size": region.plot_dims(id), "skyline": sky})
	return out


## Pays out (or collects) what the player's other cities owed this one, with a notice.
func _collect_owed() -> void:
	var owed: int = region.collect_owed(world)
	if owed != 0:
		var text: String = "Your other cities paid %s for power and water while you were away." if owed > 0 else "This city paid your other cities %s for power and water while you were away."
		(main.get("notices") as Notices).show_notice("Trade in your region", text % UiTheme.money(absi(owed)), UiTheme.GOOD if owed > 0 else UiTheme.WARN)
		region.save()


func _record_current() -> void:
	if region == null or world == null:
		return
	region.record_world(world, SaveFiles.path_for(world.city_name))
	region.current_plot = world.wide.plot_id
	region.save()


## A brand new city on a free plot picked at the start: its land is cut from the region, so the borders match the neighbours.
func new_world_on_plot(plot_id: int, city_name: String) -> SimWorld:
	var map: RegionMap = region if region != null else RegionMap.load_or_create(DEFAULT_REGION_SEED)
	if plot_id < 0 or plot_id >= map.plots.size() or str(map.plots[plot_id]["status"]) == "player":
		return null
	var dims: Vector2i = map.plot_dims(plot_id)
	var next: SimWorld = SimWorld.new(int(map.plots[plot_id]["seed"]), dims.x, dims.y)
	next.city_name = SaveFiles.unique_name(city_name)
	RegionLand.new(map.seed_value, map.land_version).apply(next, map.plot_origin(plot_id))
	next.wide.land_from_region = true
	next.wide.region_seed = map.seed_value
	next.wide.plot_id = plot_id
	next.apply_land_rules()
	CityStart.setup_region(next, RegionLand.new(map.seed_value, map.land_version), map.plot_origin(plot_id))
	return next


## Writes the current city into the region, so its plot shows as taken.
func record_now() -> void:
	_record_current()


## A plot is recorded as saved only after the city write succeeds.
func save_and_record_current() -> bool:
	if not bool(main.call("save_city")):
		(main.get("notices") as Notices).show_notice("Saving failed", "Your city is still open. Free some disk space and save again.", UiTheme.BAD)
		return false
	_record_current()
	return true


func open_region() -> void:
	if not save_and_record_current():
		return
	world.wide.region_cities = maxi(1, region.player_cities())
	region_screen.open(region, world)


## The towns the computer runs, on or off for the whole region.
func set_computer_towns(on: bool) -> void:
	if region == null or world == null or region.computer_towns == on:
		return
	region.set_computer_towns(on)
	_apply_region_to_world()
	region.save()
	region_screen.refresh()


## Buys the strip of land on one side and carries on in the same city on the larger map.
func buy_land(side: String) -> bool:
	if world == null or bool(main.get("_loading_in_progress")):
		return false
	main.call("save_city")
	_record_current()
	var on_region: bool = region != null and world.wide.land_from_region
	var why: String = MapGrowth.why_not(world, side, region if on_region else null)
	if why != "":
		(main.get("notices") as Notices).show_notice("This land can't be bought", why, UiTheme.WARN)
		return false
	var cost: int = 0 if world.cheats.unlimited_money else MapGrowth.price(world, side)
	await main.call("_show_wait", "Buying the land...")
	var id: int = world.wide.plot_id
	var grown: SimWorld = MapGrowth.grow(world, side, region.plot_origin(id) if on_region else Vector2i.ZERO)
	grown.funds -= cost
	if on_region:
		grown.wide.land_rect = region.grow_plot(id, side)
	await main.call("_loading_step", 1, "Extending the map...")
	await main.call("bind_world", grown)
	main.set("_is_players_city", true)
	main.call("save_city")
	_record_current()
	(main.get("main_menu") as MainMenu).close()
	(main.get("notices") as Notices).show_notice("New land", "Your city now reaches further %s. It paid %s." % [side, UiTheme.money(cost)], UiTheme.GOOD)
	main.call("_finish_loading")
	return true


## Pays money from this city into the airport the whole region builds.
func fund_airport(amount: int) -> void:
	if region == null or world == null or region.project_done():
		return
	var pay: int = mini(amount, world.funds)
	if pay <= 0:
		return
	var put: int = region.contribute(world.wide.plot_id, pay)
	world.funds -= put
	world.wide.regional_airport = region.project_done()
	region_screen.refresh()


## Buys one more road or rail exit for the city the player is in. The highway and the railway between the cities never jam, the exits do.
func buy_exit(plot_id: int, kind: String) -> void:
	if region == null or kind not in ["road", "rail"]:
		return
	var notices: Notices = main.get("notices") as Notices
	if world == null or plot_id != world.wide.plot_id or not bool(main.get("_is_players_city")):
		notices.show_notice("Open the city first", "Exits are paid from the city's own money. Open that city, then buy its exits on the region map.", UiTheme.WARN)
		return
	var cost: int = 0 if world.cheats.unlimited_money else region.exit_price(plot_id, kind)
	if world.funds < cost:
		notices.show_notice("Not enough money", "A new %s exit costs %s." % [kind, UiTheme.money(cost)], UiTheme.WARN)
		return
	if not region.add_exit(plot_id, kind):
		notices.show_notice("No more exits", "This city has all the %s exits it can have." % kind, UiTheme.WARN)
		return
	world.funds -= cost
	region.save()
	region_screen.refresh()
	notices.show_notice("New exit", "A %s exit now joins the city to the %s. It cost %s." % [kind, "highway" if kind == "road" else "railway", UiTheme.money(cost)], UiTheme.GOOD)


## A plot that holds a ready-made sample city: the sample is copied into the player's saves, bound to this plot and opened paused.
func open_sample(plot_id: int) -> void:
	if region == null or plot_id < 0 or plot_id >= region.plots.size():
		return
	var sample: Dictionary = RegionSamples.kind_of(region.plots[plot_id])
	if sample.is_empty() or str(region.plots[plot_id]["status"]) == "player":
		travel_to_plot(plot_id)
		return
	var menu: MainMenu = main.get("main_menu") as MainMenu
	if bool(main.get("_is_players_city")) and world != null:
		if not bool(main.call("save_city")):
			if menu.is_open():
				menu.show_message("Could not save your city. Free some disk space and try again.")
			else:
				(main.get("notices") as Notices).show_notice("Saving failed", "Your city is still open.", UiTheme.BAD)
			return
		_record_current()
	region_screen.visible = false
	if menu.is_open():
		menu.close()
	main.call("_load_city", str(sample["path"]), plot_id)


func travel_to_plot(plot_id: int) -> void:
	if plot_id < 0 or plot_id >= region.plots.size():
		return
	var has_city: bool = bool(main.get("_is_players_city"))
	var menu: MainMenu = main.get("main_menu") as MainMenu
	if has_city and plot_id == world.wide.plot_id:
		region_screen.visible = false
		menu.close()
		return
	if has_city:
		if not bool(main.call("save_city")):
			if menu.is_open():
				menu.show_message("Could not save your city. Free some disk space and try again.")
			else:
				(main.get("notices") as Notices).show_notice("Saving failed", "Your city is still open.", UiTheme.BAD)
			return
		_record_current()
	var plot: Dictionary = region.plots[plot_id]
	var next: SimWorld = null
	if str(plot["status"]) == "player":
		next = region.load_plot_city(plot_id)
		if next == null:
			# Never put empty land in the place of a city whose save is damaged.
			if menu.is_open():
				menu.show_message("No matching save for this plot could be opened. No city was replaced.")
			else:
				(main.get("notices") as Notices).show_notice("This city could not be opened", "Its save may be damaged. You are still in %s." % world.city_name, UiTheme.BAD)
			return
	if next == null:
		var dims: Vector2i = region.plot_dims(plot_id)
		next = SimWorld.new(int(plot["seed"]), dims.x, dims.y)
		next.city_name = SaveFiles.unique_name(str(plot["name"]))
		# New land is cut from the one landscape of the region, so borders match the neighbours.
		RegionLand.new(world.wide.region_seed, region.land_version).apply(next, region.plot_origin(plot_id))
		next.wide.land_from_region = true
		CityStart.setup_region(next, RegionLand.new(region.seed_value, region.land_version), region.plot_origin(plot_id))
		next.wide.region_seed = world.wide.region_seed
	next.wide.plot_id = plot_id
	region.current_plot = plot_id
	region_screen.visible = false
	main.call("bind_world", next)
	main.set("_is_players_city", true)
	save_and_record_current()


func start_scenario(def: Dictionary) -> void:
	main.call("save_city")
	_record_current()
	var size: int = int(def.get("map_size", 192))
	var next: SimWorld = SimWorld.new(int(def.get("seed", 1)), size, size)
	next.city_name = SaveFiles.unique_name(str(def["name"]))
	next.wide.scenario.begin(next, def)
	next.wide.region_seed = int(def.get("seed", 1)) * 7 + 1
	panel.close()
	main.call("bind_world", next)
	main.set("_is_players_city", true)
	main.call("save_city")
