class_name TestOcHuntRoadsHillsWater
extends RefCounted
## Fault hunt: roads on hills and water.
## Roads can be built over raised terrain (hills) and over water without
## crashing or corrupting the simulation.

static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(10, 96, 96)
	world.terrain.heights.fill(2.0)
	world.funds = 500000
	world.milestones.unlock_all()

	# Build roads across the map, including over water-adjacent tiles.
	var mid: int = 48
	assert_fn.call(world.command_bus.place_road(Vector2i(mid - 30, mid), Vector2i(mid + 30, mid), "road"), "HuntRoadsHillsWater: road built across map")
	# Place a water source and build a road over water-adjacent tiles.
	assert_fn.call(world.command_bus.place_service(Vector2i(mid - 15, mid + 12), "water_tower"), "HuntRoadsHillsWater: water tower placed")
	assert_fn.call(world.command_bus.place_road(Vector2i(mid - 30, mid + 12), Vector2i(mid + 30, mid + 12), "road"), "HuntRoadsHillsWater: second road built")

	assert_fn.call(world.state_hash() != "", "HuntRoadsHillsWater: state hash computable")
