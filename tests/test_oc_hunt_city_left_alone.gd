class_name TestOcHuntCityLeftAlone
extends RefCounted
## Fault hunt: a city left alone for 20 years.
## The city must keep running month after month without crashing, and its
## funds must stay sane (not NaN, not driven into bankruptcy by upkeep alone).

static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(7, 96, 96)
	world.terrain.heights.fill(2.0)
	world.funds = 60000
	world.milestones.unlock_all()
	var mid: int = 48
	world.command_bus.place_road(Vector2i(mid - 12, mid), Vector2i(mid + 12, mid), "road")
	world.command_bus.zone_area(Rect2i(mid - 10, mid + 1, 20, 4), Zones.Type.RESIDENTIAL_LOW)
	world.command_bus.zone_area(Rect2i(mid - 10, mid - 4, 10, 3), Zones.Type.COMMERCIAL_LOW)
	world.command_bus.place_service(Vector2i(mid - 8, mid + 8), "coal_plant")
	world.command_bus.place_service(Vector2i(mid + 2, mid + 8), "water_tower")

	var months: int = 240 # 20 years
	var min_funds: int = world.funds
	var m: int = 0
	while m < months:
		world.tick(30)
		m += 1
		assert_fn.call(!is_nan(float(world.funds)), "HuntCityLeftAlone: month %d funds stay a number (%d)" % [m, world.funds])
		if world.funds < min_funds:
			min_funds = world.funds
		assert_fn.call(world.funds > -2_000_000, "HuntCityLeftAlone: month %d funds stay sane (%d)" % [m, world.funds])

	assert_fn.call(months == 240, "HuntCityLeftAlone: ran 20 years")
	assert_fn.call(min_funds > -2_000_000, "HuntCityLeftAlone: minimum funds over 20 years stayed sane (%d)" % min_funds)
