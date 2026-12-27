class_name TestStopReport
extends RefCounted
## Pointing at a stop says who uses it, who lives within walking distance and how many it carries.


static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(5, 64, 64)
	world.milestones.unlock_all()
	world.terrain.heights.fill(2.0)
	world.funds = 5000000
	var t: TransitSystem = world.transit
	assert_fn.call(t.stop_report(world, Vector2i(10, 10)).is_empty(), "Nothing to report where no stop stands")
	world.command_bus.place_road(Vector2i(8, 10), Vector2i(40, 10), "road")
	var ok: bool = world.command_bus.build_transit_line("bus", [Vector2i(10, 10), Vector2i(30, 10)])
	assert_fn.call(ok, "A bus line can be built: %s" % world.last_action_error)
	var r: Dictionary = t.stop_report(world, Vector2i(10, 10))
	assert_fn.call(not r.is_empty() and int(r["capacity"]) > 0, "A stop reports its capacity: %s" % str(r))
	assert_fn.call(r.has("users") and r.has("walkers"), "and how many use it and walk to it")
