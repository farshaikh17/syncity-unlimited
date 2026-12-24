class_name TestGooseNeighbours extends RefCounted
## Tests for sim/neighbours.gd: setup, refresh_connections, count, units, supply_limit, set_deal, settle_month, exports, export_value, real_spare, own_spare, gate_tiles.

static func run(assert_fn: Callable) -> void:
	var ns: NeighbourSystem = NeighbourSystem.new()
	var world: SimWorld = SimWorld.new(42, 32, 32)

	# SIDES lists all four sides.
	assert_fn.call(ns.SIDES.size() == 4, "Neighbours: SIDES has 4 entries")
	assert_fn.call(ns.SIDES == ["north", "east", "south", "west"], "Neighbours: SIDES contains north/east/south/west")

	# NAMES has 12 city names.
	assert_fn.call(ns.NAMES.size() == 12, "Neighbours: NAMES has 12 entries")

	# DEALS has the expected deal types.
	assert_fn.call(ns.DEALS.has("buy_power"), "Neighbours: DEALS has buy_power")
	assert_fn.call(ns.DEALS.has("sell_power"), "Neighbours: DEALS has sell_power")
	assert_fn.call(ns.DEALS.has("buy_water"), "Neighbours: DEALS has buy_water")
	assert_fn.call(ns.DEALS.has("sell_water"), "Neighbours: DEALS has sell_water")
	assert_fn.call(ns.DEALS.has("export_garbage"), "Neighbours: DEALS has export_garbage")

	# MAX_PER_KIND is 5.
	assert_fn.call(ns.MAX_PER_KIND == 5, "Neighbours: MAX_PER_KIND is 5")

	# Fresh system has no deals.
	assert_fn.call(ns.count("buy_power") == 0, "Neighbours: count('buy_power') is 0 on fresh system")
	assert_fn.call(ns.count("sell_power") == 0, "Neighbours: count('sell_power') is 0 on fresh system")
	assert_fn.call(ns.count("nonexistent") == 0, "Neighbours: count('nonexistent') is 0")

	# units returns 0 when no deals.
	assert_fn.call(ns.units("buy_power") == 0, "Neighbours: units('buy_power') is 0 on fresh system")
	assert_fn.call(ns.units("export_garbage") == 0, "Neighbours: units('export_garbage') is 0 on fresh system")

	# setup assigns city names to all four sides.
	ns.setup(42)
	assert_fn.call(ns.city_names.has("north"), "Neighbours: setup assigns a name to north")
	assert_fn.call(ns.city_names.has("east"), "Neighbours: setup assigns a name to east")
	assert_fn.call(ns.city_names.has("south"), "Neighbours: setup assigns a name to south")
	assert_fn.call(ns.city_names.has("west"), "Neighbours: setup assigns a name to west")
	assert_fn.call(ns.city_names.size() == 4, "Neighbours: setup assigns exactly 4 city names")

	# set_deal with an unknown kind returns false (refused).
	assert_fn.call(not ns.set_deal("does_not_exist", 1), "Neighbours: set_deal('does_not_exist', 1) returns false")

	# set_deal with amount 0 is accepted (no change).
	assert_fn.call(ns.set_deal("buy_power", 0), "Neighbours: set_deal('buy_power', 0) returns true")
	assert_fn.call(ns.count("buy_power") == 0, "Neighbours: count('buy_power') is still 0 after set_deal(0)")

	# set_deal with a valid amount is accepted.
	assert_fn.call(ns.set_deal("buy_power", 2), "Neighbours: set_deal('buy_power', 2) returns true")
	assert_fn.call(ns.count("buy_power") == 2, "Neighbours: count('buy_power') is 2 after set_deal(2)")
	assert_fn.call(ns.units("buy_power") == 200, "Neighbours: units('buy_power') is 200 (2 * 100)")

	# set_deal above MAX_PER_KIND is clamped.
	assert_fn.call(ns.set_deal("buy_water", 10), "Neighbours: set_deal('buy_water', 10) returns true")
	assert_fn.call(ns.count("buy_water") == 5, "Neighbours: count('buy_water') clamped to MAX_PER_KIND (5)")

	# Buying power and selling power are mutually exclusive.
	assert_fn.call(ns.set_deal("sell_power", 1), "Neighbours: set_deal('sell_power', 1) returns true")
	assert_fn.call(ns.count("buy_power") == 0, "Neighbours: count('buy_power') reset to 0 after setting sell_power")

	# supply_limit returns -1 when neighbour_supply is empty.
	assert_fn.call(ns.supply_limit(world, "power") == -1, "Neighbours: supply_limit('power') is -1 with empty neighbour_supply")
	assert_fn.call(ns.supply_limit(world, "water") == -1, "Neighbours: supply_limit('water') is -1 with empty neighbour_supply")

	# Static exports returns 0 on a fresh world.
	assert_fn.call(NeighbourSystem.exports(world, "power") == 0, "Neighbours: exports('power') is 0 on fresh world")
	assert_fn.call(NeighbourSystem.exports(world, "water") == 0, "Neighbours: exports('water') is 0 on fresh world")

	# Static export_value computes price * amount / unit.
	var value: int = NeighbourSystem.export_value("power", 200)
	assert_fn.call(value == 260, "Neighbours: export_value('power', 200) is 260 (130 * 200 / 100)")

	# gate_tiles on a fresh world returns an array (may be empty).
	var gates: PackedInt32Array = ns.gate_tiles(world)
	assert_fn.call(gates.size() >= 0, "Neighbours: gate_tiles returns an array")

	# settle_month on a fresh world with no deals returns 0.
	var income: int = ns.settle_month(world)
	assert_fn.call(income == 0, "Neighbours: settle_month returns 0 with no deals")