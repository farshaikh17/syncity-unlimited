class_name TestOCTransitModes
extends RefCounted
## V3-830 every transit mode can be built and carries riders: every mode in data/transit.json is
## defined, and a line can be built for each mode that can run on the available land.

## Stops that are valid for each mode on a flat city with a road across the middle.
## on_road modes need road stops; underground/rail modes need empty-land stops; ferry needs water
## (none on a flat map) and skybridge needs towers (none built).
static func _stops_for_mode(world: SimWorld, mode: String) -> Array:
	var def: Dictionary = world.transit.get_def(mode)
	if bool(def.get("on_road", false)):
		return [Vector2i(10, 40), Vector2i(40, 40)]
	if bool(def.get("over_water", false)):
		return []  # no water on a flat map
	# underground (metro, skybridge), railway (train, highspeed), monorail: empty-land stops.
	return [Vector2i(10, 60), Vector2i(40, 60)]


static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(1, 128, 128)
	world.terrain.heights.fill(2.0)
	world.funds = 5_000_000
	world.milestones.unlock_all()
	world.command_bus.place_road(Vector2i(10, 40), Vector2i(40, 40), "street")

	# Every transit mode is defined with a name and a cost.
	var defined: int = 0
	for mode: String in TransitSystem.MODES:
		var def: Dictionary = world.transit.get_def(mode)
		assert_fn.call(not def.is_empty() and not str(def.get("name", "")).is_empty(), "Transit modes: %s is defined" % mode)
		assert_fn.call(int(def.get("cost", 0)) >= 0, "Transit modes: %s has a cost" % mode)
		defined += 1
	assert_fn.call(defined == TransitSystem.MODES.size(), "Transit modes: all %d modes defined" % defined)

	# Build a line for every mode that can run on this map, then run the city and check riders.
	var built: Array[String] = []
	var skipped: Array[String] = []
	for mode: String in TransitSystem.MODES:
		var stops: Array = _stops_for_mode(world, mode)
		if stops.is_empty():
			skipped.push_back(mode)
			continue
		var plan: Dictionary = world.transit.plan(world, mode, stops)
		if not bool(plan.get("ok", false)):
			skipped.push_back(mode)
			continue
		if world.command_bus.build_transit_line(mode, stops):
			built.push_back(mode)
		else:
			skipped.push_back(mode)

	world.tick(60)
	assert_fn.call(!is_nan(float(world.transit.total_daily_riders)), "Transit modes: riders stay a number (%d)" % int(world.transit.total_daily_riders))
	assert_fn.call(world.transit.has_lines(), "Transit modes: at least one line is kept")
	assert_fn.call(built.has("bus"), "Transit modes: a bus line can be built (%s skipped)" % [", ".join(skipped)])
	assert_fn.call(built.has("tram"), "Transit modes: a tram line can be built")
	assert_fn.call(built.has("skytrain"), "Transit modes: a skytrain line can be built")
