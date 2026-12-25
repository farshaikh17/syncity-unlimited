class_name TestOcHuntMoneyLoans
extends RefCounted
## Hunting faults a new player would hit: money running out and loans.
##
## Fault: a city that has been asked to resign (bankruptcy triggered) can still
## take out loans. After the state has lost patience, the bank should not lend
## any more money. `budget.gd` `take_loan` only checks loan sizes and the
## maximum loan count; it never checks `bankruptcy_triggered`.
##
## These tests assert the correct behaviour and therefore fail on the current
## code.


static func run(assert_fn: Callable) -> void:
	_test_loan_after_resignation(assert_fn)


## A city that the state has asked to resign can still take out loans.
static func _test_loan_after_resignation(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(1, 48, 48)
	world.terrain.heights.fill(2.0)
	world.funds = -200_000  # deep in debt, below the bankruptcy limit
	world.milestones.unlock_all()

	# Run 14 months of losses to trigger resignation.
	world.command_bus.place_road(Vector2i(2, 5), Vector2i(40, 5), "street")
	for i: int in range(14):
		world.budget.step_month(world)

	assert_fn.call(world.budget.bankruptcy_triggered, "Resignation should be triggered after 14 losing months")

	# The bank should not lend to a resigned city, but currently it does.
	var loan_ok: bool = world.command_bus.take_loan(10_000)
	assert_fn.call(not loan_ok, "A resigned city should not be able to take a loan")
	if loan_ok:
		assert_fn.call(world.budget.loans.size() == 0, "No loans should have been added to a resigned city")
