class_name TestOcWaterfront
extends RefCounted
## V3-705 waterfront rules: waterfront is drawn only on the shore, carries a price and upkeep
## from data, works through the CommandBus with undo, a polluted beach closes with a plain
## warning, and the sea view raises land value.

static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(1, 16, 16)
	world.terrain.heights.fill(2.0)
	world.funds = 100000
	world.milestones.unlock_all()
	# Make column x = 2 water: corners cx 2 and 3 are below sea level for every row.
	for cy in range(17):
		world.terrain.heights[cy * 17 + 2] = -1.0
		world.terrain.heights[cy * 17 + 3] = -1.0
	# Tile x = 2 is water; tile x = 3 is shore land beside it; tile x = 6 is inland.
	var shore: Vector2i = Vector2i(3, 8)
	var water: Vector2i = Vector2i(2, 8)
	var inland: Vector2i = Vector2i(6, 8)

	assert_fn.call(world.terrain.is_water_tile(water.x, water.y), "Waterfront: column x=2 is water")
	assert_fn.call(not world.terrain.is_water_tile(shore.x, shore.y), "Waterfront: column x=3 is land")
	assert_fn.call(world.waterfront.problem(world, water, WaterfrontSystem.BEACH) != "", "Waterfront: nothing can be drawn in the water")
	assert_fn.call(world.waterfront.problem(world, inland, WaterfrontSystem.BEACH) != "", "Waterfront: nothing can be drawn away from water")
	assert_fn.call(world.waterfront.problem(world, shore, WaterfrontSystem.BEACH) == "", "Waterfront: a beach can be drawn on the shore")

	assert_fn.call(world.command_bus.place_waterfront(shore, WaterfrontSystem.BEACH), "Waterfront: beach placed on the shore")
	assert_fn.call(world.waterfront.is_waterfront(shore), "Waterfront: the shore tile is waterfront")
	assert_fn.call(world.funds == 100000 - 60, "Waterfront: the beach price was deducted (60)")
	assert_fn.call(world.waterfront.upkeep_per_month == 2, "Waterfront: the beach upkeep is 2 a month")

	# Running a month charges upkeep and draws visitors (January, no summer factor yet).
	world.tick(30)
	assert_fn.call(world.funds == 100000 - 60 - 2, "Waterfront: upkeep is charged each month (2)")
	assert_fn.call(world.waterfront.visitors == 6, "Waterfront: a beach draws 6 visitors a month")

	# Undo gives the price back and removes the waterfront.
	assert_fn.call(world.undo_history.can_undo(), "Waterfront: the placement can be undone")
	world.undo_history.undo()
	assert_fn.call(not world.waterfront.is_waterfront(shore), "Waterfront: undo removes the beach")
	assert_fn.call(world.funds == 100000 - 2, "Waterfront: undo refunds placement cost (upkeep of 2 already charged)")

	# A polluted beach closes with a plain warning that says what to do.
	world.command_bus.place_waterfront(shore, WaterfrontSystem.BEACH)
	world.waterfront.water_polluted = true
	world.tick(30)
	assert_fn.call(world.waterfront.closed_beaches == 1, "Waterfront: a polluted beach is closed")
	assert_fn.call(not world.waterfront.last_warning.is_empty(), "Waterfront: the closure warning says what to do")
	assert_fn.call(world.waterfront.last_warning.find("Clean the water") >= 0, "Waterfront: the warning names the fix")

	# Sea view raises land value beside drawn waterfront.
	world.waterfront.water_polluted = false
	LandValueSystem.step_month(world)
	var beside: float = world.land_value_layer.get_value(4, 8)
	var away: float = world.land_value_layer.get_value(6, 8)
	assert_fn.call(beside > away, "Waterfront: the sea view raises land value (%f vs %f)" % [beside, away])

	assert_fn.call(HousingSystem.council_near(world, shore) == false, "Waterfront: the council-homes check runs (none near yet)")

	# Each toolbar item's waterfront string maps to the right WaterfrontSystem enum.
	# (Bug: int("beach") returns 0 in GDScript, so every button used to set NONE.)
	var kinds: Dictionary = BottomToolbar.WATERFRONT_KINDS
	assert_fn.call(kinds.has("beach") and kinds["beach"] == WaterfrontSystem.BEACH, "Waterfront: toolbar beach maps to BEACH enum")
	assert_fn.call(kinds.has("promenade") and kinds["promenade"] == WaterfrontSystem.PROMENADE, "Waterfront: toolbar promenade maps to PROMENADE enum")
	assert_fn.call(kinds.has("riverfront_walk") and kinds["riverfront_walk"] == WaterfrontSystem.RIVERFRONT, "Waterfront: toolbar riverfront maps to RIVERFRONT enum")
	assert_fn.call(kinds.has("marina") and kinds["marina"] == WaterfrontSystem.MARINA, "Waterfront: toolbar marina maps to MARINA enum")
	assert_fn.call(kinds.has("pier") and kinds["pier"] == WaterfrontSystem.PIER, "Waterfront: toolbar pier maps to PIER enum")
	assert_fn.call(kinds.has("lifeguard_post") and kinds["lifeguard_post"] == WaterfrontSystem.LIFEGUARD, "Waterfront: toolbar lifeguard_post maps to LIFEGUARD enum")
	assert_fn.call(kinds.has("cafe") and kinds["cafe"] == WaterfrontSystem.CAFE, "Waterfront: toolbar cafe maps to CAFE enum")
	assert_fn.call(kinds.size() == 7, "Waterfront: all seven toolbar items map to a kind enum")
