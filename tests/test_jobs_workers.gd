class_name TestJobsWorkers
extends RefCounted
## Unit tests for Job 9: Jobs and workers, commutes to workplaces, worker shortages, and reporting.


static func run(assert_fn: Callable) -> void:
	_test_connected_workers_fill_jobs(assert_fn)
	_test_job_shortage_numbers(assert_fn)
	_test_disconnected_workplaces_have_zero_workers(assert_fn)
	_test_public_transit_delivers_workers_across_gap(assert_fn)
	_test_worker_shortage_causes_abandonment_and_recovers(assert_fn)
	_test_demand_responds_to_worker_shortage(assert_fn)
	_test_save_load_round_trip(assert_fn)


static func _make_world() -> SimWorld:
	var world: SimWorld = SimWorld.new(42, 48, 48)
	world.terrain.heights.fill(2.0)
	world.funds = 1000000
	world.milestones.enforce_unlocks = false
	return world


## When homes and workplaces are connected by road, workers travel and fill the jobs.
static func _test_connected_workers_fill_jobs(assert_fn: Callable) -> void:
	var world: SimWorld = _make_world()
	world.command_bus.place_road(Vector2i(2, 10), Vector2i(20, 10), "street")
	world.command_bus.zone_area(Rect2i(2, 8, 2, 2), Zones.Type.RESIDENTIAL_LOW)
	world.command_bus.zone_area(Rect2i(18, 8, 2, 2), Zones.Type.INDUSTRIAL_LOW)
	var home_bid: int = world.spawn_building(int(world.lot_subdivider.get_lot_at(2, 8)["id"]), world.building_registry.get_def("res_l_t1_2x2"), false)
	var work_bid: int = world.spawn_building(int(world.lot_subdivider.get_lot_at(18, 8)["id"]), world.building_registry.get_def("ind_l_t1_2x2"), false)

	world.aging.set_mix(world.buildings[home_bid], world.aging.split_residents(50))
	world.buildings[work_bid]["jobs"] = 50

	world.traffic.step(world)

	assert_fn.call(world.traffic.total_workers == 50, "Total workers is 50")
	assert_fn.call(world.traffic.unemployed_workers == 0, "All workers found work (0 unemployed)")
	assert_fn.call(world.traffic.total_jobs == 50, "Total jobs is 50")
	assert_fn.call(world.traffic.filled_jobs == 50, "All 50 jobs are filled by traveling workers")
	assert_fn.call(world.traffic.worker_shortage == 0, "Worker shortage is 0")
	assert_fn.call(is_equal_approx(world.traffic.worker_shortage_pct, 0.0), "Worker shortage percentage is 0%")

	var insp: Dictionary = world.get_building_inspection(18, 8)
	assert_fn.call(int(insp["jobs"]) == 50, "Workplace inspection reports 50 jobs")
	assert_fn.call(int(insp["workers"]) == 50, "Workplace inspection reports 50 workers")
	assert_fn.call(int(insp["filled_jobs"]) == 50, "Workplace inspection reports 50 filled jobs")
	assert_fn.call(int(insp["worker_shortage"]) == 0, "Workplace inspection reports 0 shortage")
	assert_fn.call(not (insp["problems"] as Array).has("Worker Shortage"), "Fully staffed workplace has no Worker Shortage problem")


## When a workplace needs more workers than available, shortage shows in the numbers.
static func _test_job_shortage_numbers(assert_fn: Callable) -> void:
	var world: SimWorld = _make_world()
	world.command_bus.place_road(Vector2i(2, 10), Vector2i(20, 10), "street")
	world.command_bus.zone_area(Rect2i(2, 8, 2, 2), Zones.Type.RESIDENTIAL_LOW)
	world.command_bus.zone_area(Rect2i(18, 8, 2, 2), Zones.Type.INDUSTRIAL_LOW)
	var home_bid: int = world.spawn_building(int(world.lot_subdivider.get_lot_at(2, 8)["id"]), world.building_registry.get_def("res_l_t1_2x2"), false)
	var work_bid: int = world.spawn_building(int(world.lot_subdivider.get_lot_at(18, 8)["id"]), world.building_registry.get_def("ind_l_t1_2x2"), false)

	world.aging.set_mix(world.buildings[home_bid], world.aging.split_residents(20))
	world.buildings[work_bid]["jobs"] = 100

	world.traffic.step(world)

	assert_fn.call(world.traffic.total_jobs == 100, "Total jobs is 100")
	assert_fn.call(world.traffic.filled_jobs == 20, "20 jobs filled by available workers")
	assert_fn.call(world.traffic.worker_shortage == 80, "Worker shortage is 80 (100 - 20)")
	assert_fn.call(is_equal_approx(world.traffic.worker_shortage_pct, 80.0), "Worker shortage pct is 80%")

	var insp: Dictionary = world.get_building_inspection(18, 8)
	assert_fn.call(int(insp["jobs"]) == 100, "Inspection reports 100 jobs")
	assert_fn.call(int(insp["workers"]) == 20, "Inspection reports 20 workers")
	assert_fn.call(int(insp["worker_shortage"]) == 80, "Inspection reports 80 worker shortage")
	assert_fn.call(is_equal_approx(float(insp["worker_ratio"]), 0.20), "Inspection worker ratio is 0.20")
	assert_fn.call((insp["problems"] as Array).has("Worker Shortage"), "Workplace with >50% shortage reports 'Worker Shortage' problem")


## Disconnected workplaces receive zero workers and suffer 100% shortage.
static func _test_disconnected_workplaces_have_zero_workers(assert_fn: Callable) -> void:
	var world: SimWorld = _make_world()
	world.command_bus.place_road(Vector2i(2, 10), Vector2i(8, 10), "street")
	world.command_bus.place_road(Vector2i(14, 10), Vector2i(20, 10), "street") # gap x=9..13
	world.command_bus.zone_area(Rect2i(2, 8, 2, 2), Zones.Type.RESIDENTIAL_LOW)
	world.command_bus.zone_area(Rect2i(18, 8, 2, 2), Zones.Type.INDUSTRIAL_LOW)
	var home_bid: int = world.spawn_building(int(world.lot_subdivider.get_lot_at(2, 8)["id"]), world.building_registry.get_def("res_l_t1_2x2"), false)
	var work_bid: int = world.spawn_building(int(world.lot_subdivider.get_lot_at(18, 8)["id"]), world.building_registry.get_def("ind_l_t1_2x2"), false)

	world.aging.set_mix(world.buildings[home_bid], world.aging.split_residents(40))
	world.buildings[work_bid]["jobs"] = 60

	world.traffic.step(world)

	assert_fn.call(world.traffic.unemployed_workers == 40, "All 40 workers cannot reach jobs (100% unemployed)")
	assert_fn.call(world.traffic.filled_jobs == 0, "Disconnected workplace receives 0 workers")
	assert_fn.call(world.traffic.worker_shortage == 60, "Disconnected workplace has 100% worker shortage (60)")
	assert_fn.call(is_equal_approx(world.traffic.worker_shortage_pct, 100.0), "Worker shortage pct is 100%")

	var insp: Dictionary = world.get_building_inspection(18, 8)
	assert_fn.call(int(insp["workers"]) == 0, "Workplace inspection reports 0 workers")
	assert_fn.call(int(insp["worker_shortage"]) == 60, "Workplace inspection reports 60 worker shortage")
	assert_fn.call((insp["problems"] as Array).has("Worker Shortage"), "Disconnected workplace has 'Worker Shortage' problem")


## Public transit connects workers across a road gap and supplies staff to the workplace.
static func _test_public_transit_delivers_workers_across_gap(assert_fn: Callable) -> void:
	var world: SimWorld = _make_world()
	world.command_bus.place_road(Vector2i(2, 10), Vector2i(10, 10), "street")
	world.command_bus.place_road(Vector2i(30, 10), Vector2i(40, 10), "street") # gap between 10 and 30
	world.command_bus.zone_area(Rect2i(2, 8, 2, 2), Zones.Type.RESIDENTIAL_LOW)
	world.command_bus.zone_area(Rect2i(38, 8, 2, 2), Zones.Type.COMMERCIAL_LOW)
	var home_bid: int = world.spawn_building(int(world.lot_subdivider.get_lot_at(2, 8)["id"]), world.building_registry.get_def("res_l_t1_2x2"), false)
	var work_bid: int = world.spawn_building(int(world.lot_subdivider.get_lot_at(38, 8)["id"]), world.building_registry.get_def("com_l_t1_2x2"), false)

	world.aging.set_mix(world.buildings[home_bid], world.aging.split_residents(50))
	world.buildings[work_bid]["jobs"] = 50

	world.traffic.step(world)
	assert_fn.call(world.traffic.filled_jobs == 0, "Before transit: 0 filled jobs across the gap")
	assert_fn.call(world.traffic.worker_shortage == 50, "Before transit: 50 worker shortage")

	# Build a metro line connecting the two streets
	var built: bool = world.command_bus.build_transit_line("metro", [Vector2i(6, 10), Vector2i(34, 10)], 8)
	assert_fn.call(built, "Transit line built successfully")
	for lid: int in world.transit.lines.keys():
		world.command_bus.set_transit_line(lid, {"fare": 0.0})

	world.traffic.step(world)
	assert_fn.call(world.traffic.filled_jobs > 0, "Transit delivered workers to workplace (filled_jobs: %d > 0)" % world.traffic.filled_jobs)
	assert_fn.call(world.traffic.worker_shortage < 50, "Worker shortage decreased to %d with transit" % world.traffic.worker_shortage)
	assert_fn.call(int(world.buildings[work_bid]["filled_jobs"]) == world.traffic.filled_jobs, "Workplace building recorded arriving transit workers")


## A workplace facing persistent severe worker shortage abandons; reconnecting workers allows it to recover.
static func _test_worker_shortage_causes_abandonment_and_recovers(assert_fn: Callable) -> void:
	var world: SimWorld = _make_world()
	world.command_bus.place_road(Vector2i(2, 10), Vector2i(6, 10), "street")
	world.command_bus.place_road(Vector2i(14, 10), Vector2i(18, 10), "street") # disconnected from R
	world.command_bus.place_service(Vector2i(2, 13), "wind_turbine")
	for px: int in range(2, 16):
		world.command_bus.place_service(Vector2i(px, 13), "power_line")
	world.command_bus.zone_area(Rect2i(2, 11, 2, 2), Zones.Type.RESIDENTIAL_LOW)
	world.command_bus.zone_area(Rect2i(15, 11, 2, 2), Zones.Type.INDUSTRIAL_LOW)
	var bid_r: int = world.spawn_building(int(world.lot_subdivider.get_lot_at(2, 11)["id"]), world.building_registry.get_def("res_l_t1_2x2"), false)
	var bid_i: int = world.spawn_building(int(world.lot_subdivider.get_lot_at(15, 11)["id"]), world.building_registry.get_def("ind_l_t1_2x2"), false)
	world.utilities.recompute(world)

	world.tick(30) # Month 1
	assert_fn.call(int(world.buildings[bid_i]["worker_shortage"]) > 0, "Month 1: Disconnected industrial building has worker shortage")
	assert_fn.call(not bool(world.buildings[bid_i]["abandoned"]), "Month 1: Industrial building not yet abandoned")

	world.tick(60) # Months 2 and 3
	assert_fn.call(bool(world.buildings[bid_i]["abandoned"]), "3 consecutive months of severe worker shortage abandons workplace")

	# Now connect the road between R and I so workers can reach the factory
	world.command_bus.place_road(Vector2i(6, 10), Vector2i(14, 10), "street")
	# And allow recovery
	world.tick(90) # Month 4..6
	assert_fn.call(not bool(world.buildings[bid_i]["abandoned"]), "Workplace recovers once workers can travel to it")
	assert_fn.call(int(world.buildings[bid_i]["filled_jobs"]) > 0, "Recovered workplace has filled jobs")


## Demand model responds to city worker shortage by raising residential pull and cooling industrial expansion.
static func _test_demand_responds_to_worker_shortage(assert_fn: Callable) -> void:
	var world: SimWorld = _make_world()
	world.command_bus.place_road(Vector2i(2, 10), Vector2i(20, 10), "street")
	world.command_bus.zone_area(Rect2i(2, 8, 2, 2), Zones.Type.RESIDENTIAL_LOW)
	world.command_bus.zone_area(Rect2i(18, 8, 2, 2), Zones.Type.INDUSTRIAL_LOW)
	var home_bid: int = world.spawn_building(int(world.lot_subdivider.get_lot_at(2, 8)["id"]), world.building_registry.get_def("res_l_t1_2x2"), false)
	var work_bid: int = world.spawn_building(int(world.lot_subdivider.get_lot_at(18, 8)["id"]), world.building_registry.get_def("ind_l_t1_2x2"), false)

	world.aging.set_mix(world.buildings[home_bid], world.aging.split_residents(10))
	world.buildings[work_bid]["jobs"] = 200

	world.traffic.step(world)
	world._update_demand_mods()
	world.demand_model.recompute(world.buildings, world.tuning, true)

	assert_fn.call(world.demand_model.worker_shortage == 190, "Demand model received worker shortage (190)")
	assert_fn.call(world.demand_model.raw_r > 0.0, "Residential demand is positive to pull in workers")


## Save and load preserves total_jobs, filled_jobs, worker_shortage, and building metrics.
static func _test_save_load_round_trip(assert_fn: Callable) -> void:
	var world: SimWorld = _make_world()
	world.command_bus.place_road(Vector2i(2, 10), Vector2i(20, 10), "street")
	world.command_bus.zone_area(Rect2i(2, 8, 2, 2), Zones.Type.RESIDENTIAL_LOW)
	world.command_bus.zone_area(Rect2i(18, 8, 2, 2), Zones.Type.INDUSTRIAL_LOW)
	var home_bid: int = world.spawn_building(int(world.lot_subdivider.get_lot_at(2, 8)["id"]), world.building_registry.get_def("res_l_t1_2x2"), false)
	var work_bid: int = world.spawn_building(int(world.lot_subdivider.get_lot_at(18, 8)["id"]), world.building_registry.get_def("ind_l_t1_2x2"), false)

	world.aging.set_mix(world.buildings[home_bid], world.aging.split_residents(25))
	world.buildings[work_bid]["jobs"] = 75

	world.traffic.step(world)

	var orig_total_jobs: int = world.traffic.total_jobs
	var orig_filled_jobs: int = world.traffic.filled_jobs
	var orig_shortage: int = world.traffic.worker_shortage
	var orig_pct: float = world.traffic.worker_shortage_pct

	var saved_dict: Dictionary = SaveLoad.save_to_dict(world)
	var loaded_world: SimWorld = SaveLoad.load_from_dict(saved_dict)

	assert_fn.call(loaded_world.traffic.total_jobs == orig_total_jobs, "Saved and loaded total_jobs match (%d)" % orig_total_jobs)
	assert_fn.call(loaded_world.traffic.filled_jobs == orig_filled_jobs, "Saved and loaded filled_jobs match (%d)" % orig_filled_jobs)
	assert_fn.call(loaded_world.traffic.worker_shortage == orig_shortage, "Saved and loaded worker_shortage match (%d)" % orig_shortage)
	assert_fn.call(is_equal_approx(loaded_world.traffic.worker_shortage_pct, orig_pct), "Saved and loaded worker_shortage_pct match (%.2f)" % orig_pct)

	var loaded_insp: Dictionary = loaded_world.get_building_inspection(18, 8)
	assert_fn.call(int(loaded_insp["workers"]) == 25, "Loaded inspection preserves workplace workers (25)")
	assert_fn.call(int(loaded_insp["worker_shortage"]) == 50, "Loaded inspection preserves worker shortage (50)")
