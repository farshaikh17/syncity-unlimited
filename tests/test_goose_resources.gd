extends RefCounted


static func run(check: Callable) -> void:
	var world: SimWorld = SimWorld.new(30, 48, 48)
	var resources: ResourceSystem = world.deposits
	world.funds = 100000
	resources.stock["steel"] = 6
	resources.stock["plastics"] = 7
	var materials: Dictionary = {"materials": {"steel": 10, "plastics": 5}}
	var expected: int = roundi(resources.market_price(world, "steel") * 6.0)
	check.call(resources.materials_bill(world, materials) == expected, "Only four missing steel units are quoted at the import markup")
	check.call(resources.stock["steel"] == 6 and resources.stock["plastics"] == 7, "A materials quote leaves the inventory intact")
	check.call(resources.take_materials(world, materials) == expected, "Consuming materials returns the same import bill")
	check.call(resources.stock["steel"] == 0 and resources.stock["plastics"] == 2, "Construction draws from local stock without making it negative")

	resources.stock["coal"] = 210
	world.wide.market_capacity["coal"] = 20
	world.wide.market_capacity["plastics"] = 0
	check.call(resources.set_sell_mode("coal", "reserve") and not resources.set_sell_mode("coal", "unknown"),
		"An unsupported selling mode cannot replace the reserve setting")
	var funds: int = world.funds
	resources.settle_month(world)
	check.call(resources.stock["coal"] == 190 and resources.sold_last["coal"] == 20, "The regional market limits reserve sales to twenty")
	check.call(world.funds == funds and resources.income_last > 0, "Monthly proceeds wait for the budget to book them")
	world.wide.market_capacity["coal"] = 1000
	resources.settle_month(world)
	check.call(resources.stock["coal"] == 150 and resources.sold_last["coal"] == 40, "Reserve sales keep the last 150 units")
	var restored: SimWorld = SaveLoad.load_from_dict(SaveLoad.save_to_dict(world))
	check.call(restored.deposits.stock["coal"] == 150 and restored.deposits.sell_mode["coal"] == "reserve",
		"Resource stock and its selling policy survive a save")
