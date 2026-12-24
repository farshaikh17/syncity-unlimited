class_name TestGooseSideWalks
extends RefCounted

## Tests for sim/side_walks.gd: plan, apply, sides_of, decor_of.

static func run(assert_fn: Callable) -> void:
	var w: SimWorld = SimWorld.new(42, 48, 48)
	w.terrain.heights.fill(2.0)
	w.funds = 1000000
	w.milestones.enforce_unlocks = false

	# A horizontal boulevard: east-west stretch.
	w.command_bus.place_road(Vector2i(2, 10), Vector2i(20, 10), "boulevard")
	# A vertical boulevard: north-south stretch.
	w.command_bus.place_road(Vector2i(30, 2), Vector2i(30, 20), "boulevard")

	var rg: RoadGraph = w.road_graph

	# decor_of: plain paving is the first decor.
	assert_fn.call(SideWalks.decor_of(0) == "plain", "Side walks: decor_of(0) is plain")
	# decor_of: trees is the second decor.
	assert_fn.call(SideWalks.decor_of(1 << SideWalks.DECOR_SHIFT) == "trees", "Side walks: decor_of(trees bit) is trees")

	# sides_of: east-west road has north and south sides [0, 2].
	assert_fn.call(rg.has_road(Vector2i(10, 10)), "Side walks: road tile exists at (10,10)")
	assert_fn.call(SideWalks.sides_of(rg, Vector2i(10, 10)) == [0, 2], "Side walks: east-west road sides are north and south")
	# sides_of: north-south road has east and west sides [1, 3].
	assert_fn.call(SideWalks.sides_of(rg, Vector2i(30, 10)) == [1, 3], "Side walks: north-south road sides are east and west")
	# sides_of: a tile with no road returns empty.
	assert_fn.call(SideWalks.sides_of(rg, Vector2i(50, 50)) == [], "Side walks: tile without road has no sides")

	# plan: widen the north side of the boulevard costs 60 per tile and has no problem.
	var plain: Dictionary = SideWalks.plan(rg, Vector2i(10, 10), [0], "plain")
	assert_fn.call(str(plain["problem"]).is_empty(), "Side walks: plan plain on a boulevard has no problem")
	assert_fn.call(int(plain["cost"]) > 0, "Side walks: plan plain on a boulevard costs widening")

	# plan: a narrow street is too narrow to give up a lane.
	w.command_bus.place_road(Vector2i(2, 30), Vector2i(8, 30), "street")
	var narrow: Dictionary = SideWalks.plan(rg, Vector2i(5, 30), [0], "plain")
	assert_fn.call(not str(narrow["problem"]).is_empty(), "Side walks: plan plain on a street reports a problem")

	# apply: widening the north side succeeds and sets the side bit.
	assert_fn.call(SideWalks.apply(w, {"from": Vector2i(10, 10), "dirs": [0], "use": "plain"}), "Side walks: apply plain on a boulevard side succeeds")
	assert_fn.call(int(rg.extras.side.get(Vector2i(10, 10), 0)) & 1 == 1, "Side walks: north side bit is set after apply")
	# apply: remove gives the lane back (bit cleared).
	assert_fn.call(SideWalks.apply(w, {"from": Vector2i(10, 10), "dirs": [0], "use": "remove"}), "Side walks: apply remove succeeds")
	assert_fn.call(int(rg.extras.side.get(Vector2i(10, 10), 0)) & 1 == 0, "Side walks: remove clears the north side bit")
	# apply: unknown use is refused.
	assert_fn.call(not SideWalks.apply(w, {"from": Vector2i(10, 10), "dirs": [0], "use": "bogus"}), "Side walks: apply unknown use is refused")

