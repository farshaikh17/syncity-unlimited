class_name TestOcHuntPublicTransport
extends RefCounted
## Fault hunt: public transport lines.
## A transit line can be built between two stops and is registered in the
## transit system.

static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(8, 96, 96)
	world.terrain.heights.fill(2.0)
	world.funds = 200000
	world.milestones.unlock_all()

	world.command_bus.place_road(Vector2i(10, 30), Vector2i(50, 30), "road")

	assert_fn.call(world.command_bus.build_transit_line("bus", [Vector2i(10, 30), Vector2i(50, 30)], 2, "Line 1"), "HuntPublicTransport: bus line built between two stops")
	assert_fn.call(world.transit.lines.size() > 0, "HuntPublicTransport: transit line registered in the system")

	var line_id: int = -1
	for id_v: Variant in world.transit.lines.keys():
		line_id = int(id_v)
		break
	assert_fn.call(line_id >= 0, "HuntPublicTransport: a line id exists")
	var line: Dictionary = world.transit.lines[line_id] as Dictionary
	assert_fn.call(line.has("stops"), "HuntPublicTransport: line has stops")
	assert_fn.call(line.has("mode"), "HuntPublicTransport: line has mode")
