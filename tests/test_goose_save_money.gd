class_name TestGooseSaveMoney
extends RefCounted
## Saving test V3-765: money, loans and taxes survive a save -> load round trip.
## Set a tax rate and take a loan through the command bus, save, load into a
## new world, and check the funds, the tax rate and the loan are all still
## there.

static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 32, 32)
	world.milestones.enforce_unlocks = false
	world.funds = 100000
	assert_fn.call(world.command_bus.set_tax_rate(Zones.Category.RESIDENTIAL, 1, 11.0), "SaveTest: residential tax rate set")
	assert_fn.call(world.command_bus.take_loan(25000), "SaveTest: loan taken")
	world.tick(30)

	var funds_before: int = world.funds
	var path: String = "user://test_goose_save_money.city"
	assert_fn.call(SaveLoad.save_to_file(world, path), "SaveTest: city saved to file")

	var loaded: SimWorld = SaveLoad.load_from_file(path)
	assert_fn.call(loaded != null, "SaveTest: city loaded back from file")
	if loaded != null:
		assert_fn.call(loaded.funds == funds_before, "SaveTest: the funds are still there after load: %d" % loaded.funds)
		assert_fn.call(float(loaded.demand_model.tax_rates[Zones.Category.RESIDENTIAL][0]) == 11.0, "SaveTest: the residential tax rate is still 11%% after load")
		assert_fn.call(loaded.budget.loans.size() == 1, "SaveTest: the loan is still there after load: %d" % loaded.budget.loans.size())
		if loaded.budget.loans.size() > 0:
			assert_fn.call(int(loaded.budget.loans[0].get("amount", 0)) == 25000, "SaveTest: the loan amount is still 25000 after load")
		assert_fn.call(loaded.state_hash() == world.state_hash(), "SaveTest: loaded city keeps the same state hash")
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

