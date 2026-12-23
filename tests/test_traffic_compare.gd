class_name TestTrafficCompare
extends RefCounted
## Before and after for a change to roads or lines.


static func run(assert_fn: Callable) -> void:
	print("--- TestTrafficCompare ---")
	var world: SimWorld = SimWorld.new(7, 64, 64)
	world.terrain.heights.fill(3.0)
	world.funds = 10000000
	world.milestones.enforce_unlocks = false
	var bus: CommandBus = world.command_bus
	var compare: TrafficCompare = TrafficCompare.new(world)
	bus.place_road(Vector2i(8, 20), Vector2i(40, 20), "road")
	assert_fn.call(compare.before.is_empty(), "Nothing to compare before anyone travels")
	world.traffic.total_workers = 100
	world.traffic.unemployed_workers = 20
	bus.place_road(Vector2i(8, 22), Vector2i(40, 22), "road")
	assert_fn.call(not compare.before.is_empty() and roundi(compare.before["jobs"]) == 80, "A new road notes the city as it was")
	assert_fn.call(not compare.ready(), "No result until traffic is counted again")
	var upkeep: int = int(compare.before["upkeep"])
	bus.place_road(Vector2i(8, 24), Vector2i(40, 24), "road")
	assert_fn.call(int(compare.before["upkeep"]) == upkeep, "A second change before the count keeps the first 'before'")
	world.traffic.counted += 1
	assert_fn.call(compare.ready(), "A count gives the result")
	assert_fn.call(TrafficPanel.since_text(compare).contains("before → now"), "The window words it")
	bus.place_road(Vector2i(8, 26), Vector2i(40, 26), "road")
	assert_fn.call(int(compare.before["upkeep"]) > upkeep and not compare.ready(), "The next change starts a new comparison")
