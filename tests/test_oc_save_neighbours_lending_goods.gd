class_name TestOcSaveNeighboursLendingGoods
extends RefCounted
## Saving test: neighbours, lending and goods survive a save -> load round
## trip. Goods are recomputed from roads and buildings each step, so the
## goods object itself is checked to still exist; neighbour deals and
## lending loans are persisted state.

static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 32, 32)
	world.milestones.enforce_unlocks = false
	world.terrain.heights.fill(2.0)
	world.funds = 100000

	# A deal with a neighbouring city.
	world.neighbours.deals["sell_power"] = 3
	assert_fn.call(int(world.neighbours.deals.get("sell_power", 0)) == 3, "SaveTest: neighbour deal set before saving")
	# A loan to a neighbouring city.
	world.lending.loans.append({"to": "Northtown", "amount": 50000, "monthly": 1000, "left": 60, "late": 0})
	world.lending.shares["rail"] = 2
	assert_fn.call(world.lending.loans.size() == 1, "SaveTest: lending loan set before saving")
	assert_fn.call(int(world.lending.shares.get("rail", 0)) == 2, "SaveTest: lending shares set before saving")
	# Goods are derived from roads and buildings each step, so they are not
	# stored in the save; the goods system just has to still be there.
	assert_fn.call(world.goods != null, "SaveTest: goods system exists before saving")
	# Do not tick: save the in-progress state directly to verify it round-trips
	# through save/load. Neighbour deals and lending state are persisted in the
	# save and should survive a load.
	var path: String = "user://test_oc_save_neighbours_lending_goods.city"
	assert_fn.call(SaveLoad.save_to_file(world, path), "SaveTest: city saved to file")

	var loaded: SimWorld = SaveLoad.load_from_file(path)
	assert_fn.call(loaded != null, "SaveTest: city loaded back from file")
	if loaded != null:
		assert_fn.call(int(loaded.neighbours.deals.get("sell_power", 0)) == 3, "SaveTest: neighbour deal survived the load")
		assert_fn.call(loaded.lending.loans.size() == 1, "SaveTest: lending loan survived the load: %d" % loaded.lending.loans.size())
		if loaded.lending.loans.size() > 0:
			assert_fn.call(int(loaded.lending.loans[0].get("amount", 0)) == 50000, "SaveTest: loan amount survived the load")
		assert_fn.call(int(loaded.lending.shares.get("rail", 0)) == 2, "SaveTest: lending shares survived the load")
		assert_fn.call(loaded.goods != null, "SaveTest: goods system still exists after the load")
		assert_fn.call(loaded.state_hash() == world.state_hash(), "SaveTest: loaded city keeps the same state hash")
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
