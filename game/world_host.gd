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
var region_screen: RegionScreen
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
	region_screen = RegionScreen.new()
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
	region_screen.fund_requested.connect(fund_airport)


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
		notices.show_notice("Warning!", text, UiTheme.BAD)
		sfx.play("error"))
	d.disaster_started.connect(func(kind: String, _tile: Vector2i) -> void:
		notices.show_notice(str(DisasterSystem.KIND_NAMES[kind]) + "!", "Emergency crews are out. Fire stations and hospitals near the area reduce the damage.", UiTheme.BAD))
	d.disaster_ended.connect(func(_kind: String, report: Dictionary) -> void:
		notices.show_notice("%s is over" % str(report["name"]), "%d buildings lost, %d damaged. Relief money received: %s. The city rebuilds by itself." % [int(report["lost"]), int(report["damaged"]), UiTheme.money(int(report["relief"]))], UiTheme.WARN))
	world.wide.weather.season_changed.connect(func(season: int) -> void:
		notices.show_notice(WeatherSystem.SEASON_NAMES[season] + " has begun", "The weather and the trees change with the seasons.", UiTheme.ACCENT.lightened(0.3)))
	world.wide.achievements.achievement_unlocked.connect(func(_id: String, aname: String) -> void:
		notices.show_notice("Trophy: " + aname, "See all of them in World, Trophies.", UiTheme.GOOD)
		sfx.play("goal")
		AchievementSystem.save_store(world.wide.achievements.unlocked))
	var sc: ScenarioSystem = world.wide.scenario
	sc.scenario_won.connect(func(id: String) -> void:
		notices.show_notice("Scenario won!", "You reached every goal. Well done, mayor!", UiTheme.GOOD)
		sfx.play("goal")
		if not world.wide.achievements.unlocked.has("scenario:" + id):
			world.wide.achievements.unlocked.append("scenario:" + id)
			world.wide.scenarios_won_total += 1
		AchievementSystem.save_store(world.wide.achievements.unlocked))
	sc.scenario_lost.connect(func(_id: String) -> void:
		notices.show_notice("Scenario over", "The time ran out or the city went broke. You can keep playing, or start again from World, Scenarios.", UiTheme.BAD)
		sfx.play("error"))
	world.month_passed.connect(func(_m: int, _t: int) -> void:
		if region != null:
			region.step_month()
			world.wide.regional_airport = region.project_done())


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
	world.wide.region_cities = maxi(1, region.player_cities())


func _pick_free_plot() -> int:
	var wanted: Vector2i = Vector2i(world.width, world.height)
	for p: Dictionary in region.plots:
		if str(p["status"]) != "player" and region.plot_dims(int(p["id"])) == wanted:
			return int(p["id"])
	for p: Dictionary in region.plots:
		if str(p["status"]) != "player":
			return int(p["id"])
	return 0


## Names of the cities next door follow the plots around this one, and busy neighbours bring trade.
func _apply_region_to_world() -> void:
	for nb: Dictionary in region.neighbours_of(world.wide.plot_id):
		if world.neighbours.city_names.has(str(nb["side"])) and not str(nb["name"]).is_empty():
			world.neighbours.city_names[str(nb["side"])] = str(nb["name"])
	world.wide.region_bonus = region.trade_partners(world.wide.plot_id)
	world.wide.neighbour_supply = region.supply_by_side(world.wide.plot_id)
	world.wide.market_capacity = region.market_capacity(world.wide.plot_id)
	world.wide.air_drift = region.air_drift(world.wide.plot_id)
	var visit: Dictionary = region.visit_numbers(world.wide.plot_id)
	world.wide.visitor_pool = int(visit["people"])
	world.wide.goods_demand = int(visit["goods"])
	world.wide.regional_airport = region.project_done()
	var market: Dictionary = region.worker_market(world.wide.plot_id)
	world.wide.neighbour_openings = int(market["openings"])
	world.wide.neighbour_seekers = int(market["seekers"])
	region.apply_ports(world, world.wide.plot_id)
	var mv: MapView = main.get("map_view") as MapView
	if mv != null:
		mv.set_region_land(RegionLand.new(world.wide.region_seed) if world.wide.land_from_region else null, region.plot_origin(world.wide.plot_id))
		mv.set_neighbour_skylines(_neighbour_skyline_blocks() if world.wide.land_from_region else [])
	world.wide.region_demand = region.resource_demand(world.wide.plot_id)
	if world.wide.resources.richness.is_empty() and not world.wide.resources.has_layers():
		world.wide.resources.richness = region.plot_richness(world.wide.plot_id)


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


## What the plots next door can learn about this city: people, jobs, spare power and water, goods.
func _city_stats() -> Dictionary:
	var jobs: int = 0
	for v: Variant in world.demand_model.jobs_by_kind.values():
		jobs += int(v)
	return {
		"people": world.demand_model.pop_total, "jobs": jobs,
		"power_spare": maxi(0, world.neighbours.real_spare(world, "power_plant")),
		"water_spare": maxi(0, world.neighbours.real_spare(world, "water_source")),
		"goods": roundi(float(jobs) * 0.1),
		"air": world.civics.avg_air,
	}


func _record_current() -> void:
	if region == null or world == null:
		return
	region.set_ports(world.wide.plot_id, region.collect_ports(world, world.wide.plot_id))
	region.record_city(world.wide.plot_id, world.city_name, world.demand_model.pop_total, RegionMap.skyline_from_world(world), SaveFiles.path_for(world.city_name), _city_stats())
	region.current_plot = world.wide.plot_id
	region.save()


## A brand new city on a free plot picked at the start: its land is cut from the region, so the borders match the neighbours.
func new_world_on_plot(plot_id: int, city_name: String) -> SimWorld:
	var map: RegionMap = RegionMap.load_or_create(DEFAULT_REGION_SEED)
	if plot_id < 0 or plot_id >= map.plots.size() or str(map.plots[plot_id]["status"]) == "player":
		return null
	var dims: Vector2i = map.plot_dims(plot_id)
	var next: SimWorld = SimWorld.new(int(map.plots[plot_id]["seed"]), dims.x, dims.y)
	next.city_name = SaveFiles.unique_name(city_name)
	RegionLand.new(DEFAULT_REGION_SEED).apply(next, map.plot_origin(plot_id))
	next.wide.land_from_region = true
	next.wide.region_seed = DEFAULT_REGION_SEED
	next.wide.plot_id = plot_id
	return next


## Writes the current city into the region, so its plot shows as taken.
func record_now() -> void:
	_record_current()


func open_region() -> void:
	main.call("save_city")
	_record_current()
	world.wide.region_cities = maxi(1, region.player_cities())
	region_screen.open(region, world)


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


func travel_to_plot(plot_id: int) -> void:
	if plot_id < 0 or plot_id >= region.plots.size():
		return
	region_screen.visible = false
	main.call("save_city")
	_record_current()
	var plot: Dictionary = region.plots[plot_id]
	var next: SimWorld = null
	if str(plot["status"]) == "player" and FileAccess.file_exists(str(plot["save"])):
		next = SaveLoad.load_from_file(str(plot["save"]))
	if next == null:
		var dims: Vector2i = region.plot_dims(plot_id)
		next = SimWorld.new(int(plot["seed"]), dims.x, dims.y)
		next.city_name = SaveFiles.unique_name(str(plot["name"]))
		# New land is cut from the one landscape of the region, so borders match the neighbours.
		RegionLand.new(world.wide.region_seed).apply(next, region.plot_origin(plot_id))
		next.wide.land_from_region = true
	next.wide.region_seed = world.wide.region_seed
	next.wide.plot_id = plot_id
	region.current_plot = plot_id
	main.call("bind_world", next)
	main.set("_is_players_city", true)
	main.call("save_city")
	_record_current()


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
