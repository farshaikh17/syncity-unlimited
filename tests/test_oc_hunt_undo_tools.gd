class_name TestOcHuntUndoTools
extends RefCounted
## Fault hunt: undo of every tool.
## Undoing a road placement and a zone placement must remove what was placed
## and leave the simulation consistent.

static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(14, 64, 64)
	world.terrain.heights.fill(2.0)
	world.funds = 100000
	world.milestones.unlock_all()

	var mid: int = 32
	world.command_bus.place_road(Vector2i(mid - 10, mid), Vector2i(mid + 10, mid), "road")
	assert_fn.call(world.undo_history.can_undo(), "HuntUndoTools: can undo after placing road")
	var road_before: int = world.road_graph.road_tiles.size() > 0 and 1 or 0
	assert_fn.call(road_before == 1, "HuntUndoTools: road is present before undo")
	world.undo_history.undo()
	assert_fn.call(not world.undo_history.can_undo(), "HuntUndoTools: nothing left to undo after one undo")
	assert_fn.call(world.road_graph.road_tiles.size() == 0, "HuntUndoTools: undo takes the whole road back")

	world.command_bus.zone_area(Rect2i(mid - 8, mid + 1, 16, 3), Zones.Type.RESIDENTIAL_LOW)
	assert_fn.call(world.undo_history.can_undo(), "HuntUndoTools: can undo after zoning")
	world.undo_history.undo()
	assert_fn.call(not world.undo_history.can_undo(), "HuntUndoTools: nothing left to undo after zoning undo")

	assert_fn.call(world.state_hash() != "", "HuntUndoTools: state hash computable after undos")
