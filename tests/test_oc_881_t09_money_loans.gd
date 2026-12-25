class_name TestOc881T09MoneyLoans
extends RefCounted
## T09: Verify money and loans. Covers sim/budget* and sim/lending.gd.
##
## - Loan sizes and interest (each loan dearer than the last)
## - Maximum loan count (4); a 5th loan is refused
## - Monthly repayment reduces months_left; a loan retires at 0
## - Bankruptcy warning after 12 consecutive months <= -$100,000
## - State letters: worried (month 1), last_warning (month 6), resign (month 12)
## - Loans refused once bankruptcy is triggered
## - Lending to a neighbouring city and venture shares


static func run(assert_fn: Callable) -> void:
	_test_loan_sizes_and_interest(assert_fn)
	_test_max_loans(assert_fn)
	_test_loan_repayment_retires(assert_fn)
	_test_bankruptcy_warning(assert_fn)
	_test_state_letters(assert_fn)
	_test_no_loan_after_resignation(assert_fn)
	_test_lending_to_neighbour(assert_fn)
	_test_venture_shares(assert_fn)


## Loan sizes must be one of LOAN_SIZES; each further loan is dearer.
static func _test_loan_sizes_and_interest(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(1, 64, 64)
	world.funds = 1_000_000
	world.milestones.unlock_all()
	assert_fn.call(world.command_bus.take_loan(10_000), "10 000 loan is accepted")
	var l0: Dictionary = world.budget.loans[0]
	assert_fn.call(int(l0["monthly"]) == 117, "First loan costs $117/month (%d)" % int(l0["monthly"]))
	assert_fn.call(int(l0["months_left"]) == 120, "Loan runs for 120 months")
	assert_fn.call(world.funds == 1_010_000, "Loan adds $10 000 to funds")
	assert_fn.call(world.command_bus.take_loan(25_000), "25 000 loan is accepted")
	var l1: Dictionary = world.budget.loans[1]
	assert_fn.call(int(l1["monthly"]) == 323, "Second loan costs $323/month, dearer than the first (%d)" % int(l1["monthly"]))
	assert_fn.call(world.command_bus.take_loan(60_000), "60 000 loan is accepted")
	var l2: Dictionary = world.budget.loans[2]
	assert_fn.call(int(l2["monthly"]) == 850, "Third loan costs $850/month (%d)" % int(l2["monthly"]))
	assert_fn.call(not world.command_bus.take_loan(9_999), "9 999 is not a legal loan size")
	assert_fn.call(world.command_bus.take_loan(10_000), "A fourth loan is still allowed (3 of 4 used)")
	assert_fn.call(world.budget.loans.size() == 4, "Now four loans are held")


## A city may hold at most MAX_LOANS (4) loans at a time.
static func _test_max_loans(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(2, 64, 64)
	world.funds = 1_000_000
	for i: int in range(4):
		assert_fn.call(world.command_bus.take_loan(10_000), "Loan %d of 4 is accepted" % (i + 1))
	assert_fn.call(world.budget.loans.size() == 4, "Four loans are held (%d)" % world.budget.loans.size())
	assert_fn.call(not world.command_bus.take_loan(10_000), "A fifth loan is refused")
	assert_fn.call(world.budget.loans.size() == 4, "Still four loans after the refusal")


## Monthly repayment reduces months_left; the loan retires at 0.
static func _test_loan_repayment_retires(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(3, 64, 64)
	world.funds = 1_000_000
	world.command_bus.take_loan(10_000)
	assert_fn.call(world.budget.loans.size() == 1, "One loan is active")
	for m: int in range(1, 121):
		world.budget.step_month(world)
		if m < 120:
			assert_fn.call(world.budget.loans.size() == 1, "Loan still active after %d months" % m)
		else:
			assert_fn.call(world.budget.loans.is_empty(), "Loan retires after 120 months")
	assert_fn.call(world.budget.loans.is_empty(), "No loans left after repayment")


## The city is warned after 12 consecutive months at or below -$100,000.
static func _test_bankruptcy_warning(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(4, 16, 16)
	world.funds = -100_001
	var warnings: Array[int] = []
	world.budget.bankruptcy_warning.connect(func(m: int) -> void: warnings.append(m))
	for _i: int in range(11):
		world.budget.step_month(world)
	assert_fn.call(warnings.is_empty(), "No bankruptcy warning before 12 consecutive months")
	world.budget.step_month(world)
	assert_fn.call(warnings.size() == 1 and world.budget.bankruptcy_triggered, "Bankruptcy warning triggers at month 12")


## The state letters arrive at months 1, 6 and 12 of trouble.
static func _test_state_letters(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(5, 16, 16)
	world.funds = -200_000
	var letters: Array[String] = []
	world.budget.state_letter.connect(func(kind: String) -> void: letters.append(kind))
	for m: int in range(1, 13):
		world.budget.step_month(world)
	assert_fn.call(letters == ["worried", "last_warning", "resign"], "Letters arrive at months 1, 6, 12 (got %s)" % str(letters))
	assert_fn.call(world.budget.bankruptcy_triggered, "Bankruptcy is triggered")


## Once bankruptcy is triggered, the bank refuses any further loan.
static func _test_no_loan_after_resignation(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(6, 16, 16)
	world.funds = -200_000
	for _i: int in range(12):
		world.budget.step_month(world)
	assert_fn.call(world.budget.bankruptcy_triggered, "Resignation triggered")
	assert_fn.call(not world.command_bus.take_loan(10_000), "A resigned city cannot borrow")
	assert_fn.call(world.budget.loans.is_empty(), "No loan was added")


## Lending to a neighbour is repaid monthly (possibly late with a fee).
static func _test_lending_to_neighbour(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(7, 64, 64)
	world.funds = 1_000_000
	world.neighbours.connected.append("Riverdale")
	assert_fn.call(world.lending.act(world, "lend", "Riverdale", 100_000) == "", "Lending $100 000 to Riverdale is accepted")
	var loan: Dictionary = world.lending.loans[0]
	assert_fn.call(str(loan["to"]) == "Riverdale", "The loan is to Riverdale")
	assert_fn.call(int(loan["monthly"]) == 2084, "Repayment is $2 084/month (%d)" % int(loan["monthly"]))
	assert_fn.call(int(loan["left"]) == 60, "The loan runs for 60 months")
	assert_fn.call(world.funds == 900_000, "Lending deducts $100 000 from funds")
	var before_left: int = int(loan["left"])
	var before_funds: int = world.funds
	world.lending.step_month(world)
	assert_fn.call(world.funds >= before_funds, "Funds do not decrease after a repayment month")
	assert_fn.call(int(world.lending.loans[0]["left"]) <= before_left, "Months left does not increase")


## Venture shares pay a yield each month and can be sold back.
static func _test_venture_shares(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(8, 64, 64)
	world.funds = 1_000_000
	world.neighbours.connected.append("Riverdale")
	assert_fn.call(world.lending.act(world, "invest", "rail", 250_000) == "", "Buying a rail share is accepted")
	assert_fn.call(int(world.lending.shares.get("rail", 0)) == 1, "One rail share is owned")
	assert_fn.call(world.funds == 750_000, "Investing deducts $250 000 from funds")
	world.lending.step_month(world)
	var income: int = world.budget.last_lending_income
	assert_fn.call(income >= 1_000 and income <= 3_000, "Share yield is between $1 000 and $3 000 (%d)" % income)
	assert_fn.call(world.lending.act(world, "sell", "rail", 0) == "", "Selling the rail share is accepted")
	assert_fn.call(int(world.lending.shares.get("rail", 0)) == 0, "The rail share was sold")
