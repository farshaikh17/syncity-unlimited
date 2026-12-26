extends RefCounted
## V3-881 T07: run a growing town through ten years of changes to its main bus corridor.


static func run(check: Callable) -> void:
	var world: SimWorld = SimWorld.new(43, 64, 48)
	world.terrain.heights.fill(12.0)
	world.milestones.enforce_unlocks = false
	for flag: String in ["unlimited_money", "unlimited_power", "unlimited_water", "high_demand"]:
		world.cheats.set_flag(world, flag, true)
	var bus: CommandBus = world.command_bus
	var start: Vector2i = Vector2i(8, 20)
	var finish: Vector2i = Vector2i(54, 20)
	var cut: Vector2i = Vector2i(31, 20)
	check.call(bus.place_road(Vector2i(4, 20), Vector2i(58, 20), "road"), "T07: the main road connects homes to workplaces")
	check.call(bus.zone_area(Rect2i(5, 17, 14, 3), Zones.Type.RESIDENTIAL_LOW)
		and bus.zone_area(Rect2i(44, 17, 14, 3), Zones.Type.INDUSTRIAL_LOW), "T07: both ends of the route are zoned")
	check.call(bus.build_transit_line("bus", [start, finish], 8, "Cross-town"), "T07: the bus starts on the main road")
	var id: int = 1
	var year: int = world.ticks_per_month * 12
	world.tick(year * 3)
	var line: Dictionary = world.transit.lines.get(id, {})
	var direct: Array = (line.get("path", []) as Array).duplicate()
	check.call(direct.has(cut) and float(line.get("daily_riders", 0)) > 0.0,
		"T07 year 3: the direct road carries a working bus service")

	check.call(bus.bulldoze(Rect2i(cut, Vector2i.ONE)), "T07 year 3: the center of the direct road closes")
	world.tick(year)
	check.call(bool(line.get("broken", false)) and float(line.get("daily_riders", -1)) == 0.0,
		"T07 year 4: the isolated ends have lost bus service")
	check.call(bus.place_road(Vector2i(20, 20), Vector2i(20, 27), "road")
		and bus.place_road(Vector2i(20, 27), Vector2i(42, 27), "road")
		and bus.place_road(Vector2i(42, 27), Vector2i(42, 20), "road"), "T07 year 4: a separate detour connects both ends")
	world.tick(year * 2)
	var detour: Array = (line.get("path", []) as Array).duplicate()
	check.call(not bool(line.get("broken", true)) and detour.size() > direct.size()
		and detour.has(Vector2i(31, 27)) and not detour.has(cut) and float(line.get("daily_riders", 0)) > 0.0,
		"T07 year 6: the longer detour carries passengers while the original road stays closed")

	world = SaveLoad.load_from_dict(SaveLoad.save_to_dict(world))
	bus = world.command_bus
	line = world.transit.lines.get(id, {})
	check.call(line.get("name") == "Cross-town" and line.get("stops") == [start, finish] and line.get("path") == detour,
		"T07 year 6: reloading preserves the bus stops and the detour")
	world.tick(year * 2)
	check.call(bus.place_road(cut, cut, "road"), "T07 year 8: the original road is repaired")
	world.tick(year * 2)
	check.call(world.month_count == 120 and world.road_graph.get_road_type(cut) == "road", "T07: the repaired road is still present at the end of 120 months")
	check.call(line.get("path") == direct and not bool(line.get("broken", true))
		and float(line.get("daily_riders", 0)) > 0.0 and int(line.get("income", 0)) > 0,
		"T07 year 10: the bus uses the direct route again and earns fares")
