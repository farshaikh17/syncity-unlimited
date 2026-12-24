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
		# Grid of roads with residential, commercial and industrial zones beside them.
		for y: int in [40, 49, 58]:
			world.command_bus.place_road(Vector2i(30, y), Vector2i(80, y), "street")
		for x: int in [30, 55, 80]:
			world.command_bus.place_road(Vector2i(x, 40), Vector2i(x, 67), "street")
		world.command_bus.zone_area(Rect2i(31, 41, 49, 8), Zones.Type.RESIDENTIAL_LOW)
		world.command_bus.zone_area(Rect2i(31, 50, 49, 8), Zones.Type.COMMERCIAL_LOW)
		world.command_bus.zone_area(Rect2i(31, 59, 49, 8), Zones.Type.INDUSTRIAL_LOW)
		# Power and water so buildings can grow.
		world.command_bus.place_service(Vector2i(26, 66), "coal_plant")
		world.command_bus.place_service(Vector2i(28, 41), "water_tower")
		world.command_bus.place_service(Vector2i(52, 41), "water_tower")
		for m: int in range(24):
			world.tick(30)
		assert_fn.call(world.buildings.size() > 0, "City styles: buildings grow in %s style (%d)" % [theme, world.buildings.size()])
		assert_fn.call(world.demand_model.pop_total > 0, "City styles: people live in %s style (%d)" % [theme, world.demand_model.pop_total])
