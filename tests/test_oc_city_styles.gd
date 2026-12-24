class_name TestOCCityStyles
extends RefCounted
## V3-831 every city style grows buildings: every look in CityThemes.ORDER is a real theme with a
## name, and a city in each style actually grows buildings.

static func run(assert_fn: Callable) -> void:
	assert_fn.call(CityThemes.ORDER.size() > 0, "City styles: there are styles to check")
	for theme: String in CityThemes.ORDER:
		assert_fn.call(CityThemes.is_theme(theme), "City styles: %s is a real theme" % theme)
		assert_fn.call(not str(CityThemes.theme_name(theme)).is_empty(), "City styles: %s has a name" % theme)

		# Grow a city in this style and check buildings actually appear.
		var world: SimWorld = SimWorld.new(1, 96, 96)
		world.terrain.heights.fill(2.0)
		world.funds = 1_000_000
		world.milestones.unlock_all()
		world.wide.set_city_theme(world, theme)
		# A road beside the zone so lots are created and buildings can grow.
		world.command_bus.place_road(Vector2i(10, 40), Vector2i(40, 40), "street")
		world.command_bus.zone_area(Rect2i(11, 41, 38, 8), Zones.Type.RESIDENTIAL_LOW)
		# Power and water beside the road (1x1 buildings, no overlap with the road).
		world.command_bus.place_service(Vector2i(26, 39), "wind_turbine")
		world.command_bus.place_service(Vector2i(34, 39), "water_tower")
		for m: int in range(24):
			world.tick(30)
		assert_fn.call(world.buildings.size() > 0, "City styles: buildings grow in %s style (%d)" % [theme, world.buildings.size()])
		assert_fn.call(world.demand_model.pop_total > 0, "City styles: people live in %s style (%d)" % [theme, world.demand_model.pop_total])
