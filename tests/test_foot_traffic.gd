class_name TestFootTraffic
extends RefCounted
## Walkers follow the way from homes to shops and stops.


static func run(assert_fn: Callable) -> void:
	print("--- TestFootTraffic ---")
	var world: SimWorld = SimWorld.new(7, 64, 64)
	world.terrain.heights.fill(3.0)
	world.funds = 10000000
	world.milestones.enforce_unlocks = false
	world.command_bus.place_road(Vector2i(8, 20), Vector2i(40, 20), "road")
	world.command_bus.place_road(Vector2i(20, 20), Vector2i(20, 40), "road")
	assert_fn.call(FootTraffic.compute(world).is_empty(), "Nobody walks in an empty city")
	var flow: Dictionary = {}
	var goals: Array[Vector2i] = [Vector2i(30, 20)]
	FootTraffic._walk(world, {Vector2i(10, 20): 100}, goals, 0.5, flow)
	assert_fn.call(is_equal_approx(float(flow.get(Vector2i(20, 20), 0.0)), 50.0) and is_equal_approx(float(flow.get(Vector2i(30, 20), 0.0)), 50.0), "Walkers pass every tile on the way")
	assert_fn.call(not flow.has(Vector2i(20, 30)) and not flow.has(Vector2i(36, 20)), "And no tile off the way")
	assert_fn.call(InfoViewOverlay.color_for_mode(InfoViewOverlay.ViewMode.FOOT, world, 10, 20).a > 0.0, "The map view paints streets")
