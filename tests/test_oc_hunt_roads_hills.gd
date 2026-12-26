class_name TestOcHuntRoadsHills
extends RefCounted
## Hunting faults a new player would hit: placing and removing roads near
## water and hills.
##
## Fault: bulldozing a road does not restore the terrain that was shaped
## when the road was built. Road building runs Earthworks cut-and-fill
## (digging humps, banking hollows) and charges the player for it; undo
## restores the land via `last_land_change`, but `_handle_bulldoze` never
## restores the shaped land. A player who builds a road over a hill and
## then bulldozes it finds the hill permanently cut away or banked up.


static func run(assert_fn: Callable) -> void:
	_test_bulldoze_does_not_restore_shaped_land(assert_fn)


## A road built across height-differing land triggers earthworks, which
## reshape the corners. After bulldozing, the corners should be back to
## their pre-road heights. On the current code they are not.
static func _test_bulldoze_does_not_restore_shaped_land(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(1, 64, 64)
	world.terrain.heights.fill(2.0)  # flat land at height 2
	world.milestones.unlock_all()
	world.funds = 1_000_000

	# Set corner heights so adjacent road tiles differ by more than
	# ROUGH_M (2.5 m) while each tile's corner rise stays at exactly
	# MAX_ROAD_SLOPE (4.0 m), so the road is buildable but needs
	# earthworks. Road runs east-west from (8,10) to (12,10).
	world.terrain.set_corner_height(8, 10, 1.0)
	world.terrain.set_corner_height(9, 10, 5.0)
	world.terrain.set_corner_height(10, 10, 9.0)
	world.terrain.set_corner_height(11, 10, 5.0)
	world.terrain.set_corner_height(12, 10, 1.0)
	world.terrain.set_corner_height(8, 11, 1.0)
	world.terrain.set_corner_height(9, 11, 5.0)
	world.terrain.set_corner_height(10, 11, 9.0)
	world.terrain.set_corner_height(11, 11, 5.0)
	world.terrain.set_corner_height(12, 11, 1.0)

	# Corner (10,10) starts at 9.0, part of hill tiles (9,10) and (10,10).
	var before: float = world.terrain.get_corner_height(10, 10)
	assert_fn.call(is_equal_approx(before, 9.0), "Corner (10,10) starts at 9.0 (got %.2f)" % [before])

	# Place the road: earthworks should reshape the land.
	var ok: bool = world.command_bus.place_road(Vector2i(8, 10), Vector2i(12, 10), "street")
	assert_fn.call(ok, "Road can be built across height-differing land with earthworks")

	# Confirm the land was actually shaped (corner height changed).
	var after_road: float = world.terrain.get_corner_height(10, 10)
	assert_fn.call(not is_equal_approx(after_road, before), "Land is shaped when road is built (corner was %.2f, now %.2f)" % [before, after_road])

	# Bulldoze the road.
	var bulldozed: bool = world.command_bus.bulldoze(Rect2i(8, 10, 5, 1))
	assert_fn.call(bulldozed, "Road can be bulldozed")

	# After bulldozing, the land should be restored to its pre-road height.
	var after_bulldoze: float = world.terrain.get_corner_height(10, 10)
	assert_fn.call(is_equal_approx(after_bulldoze, before), "Bulldozing restores the land to its pre-road height (was %.2f, now %.2f)" % [before, after_bulldoze])
