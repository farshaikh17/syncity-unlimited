class_name TestResign
extends RefCounted
## Too many loans in a city that keeps losing money end with a letter asking the mayor to resign; a city that can pay is left alone.


static func run(assert_fn: Callable) -> void:
	_test_letters(assert_fn)
	_test_left_alone(assert_fn)
	_test_dearer_loans(assert_fn)
	_test_save(assert_fn)


## An empty city with a long road loses money every month.
static func _losing_city(loans: int) -> SimWorld:
	var world: SimWorld = SimWorld.new(42, 48, 48)
	world.terrain.heights.fill(2.0)
	world.funds = 20000
	world.command_bus.place_road(Vector2i(2, 5), Vector2i(40, 5), "street")
	for i: int in range(loans):
		world.command_bus.take_loan(10000)
	return world


static func _letters_of(world: SimWorld, months: int) -> Array[String]:
	var got: Array[String] = []
	world.budget.state_letter.connect(func(kind: String) -> void: got.append(kind))
	for i: int in range(months):
		world.budget.step_month(world)
	return got


static func _test_letters(assert_fn: Callable) -> void:
	var got: Array[String] = _letters_of(_losing_city(4), 11)
	assert_fn.call(got == (["worried", "last_warning"] as Array[String]), "Two warnings come before the last letter (%s)" % str(got))
	var world: SimWorld = _losing_city(4)
	got = _letters_of(world, 14)
	assert_fn.call(got.count("resign") == 1 and world.budget.bankruptcy_triggered, "After a year with four loans and losses the mayor is asked to resign, once")


static func _test_left_alone(assert_fn: Callable) -> void:
	assert_fn.call(_letters_of(_losing_city(3), 14).is_empty(), "Three loans bring no letter")
	var rich: SimWorld = _losing_city(4)
	rich.funds = 2000000
	assert_fn.call(_letters_of(rich, 14).is_empty(), "A city that could pay everything back is left alone")
	var cheat: SimWorld = _losing_city(4)
	cheat.funds = -500000
	cheat.cheats.unlimited_money = true
	assert_fn.call(_letters_of(cheat, 14).is_empty(), "Unlimited money: no letters")
	var off: SimWorld = _losing_city(4)
	off.budget.bankruptcy_enabled = false
	assert_fn.call(_letters_of(off, 14).is_empty(), "Switched off: no letters")
	var saved: SimWorld = _losing_city(4)
	_letters_of(saved, 8)
	saved.budget.loans.clear()
	_letters_of(saved, 4)
	assert_fn.call(saved.budget.months_in_bankruptcy == 0, "A city that recovers is soon trusted again")


static func _test_dearer_loans(assert_fn: Callable) -> void:
	var world: SimWorld = _losing_city(3)
	var l: Array[Dictionary] = world.budget.loans
	assert_fn.call(int(l[0]["monthly"]) < int(l[1]["monthly"]) and int(l[1]["monthly"]) < int(l[2]["monthly"]), "Each loan is dearer than the one before")
	assert_fn.call(int(l[0]["monthly"]) == BudgetSystem.loan_monthly(10000), "The first loan costs the normal rate")


static func _test_save(assert_fn: Callable) -> void:
	var world: SimWorld = _losing_city(4)
	_letters_of(world, 12)
	var again: SimWorld = SaveLoad.load_from_dict(SaveLoad.save_to_dict(world))
	assert_fn.call(again != null and again.budget.bankruptcy_triggered and again.budget.loans.size() == 4, "The last letter is still there after saving and loading")
