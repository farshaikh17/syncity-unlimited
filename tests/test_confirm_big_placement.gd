class_name TestConfirmBigPlacement
extends RefCounted
## Placing a big thing defers to the consequence card; confirming spends and builds.

static func run(assert_fn: Callable) -> void:
	print("--- TestConfirmBigPlacement ---")
	var world: SimWorld = SimWorld.new(42, 48, 48)
	world.milestones.unlock_all()
	world.terrain.heights.fill(2.0)
	world.command_bus.place_road(Vector2i(2, 5), Vector2i(35, 5), "street")
	var funds_before: int = world.funds
	var tc: ToolController = ToolController.new()
	tc.sim_world = world
	# A cheap thing places at once through the confirm path.
	var ok: bool = tc.place_confirmed("police_station", Vector2i(2, 3))
	assert_fn.call(ok, "place_confirmed builds a police station")
	assert_fn.call(world.funds == funds_before - 1200, "place_confirmed spends the price")
	# A big thing is flagged big, so it must be confirmed on the card first.
	assert_fn.call(bool(Consequences.of(world, "sky_tether", Vector2i(10, 10))["big"]), "A sky tether is big and needs confirmation")
	assert_fn.call(not bool(Consequences.of(world, "police_station", Vector2i(2, 3))["big"]), "A police station is cheap and places at once")
	# Confirming a big thing spends and builds.
	world.funds = 1000000
	var tether_funds: int = world.funds
	ok = tc.place_confirmed("sky_tether", Vector2i(10, 10))
	assert_fn.call(ok, "place_confirmed builds a sky tether after confirmation")
	assert_fn.call(world.funds == tether_funds - 500000, "place_confirmed spends the sky tether price")
