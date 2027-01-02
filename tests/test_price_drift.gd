class_name TestPriceDrift
extends RefCounted


static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(9, 96, 64)
	var res: ResourceSystem = world.wide.resources
	assert_fn.call(is_equal_approx(res.price_drift("coal"), 1.0), "Price drift: prices start as usual")
	for i: int in range(12):
		res.sold_last["coal"] = res.market_room(world, "coal")
		res.settle_month(world)
	var low: float = res.price_drift("coal")
	assert_fn.call(low < 0.95 and low >= TradePrices.MIN_MULTIPLIER, "Price drift: flooding the market lowers the price (%.2f)" % low)
	for i: int in range(40):
		res.settle_month(world)
	assert_fn.call(res.price_drift("coal") > low, "Price drift: it comes back when selling stops")
	for i: int in range(12):
		res.sold_last["oil"] = 1
		res.settle_month(world)
	assert_fn.call(res.price_drift("oil") > 1.0, "Price drift: a scarce good costs more")
	assert_fn.call(is_equal_approx(res.price_drift("steel"), 1.0), "Price drift: made goods keep their price")
	var again: ResourceSystem = ResourceSystem.new()
	again.from_dict(res.to_dict())
	assert_fn.call(is_equal_approx(again.price_drift("oil"), res.price_drift("oil")), "Price drift: saved and loaded")
	var old: Dictionary = res.to_dict()
	old.erase("drift")
	again.from_dict(old)
	assert_fn.call(is_equal_approx(again.price_drift("oil"), 1.0), "Price drift: an older save starts as usual")
