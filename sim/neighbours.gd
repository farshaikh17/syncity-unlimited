class_name NeighbourSystem
extends RefCounted
## The four cities around the map. A road to the map edge connects you to one of them: more trade, and deals to buy or sell
## power and water, or to send garbage away.

const SIDES: Array[String] = ["north", "east", "south", "west"]
const NAMES: Array[String] = ["Millbrook", "Harlow Bay", "Eastmere", "Copperfield", "Lindenau", "Port Avery", "Ashdown", "Greyfell", "Saltmarsh", "Rosedale", "Kestrel Point", "Winterbourne"]
## kind -> price per unit and month (positive: you pay, negative: you earn), and the size of one deal.
const DEALS: Dictionary = {
	"buy_power": {"label": "Buy power", "unit": 100, "price": 130, "text": "100 power from next door"},
	"sell_power": {"label": "Sell power", "unit": 100, "price": -75, "text": "Sells 100 of your spare power"},
	"buy_water": {"label": "Buy water", "unit": 100, "price": 90, "text": "100 water from next door"},
	"sell_water": {"label": "Sell water", "unit": 100, "price": -45, "text": "Sells 100 of your spare water"},
	"export_garbage": {"label": "Send garbage away", "unit": 40, "price": 160, "text": "They take 40 loads a month"},
}
const MAX_PER_KIND: int = 5

var city_names: Dictionary = {} # side -> name
var connected: Array[String] = []
## Sides with a road over the map edge, whoever lives there: the wider world still buys goods and sends people and visitors.
var roads_out: int = 0
var deals: Dictionary = {} # kind -> count
var exports_wanted: Array[String] = []
var imports_offered: Array[String] = []


func setup(seed_value: int) -> void:
	var pool: Array[String] = NAMES.duplicate()
	for i: int in range(SIDES.size()):
		var pick: int = absi(hash(seed_value * 31 + i * 977)) % pool.size()
		city_names[SIDES[i]] = pool[pick]
		pool.remove_at(pick)


## Which sides have a road running to the map edge, and somebody living behind it.
func refresh_connections(world: SimWorld) -> void:
	connected.clear()
	var road_b: PackedByteArray = world.road_graph.tile_layer.raw_bytes()
	var w: int = world.width
	var h: int = world.height
	var hit: Dictionary = {}
	for x: int in range(w):
		if road_b[x] != 0:
			hit["north"] = true
		if road_b[(h - 1) * w + x] != 0:
			hit["south"] = true
	for y: int in range(h):
		if road_b[y * w] != 0:
			hit["west"] = true
		if road_b[y * w + w - 1] != 0:
			hit["east"] = true
	for side: String in SIDES:
		if hit.has(side) and not world.wide.empty_sides.has(side):
			connected.append(side)
	roads_out = hit.size()
	if connected.is_empty():
		deals.clear()


func gate_tiles(world: SimWorld) -> PackedInt32Array:
	var out: PackedInt32Array = PackedInt32Array()
	var road_b: PackedByteArray = world.road_graph.tile_layer.raw_bytes()
	var w: int = world.width
	var h: int = world.height
	for x: int in range(w):
		for i: int in [x, (h - 1) * w + x]:
			if road_b[i] != 0:
				out.append(i)
	for y: int in range(h):
		for i: int in [y * w, y * w + w - 1]:
			if road_b[i] != 0:
				out.append(i)
	return out


func count(kind: String) -> int:
	return int(deals.get(kind, 0))


func units(kind: String) -> int:
	return count(kind) * int((DEALS[kind] as Dictionary)["unit"])


## Most power or water ("power" / "water") the cities you are connected to can really sell you. -1 means no limit (a city that
## is not part of a region). Where the region ends nobody lives, so nobody sells.
func supply_limit(world: SimWorld, what: String) -> int:
	var by_side: Dictionary = world.wide.neighbour_supply
	if by_side.is_empty():
		return -1
	var total: int = 0
	for side: String in connected:
		total += int((by_side.get(side, {}) as Dictionary).get(what, 0))
	return total


func set_deal(kind: String, amount: int, world: SimWorld = null) -> bool:
	if not DEALS.has(kind) or connected.is_empty():
		return false
	var wanted: int = clampi(amount, 0, MAX_PER_KIND)
	# You can only sell what you really have left over.
	if world != null and wanted > count(kind) and (kind == "sell_power" or kind == "sell_water"):
		var source: String = "power_plant" if kind == "sell_power" else "water_source"
		var extra_units: int = (wanted - count(kind)) * int((DEALS[kind] as Dictionary)["unit"])
		if real_spare(world, source) < extra_units:
			return false
	# And you can only buy what the cities next door really have to spare.
	if world != null and wanted > count(kind) and (kind == "buy_power" or kind == "buy_water"):
		var cap: int = supply_limit(world, kind.trim_prefix("buy_"))
		if cap >= 0 and wanted * int((DEALS[kind] as Dictionary)["unit"]) > cap:
			return false
	deals[kind] = wanted
	# Buying and selling the same thing at once would only cost money.
	var opposite: String = kind.replace("buy_", "sell_") if kind.begins_with("buy_") else kind.replace("sell_", "buy_")
	if int(deals[kind]) > 0 and opposite != kind:
		deals[opposite] = 0
	return true


## Money from deals this month: positive when the city earns. Deals you can no longer supply end by themselves.
func settle_month(world: SimWorld) -> int:
	if connected.is_empty():
		return 0
	while count("sell_power") > 0 and real_spare(world, "power_plant") < 0:
		deals["sell_power"] = count("sell_power") - 1
		world.utilities.dirty = true
	while count("sell_water") > 0 and real_spare(world, "water_source") < 0:
		deals["sell_water"] = count("sell_water") - 1
		world.utilities.dirty = true
	for what: String in ["power", "water"]:
		var cap: int = supply_limit(world, what)
		while cap >= 0 and count("buy_" + what) > 0 and units("buy_" + what) > cap:
			deals["buy_" + what] = count("buy_" + what) - 1
			world.utilities.dirty = true
	# What the player's other cities buy here goes on only while this city has it to spare.
	for what: String in ["power", "water"]:
		var most: int = maxi(0, own_spare(world, "power_plant" if what == "power" else "water_source"))
		if exports(world, what) > most:
			world.wide.region_exports[what] = most
			world.utilities.dirty = true
	var total: int = export_value("power", exports(world, "power")) + export_value("water", exports(world, "water"))
	var exp_mult: float = StartingCities.get_export_income_mult(world)
	if exp_mult != 1.0 and total > 0:
		total = roundi(float(total) * exp_mult)
	for kind_v: Variant in deals.keys():
		var p: int = int((DEALS[kind_v] as Dictionary)["price"])
		if p < 0 and exp_mult != 1.0:
			total -= roundi(float(int(deals[kind_v]) * p) * exp_mult)
		else:
			total -= int(deals[kind_v]) * p
	return total


## What the plants really make, plus what is bought, minus what is already sold, minus what the city uses. Unlike the balance's
## supply this can go below zero, so a city without plants can't sell power it doesn't have.
func real_spare(world: SimWorld, kind: String) -> int:
	var made: int = 0
	for u_v: Variant in world.utilities.utility_buildings.values():
		if str((u_v as Dictionary)["kind"]) == kind:
			made += world.utilities.plant_output(u_v as Dictionary, world)
	var what: String = "power" if kind == "power_plant" else "water"
	var b: Dictionary = world.utilities.get_balance(world, kind)
	return made + units("buy_" + what) - units("sell_" + what) - exports(world, what) - int(b["use"])


## What this city can sell to the player's other cities: only what its own plants make, never what it buys itself.
func own_spare(world: SimWorld, kind: String) -> int:
	var what: String = "power" if kind == "power_plant" else "water"
	if world.cheats.unlimited_power if what == "power" else world.cheats.unlimited_water:
		return 100000
	return real_spare(world, kind) - units("buy_" + what) + exports(world, what)


## Power or water that the player's other cities take from this one every month.
static func exports(world: SimWorld, what: String) -> int:
	return int(world.wide.region_exports.get(what, 0))


## What a sister city pays a month for this much: the same price it would pay anyone.
static func export_value(what: String, amount: int) -> int:
	var deal: Dictionary = DEALS["buy_" + what] as Dictionary
	return roundi(float(amount) * float(int(deal["price"])) / float(int(deal["unit"])))


func _spare(world: SimWorld, kind: String) -> int:
	var b: Dictionary = world.utilities.get_balance(world, kind)
	return int(b["supply"]) - int(b["use"])
