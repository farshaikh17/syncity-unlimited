class_name SimWorld
extends RefCounted
## Root simulation state container: owns layers, RNG, ticks, monthly events, and CommandBus.

signal tick_passed(tick: int)
signal month_passed(month: int, tick: int)
signal building_added(building_id: int)
signal building_removed(building_id: int)
signal building_state_changed(building_id: int)
signal road_tiles_changed(tiles: Array[Vector2i])
signal zones_changed(rect: Rect2i)
signal utilities_changed()
signal services_changed()
signal traffic_updated()
signal goal_reached(title: String, prize: int)
## A mission was finished (with its prize) or ran out of time (prize 0).
signal mission_news(title: String, prize: int)
signal event_news(title: String, text: String)
signal rules_changed()
signal action_failed(reason: String)

const DAY_PARTS: int = 4
## A pass over fewer tiles than this is not worth handing to other cores.
const SHARE_TILES: int = 24000

var width: int
var height: int
var seed_value: int
var city_name: String = "New City"
## Player labels, keyed by road tile rather than transient traffic-edge IDs.
var street_names: Dictionary = {}
var tick_count: int = 0
## The day the city was founded on: 0 is 1 January, later for a city that opened in spring.
var start_tick: int = 0
var month_count: int = 0
var ticks_per_month: int = 30
var ticks_per_week: int = 7
var time_slice_monthly: bool = true
var funds: int = 0
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var tuning: Dictionary = {}
var command_bus: CommandBus = CommandBus.new()
var terrain: TerrainMap
var road_graph: RoadGraph
var lot_subdivider: LotSubdivider
var building_registry: BuildingRegistry
var demand_model: DemandModel
var utilities: UtilitiesSystem
var services: ServicesSystem
var traffic: TrafficSystem
var transit: TransitSystem
var budget: BudgetSystem
var milestones: MilestonesSystem
var policies: PolicySystem
var neighbours: NeighbourSystem
var sanctuary: SanctuarySystem = SanctuarySystem.new()
var civics: CivicsSystem
var housing: HousingSystem
var slums: SlumSystem
var goods: Goods = Goods.new()
var parking: Parking = Parking.new()
var lending: Lending = Lending.new()
var goals: CityGoals = CityGoals.new()
var missions: CityMissions = CityMissions.new()
var events: CityEvents = CityEvents.new()
var specialisations: Specialisations = Specialisations.new()
var cheats: Cheats = Cheats.new()
var options: CityOptions = CityOptions.new()
var undo_history: UndoHistory
var road_wear: RoadWear = RoadWear.new()
var fires: FireSystem
var aging: AgingSystem
var hospital_growth: HospitalGrowthSystem = HospitalGrowthSystem.new()
var wide: WideWorld
var advisors: Advisors
var heritage: HeritageRules = HeritageRules.new() ## Old buildings the mayor protects
## Technology research (V3-700, V3-701): branches such as nuclear, solar, wind, hydro,
# mining, oil, industry and water, researched over months at a research centre.
var research: ResearchSystem = ResearchSystem.new()
## Waterfront drawn along the shore (V3-705): beach, promenade, marina, pier and the like.
var waterfront: WaterfrontSystem = WaterfrontSystem.new()
## Natural resources in the ground (coal, oil, ore, farmland): the same object as wide.resources.
var farm_storage: Dictionary = LivingFarms.default_storage_state()
var deposits: ResourceSystem:
	get:
		return wide.resources
var history: CityHistory
var buildings: Dictionary = {} # int building_id -> Dictionary
var tile_to_building: PackedInt32Array = PackedInt32Array()
var _next_building_id: int = 1
var _day_part: int = 0

var zone_layer: GridLayer
var land_value_layer: GridLayer
var pollution_air_layer: GridLayer
var crime_layer: GridLayer
var desirability_r_layer: GridLayer
var desirability_c_layer: GridLayer
var desirability_i_layer: GridLayer
var coverage_police_layer: GridLayer
var coverage_fire_layer: GridLayer
var coverage_health_layer: GridLayer
var coverage_education_layer: GridLayer
var park_layer: GridLayer
var traffic_layer: GridLayer
var noise_layer: GridLayer
var water_bonus_layer: GridLayer
var sanctuary_layer: GridLayer
var park_tiles: Array[Vector2i] = []
var _poll_coarse: GridLayer
var _grow_lots: Array[int] = []
var _grew: bool = false
var _lv_coarse: GridLayer
var last_action_error: String = ""
## The old heights of the corners the last road shaped, so that undo can put the land back.
var last_land_change: Dictionary = {}


## Name the traffic graph stretch between junctions. Junctions may belong to
## several streets, so they never receive a competing label.
func rename_street(tile: Vector2i, words: String) -> bool:
	if not road_graph.has_road(tile) or road_graph.is_junction(tile):
		return false
	var label: String = words.strip_edges().left(48)
	var eid: int = road_graph.get_edge_for_tile(tile)
	var tiles: Array = road_graph.edges[eid]["tiles"] if eid >= 0 and eid < road_graph.edges.size() else [tile]
	for t: Vector2i in tiles:
		if road_graph.has_road(t) and not road_graph.is_junction(t):
			if label.is_empty():
				street_names.erase(t)
			else:
				street_names[t] = label
	return true


func _prune_street_names(tiles: Array[Vector2i]) -> void:
	for tile: Vector2i in tiles:
		if street_names.has(tile) and not road_graph.has_road(tile):
			street_names.erase(tile)


func _init(p_seed: int = 1, p_width: int = -1, p_height: int = -1, p_tuning_path: String = Tuning.DEFAULT_PATH) -> void:
	tuning = Tuning.load_from_file(p_tuning_path)
	var map_cfg: Dictionary = tuning.get("map", {}) as Dictionary
	var terrain_cfg: Dictionary = tuning.get("terrain", {}) as Dictionary
	var time_cfg: Dictionary = tuning.get("time", {}) as Dictionary
	var lv_cfg: Dictionary = tuning.get("land_value", {}) as Dictionary
	var crime_cfg: Dictionary = tuning.get("crime", {}) as Dictionary
	var desir_cfg: Dictionary = tuning.get("desirability", {}) as Dictionary
	var econ_cfg: Dictionary = tuning.get("economy", {}) as Dictionary

	width = p_width if p_width > 0 else int(map_cfg.get("default_width", 256))
	height = p_height if p_height > 0 else int(map_cfg.get("default_height", 256))
	var tile_size: float = float(map_cfg.get("tile_size_meters", 8.0))
	var chunk_size: int = int(map_cfg.get("chunk_size", 32))
	var sea_level: float = float(terrain_cfg.get("sea_level", 0.0))
	ticks_per_month = maxi(1, int(time_cfg.get("ticks_per_month", 30)))
	ticks_per_week = maxi(1, int(time_cfg.get("ticks_per_week", 7)))
	funds = int(econ_cfg.get("starting_funds", 50000))

	seed_value = p_seed
	rng.seed = p_seed
	terrain = TerrainMap.new(width, height, tile_size, chunk_size, sea_level)
	terrain.generate_from_seed(p_seed, terrain_cfg)
	road_graph = RoadGraph.new(width, height, tile_size)
	road_tiles_changed.connect(_prune_street_names)
	lot_subdivider = LotSubdivider.new(width, height)
	building_registry = BuildingRegistry.new()
	utilities = UtilitiesSystem.new(width, height)
	services = ServicesSystem.new(width, height)
	traffic = TrafficSystem.new()
	road_graph.renumbered.connect(func() -> void: traffic.follow_roads(road_graph))
	transit = TransitSystem.new()
	road_tiles_changed.connect(func(_tiles: Array[Vector2i]) -> void: transit.on_roads_changed(self))
	services_changed.connect(func() -> void: transit.mark_stops(self)) # a footpath may have come or gone beside a stop
	tile_to_building.resize(width * height)
	tile_to_building.fill(-1)
	demand_model = DemandModel.new(float(econ_cfg.get("default_tax_rate", 9)))
	demand_model.aging = aging
	budget = BudgetSystem.new()
	milestones = MilestonesSystem.new()
	milestones.options = options
	policies = PolicySystem.new()
	neighbours = NeighbourSystem.new()
	neighbours.setup(p_seed)
	civics = CivicsSystem.new(width, height)
	housing = HousingSystem.new()
	slums = SlumSystem.new()
	fires = FireSystem.new()
	fires.setup(p_seed)
	advisors = Advisors.new()
	advisors.setup()
	aging = AgingSystem.new(tuning.get("aging", {}) as Dictionary)
	demand_model.aging = aging
	history = CityHistory.new()
	undo_history = UndoHistory.new(self)
	wide = WideWorld.new()
	demand_model.recompute(buildings, tuning)

	zone_layer = GridLayer.new(width, height, GridLayer.DataType.BYTE, float(Zones.Type.NONE))
	land_value_layer = GridLayer.new(width, height, GridLayer.DataType.FLOAT, float(lv_cfg.get("base", 64.0)))
	pollution_air_layer = GridLayer.new(width, height, GridLayer.DataType.FLOAT, 0.0)
	crime_layer = GridLayer.new(width, height, GridLayer.DataType.FLOAT, float(crime_cfg.get("base", 20.0)))
	var default_desir: float = float(desir_cfg.get("default_base", 45.0))
	desirability_r_layer = GridLayer.new(width, height, GridLayer.DataType.FLOAT, default_desir)
	desirability_c_layer = GridLayer.new(width, height, GridLayer.DataType.FLOAT, default_desir)
	desirability_i_layer = GridLayer.new(width, height, GridLayer.DataType.FLOAT, default_desir)
	coverage_police_layer = GridLayer.new(width, height, GridLayer.DataType.FLOAT, 0.0)
	coverage_fire_layer = GridLayer.new(width, height, GridLayer.DataType.FLOAT, 0.0)
	coverage_health_layer = GridLayer.new(width, height, GridLayer.DataType.FLOAT, 0.0)
	coverage_education_layer = GridLayer.new(width, height, GridLayer.DataType.FLOAT, 0.0)
	park_layer = GridLayer.new(width, height, GridLayer.DataType.FLOAT, 0.0)
	traffic_layer = GridLayer.new(width, height, GridLayer.DataType.FLOAT, 0.0)
	noise_layer = GridLayer.new(width, height, GridLayer.DataType.FLOAT, 0.0)
	water_bonus_layer = LandValueSystem.build_water_bonus_layer(terrain, float(lv_cfg.get("water_bonus", 40.0)), int(lv_cfg.get("water_radius", 4)))
	sanctuary_layer = GridLayer.new(width, height, GridLayer.DataType.BYTE, 0.0)
	sanctuary.read_tuning(self)
	waterfront.setup(self)

	command_bus.before_dispatch = finish_day
	command_bus.register_handler(CommandBus.CommandType.PLACE_ROAD, _handle_place_road)
	command_bus.register_handler(CommandBus.CommandType.ZONE_AREA, _handle_zone_area)
	command_bus.register_handler(CommandBus.CommandType.BULLDOZE, _handle_bulldoze)
	command_bus.register_handler(CommandBus.CommandType.PLACE_SERVICE, _handle_place_service)
	command_bus.register_handler(CommandBus.CommandType.EXTEND, _handle_extend)
	command_bus.register_handler(CommandBus.CommandType.PROMOTE, func(payload: Dictionary) -> bool:
		var ok: bool = specialisations.promote(str(payload.get("track", "")))
		rules_changed.emit()
		return ok
	)
	command_bus.register_handler(CommandBus.CommandType.SET_TAX, _handle_set_tax)
	command_bus.register_handler(CommandBus.CommandType.SET_POLICY, _handle_set_policy)
	command_bus.register_handler(CommandBus.CommandType.STAMP_DUTY, func(payload: Dictionary) -> bool:
		var rate: int = clampi(int(payload.get("rate", 0)), 0, PolicySystem.MAX_STAMP_DUTY)
		if rate == policies.stamp_duty_rate:
			return false
		policies.stamp_duty_rate = rate
		return true)
	command_bus.register_handler(CommandBus.CommandType.CREATE_POLICY, _handle_create_policy)
	command_bus.register_handler(CommandBus.CommandType.DELETE_POLICY, _handle_delete_policy)
	command_bus.register_handler(CommandBus.CommandType.SET_FUNDING, _handle_set_funding)
	command_bus.register_handler(CommandBus.CommandType.TAKE_LOAN, _handle_take_loan)
	command_bus.register_handler(CommandBus.CommandType.SET_DEAL, _handle_set_deal)
	command_bus.register_handler(CommandBus.CommandType.BUY_CONNECTION, _handle_buy_connection)
	command_bus.register_handler(CommandBus.CommandType.PLACE_ROUNDABOUT, _handle_place_roundabout)
	command_bus.register_handler(CommandBus.CommandType.EVENT, func(payload: Dictionary) -> bool:
		var why: String = events.hold(self, str(payload.get("id", "")))
		return _fail_action(why) if not why.is_empty() else true)
	command_bus.register_handler(CommandBus.CommandType.MISSION, func(payload: Dictionary) -> bool:
		var why: String = missions.take(self, str(payload["id"])) if str(payload.get("id", "")) != "" else missions.drop()
		return _fail_action(why) if not why.is_empty() else true)
	command_bus.register_handler(CommandBus.CommandType.HOMES, func(payload: Dictionary) -> bool:
		var why: String = HousingSystem.act(self, str(payload.get("what", "")), int(payload.get("places", 0)))
		if not why.is_empty():
			return _fail_action(why)
		rules_changed.emit()
		return true
	)
	command_bus.register_handler(CommandBus.CommandType.PROJECT, func(payload: Dictionary) -> bool:
		var id: String = str(payload.get("id", ""))
		var why: String
		match str(payload.get("action", "start")):
			"pause":
				why = MegaProjects.pause(self, id)
			"resume":
				why = MegaProjects.resume(self, id)
			"cancel":
				why = MegaProjects.cancel(self, id)
			_:
				why = MegaProjects.start(self, id)
		if not why.is_empty():
			return _fail_action(why)
		rules_changed.emit()
		return true
	)
	command_bus.register_handler(CommandBus.CommandType.LEND, func(payload: Dictionary) -> bool:
		var why: String = lending.act(self, str(payload.get("what", "")), str(payload.get("who", "")), int(payload.get("amount", 0)))
		if not why.is_empty():
			return _fail_action(why)
		rules_changed.emit()
		return true
	)
	command_bus.register_handler(CommandBus.CommandType.DEBT, func(payload: Dictionary) -> bool:
		var why: String = DebtMarket.act(self, str(payload.get("what", "")), int(payload.get("value", 0)))
		if not why.is_empty():
			return _fail_action(why)
		rules_changed.emit()
		return true
	)
	command_bus.register_handler(CommandBus.CommandType.PLACE_RAMP, _handle_place_ramp)
	command_bus.register_handler(CommandBus.CommandType.FOOTBRIDGE, func(payload: Dictionary) -> bool: return Footbridges.apply(self, payload))
	command_bus.register_handler(CommandBus.CommandType.SET_JUNCTION, func(payload: Dictionary) -> bool: return RoadBuilder.set_junction(self, payload))
	command_bus.register_handler(CommandBus.CommandType.TRUCK_BAN, func(payload: Dictionary) -> bool: return RoadBuilder.toggle_truck_ban(self, payload))
	command_bus.register_handler(CommandBus.CommandType.FLYOVER, func(payload: Dictionary) -> bool: return Flyovers.apply(self, payload))
	command_bus.register_handler(CommandBus.CommandType.PATH, func(payload: Dictionary) -> bool: return WalkPaths.apply(self, payload))
	command_bus.register_handler(CommandBus.CommandType.RESHAPE, func(payload: Dictionary) -> bool: return RoadReshape.apply(self, payload))
	command_bus.register_handler(CommandBus.CommandType.SIDEWALK, func(payload: Dictionary) -> bool: return SideWalks.apply(self, payload))
	command_bus.register_handler(CommandBus.CommandType.FURNISH, func(payload: Dictionary) -> bool: return StreetFurniture.apply(self, payload))
	command_bus.register_handler(CommandBus.CommandType.BUS_LANE, func(payload: Dictionary) -> bool: return BusLanes.apply(self, payload))
	command_bus.register_handler(CommandBus.CommandType.SET_LANES, func(payload: Dictionary) -> bool: return LaneControl.apply(self, payload))
	command_bus.register_handler(CommandBus.CommandType.WIDEN_ROADS, func(payload: Dictionary) -> bool: return RoadWidening.apply(self, payload))
	command_bus.register_handler(CommandBus.CommandType.PLACE_INTERCHANGE, func(payload: Dictionary) -> bool: return RoadBuilder.place_interchange(self, payload))
	command_bus.register_handler(CommandBus.CommandType.FLIP_ONE_WAY, func(payload: Dictionary) -> bool: return RoadBuilder.flip_one_way(self, payload))
	command_bus.register_handler(CommandBus.CommandType.TOLL, func(payload: Dictionary) -> bool: return Tolls.handle(self, payload))
	command_bus.register_handler(CommandBus.CommandType.TRANSIT, func(payload: Dictionary) -> bool: return transit.handle(self, payload))
	command_bus.register_handler(CommandBus.CommandType.RESEARCH, func(payload: Dictionary) -> bool:
		return research.start_research(self, str(payload.get("branch", ""))))
	command_bus.register_handler(CommandBus.CommandType.SANCTUARY, func(payload: Dictionary) -> bool:
		return sanctuary.paint(self, payload["rect"] as Rect2i, bool(payload["sanctuary"])))
	command_bus.register_handler(CommandBus.CommandType.FIRE_ADVISOR, func(payload: Dictionary) -> bool:
		return advisors.fire(int(payload.get("id", 0))))
	command_bus.register_handler(CommandBus.CommandType.HIRE_ADVISOR, func(payload: Dictionary) -> bool:
		var id: int = int(payload.get("id", 0))
		var cost: int = int(payload.get("cost", 0))
		if funds < cost:
			return _fail_action("Not enough funds to hire an adviser")
		funds -= cost
		return advisors.hire(id, cost))
	command_bus.register_handler(CommandBus.CommandType.WATERFRONT, func(payload: Dictionary) -> bool:
		return waterfront.place(self, payload["tile"] as Vector2i, int(payload.get("kind", 0))))
	command_bus.register_handler(CommandBus.CommandType.PLANT_TREES, _handle_plant_trees)
	command_bus.register_handler(CommandBus.CommandType.HERITAGE, _handle_heritage)
	command_bus.register_handler(CommandBus.CommandType.DISASTER, func(payload: Dictionary) -> bool:
		if not wide.disasters.events.is_empty():
			return _fail_action("A disaster is already underway.")
		var target: Vector2i = payload["tile"] as Vector2i
		if target != Vector2i(-1, -1) and not terrain.in_tile_bounds(target.x, target.y):
			return _fail_action("Choose a place inside the city.")
		if not wide.disasters.schedule(self, str(payload["kind"]), target, int(payload["radius"]), float(payload["magnitude"])):
			return _fail_action("Build part of the city first, or choose a place on the map.")
		return true)
	command_bus.register_handler(CommandBus.CommandType.BRIDGE_STYLE, func(payload: Dictionary) -> bool:
		return BridgeTypes.retrofit(self, payload["tile"] as Vector2i, str(payload["style"])))
	command_bus.register_handler(CommandBus.CommandType.UPGRADE_HOSPITAL, _handle_upgrade_hospital)
	command_bus.register_handler(CommandBus.CommandType.CANCEL_HOSPITAL_UPGRADE, _handle_cancel_hospital_upgrade)
	command_bus.register_handler(CommandBus.CommandType.FARM_TYPE, func(payload: Dictionary) -> bool:
		return LivingFarms.set_type(self, payload["tile"] as Vector2i, str(payload["farm_type"])))
	wide.setup(self)


## A new city opens in April, with leaves on the trees, not in bare January.
func begin_in_spring() -> void:
	if tick_count != 0:
		return
	start_tick = 3 * ticks_per_month
	tick_count = start_tick
	month_count = 3 # the date on screen is read from this, so it must say April too
	wide.weather.season = WeatherSystem.Season.SPRING


func tick(steps: int = 1) -> void:
	finish_day()
	for _i: int in range(maxi(0, steps)):
		while not advance_part():
			pass
	traffic.do_owed()


## Runs one slice of the current day and returns true when the day is over. The game calls this once per frame so that the heavy
## days don't freeze the picture; tick() runs all slices in one go with exactly the same result.
func advance_part() -> bool:
	traffic.do_owed()
	if _day_part == 0:
		tick_count += 1
	var day_in_month: int = ((tick_count - 1) % ticks_per_month) + 1
	if time_slice_monthly and ticks_per_month >= 20:
		var in_parts: bool = _step_monthly_sliced(day_in_month, _day_part)
		# The later days of a month belong to land, crime and growth. Traffic and services that aren't done yet go on beside them,
		# more slowly, so a new road or school shows within weeks.
		if in_parts and ticks_per_month - day_in_month <= 20:
			if traffic.is_stepping():
				if traffic.step_chunk(self, DAY_PARTS * 3, _day_part):
					traffic_updated.emit()
			elif services.is_recomputing():
				services.step_recompute(self, DAY_PARTS * 3)
		if in_parts:
			_day_part += 1
			if _day_part < DAY_PARTS:
				return false
		_day_part = 0
	else:
		if tick_count % ticks_per_week == 0:
			_apply_tolls()
			if traffic.step_if_dirty(self):
				traffic_updated.emit()
		if tick_count % ticks_per_month == 0:
			month_count += 1
			_step_monthly()
			month_passed.emit(month_count, tick_count)
	LaneControl.step_day(self)
	SignalTiming.auto_tune_step(self)
	fires.step_day(self)
	road_wear.step_day(self)
	wide.step_day(self)
	cheats.apply(self)
	tick_passed.emit(tick_count)
	return true


## Commands and saves only happen between days, never in the middle of one.
func finish_day() -> void:
	while _day_part != 0:
		advance_part()
	traffic.do_owed()


## Pictures between two parts of a day are used to work ahead, so a part never has to do much at once.
func work_ahead(usec: int) -> void:
	traffic.do_owed(usec)


func state_hash() -> String:
	var ctx: HashingContext = HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	var scalars: PackedInt64Array = PackedInt64Array([seed_value, width, height, tick_count, month_count, funds])
	ctx.update(scalars.to_byte_array())
	ctx.update(var_to_bytes(rng.state))
	var layers: Array[GridLayer] = [
		zone_layer,
		land_value_layer,
		pollution_air_layer,
		crime_layer,
		desirability_r_layer,
		desirability_c_layer,
		desirability_i_layer,
	]
	for layer: GridLayer in layers:
		ctx.update(layer.to_bytes())
	if sanctuary_layer != null:
		ctx.update(sanctuary_layer.to_bytes())
	if waterfront != null and waterfront.layer != null:
		ctx.update(waterfront.layer.to_bytes())
	ctx.update(terrain.to_bytes())
	ctx.update(road_graph.tile_layer.to_bytes())
	ctx.update(lot_subdivider.to_bytes())
	ctx.update(tile_to_building.to_byte_array())
	ctx.update(utilities.power_lines.to_bytes())
	ctx.update(utilities.water_pipes.to_bytes())
	ctx.update(utilities.power_layer.to_bytes())
	ctx.update(utilities.water_layer.to_bytes())
	ctx.update(services.tile_to_service.to_byte_array())
	ctx.update(var_to_bytes(demand_model.tax_rates))
	ctx.update(PackedInt64Array([budget.last_net, budget.months_in_bankruptcy]).to_byte_array())
	ctx.update(var_to_bytes(milestones.unlocked_milestones))
	ctx.update(var_to_bytes([wide.weather.to_dict(), wide.disasters.to_dict(), wide.founded, wide.terrain_edits, wide.districts.districts]))
	ctx.update(wide.districts.layer.to_bytes())
	ctx.update(var_to_bytes([policies.active, policies.stamp_duty_rate, policies.stamp_duty_pending, budget.last_stamp_duty, budget.funding, budget.loans, neighbours.deals, fires.burning, fires.fires_total]))
	ctx.update(PackedFloat32Array([civics.education, civics.health, civics.rating, civics.garbage_pile]).to_byte_array())
	return ctx.finish().hex_encode()


func lot_has_power(origin: Vector2i) -> bool:
	return int(utilities.power_layer.get_value(origin.x, origin.y)) == 1


func lot_has_water(origin: Vector2i) -> bool:
	return int(utilities.water_layer.get_value(origin.x, origin.y)) == 1


## Marks hot ground tiles where geothermal plants can be built.
## Computed from terrain features (elevated ridges) without changing terrain.
## Called for new maps and on load so old saves get hot spots safely.
func compute_hot_ground() -> void:
	var t: TerrainMap = terrain
	var w: int = t.width
	var h: int = t.height
	for y: int in range(h):
		for x: int in range(w):
			var ht: float = t.get_tile_height(x, y)
			# Hot ground: elevated areas where geothermal energy is accessible.
			if ht > t.sea_level + 1.0:
				t.set_hot_ground(x, y, true)


func get_next_building_id() -> int:
	return _next_building_id


func set_next_building_id(val: int) -> void:
	_next_building_id = val


func get_service_upkeep() -> int:
	return services.total_upkeep()


## Returns true when this day's work comes in DAY_PARTS slices, false when it is done in one.
func _step_monthly_sliced(day_in_month: int, part: int) -> bool:
	var offset: int = ticks_per_month - day_in_month
	var h: int = height
	var h3_1: int = h / 3
	var h3_2: int = (h * 2) / 3
	var h2: int = h / 2
	match offset:
		21:
			if part == 0:
				NoiseSystem.step_month(self)
			elif part == 1:
				# Finish ageing before the census and keep it off the month-end budget day.
				_step_aging(month_count + 1)
			elif part == 2:
				specialisations.count_beds(self, month_count + 1)
			return true
		20:
			if part == 0:
				wide.districts.update_areas(self)
				civics.measure(self)
			elif part == 1:
				civics.step_environment(self)
			elif part == 2:
				civics.step_people(self)
			else:
				_update_demand_mods()
			return true
		19:
			if part == 0:
				_poll_coarse = pollution_air_layer.new_coarse(4)
			if part < DAY_PARTS - 1:
				_coarse_part(pollution_air_layer, _poll_coarse, part)
			elif _poll_coarse != null:
				PollutionSystem.add_sources(self, _poll_coarse)
			return true
		18:
			_run_part(0, h3_1, part, _add_traffic_pollution)
			return true
		17:
			_run_part(h3_1, h3_2, part, _add_traffic_pollution)
			return true
		16:
			_run_part(h3_2, h, part, _add_traffic_pollution)
			return true
		15:
			if _poll_coarse != null and part == 0:
				PollutionSystem.diffuse_and_parks(self, _poll_coarse)
			_run_shared(0, h2, part, _spread_pollution)
			return true
		14:
			_run_shared(h2, h, part, _spread_pollution)
			if part == DAY_PARTS - 1:
				_poll_coarse = null
			return true
		13:
			_run_shared(0, h3_1, part, _land_value_rows)
			return true
		12:
			_run_shared(h3_1, h3_2, part, _land_value_rows)
			return true
		11:
			_run_shared(h3_2, h, part, _land_value_rows)
			return true
		10:
			# Counting the beach visitors is a scan of the whole map; it is done here, on a light day, for next month's season,
			# so that the month-end day stays short.
			if part == 1:
				waterfront.step_month(self, 1)
			if part == 0:
				_lv_coarse = land_value_layer.new_coarse(4)
			if part < DAY_PARTS - 1:
				_coarse_part(land_value_layer, _lv_coarse, part)
			elif _lv_coarse != null:
				LandValueSystem.diffuse(_lv_coarse)
			return true
		9:
			_run_shared(0, h2, part, _spread_land_value)
			return true
		8:
			# The month's tax sum only reads the buildings, so it is worked out here on a light day, not on the month-end day.
			if part == 1:
				budget.collect_taxes(self)
			_run_shared(h2, h, part, _spread_land_value)
			if part == DAY_PARTS - 1:
				_lv_coarse = null
			return true
		7:
			# The achievement and season checks only read the city, so they run on this light day instead of the month-end day.
			if part == 1:
				wide.step_month_checks(self)
			_run_shared(0, h2, part, _crime_rows)
			return true
		6:
			goods.step_part(self, part, DAY_PARTS)
			_run_shared(h2, h, part, _crime_rows)
			return true
		5:
			if part == 0:
				parking.step(self)
			_run_shared(0, h2, part, _desirability_rows)
			return true
		4:
			_run_shared(h2, h, part, _desirability_rows)
			return true
		3:
			_evaluate_part(0, buildings.size() / 2, part)
			return true
		2:
			_evaluate_part(buildings.size() / 2, buildings.size(), part)
			return true
		1:
			if part == 0:
				demand_model.recompute(buildings, tuning)
				_grow_lots = GrowthSystem.pick_lots(self)
				_grew = false
			else:
				var lots: int = _grow_lots.size()
				_grew = GrowthSystem.grow_lots(self, _grow_lots, lots * (part - 1) / 3, lots * part / 3) or _grew
				if part == DAY_PARTS - 1:
					GrowthSystem.finish_growth(self, _grew)
					_grow_lots.clear()
			return true
		0:
			if part == 0:
				month_count += 1
				hospital_growth.step_month(self)
			elif part == 1:
				budget.step_month_costs(self, true)
			elif part == 2:
				budget.step_month_income(self)
				utilities.dirty = true
			else:
				milestones.evaluate(demand_model.pop_total)
				goals.step_month(self)
				if goals.last_title != "":
					goal_reached.emit(goals.last_title, goals.last_prize)
				_step_mission()
				wide.step_month(self)
				history.record(self)
				_collect_burials()
				research.step_month(self)
				month_passed.emit(month_count, tick_count)
			return true
		_:
			if part > 0:
				if utilities.is_sharing():
					utilities.step_share(self, part)
				elif traffic.is_preparing():
					traffic.prepare_next(self)
				elif traffic.is_stepping():
					if traffic.step_chunk(self, DAY_PARTS, part):
						traffic_updated.emit()
				elif services.is_recomputing():
					services.step_recompute(self, DAY_PARTS)
				return true
			# Fires change the power and water needs almost daily in a big city. They must not keep traffic and services waiting for ever.
			var others_wait: bool = traffic.dirty or services.dirty or traffic.is_stepping() or services.is_recomputing()
			if (utilities.is_halfway() or not others_wait or tick_count % 6 == 0) and utilities.begin_share_if_dirty(self):
				return true
			if traffic.is_stepping():
				if traffic.step_chunk(self, DAY_PARTS, part):
					traffic_updated.emit()
				return true
			if services.is_recomputing():
				traffic.is_next = traffic.dirty
				services.step_recompute(self, DAY_PARTS)
				return true
			# In a growing city both nearly always have something to do, so they take turns.
			if traffic.dirty:
				_apply_tolls()
			if (traffic.is_next or not services.dirty or day_in_month == 1 or tick_count % ticks_per_week == 0) and traffic.begin_step_if_dirty(self):
				return true
			traffic.is_next = traffic.dirty
			services.begin_recompute_if_dirty(self)
	return false


## A share of the month's check of existing buildings. Demand is refreshed before growing lots.
func _evaluate_part(first: int, last: int, part: int) -> void:
	var span: int = last - first
	GrowthSystem.evaluate_slice(self, first + span * part / DAY_PARTS, first + span * (part + 1) / DAY_PARTS, false)


## A third of the rows of a map made four times coarser; the last part of the day is for what comes after.
func _coarse_part(fine: GridLayer, coarse: GridLayer, part: int) -> void:
	var first: int = coarse.height * part / 3
	var count: int = coarse.height * (part + 1) / 3 - first
	_share_out(first, count, count * 4 * width, func(a: int, b: int) -> void: fine.downsample_rows(coarse, 4, a, b))


func _run_part(y_start: int, y_end: int, part: int, rows: Callable) -> void:
	var span: int = y_end - y_start
	rows.call(y_start + span * part / DAY_PARTS, y_start + span * (part + 1) / DAY_PARTS)


## As _run_part, for passes where every tile is worked out on its own: on a big map the rows are shared between the processor's
## cores. The result is the same whichever core does a row.
func _run_shared(y_start: int, y_end: int, part: int, rows: Callable) -> void:
	var span: int = y_end - y_start
	var first: int = y_start + span * part / DAY_PARTS
	var count: int = y_start + span * (part + 1) / DAY_PARTS - first
	_share_out(first, count, count * width, rows)


func _share_out(first: int, count: int, tiles: int, rows: Callable) -> void:
	if tiles < SHARE_TILES:
		rows.call(first, first + count)
		return
	var shares: int = 4
	var share: Callable = func(i: int) -> void:
		rows.call(first + count * i / shares, first + count * (i + 1) / shares)
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(share, shares, -1, true))


func _add_traffic_pollution(y_start: int, y_end: int) -> void:
	if _poll_coarse != null:
		PollutionSystem.add_traffic_rows(self, _poll_coarse, y_start, y_end)


func _spread_pollution(y_start: int, y_end: int) -> void:
	if _poll_coarse != null:
		pollution_air_layer.copy_from_coarse_rows(_poll_coarse, 4, y_start, y_end)


func _spread_land_value(y_start: int, y_end: int) -> void:
	if _lv_coarse != null:
		LandValueSystem.apply_coarse_rows(self, _lv_coarse, y_start, y_end)


func _land_value_rows(y_start: int, y_end: int) -> void:
	LandValueSystem.step_base_rows(self, y_start, y_end)


func _crime_rows(y_start: int, y_end: int) -> void:
	CrimeSystem.step_rows(self, y_start, y_end)


func _desirability_rows(y_start: int, y_end: int) -> void:
	DesirabilitySystem.step_rows(self, y_start, y_end)


func _apply_tolls() -> void:
	if not road_graph.extras.toll.is_empty():
		Tolls.apply(road_graph)
	if not road_wear.worn.is_empty() or not road_wear.accidents.is_empty():
		road_wear.apply(road_graph)


func _step_monthly() -> void:
	_step_aging(month_count)
	_apply_tolls()
	traffic.step_if_dirty(self)
	traffic_updated.emit()
	services.recompute_if_dirty(self)
	wide.districts.update_areas(self)
	PollutionSystem.step_month(self)
	NoiseSystem.step_month(self)
	LandValueSystem.step_month(self)
	waterfront.step_month(self)
	hospital_growth.step_month(self)
	CrimeSystem.step_month(self)
	DesirabilitySystem.step_month(self)
	civics.step_month(self)
	_update_demand_mods()
	goods.step(self)
	parking.step(self)
	GrowthSystem.step_month(self)
	_collect_burials()
	_close_month()


func _step_aging(month: int) -> void:
	var changes: Dictionary = aging.step_month(self, month)
	if int(changes["births"]) > 0 or int(changes["deaths"]) > 0 or bool(changes["workers_changed"]):
		demand_model.recompute(buildings, tuning)


## Ageing has already counted deaths this month, before the census.
func _collect_burials() -> void:
	services.collect_deaths(aging.deaths_last, demand_model.pop_total)
	if services.burial_shortage:
		civics.health = maxf(0.0, civics.health - 2.0)


func _close_month() -> void:
	budget.step_month(self)
	milestones.evaluate(demand_model.pop_total)
	goals.step_month(self)
	if goals.last_title != "":
		goal_reached.emit(goals.last_title, goals.last_prize)
	_step_mission()
	wide.step_month(self)
	history.record(self)
	advisors.evaluate(self, month_count)
	research.step_month(self)


## Shop jobs the people of the plots next door ask for: they drive over to shop when a road leads there.
func shoppers_next_door() -> float:
	if wide.visitor_pool <= 0 or neighbours.connected.is_empty():
		return 0.0
	return float(wide.visitor_pool) * 0.003


func _step_mission() -> void:
	events.step_month(self)
	if events.news:
		event_news.emit(events.last_title, events.last_text)
	missions.step_month(self)
	if missions.last_title != "":
		mission_news.emit(missions.last_title, missions.last_prize)


## Popularity, rules, landmarks and neighbours change how many people and companies want to come.
func _update_demand_mods() -> void:
	demand_model.education = civics.education
	var short_of_work: int = maxi(0, traffic.total_workers - demand_model.jobs_c - demand_model.jobs_i - demand_model.landmark_jobs)
	demand_model.stranded_workers = maxi(0, traffic.unemployed_workers - short_of_work)
	demand_model.pull = specialisations.pull()
	demand_model.landmark_jobs = roundi(services.sum_bonus("landmark_jobs")) + MegaProjects.shared_jobs(self) + services.staff_jobs(demand_model.pop_total, utilities.utility_buildings)
	demand_model.trade_routes = neighbours.roads_out + wide.region_bonus
	specialisations.last_shoppers = roundi(shoppers_next_door())
	demand_model.tourist_commerce = specialisations.tourist_commerce() + shoppers_next_door()
	demand_model.mod_r = policies.factor("demand_r") * lerpf(0.6, 1.25, clampf(civics.rating / 100.0, 0.0, 1.0)) * 1.08
	demand_model.mod_c = policies.factor("demand_c") + services.sum_bonus("demand_c")
	demand_model.mod_i = policies.factor("demand_i")
	var time_mods: Dictionary = TrafficClock.demand_multipliers(self)
	demand_model.mod_r *= float(time_mods["r"])
	demand_model.mod_c *= float(time_mods["c"])
	demand_model.mod_i *= float(time_mods["i"])
	var base: Dictionary = tuning.get("limits", {}) as Dictionary
	var routes: float = float(demand_model.trade_routes)
	for key: String in ["homes", "shops", "offices", "industry"]:
		demand_model.limits[key] = float(base.get(key, 1000.0)) + routes * float(base.get(key + "_per_route", 0.0)) + services.sum_bonus("limit_" + key)
		var cat: int = Zones.Category.RESIDENTIAL if key == "homes" else (Zones.Category.INDUSTRIAL if key == "industry" else Zones.Category.COMMERCIAL)
		demand_model.limits[key] = float(demand_model.limits[key]) * MovingOut.low_tax_room(self, cat)
		demand_model.staying_away[key] = MovingOut.pressure(self, cat, MovingOut.average_tax(self, cat))


func _handle_set_policy(payload: Dictionary) -> bool:
	var id: String = str(payload.get("id", ""))
	var on: bool = bool(payload.get("on", false))
	var def: Dictionary = policies.get_def(id)
	if def.is_empty():
		return false
	if on and not policies.is_available(id, demand_model.pop_total, milestones.enforce_unlocks):
		return _fail_action("%s opens at %d people" % [str(def.get("name", "")), int(def["population"])])
	var replace_conflicts: bool = bool(payload.get("replace_conflicts", false))
	if not policies.set_active(id, on, replace_conflicts):
		var conflict_err: String = policies.get_last_conflict_error()
		return _fail_action(conflict_err) if not conflict_err.is_empty() else false
	road_graph.set_lights_mult(policies.factor("junction_capacity"))
	utilities.dirty = true
	_update_demand_mods()
	demand_model.recompute(buildings, tuning)
	rules_changed.emit()
	return true


func _handle_create_policy(payload: Dictionary) -> bool:
	var res: Dictionary = policies.add_custom_policy(payload)
	if not bool(res.get("ok", false)):
		return _fail_action(str(res.get("error", "Invalid policy")))
	var id: String = str(res.get("id", ""))
	if bool(payload.get("activate", false)) or bool(payload.get("active", false)):
		policies.set_active(id, true)
		road_graph.set_lights_mult(policies.factor("junction_capacity"))
		utilities.dirty = true
		_update_demand_mods()
		demand_model.recompute(buildings, tuning)
	rules_changed.emit()
	return true


func _handle_delete_policy(payload: Dictionary) -> bool:
	var id: String = str(payload.get("id", ""))
	if not policies.remove_custom_policy(id):
		return _fail_action("Custom policy not found: %s" % id)
	road_graph.set_lights_mult(policies.factor("junction_capacity"))
	utilities.dirty = true
	_update_demand_mods()
	demand_model.recompute(buildings, tuning)
	rules_changed.emit()
	return true


func get_policy_inspection(id: String) -> Dictionary:
	var def: Dictionary = policies.get_def(id)
	if def.is_empty():
		return {}
	var is_act: bool = policies.is_active(id)
	var pop: int = int(demand_model.pop_total)
	var cost: int = policies.monthly_cost_of(def, pop)
	return {
		"id": id,
		"name": str(def.get("name", "")),
		"group": str(def.get("group", "")),
		"text": str(def.get("text", "")),
		"active": is_act,
		"is_custom": bool(def.get("is_custom", false)),
		"cost_per_1000": int(def.get("cost_per_1000", 0)),
		"monthly_cost": cost,
		"effects": (def.get("effects", {}) as Dictionary).duplicate(true),
		"population_required": int(def.get("population", 0)),
		"starter": policies.is_starter(id),
		"conflicts_with": policies.conflicts_for(id),
		"active_conflicts": policies.active_conflicts_for(id),
		"clashes_with": policies.clashes_for(id),
		"active_clashes": policies.active_clashes(pop),
		"can_activate": policies.is_available(id, pop, milestones.enforce_unlocks) and policies.active_conflicts_for(id).is_empty(),
	}


func _handle_set_funding(payload: Dictionary) -> bool:
	var department: String = str(payload.get("department", ""))
	if not budget.set_funding(department, float(payload.get("level", 1.0))):
		return false
	services.dirty = true
	utilities.dirty = true
	if department == "transit":
		transit.refresh_funding(self)
		traffic.dirty = true
	rules_changed.emit()
	return true


func _handle_take_loan(payload: Dictionary) -> bool:
	if not budget.take_loan(self, int(payload.get("amount", 0))):
		return _fail_action("The bank won't lend you more")
	rules_changed.emit()
	return true


func _handle_set_deal(payload: Dictionary) -> bool:
	if neighbours.connected.is_empty():
		return _fail_action("Build a road to the edge of the map first")
	var deal_kind: String = str(payload.get("kind", ""))
	if not neighbours.set_deal(deal_kind, int(payload.get("count", 0)), self):
		if deal_kind.begins_with("sell_") and neighbours.DEALS.has(deal_kind):
			return _fail_action("You don't have that much spare %s to sell" % deal_kind.trim_prefix("sell_"))
		if deal_kind.begins_with("buy_") and neighbours.DEALS.has(deal_kind):
			return _fail_action("The cities next door can't spare more %s" % deal_kind.trim_prefix("buy_"))
		return false
	utilities.recompute(self)
	utilities_changed.emit()
	rules_changed.emit()
	return true


func _handle_buy_connection(payload: Dictionary) -> bool:
	var kind: String = str(payload.get("kind", ""))
	var side: String = str(payload.get("side", ""))
	var res: Dictionary = neighbours.buy_connection(self, kind, side)
	if not bool(res.get("ok", false)):
		return _fail_action(str(res.get("problem", "Could not build connection")))
	rules_changed.emit()
	return true


func _handle_set_tax(payload: Dictionary) -> bool:
	var cat: int = int(payload.get("zone_cat", Zones.Category.NONE))
	var tier: int = int(payload.get("tier", 1))
	var pct: float = float(payload.get("pct", 9.0))
	if payload.has("kind"):
		if not demand_model.set_kind_tax(str(payload["kind"]), pct):
			return false
		demand_model.recompute(buildings, tuning)
		return true
	if cat < Zones.Category.RESIDENTIAL or cat > Zones.Category.INDUSTRIAL or tier < 1 or tier > 3:
		return false
	demand_model.set_tax_rate(cat, tier, pct)
	demand_model.recompute(buildings, tuning)
	return true


func count_unpowered_zoned_tiles() -> int:
	var z_bytes: PackedByteArray = zone_layer.raw_bytes()
	var p_bytes: PackedByteArray = utilities.power_layer.raw_bytes()
	var count: int = 0
	var total: int = width * height
	for i: int in range(total):
		if z_bytes[i] != 0 and p_bytes[i] == 0:
			count += 1
	return count


## Of the zoned tiles that have no power, how many of the first `sample` have no road within two tiles. A new player who
## zones before building a road should hear "build a road", not "build a power plant".
func count_unpowered_zoned_tiles_without_road(sample: int = 300) -> Vector2i:
	var z_bytes: PackedByteArray = zone_layer.raw_bytes()
	var p_bytes: PackedByteArray = utilities.power_layer.raw_bytes()
	var checked: int = 0
	var roadless: int = 0
	for i: int in range(width * height):
		if z_bytes[i] == 0 or p_bytes[i] != 0:
			continue
		checked += 1
		var t: Vector2i = Vector2i(i % width, i / width)
		var near: bool = false
		for dy: int in range(-2, 3):
			for dx: int in range(-2, 3):
				if road_graph.has_road(t + Vector2i(dx, dy)):
					near = true
					break
			if near:
				break
		if not near:
			roadless += 1
		if checked >= sample:
			break
	return Vector2i(checked, roadless)


func _fail_action(reason: String) -> bool:
	last_action_error = reason
	action_failed.emit(reason)
	return false


func _handle_place_road(payload: Dictionary) -> bool:
	return RoadBuilder.place(self, payload)


func _handle_place_roundabout(payload: Dictionary) -> bool:
	return RoadBuilder.place_roundabout(self, payload)


func _handle_place_ramp(payload: Dictionary) -> bool:
	return RoadBuilder.place_ramp(self, payload)


func _handle_zone_area(payload: Dictionary) -> bool:
	var rect: Rect2i = payload.get("rect", Rect2i()) as Rect2i
	var zone_type: int = int(payload.get("zone_type", Zones.Type.NONE))
	if not Zones.is_valid(zone_type) or rect.size.x <= 0 or rect.size.y <= 0:
		return false
	if not milestones.is_zone_unlocked(zone_type):
		return _fail_action("Locked: grow your city to unlock denser zones")
	if zone_type != Zones.Type.NONE and sanctuary.blocks_area(sanctuary_layer, "", rect):
		return _fail_action(SanctuarySystem.PROTECTED)
	var streets: Array[Array] = []
	if zone_type != Zones.Type.NONE and bool(payload.get("streets", false)) and not _has_zoning(rect):
		streets = ZoneStreets.plan(self, rect, zone_type, bool(payload.get("turned", false)))
		if streets.is_empty():
			ZoneStreets.wait_for_road(self, rect, zone_type, bool(payload.get("turned", false)))
	if ZoneStreets.cost_of(self, streets) > funds:
		return _fail_action("Not enough money for the streets in this zone. Hold Shift to zone without them")
	var ok: bool = _paint_zone_rect(rect, zone_type)
	if ok:
		RoadBuilder.place_zone_streets(self, streets)
	if not ok:
		var historic_msg: String = CityStart.historic_rect_problem(self, rect)
		if not historic_msg.is_empty():
			return _fail_action(historic_msg)
		return _fail_action("Nothing to zone here: drag over empty land beside a road")
	if ok:
		_refresh_lots_in_rect(rect, true)
		utilities.recompute(self)
		zones_changed.emit(rect)
		utilities_changed.emit()
	return ok


func _has_zoning(rect: Rect2i) -> bool:
	var clipped: Rect2i = rect.intersection(Rect2i(0, 0, width, height))
	for y: int in range(clipped.position.y, clipped.end.y):
		for x: int in range(clipped.position.x, clipped.end.x):
			if int(zone_layer.get_value(x, y)) != Zones.Type.NONE or tile_to_building[y * width + x] >= 0:
				return true
	return false


func _handle_place_service(payload: Dictionary) -> bool:
	var tile: Vector2i = payload.get("tile", Vector2i(-1, -1)) as Vector2i
	var service_id: String = str(payload.get("service_id", ""))
	var farm_type: String = str(payload.get("farm_type", ""))
	if service_id == "farm_estate" and not farm_type.is_empty() and not LivingFarms.TYPES.has(farm_type):
		return _fail_action("Choose a valid farm type.")
	if (service_id == "casino" or service_id == "casino_resort") and not bool(options.casinos):
		return _fail_action("Casinos are switched off in City Options")
	var problem: String = get_placement_problem(service_id, tile)
	if not problem.is_empty():
		return _fail_action(problem)
	if utilities.has_def(service_id):
		var cost: int = utilities.place_utility(tile, service_id, self)
		if cost < 0:
			return false
		if service_id == "farm_estate" and not farm_type.is_empty():
			var farm: Dictionary = LivingFarms.farm_at(self, tile)
			farm["farm_type"] = farm_type
		funds -= cost + deposits.take_materials(self, utilities.get_def(service_id))
		_clear_lots_under(tile, utilities.get_def(service_id))
		utilities.recompute(self)
		utilities_changed.emit()
		return true
	if services.has_def(service_id):
		var cost: int = services.place_service(tile, service_id, self)
		if cost < 0:
			return false
		funds -= cost + deposits.take_materials(self, services.get_def(service_id))
		_clear_lots_under(tile, services.get_def(service_id))
		var placed_sid: int = services.get_next_id() - 1
		services.add_coverage_of(placed_sid, self)
		if service_id == "hospital":
			hospital_growth.register_hospital(placed_sid, tile, self)
		if float(services.get_def(service_id).get("landmark_jobs", 0.0)) > 0.0:
			traffic.dirty = true # its jobs open for commuters
		services_changed.emit()
		return true
	return false


func _handle_plant_trees(payload: Dictionary) -> bool:
	var raw: Variant = payload.get("tiles", [])
	var tiles: Array[Vector2i] = []
	if raw is Array:
		for v: Variant in (raw as Array):
			if v is Vector2i:
				tiles.append(v as Vector2i)
	var kind: int = int(payload.get("kind", WideWorld.TREE_SINGLE))
	var res: Dictionary = TerrainTools.apply_trees(self, tiles, kind)
	if not bool(res["ok"]):
		return _fail_action(str(res["reason"]))
	return true


func _handle_extend(payload: Dictionary) -> bool:
	var tile: Vector2i = payload.get("tile", Vector2i(-1, -1)) as Vector2i
	var problem: String = Extensions.build(self, tile, str(payload.get("id", "")), payload.get("spot", Extensions.AUTO_SPOT) as Vector2i)
	if not problem.is_empty():
		return _fail_action(problem)
	if Extensions.is_utility(self, tile):
		utilities.recompute(self)
		utilities_changed.emit()
	else:
		services.refresh_soon(self)
		services_changed.emit()
	return true


## The zone under a new public building is gone, so its lots have to go too, or a house could grow through it.
func _clear_lots_under(tile: Vector2i, def: Dictionary) -> void:
	if str(def.get("kind", "")) in ["power_line", "water_pipe"]:
		return
	var sz: Array = def.get("size", [1, 1]) as Array
	var area: Rect2i = Rect2i(tile, Vector2i(int(sz[0]), int(sz[1])))
	wide.clear_trees_in_rect(area)
	clear_lots_in(area)


func clear_lots_in(area: Rect2i) -> void:
	_refresh_lots_in_rect(area)
	zones_changed.emit(area)


## Reward buildings can be built once, and only by a mayor people like. Empty when nothing stands in the way.
func special_building_problem(def_id: String) -> String:
	var def: Dictionary = services.get_def(def_id) if services.has_def(def_id) else {}
	var at_most: int = 1 if bool(def.get("once", false)) else int(def.get("at_most", 0))
	if at_most <= 0:
		return ""
	if services.count_built(def_id) >= at_most:
		return "You already have the %s" % str(def["name"]) if at_most == 1 else "A city has room for %d of these" % at_most
	if milestones.enforce_unlocks and civics.rating < float(def.get("rating", 0)):
		return "People must like you more first (%d of %d)" % [roundi(civics.rating), int(def["rating"])]
	return ""


## Why a plant, pipe or service building can't go on this tile, in words for the player. Empty when it can.
func get_placement_problem(def_id: String, tile: Vector2i) -> String:
	var is_utility: bool = utilities.has_def(def_id)
	if not is_utility and not services.has_def(def_id):
		return "Unknown building"
	var def: Dictionary = utilities.get_def(def_id) if is_utility else services.get_def(def_id)
	var def_name: String = str(def.get("name", def_id))
	var project: String = MegaProjects.site_problem(self, def_id) if not is_utility else ""
	if not project.is_empty():
		return project
	if not milestones.is_unlocked(def_id):
		return "Locked: grow your city to unlock the %s" % def_name
	var cost: int = int(def.get("cost", 0)) + deposits.materials_bill(self, def)
	if funds < cost:
		return "Not enough funds (need $%d, have $%d)" % [cost, funds]
	var special: String = special_building_problem(def_id)
	if not special.is_empty():
		return special
	var sz_arr: Array = def.get("size", [1, 1]) as Array
	var area: Rect2i = Rect2i(tile, Vector2i(int(sz_arr[0]), int(sz_arr[1])))
	if not Rect2i(0, 0, width, height).encloses(area):
		return "Too close to the edge of the map"
	var historic_msg: String = CityStart.historic_rect_problem(self, area)
	if not historic_msg.is_empty():
		return historic_msg
	if sanctuary.blocks_area(sanctuary_layer, def_id, area):
		return SanctuarySystem.PROTECTED
	var kind: String = str(def.get("kind", ""))
	if kind == "water_pipe":
		return "There is already a pipe here" if int(utilities.water_pipes.get_value(tile.x, tile.y)) == 1 else ""
	if kind == "power_line":
		if terrain.is_water_tile(tile.x, tile.y):
			return "Power lines can't stand in water"
		return "There is already a power line here" if int(utilities.power_lines.get_value(tile.x, tile.y)) == 1 else ""
	var near_water: bool = false
	for y: int in range(area.position.y, area.end.y):
		for x: int in range(area.position.x, area.end.x):
			var idx: int = y * width + x
			if terrain.is_water_tile(x, y):
				return "Can't build the %s on water" % def_name
			if terrain.is_outside_limits(x, y):
				return "That is outside your city limits"
			if terrain.is_too_steep(x, y):
				return "The land is too steep for the %s. Level it first" % def_name
			if road_graph.has_road(Vector2i(x, y)):
				return "A road is in the way"
			if tile_to_building[idx] >= 0 or utilities.tile_to_utility[idx] >= 0 or services.tile_to_service[idx] >= 0:
				return "Another building is in the way"
			for dy: int in range(-2, 3):
				for dx: int in range(-2, 3):
					near_water = near_water or terrain.is_water_tile(x + dx, y + dy)
	if bool(def.get("requires_water", false)) and not near_water:
		return "The %s must be right beside water" % def_name
	# A mine, well or farm only works where there is something in the ground to take out. Without this
	# check, place_utility refuses the building silently and the player is never told why.
	if kind == "extractor":
		var res: String = str(def.get("resource", ""))
		var sz: Vector2i = Vector2i(int(sz_arr[0]), int(sz_arr[1]))
		if not deposits.can_extract(def, tile, sz):
			if int(deposits.total(res)) <= 0:
				return "There is no %s in the ground here to mine, and this map has no %s deposits at all." % [res, res]
			return "There is no %s in the ground here to mine, and %s deposits are elsewhere on the land." % [res, res.capitalize()]
	return ""


## Land made since V3-500 has slopes too steep to build on.
func apply_land_rules() -> void:
	var modern: bool = not wide.land_gen.is_empty() or wide.region_land_version >= 2
	terrain.max_build_rise = LandGen.MAX_BUILD_RISE if modern else INF
	terrain.outside = PackedByteArray()
	if wide.land_from_region and wide.region_land_version == RegionLand.NATURAL_VERSION and wide.plot_id >= 0:
		var natural: RegionNatural = RegionNatural.of(wide.region_seed)
		if wide.plot_id < natural.plots.size():
			var bought: Rect2i = Rect2i(wide.land_rect.position * RegionLand.CELL_TILES, wide.land_rect.size * RegionLand.CELL_TILES)
			terrain.outside = natural.outside_mask(wide.plot_id, width, height, bought)


func _handle_bulldoze(payload: Dictionary) -> bool:
	var rect: Rect2i = payload.get("rect", Rect2i()) as Rect2i
	if rect.size.x <= 0 or rect.size.y <= 0:
		return false
	var clearance: int = services.landfill_clearance_cost(rect)
	if clearance > 0 and funds < clearance:
		return _fail_action("Clearing the full landfill costs $%d" % clearance)
	funds -= clearance
	var zoned_ok: bool = _paint_zone_rect(rect, Zones.Type.NONE)
	var clipped: Rect2i = rect.intersection(Rect2i(0, 0, width, height))
	var retained: Dictionary[int, bool] = {}
	for y: int in range(clipped.position.y, clipped.end.y):
		for x: int in range(clipped.position.x, clipped.end.x):
			var bid: int = tile_to_building[y * width + x]
			if bid >= 0:
				var lot: Dictionary = lot_subdivider.lots[buildings[bid]["lot_id"]]
				if bool(lot.get("zoning_mismatch", false)):
					retained[bid] = true
	for bid: int in retained:
		remove_building(bid)
		zoned_ok = true
	var removed_roads: Array[Vector2i] = road_graph.remove_rect(rect)
	if not removed_roads.is_empty() and not last_land_change.is_empty():
		Earthworks.apply(self, last_land_change)
		last_land_change = {}
	var removed_util: bool = utilities.remove_rect(rect)
	var removed_srv: bool = services.remove_rect(rect)
	var removed_stops: bool = transit.remove_stops_in(self, rect)
	if zoned_ok or not removed_roads.is_empty() or removed_srv:
		_refresh_lots_in_rect(rect)
	if not removed_roads.is_empty():
		neighbours.refresh_connections(self)
	if zoned_ok or removed_util or removed_srv or not removed_roads.is_empty():
		utilities.recompute(self)
		utilities_changed.emit()
	if removed_srv:
		traffic.dirty = true
		for sid_v: Variant in hospital_growth.hospitals.keys():
			var sid: int = int(sid_v)
			if not services.service_buildings.has(sid):
				hospital_growth.remove_hospital(sid)
	if removed_srv or not removed_roads.is_empty():
		services.refresh_soon(self)
		services_changed.emit()
	if zoned_ok:
		zones_changed.emit(rect)
	if not removed_roads.is_empty():
		traffic.live_reroute_cut_roads(self, removed_roads)
		road_tiles_changed.emit(removed_roads)
		traffic.dirty = true
	var did_any: bool = zoned_ok or removed_util or removed_srv or removed_stops or not removed_roads.is_empty()
	if not did_any:
		var historic_msg: String = CityStart.historic_rect_problem(self, rect)
		if not historic_msg.is_empty():
			return _fail_action(historic_msg)
	return did_any


## Live reroutes active traffic paths around cut or removed road tiles.
func live_reroute_cut_roads(cut_tiles: Array[Vector2i]) -> Dictionary:
	if cut_tiles.is_empty():
		return {"unaffected": 0, "rerouted": 0, "turned_around": 0, "stranded": 0}
	return traffic.live_reroute_cut_roads(self, cut_tiles)


func spawn_building(lot_id: int, def: Dictionary, recompute_utils: bool = true, household: Dictionary = {}) -> int:
	if not lot_subdivider.lots.has(lot_id) or def.is_empty():
		return -1
	var lot: Dictionary = lot_subdivider.lots[lot_id] as Dictionary
	var prev_bid: int = int(lot.get("building_id", -1))
	if prev_bid >= 0:
		remove_building(prev_bid, false)

	var sz_arr: Array = def.get("size", [1, 1]) as Array
	var b_size: Vector2i = Vector2i(int(sz_arr[0]), int(sz_arr[1]))
	var origin: Vector2i = lot["origin"] as Vector2i
	var bid: int = _next_building_id
	_next_building_id += 1
	buildings[bid] = {
		"id": bid,
		"def_id": str(def["id"]),
		"name": str(def.get("name", def["id"])),
		"lot_id": lot_id,
		"origin": origin,
		"size": b_size,
		"zone_cat": int(def.get("zone_cat", Zones.Category.RESIDENTIAL)),
		"density": int(def.get("density", 1)),
		"tier": int(def.get("tier", 1)),
		"residents": int(def.get("residents", 0)),
		"jobs": int(def.get("jobs", 0)),
		"power_use": int(def.get("power_use", 1)),
		"water_use": int(def.get("water_use", 1)),
		"height_m": float(def.get("height_m", 6.0)),
		"kind": str(def.get("kind", "")),
		"stage": int(def.get("stage", int(def.get("density", 1)) * 2)),
		"model_path": str(def.get("model_path", "")),
		"has_power": true,
		"has_water": true,
		"unemployed_ratio": 0.0,
		"fail_months": 0,
		"unemployed_months": 0,
		"abandoned": false,
		"built_month": month_count,
	}
	lot["building_id"] = bid
	for y: int in range(origin.y, origin.y + b_size.y):
		for x: int in range(origin.x, origin.x + b_size.x):
			if x >= 0 and x < width and y >= 0 and y < height:
				tile_to_building[y * width + x] = bid
	wide.clear_trees_in_rect(Rect2i(origin, b_size))
	if int(buildings[bid]["zone_cat"]) == Zones.Category.RESIDENTIAL:
		var capacity: int = int(def.get("residents", 0))
		buildings[bid]["resident_capacity"] = capacity
		if household.is_empty():
			aging.register_building(bid, capacity)
		else:
			aging.set_mix(buildings[bid], household)
	building_added.emit(bid)
	traffic.dirty = true
	services.dirty = true
	if recompute_utils and not utilities.utility_buildings.is_empty():
		utilities.recompute(self)
		utilities_changed.emit()
	return bid


func remove_building(bid: int, recompute_utils: bool = true) -> void:
	if not buildings.has(bid):
		return
	heritage.forget(bid)
	var b: Dictionary = buildings[bid] as Dictionary
	var origin: Vector2i = b["origin"] as Vector2i
	var b_size: Vector2i = b["size"] as Vector2i
	for y: int in range(origin.y, origin.y + b_size.y):
		for x: int in range(origin.x, origin.x + b_size.x):
			if x >= 0 and x < width and y >= 0 and y < height and tile_to_building[y * width + x] == bid:
				tile_to_building[y * width + x] = -1
	var lid: int = int(b.get("lot_id", -1))
	if lot_subdivider.lots.has(lid):
		var lot: Dictionary = lot_subdivider.lots[lid] as Dictionary
		if int(lot.get("building_id", -1)) == bid:
			lot["building_id"] = -1
			lot["settled"] = true
	buildings.erase(bid)
	aging.remove_building(bid)
	building_removed.emit(bid)
	traffic.dirty = true
	services.dirty = true
	if recompute_utils and not utilities.utility_buildings.is_empty():
		utilities.recompute(self)
		utilities_changed.emit()


func get_building_at(tx: int, ty: int) -> Dictionary:
	if tx < 0 or tx >= width or ty < 0 or ty >= height:
		return {}
	var bid: int = tile_to_building[ty * width + tx]
	return buildings.get(bid, {}) as Dictionary


func get_building_inspection(tx: int, ty: int) -> Dictionary:
	var b: Dictionary = get_building_at(tx, ty)
	if b.is_empty():
		return {}
	var origin: Vector2i = b["origin"] as Vector2i
	var cat: int = int(b["zone_cat"])
	var desir: float = desirability_r_layer.get_value(origin.x, origin.y)
	if cat == Zones.Category.COMMERCIAL:
		desir = desirability_c_layer.get_value(origin.x, origin.y)
	elif cat == Zones.Category.INDUSTRIAL:
		desir = desirability_i_layer.get_value(origin.x, origin.y)
	var problems: Array[String] = []
	if bool(b.get("abandoned", false)):
		problems.append("Abandoned")
	if not bool(b.get("has_power", true)):
		problems.append("No Power")
	if int(b.get("density", 1)) >= 2 and not bool(b.get("has_water", true)):
		problems.append("No Water")
	if cat == Zones.Category.RESIDENTIAL and float(b.get("unemployed_ratio", 0.0)) > 0.5:
		problems.append("No Jobs")
	if bool(b.get("fed_up", false)):
		problems.append("Taxes Too High" if MovingOut.tax_at(self, origin, demand_model.tax_for(b)) > float((tuning.get("moving_out", {}) as Dictionary).get("tax_ok_until", 10.0)) else "Unhappy With The Mayor")
	if bool(b.get("bad_area", false)):
		problems.append("Pollution" if pollution_air_layer.get_value(origin.x, origin.y) > 30.0 else "Bad Surroundings")
	var res: Dictionary = {
		"id": int(b["id"]),
		"name": str(b.get("name", "")),
		"zone_cat": cat,
		"density": int(b["density"]),
		"tier": int(b["tier"]),
		"residents": int(b["residents"]),
		"jobs": int(b["jobs"]),
		"desirability": desir,
		"has_power": bool(b.get("has_power", true)),
		"has_water": bool(b.get("has_water", true)),
		"abandoned": bool(b.get("abandoned", false)),
		"problems": problems,
	}
	if cat == Zones.Category.INDUSTRIAL and DemandModel.kind_of(b, Zones.Category.INDUSTRIAL) == "farming":
		var crop: String = LivingFarms.crop_for_farm(b, self)
		var cl: String = LivingFarms.climate_for_world(self)
		var st: Dictionary = CropSeasons.get_state(crop, month_count, cl)
		var sz: Vector2i = b.get("size", Vector2i(2, 2)) as Vector2i
		var tiles: int = maxi(1, sz.x * sz.y)
		var h_amt: int = CropSeasons.harvest_for_tiles(crop, month_count, cl, tiles)
		var stage_str: String = str(st.get("stage", CropSeasons.STAGE_BARE))
		res["crop"] = crop
		res["crop_name"] = CropSeasons.crop_name(crop)
		res["crop_stage"] = stage_str
		res["crop_stage_name"] = CropSeasons.stage_name_plain(stage_str)
		res["crop_water_need"] = float(st.get("water_need", 1.0))
		res["crop_harvest"] = h_amt
	return res


func get_farm_estate_inspection(uid: int) -> Dictionary:
	if utilities == null or not utilities.utility_buildings.has(uid):
		return {}
	var site: Dictionary = utilities.utility_buildings[uid] as Dictionary
	if str(site.get("def_id", "")) != "farm_estate":
		return {}
	var crop: String = LivingFarms.crop_for_farm(site, self)
	var cl: String = LivingFarms.climate_for_world(self)
	var st: Dictionary = CropSeasons.get_state(crop, month_count, cl)
	var sz: Vector2i = site.get("size", Vector2i(3, 3)) as Vector2i
	var tiles: int = maxi(1, sz.x * sz.y)
	var h_amt: int = CropSeasons.harvest_for_tiles(crop, month_count, cl, tiles)
	var stage_str: String = str(st.get("stage", CropSeasons.STAGE_BARE))
	return {
		"id": uid,
		"def_id": "farm_estate",
		"name": str(site.get("name", "Farm Estate")),
		"crop": crop,
		"crop_name": CropSeasons.crop_name(crop),
		"crop_stage": stage_str,
		"crop_stage_name": CropSeasons.stage_name_plain(stage_str),
		"crop_water_need": float(st.get("water_need", 1.0)),
		"crop_harvest": h_amt,
		"tiles": tiles,
		"upkeep": int(site.get("upkeep", 50)),
		"origin": site.get("origin", Vector2i.ZERO),
	}



func _refresh_lots_in_rect(rect: Rect2i, keep_buildings: bool = false) -> void:
	# Pedestrian streets first, so the lots see which footpaths are streets now. Where one changed, the lots around it are looked at too.
	var street_change: Rect2i = WalkPaths.refresh_front(self)
	var removed_bids: Array[int] = lot_subdivider.update_region(rect, zone_layer, road_graph, terrain, keep_buildings)
	if street_change.has_area() and not rect.encloses(street_change):
		removed_bids.append_array(lot_subdivider.update_region(street_change, zone_layer, road_graph, terrain, keep_buildings))
	for bid: int in removed_bids:
		remove_building(bid)


func _paint_zone_rect(rect: Rect2i, zone_type: int) -> bool:
	var map_bounds: Rect2i = Rect2i(0, 0, width, height)
	var clipped: Rect2i = rect.intersection(map_bounds)
	if not clipped.has_area():
		return false
	var changed_any: bool = false
	for y: int in range(clipped.position.y, clipped.end.y):
		for x: int in range(clipped.position.x, clipped.end.x):
			if zone_type != Zones.Type.NONE:
				var t: Vector2i = Vector2i(x, y)
				if terrain.is_water_tile(x, y) or terrain.is_too_steep(x, y) or terrain.is_outside_limits(x, y) or road_graph.has_road(t) or transit.is_historic_rail(t):
					continue
				if utilities.tile_to_utility[y * width + x] >= 0 or services.tile_to_service[y * width + x] >= 0:
					continue
			if int(zone_layer.get_value(x, y)) != zone_type:
				zone_layer.set_value(x, y, float(zone_type))
				changed_any = true
	return changed_any


## {"id": building, "protect": bool}: the mayor's answer to a heritage offer.
func _handle_heritage(payload: Dictionary) -> bool:
	var result: Dictionary = heritage.decide_offer(int(payload.get("id", -1)), bool(payload.get("protect", false)))
	if not bool(result["ok"]):
		return _fail_action("That building cannot be protected")
	return true
func _handle_upgrade_hospital(payload: Dictionary) -> bool:
	var tile: Vector2i = payload.get("tile", Vector2i(-1, -1)) as Vector2i
	if tile.x < 0 or tile.y < 0 or tile.x >= width or tile.y >= height:
		return _fail_action("Tile out of bounds")
	var i: int = tile.y * width + tile.x
	var sid: int = services.tile_to_service[i]
	if sid <= 0:
		return _fail_action("No hospital on this tile")
	var res: Dictionary = hospital_growth.start_upgrade(sid, self)
	if not bool(res.get("ok", false)):
		return _fail_action(str(res.get("reason", "Cannot upgrade hospital")))
	services_changed.emit()
	return true


func _handle_cancel_hospital_upgrade(payload: Dictionary) -> bool:
	var tile: Vector2i = payload.get("tile", Vector2i(-1, -1)) as Vector2i
	if tile.x < 0 or tile.y < 0 or tile.x >= width or tile.y >= height:
		return _fail_action("Tile out of bounds")
	var i: int = tile.y * width + tile.x
	var sid: int = services.tile_to_service[i]
	if sid <= 0:
		return _fail_action("No hospital on this tile")
	var res: Dictionary = hospital_growth.cancel_upgrade(sid, self)
	if not bool(res.get("ok", false)):
		return _fail_action(str(res.get("reason", "No active upgrade to cancel")))
	services_changed.emit()
	return true


func get_hospital_inspection(tile: Vector2i) -> Dictionary:
	var h: HospitalGrowth = hospital_growth.get_hospital_at(tile, self)
	if h == null:
		return {}
	return h.get_snapshot()

