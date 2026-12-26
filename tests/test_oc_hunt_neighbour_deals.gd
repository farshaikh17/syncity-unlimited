class_name TestOcHuntNeighbourDeals
extends RefCounted
## Fault hunt: neighbour deals.
## Deals with neighbouring cities must be settable, persist through save/load,
## and keep being applied month after month.

static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(5, 64, 64)
	world.terrain.heights.fill(2.0)
	world.funds = 100000
	world.milestones.unlock_all()
	world.command_bus.place_road(Vector2i(0, 30), Vector2i(63, 30), "road")
	# Power plants to have spare power to sell.
	world.command_bus.place_service(Vector2i(10, 10), "coal_plant")
	world.command_bus.place_service(Vector2i(20, 10), "coal_plant")

	assert_fn.call(world.command_bus.set_deal("sell_power", 3), "HuntNeighbourDeals: sell power deal set")
	assert_fn.call(world.command_bus.set_deal("buy_water", 2), "HuntNeighbourDeals: buy water deal set")
	assert_fn.call(world.command_bus.set_deal("export_garbage", 1), "HuntNeighbourDeals: export garbage deal set")
	assert_fn.call(int(world.neighbours.deals.get("sell_power", 0)) == 3, "HuntNeighbourDeals: sell_power deal stored")
	assert_fn.call(int(world.neighbours.deals.get("buy_water", 0)) == 2, "HuntNeighbourDeals: buy_water deal stored")
	assert_fn.call(int(world.neighbours.deals.get("export_garbage", 0)) == 1, "HuntNeighbourDeals: export_garbage deal stored")

	var path: String = "user://test_oc_hunt_neighbour_deals.city"
	assert_fn.call(SaveLoad.save_to_file(world, path), "HuntNeighbourDeals: city saved with deals")

	var loaded: SimWorld = SaveLoad.load_from_file(path)
	assert_fn.call(loaded != null, "HuntNeighbourDeals: city loaded back")
	if loaded != null:
		assert_fn.call(int(loaded.neighbours.deals.get("sell_power", 0)) == 3, "HuntNeighbourDeals: sell_power deal survived load")
		assert_fn.call(int(loaded.neighbours.deals.get("buy_water", 0)) == 2, "HuntNeighbourDeals: buy_water deal survived load")
		assert_fn.call(int(loaded.neighbours.deals.get("export_garbage", 0)) == 1, "HuntNeighbourDeals: export_garbage deal survived load")
		assert_fn.call(loaded.state_hash() == world.state_hash(), "HuntNeighbourDeals: state hash matches after load")

	# Let deals keep applying month after month.
	loaded.tick(30)
	assert_fn.call(loaded.neighbours.deals.has("sell_power"), "HuntNeighbourDeals: sell_power deal still present after a month")

	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
