class_name TestDemandGrowth
extends RefCounted
## Unit tests for DemandModel and GrowthSystem: R stops without jobs, I adds jobs and restores R demand.


static func run(assert_fn: Callable) -> void:
	_test_only_r_grows_then_stops_until_i_added(assert_fn)
	_test_tax_factor_reduces_demand(assert_fn)


static func _test_only_r_grows_then_stops_until_i_added(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 100, 64)
	world.milestones.unlock_all()
	world.terrain.heights.fill(2.0)
	world.command_bus.place_road(Vector2i(2, 6), Vector2i(94, 6), "street")
	world.command_bus.place_service(Vector2i(2, 9), "gas_plant")
	world.command_bus.place_service(Vector2i(4, 9), "water_tower")
	world.command_bus.zone_area(Rect2i(2, 7, 92, 2), Zones.Type.RESIDENTIAL_LOW)

	# Run 2 months with only R zoned (before 3-month unemployment abandonment triggers).
	world.tick(60)
	var pop_only_r: int = world.demand_model.pop_total
	var homes_only_r: int = world.buildings.size()
	assert_fn.call(pop_only_r >= 60, "Newcomers fill the first homes without any jobs (>=60, got %d)" % pop_only_r)
	assert_fn.call(world.demand_model.raw_r <= 0.0, "R demand drops <= 0 once base growth fulfilled without jobs")

	# Run one more month. Births and deaths can change population, but demand cannot add homes.
	world.tick(30)
	assert_fn.call(world.buildings.size() == homes_only_r, "Residential development stops when there are no jobs and R demand <= 0")

	# Add Industrial zoning on opposite side of road (y=4..5) and bridge power across road.
	world.command_bus.zone_area(Rect2i(2, 4, 90, 2), Zones.Type.INDUSTRIAL_LOW)
	world.command_bus.place_service(Vector2i(10, 6), "power_line")
	world.tick(90)
	assert_fn.call(world.demand_model.jobs_i > 0, "Industrial zones grow jobs (%d)" % world.demand_model.jobs_i)
	assert_fn.call(world.demand_model.pop_total > pop_only_r, "Adding I creates R demand and R resumes growing (%d > %d)" % [world.demand_model.pop_total, pop_only_r])


static func _test_tax_factor_reduces_demand(assert_fn: Callable) -> void:
	var dm_low: DemandModel = DemandModel.new(5.0)
	var dm_high: DemandModel = DemandModel.new(18.0)
	var tuning: Dictionary = Tuning.load_from_file()
	dm_low.recompute({}, tuning)
	dm_high.recompute({}, tuning)
	assert_fn.call(dm_low.raw_r > dm_high.raw_r, "Higher tax rate lowers residential demand")
