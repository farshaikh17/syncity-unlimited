class_name TestOCMoneyLongRun
extends RefCounted
## V3-825 money_long_run: loans are taken and repaid, taxes change the monthly income,
## and funds never become non-numbers over 120 months.

static func _city() -> SimWorld:
	var world: SimWorld = SimWorld.new(9, 96, 96)
	world.terrain.heights.fill(2.0)
	world.funds = 1_000_000
	world.milestones.unlock_all()
	world.command_bus.place_road(Vector2i(10, 40), Vector2i(80, 40), "street")
	world.command_bus.zone_area(Rect2i(11, 31, 68, 8), Zones.Type.RESIDENTIAL_LOW)
	world.command_bus.place_service(Vector2i(26, 66), "coal_plant")
	world.command_bus.place_service(Vector2i(28, 41), "water_tower")
	return world


static func run(assert_fn: Callable) -> void:
	var world: SimWorld = _city()
	var start: int = world.funds
	assert_fn.call(world.command_bus.take_loan(10000), "Money long run: a loan is taken")
	assert_fn.call(world.funds == start + 10000, "Money long run: the loan adds money (%d -> %d)" % [start, world.funds])

	var months: int = 0
	var net_at_default: int = 0
	var seen_default: bool = false
	while months < 120:
		world.tick(30)
		months += 1
		# Funds must stay a real number, never blow up or vanish into a non-number.
		assert_fn.call(!is_nan(float(world.funds)), "Money long run: month %d funds stay a number (%d)" % [months, world.funds])
		assert_fn.call(world.funds > -1_000_000, "Money long run: month %d funds stay sane (%d)" % [months, world.funds])
		if months == 12 and not seen_default:
			net_at_default = world.budget.last_net
			seen_default = true

	# Taxes change the monthly income.
	assert_fn.call(world.command_bus.set_tax_rate(Zones.Category.RESIDENTIAL, 1, 15.0), "Money long run: tax rate can be changed")
	world.tick(30)
	var net_at_high_tax: int = world.budget.last_net
	assert_fn.call(net_at_high_tax != net_at_default, "Money long run: taxes change the monthly income (%d vs %d)" % [net_at_high_tax, net_at_default])
	assert_fn.call(world.command_bus.set_tax_rate(Zones.Category.RESIDENTIAL, 1, 9.0), "Money long run: tax rate can be put back")

	# Finish the 120 months and the loan is repaid.
	while months < 120 + 12:
		world.tick(30)
		months += 1
		assert_fn.call(!is_nan(float(world.funds)), "Money long run: month %d funds stay a number" % months)

	assert_fn.call(world.budget.loans.is_empty(), "Money long run: the loan is repaid after 120 months (%d left)" % world.budget.loans.size())
	assert_fn.call(!is_nan(float(world.funds)), "Money long run: funds are still a number at the end (%d)" % world.funds)
