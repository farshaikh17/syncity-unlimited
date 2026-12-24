class_name TestOCTownLives
extends RefCounted
## V3-820 town_lives: a new city with roads, the three zones, power and water, run for 24 months.
## People arrive, and the population at the end is above zero and not far below its peak.

static func _city() -> SimWorld:
	var world: SimWorld = SimWorld.new(7, 128, 128)
	world.terrain.heights.fill(2.0)
	world.funds = 1_000_000
	world.milestones.unlock_all()
	for y: int in [40, 49, 58, 67]:
		world.command_bus.place_road(Vector2i(30, y), Vector2i(80, y), "street")
	for x: int in [30, 55, 80]:
		world.command_bus.place_road(Vector2i(x, 40), Vector2i(x, 67), "street")
	world.command_bus.zone_area(Rect2i(31, 41, 49, 8), Zones.Type.RESIDENTIAL_LOW)
	world.command_bus.zone_area(Rect2i(31, 50, 49, 8), Zones.Type.COMMERCIAL_LOW)
	world.command_bus.zone_area(Rect2i(31, 59, 49, 8), Zones.Type.INDUSTRIAL_LOW)
	world.command_bus.place_service(Vector2i(26, 66), "coal_plant")
	world.command_bus.place_service(Vector2i(28, 41), "water_tower")
	world.command_bus.place_service(Vector2i(28, 44), "water_tower")
	return world


static func run(assert_fn: Callable) -> void:
	var world: SimWorld = _city()
	assert_fn.call(world.demand_model.pop_total == 0, "Town lives: a brand new city has no people yet")

	var peak: int = 0
	var end: int = 0
	for m: int in range(1, 25):
		world.tick(30)
		var pop: int = world.demand_model.pop_total
		peak = maxi(peak, pop)
		end = pop
	assert_fn.call(end > 0, "Town lives: people arrive and the city still has people after 24 months (%d)" % end)
	assert_fn.call(float(end) >= float(peak) * 0.6, "Town lives: the end is not far below the peak (%d of %d)" % [end, peak])
	assert_fn.call(world.lot_has_power(Vector2i(35, 45)) or world.lot_has_power(Vector2i(65, 45)), "Town lives: power reaches zoned land beside the road")
	assert_fn.call(world.lot_has_water(Vector2i(35, 45)) or world.lot_has_water(Vector2i(65, 45)), "Town lives: water reaches zoned land beside the road")
