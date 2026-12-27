class_name TestGooseRoadExtras
extends RefCounted
## Tests for sim/road_extras.gd: is_empty, erase_tile, tile_state, set_tile_state, copy, inside_roundabout, add_changes.

static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 32, 32)
	var rg: RoadGraph = world.road_graph
	var ex: RoadExtras = rg.extras

	# A fresh RoadExtras is empty.
	assert_fn.call(ex.is_empty(), "Road extras: fresh extras is empty")

	# Place a road tile.
	assert_fn.call(world.command_bus.place_road(Vector2i(10, 10), Vector2i(20, 10), "road"), "Road extras: road placed")

	# tile_state returns an array of 14 values for a tile with no extras.
	var state: Array = ex.tile_state(Vector2i(10, 10))
	assert_fn.call(state.size() == 14, "Road extras: tile_state returns 14 values")
	assert_fn.call(state[0] == null, "Road extras: one_way is null on a plain tile")

	# Set one_way on a tile and verify it shows in tile_state.
	ex.one_way[Vector2i(10, 10)] = 1
	state = ex.tile_state(Vector2i(10, 10))
	assert_fn.call(state[0] == 1, "Road extras: tile_state shows one_way direction")

	# set_tile_state can change the one_way value.
	ex.set_tile_state(Vector2i(10, 10), [2, null, null, null, null, null, null, null, null, null, null, null, null, null])
	state = ex.tile_state(Vector2i(10, 10))
	assert_fn.call(state[0] == 2, "Road extras: set_tile_state changes one_way direction")

	# erase_tile removes the one_way.
	ex.erase_tile(Vector2i(10, 10))
	state = ex.tile_state(Vector2i(10, 10))
	assert_fn.call(state[0] == null, "Road extras: erase_tile removes one_way")

	# After erase, extras is empty again.
	assert_fn.call(ex.is_empty(), "Road extras: is_empty after erase_tile")

	# copy() returns a copy that is also empty.
	var copy: RoadExtras = ex.copy()
	assert_fn.call(copy.is_empty(), "Road extras: copy of empty is empty")
	assert_fn.call(copy is RoadExtras, "Road extras: copy returns a RoadExtras")

	# inside_roundabout returns false when there are no roundabouts.
	assert_fn.call(not ex.inside_roundabout(Vector2i(10, 10)), "Road extras: inside_roundabout is false with no roundabouts")

	# add_changes with an identical copy produces no changes.
	var copy2: RoadExtras = ex.copy()
	var changes: Dictionary = {}
	ex.add_changes(copy2, changes)
	assert_fn.call(changes.is_empty(), "Road extras: add_changes with identical copy reports no changes")
