class_name TestSupplyChain
extends RefCounted
## Steel, plastics and electronics: processing plants, the materials the futuristic buildings need, and saving.


static func _flat() -> SimWorld:
	var world: SimWorld = SimWorld.new(42, 64, 64)
	world.milestones.unlock_all()
	world.terrain.heights.fill(2.0)
	world.funds = 5000000
	world.command_bus.place_road(Vector2i(2, 9), Vector2i(50, 9), "street")
	return world


static func run(assert_fn: Callable) -> void:
	_plants(assert_fn)
	_materials(assert_fn)
	_extension(assert_fn)
	_save(assert_fn)


static func _plants(assert_fn: Callable) -> void:
	var world: SimWorld = _flat()
	var dep: ResourceSystem = world.deposits
	for id: String in ["steel_mill", "plastics_plant", "electronics_factory"]:
		assert_fn.call(world.command_bus.place_service(Vector2i(4 + 8 * ["steel_mill", "plastics_plant", "electronics_factory"].find(id), 12), id), "Chain: the %s can be built" % id)
	dep.stock["coal"] = 100
	dep.stock["ore"] = 70
	dep.stock["oil"] = 90
	dep.stock["gas"] = 30
	dep.settle_month(world)
	assert_fn.call(int(dep.made_last["steel"]) == 60 and int(dep.stock["coal"]) == 40 and int(dep.stock["ore"]) == 10, "Chain: the steel mill works up to its capacity (made %d)" % int(dep.made_last["steel"]))
	assert_fn.call(int(dep.stock["plastics"]) > 0 and int(dep.stock["oil"]) < 90, "Chain: oil and gas become plastics (%d)" % int(dep.stock["plastics"]))
	assert_fn.call(int(dep.stock["electronics"]) > 0 and int(dep.made_last["electronics"]) == int(dep.stock["electronics"]), "Chain: electronics come from the steel and plastics made the same month (%d)" % int(dep.stock["electronics"]))
	var empty: SimWorld = _flat()
	empty.command_bus.place_service(Vector2i(4, 12), "steel_mill")
	empty.deposits.settle_month(empty)
	assert_fn.call(int(empty.deposits.stock["steel"]) == 0, "Chain: a mill with nothing to melt stands idle and buys nothing")


static func _materials(assert_fn: Callable) -> void:
	var world: SimWorld = _flat()
	var dep: ResourceSystem = world.deposits
	var def: Dictionary = world.utilities.get_def("fusion_plant")
	assert_fn.call(not (def.get("materials", {}) as Dictionary).is_empty(), "Chain: the fusion plant lists the materials it needs")
	var bill: int = dep.materials_bill(world, def)
	assert_fn.call(bill > 0, "Chain: with an empty stock the missing materials are bought ($%d)" % bill)
	var funds: int = world.funds
	assert_fn.call(world.command_bus.place_service(Vector2i(10, 12), "fusion_plant"), "Chain: the plant is built even with no stock")
	assert_fn.call(world.funds == funds - int(def["cost"]) - bill, "Chain: the bill was paid on top of the price")
	var rich: SimWorld = _flat()
	for k: String in ResourceSystem.GOODS:
		rich.deposits.stock[k] = 1000
	var funds2: int = rich.funds
	rich.command_bus.place_service(Vector2i(10, 12), "fusion_plant")
	assert_fn.call(rich.funds == funds2 - int(def["cost"]), "Chain: own stock pays for the materials, nothing extra is bought")
	assert_fn.call(int(rich.deposits.stock["steel"]) == 1000 - 120 and int(rich.deposits.stock["electronics"]) == 960, "Chain: the stock goes down by what the plant used")
	var poor: SimWorld = _flat()
	poor.funds = int(def["cost"]) + 10
	assert_fn.call(not poor.command_bus.place_service(Vector2i(10, 12), "fusion_plant"), "Chain: not enough money for price plus materials is refused")
	assert_fn.call(poor.get_placement_problem("fusion_plant", Vector2i(10, 12)).begins_with("Not enough funds"), "Chain: and it says why")


static func _extension(assert_fn: Callable) -> void:
	var world: SimWorld = _flat()
	world.command_bus.place_service(Vector2i(10, 12), "skyspire")
	for k: String in ResourceSystem.GOODS:
		world.deposits.stock[k] = 500
	var funds: int = world.funds
	assert_fn.call(world.command_bus.extend(Vector2i(10, 12), "sky_offices"), "Chain: a tower section is built")
	var def: Dictionary = Extensions.defs()["sky_offices"] as Dictionary
	assert_fn.call(world.funds == funds - int(def["cost"]) and int(world.deposits.stock["steel"]) == 440 and int(world.deposits.stock["electronics"]) == 460, "Chain: sections use steel, plastics and electronics from the stock")
	assert_fn.call(world.deposits.materials_text(world, def).begins_with("Needs"), "Chain: the build menu can say what a section needs")


static func _save(assert_fn: Callable) -> void:
	var world: SimWorld = _flat()
	world.deposits.stock["steel"] = 77
	world.deposits.stock["electronics"] = 12
	world.deposits.set_sell_mode("electronics", "reserve")
	var path: String = "user://test_chain.city"
	SaveLoad.save_to_file(world, path)
	var loaded: SimWorld = SaveLoad.load_from_file(path)
	DirAccess.remove_absolute(path)
	assert_fn.call(int(loaded.deposits.stock["steel"]) == 77 and int(loaded.deposits.stock["electronics"]) == 12 and str(loaded.deposits.sell_mode["electronics"]) == "reserve", "Chain: goods stock and sell mode come back after loading")
	var old: Dictionary = world.deposits.to_dict()
	(old["stock"] as Dictionary).erase("steel")
	var fresh: SimWorld = _flat()
	fresh.deposits.from_dict(old)
	assert_fn.call(int(fresh.deposits.stock["steel"]) == 0, "Chain: an old save without goods starts at zero")
