class_name TestGooseLending
extends RefCounted
## Tests for sim/lending.gd: monthly_of, act, step_month, lent_out.

static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 32, 32)
	var lending: Lending = world.lending

	# monthly_of for each standard loan size.
	assert_fn.call(Lending.monthly_of(100000) == 2084, "Lending: monthly_of(100000) is 2084")
	assert_fn.call(Lending.monthly_of(500000) == 10417, "Lending: monthly_of(500000) is 10417")
	assert_fn.call(Lending.monthly_of(2000000) == 41667, "Lending: monthly_of(2000000) is 41667")

	# lent_out() on a fresh world is 0.
	assert_fn.call(lending.lent_out() == 0, "Lending: lent_out() is 0 on a fresh world")

	# step_month() on a fresh world returns 0.
	var income: int = lending.step_month(world)
	assert_fn.call(income == 0, "Lending: step_month() returns 0 with no loans")

	# act("sell") with no shares reports it.
	var sell_msg: String = lending.act(world, "sell", "rail", 0)
	assert_fn.call(sell_msg == "You own no share of it", "Lending: sell with no share reports it")

	# act("lend") without neighbours reports the road requirement.
	var lend_msg: String = lending.act(world, "lend", "any_city", 100000)
	assert_fn.call(lend_msg == "Build a road to a neighbouring city first", "Lending: lend needs a neighbouring road first")

	# act("invest") without neighbours reports the road requirement.
	var invest_msg: String = lending.act(world, "invest", "rail", 0)
	assert_fn.call(invest_msg == "Build a road to a neighbouring city first", "Lending: invest needs a neighbouring road first")

