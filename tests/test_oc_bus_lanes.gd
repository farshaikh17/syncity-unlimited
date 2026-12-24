class_name TestOCBusLanes
extends RefCounted
## Tests for sim/bus_lanes.gd: stretches, plan and apply, following the form of tests/test_goose_policies.gd.
## Every check shows something change: empty land gains no stretch, a road gains a stretch, plan flips from add to remove,
## apply puts a lane on and cars lose room, a second apply takes it off and cars get their room back.

static func _town() -> SimWorld:
	var world: SimWorld = SimWorld.new(7, 48, 48)
	world.terrain.heights.fill(2.0)
	world.funds = 1000000
	world.milestones.enforce_unlocks = false
	world.command_bus.place_road(Vector2i(6, 20), Vector2i(36, 20), "avenue")
	return world


static func run(assert_fn: Callable) -> void:
	var world: SimWorld = _town()
	var rg: RoadGraph = world.road_graph
	var eid: int = rg.get_edge_for_tile(Vector2i(20, 20))
	var before_cap: float = float(rg.edges[eid]["capacity"])

	# No road: no stretch at all.
	assert_fn.call(BusLanes.stretches(rg, Vector2i(2, 2), Vector2i(2, 2)).is_empty(), "Bus lanes: empty land has no stretch")

	# One tile on the avenue: its stretch is the avenue edge.
	var one: Array[int] = BusLanes.stretches(rg, Vector2i(20, 20), Vector2i(20, 20))
	assert_fn.call(one.size() == 1 and one[0] == eid, "Bus lanes: one tile's stretch is its edge")

	# No lane yet: plan names the edge and says add.
	var plan: Dictionary = BusLanes.plan(rg, Vector2i(20, 20), Vector2i(20, 20))
	assert_fn.call(plan["problem"].is_empty() and plan["edges"].has(eid) and bool(plan["add"]), "Bus lanes: plan adds a lane to an empty avenue")

	# Apply puts the lane on: cars lose room.
	assert_fn.call(BusLanes.apply(world, {"from": Vector2i(20, 20), "to": Vector2i(20, 20)}), "Bus lanes: apply puts a lane on the avenue")
	assert_fn.call(rg.has_bus_lane(Vector2i(15, 20)), "Bus lanes: the lane is on the road after apply")
	assert_fn.call(float(rg.edges[eid]["capacity"]) < before_cap, "Bus lanes: cars lose room (capacity %.1f was %.1f)" % [float(rg.edges[eid]["capacity"]), before_cap])

	# With the lane on, plan now says take it away.
	plan = BusLanes.plan(rg, Vector2i(20, 20), Vector2i(20, 20))
	assert_fn.call(plan["problem"].is_empty() and not bool(plan["add"]), "Bus lanes: plan takes the lane away once it is there")

	# Apply again: the lane comes off and cars get their room back.
	assert_fn.call(BusLanes.apply(world, {"from": Vector2i(20, 20), "to": Vector2i(20, 20)}), "Bus lanes: apply takes the lane away again")
	assert_fn.call(not rg.has_bus_lane(Vector2i(15, 20)), "Bus lanes: the lane is gone after a second apply")
	assert_fn.call(is_equal_approx(float(rg.edges[eid]["capacity"]), before_cap), "Bus lanes: car room is back after removing the lane")
