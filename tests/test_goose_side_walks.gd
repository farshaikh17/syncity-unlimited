class_name TestGooseSideWalks
extends RefCounted
## Tests for sim/side_walks.gd: plan, apply, sides_of, decor_of.

static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 32, 32)
	world.terrain.heights.fill(2.0)
	var rg: RoadGraph = world.road_graph

	# Place a north-south boulevard and an east-west boulevard.
	world.command_bus.place_road(Vector2i(10, 2), Vector2i(10, 20), "boulevard")
	world.command_bus.place_road(Vector2i(2, 10), Vector2i(20, 10), "boulevard")

	# sides_of on a north-south road tile gives east and west sides [1, 3].
	var ns_sides: Array[int] = SideWalks.sides_of(rg, Vector2i(10, 5))
	assert_fn.call(ns_sides == [1, 3], "Side walks: sides_of north-south road is [1, 3]")

	# sides_of on an east-west road tile gives north and south sides [0, 2].
	var ew_sides: Array[int] = SideWalks.sides_of(rg, Vector2i(5, 10))
	assert_fn.call(ew_sides == [0, 2], "Side walks: sides_of east-west road is [0, 2]")

	# sides_of on a tile with no road returns empty.
	var no_road_sides: Array[int] = SideWalks.sides_of(rg, Vector2i(30, 30))
	assert_fn.call(no_road_sides.is_empty(), "Side walks: sides_of no road is empty")

	# decor_of(0) returns "plain" (the first decor).
	assert_fn.call(SideWalks.decor_of(0) == "plain", "Side walks: decor_of(0) is plain")

	# plan() on a tile with no road reports nothing to change.
	var no_change: Dictionary = SideWalks.plan(rg, Vector2i(30, 30), [], "plain")
	assert_fn.call(not str(no_change["problem"]).is_empty(), "Side walks: plan() on no road reports nothing to change")

	# plan() on a boulevard with plain sides returns values and no problem.
	var sidewalk_plan: Dictionary = SideWalks.plan(rg, Vector2i(10, 5), [1], "plain")
	assert_fn.call(str(sidewalk_plan["problem"]).is_empty(), "Side walks: plan() plain on boulevard has no problem")
	assert_fn.call(not sidewalk_plan["values"].is_empty(), "Side walks: plan() returns values to change")

	# apply() on a valid boulevard stretch returns true (sufficient funds).
	world.funds = 10000
	var result: bool = SideWalks.apply(world, {"from": Vector2i(10, 5), "dirs": [1], "use": "plain"})
	assert_fn.call(result, "Side walks: apply() returns true on valid boulevard")
