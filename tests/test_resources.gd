class_name TestResources
extends RefCounted
## Tests for natural resources: deposits, mines and farms, fuel for plants, selling and the region's richness.


static func _flat(seed_value: int = 42) -> SimWorld:
	var world: SimWorld = SimWorld.new(seed_value, 64, 64)
	world.milestones.unlock_all()
	world.terrain.heights.fill(2.0)
	world.funds = 500000
	return world


static func run(assert_fn: Callable) -> void:
	run_warnings(assert_fn)
	run_shipping(assert_fn)
	var rich_a: Dictionary = ResourceSystem.richness_for_seed(99)
	assert_fn.call(rich_a == ResourceSystem.richness_for_seed(99), "Resources: richness follows the seed")
	var best: int = 0
	for k: String in ResourceSystem.KINDS:
		best = maxi(best, int(rich_a[k]))
	assert_fn.call(best >= 2, "Resources: every plot is rich in something")

	var world: SimWorld = _flat()
	world.wide.resources.richness = {"coal": 3, "oil": 3, "ore": 3, "farmland": 3}
	var dep: ResourceSystem = world.deposits
	assert_fn.call(dep != null and dep == world.wide.resources, "Resources: world.deposits is the resource system")
	for k: String in ResourceSystem.KINDS:
		assert_fn.call(dep.total(k) > 0, "Resources: a rich map holds %s" % k)
	var water: Vector2i = Vector2i(-1, -1)
	assert_fn.call(not dep.paint("gold", Vector2i(5, 5), 2, 50.0) and not dep.paint("coal", water, 2, 50.0), "Resources: painting rejects unknown kinds and tiles off the map")

	# Painting adds and removes units and tells the view.
	var spot: Vector2i = Vector2i(30, 40)
	var seen: Array[Rect2i] = []
	dep.changed.connect(func(r: Rect2i) -> void: seen.append(r))
	var before: float = dep.amount("coal", spot)
	dep.paint("coal", spot, 3, 30.0)
	assert_fn.call(dep.amount("coal", spot) > before and not seen.is_empty(), "Resources: painting adds units and signals")
	dep.paint("coal", spot, 3, -255.0)
	assert_fn.call(dep.amount("coal", spot) == 0.0, "Resources: a negative amount takes them away")

	# A mine needs something to dig.
	var empty: Vector2i = Vector2i(40, 20)
	dep.paint("ore", empty, 6, -255.0)
	assert_fn.call(world.utilities.place_utility(empty, "ore_mine", world) == -1, "Resources: a mine on bare ground is refused")
	dep.paint("ore", empty, 3, 150.0)
	var funds_before: int = world.funds
	var uid_cost: int = world.utilities.place_utility(empty, "ore_mine", world)
	assert_fn.call(uid_cost > 0, "Resources: a mine on a deposit is built")
	world.funds = funds_before - uid_cost

	# It fills the stock and uses the ground up.
	var ground: int = dep.total("ore")
	dep.settle_month(world)
	assert_fn.call(int(dep.stock["ore"]) > 0 and dep.total("ore") < ground and int(dep.made_last["ore"]) == int(dep.stock["ore"]), "Resources: a mine fills the stock and depletes the deposit")

	# Plants really need fuel: bought when there is none, free of purchase when the stock covers it.
	var plant_world: SimWorld = _flat(5)
	plant_world.command_bus.place_service(Vector2i(10, 10), "coal_plant")
	var funds0: int = plant_world.funds
	var net0: int = plant_world.wide.resources.settle_month(plant_world)
	assert_fn.call(plant_world.wide.resources.fuel_bought_last > 0 and net0 < 0 and plant_world.funds == funds0, "Resources: a coal plant without coal buys it")
	var purchases: ResourceSystem = plant_world.deposits
	assert_fn.call(purchases.fuel_records_available and int(purchases.fuel_units_last.get("coal", 0)) > 0 and int(purchases.fuel_cost_last.get("coal", 0)) == purchases.fuel_bought_last, "Trade: actual coal units and cost are recorded when purchased")
	var restored := ResourceSystem.new()
	restored.from_dict(purchases.to_dict())
	assert_fn.call(restored.fuel_units_last == purchases.fuel_units_last and restored.fuel_cost_last == purchases.fuel_cost_last, "Trade: fuel purchase records survive saving")
	var old_save: Dictionary = purchases.to_dict()
	old_save.erase("fuel_units")
	old_save.erase("fuel_cost")
	restored.from_dict(old_save)
	assert_fn.call(not restored.fuel_records_available and restored.fuel_bought_last == purchases.fuel_bought_last, "Trade: old saves do not invent fuel quantities")
	plant_world.wide.resources.stock["coal"] = 500
	var funds1: int = plant_world.funds
	var net1: int = plant_world.wide.resources.settle_month(plant_world)
	assert_fn.call(plant_world.wide.resources.fuel_bought_last == 0 and net1 == 0 and plant_world.funds == funds1 and int(plant_world.wide.resources.stock["coal"]) < 500, "Resources: a coal plant with a stock burns it and pays nothing")
	var gas_world: SimWorld = _flat(6)
	gas_world.command_bus.place_service(Vector2i(10, 10), "gas_plant")
	gas_world.wide.resources.settle_month(gas_world)
	assert_fn.call(gas_world.wide.resources.fuel_bought_last > 0, "Resources: a gas plant buys gas")

	# Selling: better with a road to the neighbours, stock goes down, money comes in.
	var shop: SimWorld = _flat(8)
	var res: ResourceSystem = shop.wide.resources
	res.stock["ore"] = 400
	var cheap: float = res.price(shop, "ore")
	shop.wide.region_bonus = 2
	assert_fn.call(res.price(shop, "ore") > cheap * 1.5, "Resources: neighbours pay more than a town with no outlet")
	assert_fn.call(res.set_sell_mode("ore", "reserve") and not res.set_sell_mode("ore", "bogus"), "Resources: sell modes are checked")
	var money: int = res.settle_month(shop)
	assert_fn.call(int(res.stock["ore"]) == ResourceSystem.RESERVE and money > 0 and int(res.sold_last["ore"]) == 400 - ResourceSystem.RESERVE, "Resources: surplus above the reserve is sold")
	var manual: int = res.sell(shop, "ore", 50)
	assert_fn.call(manual > 0 and int(res.stock["ore"]) == ResourceSystem.RESERVE - 50, "Resources: selling by hand works")

	# Saving keeps stock, settings and the ground exactly.
	var d: Dictionary = dep.to_dict()
	var copy: SimWorld = _flat()
	copy.wide.resources.from_dict(d)
	assert_fn.call(copy.wide.resources.to_dict() == d and copy.wide.resources.total("coal") == dep.total("coal"), "Resources: saving and loading is exact")

	# Region: richness per plot and a better price next to plots that lack a kind.
	var region: RegionMap = RegionMap.new()
	region.generate(77)
	assert_fn.call(region.plot_richness(3) == region.plot_richness(3) and not region.plot_richness(3).is_empty(), "Region: every plot has a richness")
	var demand: Dictionary = region.resource_demand(5)
	assert_fn.call(float(demand["coal"]) >= 1.0 and float(demand["gas"]) == 1.0, "Region: demand factors are at least 1")


static func run_warnings(assert_fn: Callable) -> void:
	var w: SimWorld = _flat(7)
	w.wide.resources.richness = {"coal": 3, "oil": 3, "ore": 3, "farmland": 3}
	var dep: ResourceSystem = w.deposits
	assert_fn.call(str(dep.sell_mode["steel"]) == "reserve" and str(dep.sell_mode["ore"]) == "off", "Resources: finished goods sell above a reserve from the start, raw stuff is kept")
	var said: Array[String] = []
	dep.warning.connect(func(key: String, _text: String) -> void: said.append(key))
	# A steel mill with nothing to melt says so once.
	w.command_bus.place_service(Vector2i(10, 10), "steel_mill")
	dep.settle_month(w)
	dep.settle_month(w)
	var idle_in: int = said.filter(func(k: String) -> bool: return k.begins_with("idle_in")).size()
	assert_fn.call(idle_in >= 1 and idle_in <= 2, "Resources: an idle plant says what it lacks, not every month (%d)" % idle_in)
	# A full store stops it, and it says so.
	var full: SimWorld = _flat(9)
	var fdep: ResourceSystem = full.deposits
	var full_said: Array[String] = []
	fdep.warning.connect(func(key: String, _text: String) -> void: full_said.append(key))
	full.command_bus.place_service(Vector2i(10, 10), "steel_mill")
	fdep.stock["steel"] = ResourceSystem.STORE_CAP
	fdep.stock["ore"] = 500
	fdep.stock["coal"] = 500
	fdep.sell_mode["steel"] = "off"
	fdep.settle_month(full)
	assert_fn.call(full_said.any(func(k: String) -> bool: return k.begins_with("idle_full")), "Resources: a plant stopped by a full store warns")
	# A mine that has dug everything out says so.
	var dry: SimWorld = _flat(11)
	dry.wide.resources.richness = {"coal": 3, "oil": 3, "ore": 3, "farmland": 3}
	var ddep: ResourceSystem = dry.deposits
	var spot: Vector2i = Vector2i(30, 30)
	ddep.paint("ore", spot, 8, -255.0)
	ddep.paint("ore", spot, 2, 20.0)
	var dry_said: Array[String] = []
	ddep.warning.connect(func(key: String, _text: String) -> void: dry_said.append(key))
	var cost: int = dry.utilities.place_utility(spot, "ore_mine", dry)
	assert_fn.call(cost > 0, "Resources: the test mine is built")
	for _i: int in range(40):
		ddep.settle_month(dry)
		dry.month_count += 1
	assert_fn.call(dry_said.any(func(k: String) -> bool: return k.begins_with("dry:")), "Resources: a mine that ran dry says so")


## A town with a dozen mines has to be able to sell what they dig; one road out carries at least ten mines' output.
static func run_shipping(assert_fn: Callable) -> void:
	var w: SimWorld = _flat(7)
	var alone: int = w.deposits.ship_limit(w)
	w.wide.region_bonus = 1
	var linked: int = w.deposits.ship_limit(w)
	assert_fn.call(linked >= 600 and linked > alone, "Resources: one outlet carries at least ten mines' output a month (%d, alone %d)" % [linked, alone])
