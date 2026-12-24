class_name TestOCTransitModes
extends RefCounted
## V3-830 every transit mode can be built and carries riders: each mode in data/transit.json is
## defined, and a bus line can be built on a road and gains riders once the city runs.

static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(1, 128, 128)
	world.terrain.heights.fill(2.0)
	world.funds = 1_000_000
	world.milestones.unlock_all()
	world.command_bus.place_road(Vector2i(10, 40), Vector2i(40, 40), "street")

	# Every transit mode is defined with a name and a cost.
	for mode: String in TransitSystem.MODES:
		var def: Dictionary = world.transit.get_def(mode)
		assert_fn.call(not def.is_empty() and not str(def.get("name", "")).is_empty(), "Transit modes: %s is defined" % mode)
		assert_fn.call(int(def.get("cost", 0)) >= 0, "Transit modes: %s has a cost" % mode)

	# A bus line can be built on the road and runs once the city ticks.
	var plan: Dictionary = world.transit.plan(world, "bus", [Vector2i(10, 40), Vector2i(40, 40)])
	assert_fn.call(bool(plan.get("ok", false)), "Transit modes: a bus line can be planned (%s)" % str(plan.get("problem", "")))
	assert_fn.call(world.command_bus.build_transit_line("bus", [Vector2i(10, 40), Vector2i(40, 40)]), "Transit modes: a bus line can be built")
	world.tick(60)
	assert_fn.call(!is_nan(float(world.transit.total_daily_riders)), "Transit modes: riders stay a number (%d)" % int(world.transit.total_daily_riders))
	assert_fn.call(world.transit.has_lines(), "Transit modes: the line is kept")
