extends RefCounted
## V3-881 T06: exercise density changes through ordinary growth over 120 game months.


static func run(check: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 48, 48)
	world.terrain.heights.fill(12.0)
	world.funds = 500000
	world.milestones.enforce_unlocks = false
	# Keep the fixture independent of city-wide demand and power supply. Water remains a separate test input.
	world.cheats.set_flag(world, "unlimited_money", true)
	world.cheats.set_flag(world, "unlimited_power", true)
	world.cheats.set_flag(world, "high_demand", true)
	var bus: CommandBus = world.command_bus
	var west: Rect2i = Rect2i(8, 13, 9, 3)
	var east: Rect2i = Rect2i(24, 13, 9, 3)
	var disconnected: Rect2i = Rect2i(24, 28, 9, 3)
	check.call(bus.place_road(Vector2i(4, 12), Vector2i(38, 12), "road"), "T06: a road joins the two residential blocks")
	check.call(bus.zone_area(west, Zones.Type.RESIDENTIAL_LOW) and bus.zone_area(east, Zones.Type.RESIDENTIAL_LOW)
		and bus.zone_area(disconnected, Zones.Type.RESIDENTIAL_HIGH), "T06: two low-density blocks and an isolated high-density block can be marked")
	bus.zone_area(Rect2i(7, 10, 12, 2), Zones.Type.COMMERCIAL_LOW)
	# Keep industrial pollution away from the blocks whose density we compare.
	bus.place_road(Vector2i(4, 3), Vector2i(4, 12), "road")
	bus.place_road(Vector2i(4, 3), Vector2i(21, 3), "road")
	bus.zone_area(Rect2i(9, 4, 10, 3), Zones.Type.INDUSTRIAL_LOW)
	bus.place_service(Vector2i(21, 13), "park")
	bus.place_service(Vector2i(33, 13), "park")
	bus.place_service(Vector2i(20, 10), "health_clinic")
	bus.place_service(Vector2i(24, 10), "police_station")
	bus.place_service(Vector2i(28, 10), "fire_station")
	bus.place_service(Vector2i(34, 9), "elementary_school")

	var year: int = world.ticks_per_month * 12
	world.tick(year * 2)
	check.call(_density(world, west) == 1 and _density(world, east) == 1, "T06 year 2: both connected low-density blocks have homes")
	check.call(_density(world, disconnected) == 0, "T06 year 2: high-density zoning alone cannot create frontage")
	check.call(bus.zone_area(east, Zones.Type.RESIDENTIAL_MEDIUM), "T06 year 2: the east block is upzoned")
	world.tick(year)
	check.call(_density(world, east) == 1, "T06 year 3: the upzoned block keeps its houses without water")

	world.cheats.set_flag(world, "unlimited_water", true)
	world.tick(year * 5)
	var east_density: int = _density(world, east)
	check.call(east_density == 2, "T06 year 8: the watered block redevelops to medium density (observed %d)" % east_density)
	check.call(_density(world, west) == 1, "T06 year 8: the control block remains low density with the same utilities")
	check.call(bus.zone_area(east, Zones.Type.RESIDENTIAL_LOW), "T06 year 8: the east block is downzoned")
	world.tick(year * 2)
	check.call(world.month_count == 120, "T06: the city reaches exactly 120 game months")
	check.call(_density(world, west) == 1 and _density(world, east) == 2, "T06 year 10: downzoning retains existing denser homes while the control stays low")
	check.call(_density(world, disconnected) == 0, "T06 year 10: the roadless high-density block is still empty")


static func _density(world: SimWorld, area: Rect2i) -> int:
	var highest: int = 0
	for building: Dictionary in world.buildings.values():
		if area.has_point(building["origin"]) and int(building["zone_cat"]) == Zones.Category.RESIDENTIAL:
			highest = maxi(highest, int(building["density"]))
	return highest
