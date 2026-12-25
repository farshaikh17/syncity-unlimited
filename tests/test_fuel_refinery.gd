class_name TestFuelRefinery
extends RefCounted
## Fuel refinery (V3-605): oil to fuel, the fuel stock, selling it, ordinary industry using our own steel, plastics and fuel,
## and old saves starting with no fuel.

static func _flat() -> SimWorld:
	var world: SimWorld = SimWorld.new(42, 64, 64)
	world.milestones.unlock_all()
	world.terrain.heights.fill(2.0)
	world.funds = 500000
	return world


static func run(assert_fn: Callable) -> void:
	_refinery(assert_fn)
	_stock_and_selling(assert_fn)
	_supply_bonus(assert_fn)
	_save(assert_fn)


static func _refinery(assert_fn: Callable) -> void:
	var world: SimWorld = _flat()
	var dep: ResourceSystem = world.deposits
	var ok: bool = world.command_bus.place_service(Vector2i(10, 12), "fuel_refinery")
	assert_fn.call(ok, "Refinery: the fuel refinery can be built")
	assert_fn.call(str(dep.sell_mode["fuel"]) == "reserve", "Refinery: fuel is sold above a reserve, like other finished goods")
	dep.stock["oil"] = 200
	dep.settle_month(world)
	assert_fn.call(int(dep.made_last["fuel"]) == 135 and int(dep.stock["oil"]) == 110 and int(dep.stock["fuel"]) == 135,
		"Refinery: 45 runs turn 90 oil into 135 fuel (made %d, oil left %d, fuel %d)" % [int(dep.made_last["fuel"]), int(dep.stock["oil"]), int(dep.stock["fuel"])])
	var price: float = dep.price(world, "fuel")
	assert_fn.call(price > 0.0, "Refinery: fuel has a market price ($%s)" % ["%.1f" % price])


static func _stock_and_selling(assert_fn: Callable) -> void:
	var world: SimWorld = _flat()
	var dep: ResourceSystem = world.deposits
	dep.stock["fuel"] = 400
	var cheap: float = dep.price(world, "fuel")
	world.wide.region_bonus = 2
	assert_fn.call(dep.price(world, "fuel") > cheap * 1.5, "Refinery: neighbours pay more for fuel than a town with no outlet")
	dep.set_sell_mode("fuel", "all")
	var money: int = dep.settle_month(world)
	assert_fn.call(int(dep.stock["fuel"]) == 0 and money > 0 and int(dep.sold_last["fuel"]) == 400,
		"Refinery: sell everything clears the stock and brings in money (%d)" % money)
	dep.stock["fuel"] = 400
	dep.set_sell_mode("fuel", "reserve")
	dep.settle_month(world)
	assert_fn.call(int(dep.stock["fuel"]) == ResourceSystem.RESERVE, "Refinery: reserve keeps %d units" % ResourceSystem.RESERVE)


static func _supply_bonus(assert_fn: Callable) -> void:
	var world: SimWorld = _flat()
	var dep: ResourceSystem = world.deposits
	var dm: DemandModel = world.demand_model
	# Ordinary industry exists, so it would import its inputs.
	dm.jobs_i = 1000
	for k: String in ResourceSystem.REFINED:
		dep.stock[k] = 500
		dep.sell_mode[k] = "off"
	dep.settle_month(world)
	assert_fn.call(int(dep.supply_saved_last) > 0 and float(dm.industry_supply_bonus) > 0.0,
		"Refinery: with our own steel, plastics and fuel in stock, industry saves money ($%d) and fills more jobs (bonus %s)" % [int(dep.supply_saved_last), ["%.2f" % float(dm.industry_supply_bonus)]])
	# None in stock: nothing saved, no bonus, and nobody is forced to have it.
	var bare: SimWorld = _flat()
	var bdep: ResourceSystem = bare.deposits
	var bdm: DemandModel = bare.demand_model
	bdm.jobs_i = 1000
	for k: String in ResourceSystem.REFINED:
		bdep.stock[k] = 0
		bdep.sell_mode[k] = "off"
	bdep.settle_month(bare)
	assert_fn.call(int(bdep.supply_saved_last) == 0 and float(bdm.industry_supply_bonus) == 0.0,
		"Refinery: a city with none in stock saves nothing and gets no bonus")


static func _save(assert_fn: Callable) -> void:
	var world: SimWorld = _flat()
	world.deposits.stock["fuel"] = 77
	var path: String = "user://test_fuel_refinery.city"
	SaveLoad.save_to_file(world, path)
	var loaded: SimWorld = SaveLoad.load_from_file(path)
	DirAccess.remove_absolute(path)
	assert_fn.call(int(loaded.deposits.stock["fuel"]) == 77, "Refinery: fuel stock comes back after loading")
	var old: Dictionary = world.deposits.to_dict()
	(old["stock"] as Dictionary).erase("fuel")
	var fresh: SimWorld = _flat()
	fresh.deposits.from_dict(old)
	assert_fn.call(int(fresh.deposits.stock["fuel"]) == 0, "Refinery: an old save without fuel starts at zero")
