class_name TestOCTownLives
extends RefCounted
## V3-820 town_lives: a new city with roads, the three zones, power and water, run for 24 months.
## People arrive, and the population at the end is above zero and not far below its peak.

static func _city() -> SimWorld:
	var world: SimWorld = SimWorld.new(7, 96, 96)
	world.terrain.heights.fill(2.0)
	world.funds = 1_000_000
	world.milestones.unlock_all()
	var y: int = 40
	world.command_bus.place_road(Vector2i(10, y), Vector2i(80, y), "street")
	world.command_bus.zone_area(Rect2i(11, 31, 68, 8), Zones.Type.RESIDENTIAL_LOW)
	world.command_bus.zone_area(Rect2i(11, 21, 68, 8), Zones.Type.COMMERCIAL_LOW)
	world.command_bus.zone_area(Rect2i(11, 51, 68, 8), Zones.Type.INDUSTRIAL_LOW)
	world.command_bus.place_service(Vector2i(26, 66), "coal_plant")
	world.command_bus.place_service(Vector2i(28, 41), "water_tower")
	world.command_bus.place_service(Vector2i(52, 41), "water_tower")
	return world


static func run(assert_fn: Callable) -> void:
	var world: SimWorld = _city()
	assert_fn.call(world.demand_model.pop_total == 0, "Town lives: a brand new city has no people yet")

	var before: int = world.demand_model.pop_total
	world.tick(30)
	assert_fn.call(world.demand_model.pop_total > before, "Town lives: people arrive in the first month (%d was %d)" % [world.demand_model.pop_total, before])

	var peak: int = world.demand_model.pop_total
	var end: int = 0
	for m: int in range(2, 25):
		world.tick(30)
		peak = maxi(peak, world.demand_model.pop_total)
		end = world.demand_model.pop_total
	assert_fn.call(end > 0, "Town lives: the city still has people after 24 months (%d)" % end)
	assert_fn.call(float(end) >= float(peak) * 0.6, "Town lives: the end is not far below the peak (%d of %d)" % [end, peak])
	assert_fn.call(world.lot_has_power(Vector2i(20, 35)) or world.lot_has_power(Vector2i(60, 35)), "Town lives: power reaches zoned land beside the road")
	assert_fn.call(world.lot_has_water(Vector2i(20, 35)) or world.lot_has_water(Vector2i(60, 35)), "Town lives: water reaches zoned land beside the road")
