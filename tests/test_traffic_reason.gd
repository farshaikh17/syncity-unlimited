class_name TestTrafficReason
extends RefCounted
## Why a resident drives or rides.


static func run(assert_fn: Callable) -> void:
	print("--- TestTrafficReason ---")
	var world: SimWorld = SimWorld.new(7, 64, 64)
	world.terrain.heights.fill(3.0)
	world.funds = 10000000
	world.milestones.enforce_unlocks = false
	world.command_bus.place_road(Vector2i(4, 20), Vector2i(60, 20), "road")
	var way: Array[Vector2i] = []
	for x: int in range(6, 57):
		way.append(Vector2i(x, 20))
	assert_fn.call(TrafficReason.car_minutes(world, way) > 0.0, "Driving the way takes some minutes")
	assert_fn.call(TrafficReason.explain(world, way, 1).contains("no transit lines"), "Without lines the reason says so")
	world.command_bus.build_transit_line("bus", [Vector2i(6, 20), Vector2i(20, 20)])
	assert_fn.call(TrafficReason.explain(world, way, 1).contains("close enough to work"), "A line that stops short of work is named as the reason")
	world.command_bus.build_transit_line("tram", [Vector2i(6, 20), Vector2i(56, 20)])
	var text: String = TrafficReason.explain(world, way, 99)
	assert_fn.call(text.contains("on this trip ride") and text.contains("Tram"), "With a line all the way it names the line and the share: " + text)
	assert_fn.call(TrafficReason.explain(world, way, 0).begins_with("Takes "), "Some of them ride")
