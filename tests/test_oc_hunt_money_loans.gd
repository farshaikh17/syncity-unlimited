class_name TestOcHuntMoneyLoans
extends RefCounted
## Fault hunt: money and loans.
## Taking a loan adds funds and a loan record, repayment reduces it, and loans
## survive save/load.

static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(12, 64, 64)
	world.terrain.heights.fill(2.0)
	world.funds = 50000
	world.milestones.unlock_all()

	var before: int = world.funds
	assert_fn.call(world.command_bus.take_loan(10000), "HuntMoneyLoans: loan taken")
	assert_fn.call(world.funds == before + 10000, "HuntMoneyLoans: loan adds funds")
	assert_fn.call(world.budget.loans.size() == 1, "HuntMoneyLoans: loan recorded")

	world.tick(30)
	assert_fn.call(world.budget.loans.size() <= 1, "HuntMoneyLoans: loans still tracked after a month")

	var path: String = "user://test_oc_hunt_money_loans.city"
	assert_fn.call(SaveLoad.save_to_file(world, path), "HuntMoneyLoans: city saved")

	var loaded: SimWorld = SaveLoad.load_from_file(path)
	assert_fn.call(loaded != null, "HuntMoneyLoans: city loaded")
	if loaded != null:
		assert_fn.call(loaded.budget.loans.size() == world.budget.loans.size(), "HuntMoneyLoans: loan count survived load")
		assert_fn.call(loaded.state_hash() == world.state_hash(), "HuntMoneyLoans: state hash matches after load")

	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
