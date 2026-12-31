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
const CONNECTION_KINDS: Array[String] = ["highway", "rail"]
const HIGHWAY_CONNECTION_BASE_COST: int = 2500
const HIGHWAY_CONNECTION_TILE_COST: int = 120
const HIGHWAY_CONNECTION_BRIDGE_COST: int = 240
const RAIL_CONNECTION_BASE_COST: int = 2000
const RAIL_CONNECTION_TILE_COST: int = 90
const RAIL_CONNECTION_BRIDGE_COST: int = 180
const CITY_ID: String = "player"
const TRADE_GOOD_TO_STOCK: Dictionary = {"coal": "coal", "oil": "oil", "ore": "ore", "food": "farmland"}
const NEIGHBOUR_BASE_STOCK: int = 100000
const NEIGHBOUR_BASE_CASH: int = 1000000

var city_names: Dictionary = {} # side -> name
var connected: Array[String] = []
## Sides with a road over the map edge, whoever lives there: the wider world still buys goods and sends people and visitors.
var roads_out: int = 0
var deals: Dictionary = {} # kind -> count
var offered_deals: Array[Dictionary] = [] # pending offers waiting for accept/decline
var trade_deals_state: Dictionary = {} # serialized TradeDeals state
var last_trade_deal_net: int = 0
var last_trade_deal_warnings: Array = []
var last_trade_deal_ended: Array = []
var _next_offer_id: int = 1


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
	for kind_v: Variant in deals.keys():
		total -= int(deals[kind_v]) * int((DEALS[kind_v] as Dictionary)["price"])
	total += _settle_resource_deals(world)
	return total


## Offers a standing resource trade deal with a connected neighbour. Returns the offer_id, or "" if invalid.
func offer_trade_deal(side: String, direction: String, good: String, amount: int, unit_price: int = 0, world: SimWorld = null) -> String:
	if not connected.has(side):
		return ""
	if direction != "buy" and direction != "sell":
		return ""
	if not TRADE_GOOD_TO_STOCK.has(good):
		return ""
	if amount <= 0 or amount > TradeDeals.MAX_DEAL_AMOUNT:
		return ""
	var stock_key: String = str(TRADE_GOOD_TO_STOCK[good])
	var price_val: int = unit_price
	if price_val <= 0:
		if world != null:
			price_val = maxi(1, roundi(world.deposits.market_price(world, stock_key)))
		else:
			price_val = maxi(1, roundi(float(ResourceSystem.BASE_PRICE.get(stock_key, 6.0))))
	var offer_id: String = "offer_%d" % _next_offer_id
	_next_offer_id += 1
	offered_deals.append({
		"offer_id": offer_id,
		"side": side,
		"city": str(city_names.get(side, side)),
		"direction": direction,
		"good": good,
		"amount": amount,
		"unit_price": mini(price_val, TradeDeals.MAX_UNIT_PRICE),
		"priority": 0,
	})
	return offer_id


## Accepts a pending offer and activates it as a monthly standing TradeDeals contract. Returns deal_id, or "" if invalid.
func accept_trade_deal(offer_id: String, world: SimWorld = null) -> String:
	var idx: int = -1
	for i: int in range(offered_deals.size()):
		if str((offered_deals[i] as Dictionary).get("offer_id", "")) == offer_id:
			idx = i
			break
	if idx < 0:
		return ""
	var offer: Dictionary = offered_deals[idx] as Dictionary
	var side: String = str(offer.get("side", ""))
	if not connected.has(side):
		return ""
	offered_deals.remove_at(idx)
	var td: TradeDeals = TradeDeals.from_dict(trade_deals_state)
	var direction: String = str(offer.get("direction", "sell"))
	var seller: String = CITY_ID if direction == "sell" else side
	var buyer: String = side if direction == "sell" else CITY_ID
	var deal_id: String = td.create_deal(seller, buyer, str(offer.get("good", "")), int(offer.get("amount", 0)), int(offer.get("priority", 0)))
	if deal_id == "":
		return ""
	trade_deals_state = td.to_dict()
	if world != null and world.deposits != null:
		world.deposits.ensure()
	return deal_id


func decline_trade_deal(offer_id: String) -> bool:
	for i: int in range(offered_deals.size()):
		if str((offered_deals[i] as Dictionary).get("offer_id", "")) == offer_id:
			offered_deals.remove_at(i)
			return true
	return false


func cancel_trade_deal(deal_id: String) -> bool:
	if trade_deals_state.is_empty():
		return false
	var td: TradeDeals = TradeDeals.from_dict(trade_deals_state)
	var ok: bool = td.cancel_deal(deal_id)
	if ok:
		trade_deals_state = td.to_dict()
	return ok


func active_trade_deals() -> Array[Dictionary]:
	if trade_deals_state.is_empty():
		return []
	return TradeDeals.from_dict(trade_deals_state).get_active_deals()


func _settle_resource_deals(world: SimWorld) -> int:
	last_trade_deal_net = 0
	last_trade_deal_warnings.clear()
	last_trade_deal_ended.clear()
	if trade_deals_state.is_empty():
		return 0
	var td: TradeDeals = TradeDeals.from_dict(trade_deals_state)
	if td.get_active_deals().is_empty():
		return 0
	var player_stock: Dictionary = {}
	var prices: Dictionary = {}
	for good_key_v: Variant in TRADE_GOOD_TO_STOCK.keys():
		var good_key: String = str(good_key_v)
		var stock_key: String = str(TRADE_GOOD_TO_STOCK[good_key])
		player_stock[good_key] = int(world.deposits.stock.get(stock_key, 0))
		prices[good_key] = maxi(1, roundi(world.deposits.price(world, stock_key)))
	var city_stocks: Dictionary = {CITY_ID: player_stock}
	var start_cash: int = maxi(0, world.funds)
	var city_money: Dictionary = {CITY_ID: start_cash}
	for side: String in connected:
		var ns: Dictionary = {}
		for good_key_v: Variant in TRADE_GOOD_TO_STOCK.keys():
			ns[str(good_key_v)] = NEIGHBOUR_BASE_STOCK
		city_stocks[side] = ns
		city_money[side] = NEIGHBOUR_BASE_CASH
	var report: Dictionary = td.step_month(city_stocks, city_money, prices)
	var updated_player_stock: Dictionary = city_stocks[CITY_ID] as Dictionary
	for good_key_v: Variant in TRADE_GOOD_TO_STOCK.keys():
		var good_key: String = str(good_key_v)
		var stock_key: String = str(TRADE_GOOD_TO_STOCK[good_key])
		world.deposits.stock[stock_key] = clampi(int(updated_player_stock.get(good_key, 0)), 0, ResourceSystem.STORE_CAP)
	trade_deals_state = td.to_dict()
	last_trade_deal_warnings = (report.get("warnings", []) as Array).duplicate(true)
	last_trade_deal_ended = (report.get("ended", []) as Array).duplicate(true)
	last_trade_deal_net = int(city_money.get(CITY_ID, start_cash)) - start_cash
	return last_trade_deal_net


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


## True if `side` already has a connection of `kind` ("highway" or "rail") reaching the map edge.
func has_edge_connection(world: SimWorld, kind: String, side: String) -> bool:
	if world == null or not SIDES.has(side):
		return false
	if kind == "rail":
		for r: Dictionary in world.transit.external_rails:
			if str(r.get("side", "")) == side:
				return true
		return false
	if kind == "highway":
		var w: int = world.width
		var h: int = world.height
		for t_v: Variant in world.road_graph.road_tiles.keys():
			var t: Vector2i = t_v as Vector2i
			if str(world.road_graph.road_tiles[t]) != "highway":
				continue
			if (side == "north" and t.y == 0) or (side == "south" and t.y == h - 1) or (side == "west" and t.x == 0) or (side == "east" and t.x == w - 1):
				return true
	return false


## Plans a new highway or railway connection from `side` without mutating the city or spending money.
## Returns {"ok", "can_afford", "kind", "side", "path", "price", "bridges", "problem"}.
func preview_connection(world: SimWorld, kind: String, side: String) -> Dictionary:
	var empty: Dictionary = {"ok": false, "can_afford": false, "kind": kind, "side": side, "path": [] as Array[Vector2i], "price": 0, "bridges": 0, "problem": ""}
	if world == null:
		empty["problem"] = "No city loaded"
		return empty
	if not CONNECTION_KINDS.has(kind):
		empty["problem"] = "Choose a highway or a railway"
		return empty
	if not SIDES.has(side):
		empty["problem"] = "There is no such side"
		return empty
	if has_edge_connection(world, kind, side):
		var label: String = "highway" if kind == "highway" else "railway"
		empty["problem"] = "There is already a %s on the %s edge" % [label, side]
		return empty

	var forbidden: Dictionary = _connection_forbidden(world, kind)
	var target: Vector2i = _pick_connection_target(world, side, forbidden)
	if target.x < 0:
		empty["problem"] = "No clear land to bring a connection into the city"
		return empty
	var entry: Vector2i = CityStart.pick_edge_entry_on_side(world, side, target, forbidden)
	if forbidden.has(entry):
		empty["problem"] = "No clear place on the %s edge" % side
		return empty
	var path: Array[Vector2i] = CityStart.route_corridor(world, entry, target, forbidden)
	if path.size() < 2:
		empty["problem"] = "No clear route from the %s edge" % side
		return empty
	for t: Vector2i in path:
		if forbidden.has(t):
			empty["problem"] = "Buildings or tracks block the route from the %s edge" % side
			return empty

	var bridges: int = 0
	for t: Vector2i in path:
		if world.terrain.is_water_tile(t.x, t.y):
			bridges += 1
	var price: int = (HIGHWAY_CONNECTION_BASE_COST + path.size() * HIGHWAY_CONNECTION_TILE_COST + bridges * HIGHWAY_CONNECTION_BRIDGE_COST) if kind == "highway" else (RAIL_CONNECTION_BASE_COST + path.size() * RAIL_CONNECTION_TILE_COST + bridges * RAIL_CONNECTION_BRIDGE_COST)
	var can_afford: bool = world.cheats.unlimited_money or world.funds >= price
	var problem: String = "" if can_afford else "You do not have enough money"
	return {
		"ok": can_afford,
		"can_afford": can_afford,
		"kind": kind,
		"side": side,
		"path": path,
		"price": price,
		"bridges": bridges,
		"problem": problem,
	}


## Pays for and builds the previewed highway or railway connection from `side`.
func buy_connection(world: SimWorld, kind: String, side: String) -> Dictionary:
	var plan: Dictionary = preview_connection(world, kind, side)
	if not bool(plan["ok"]):
		if world != null:
			world.last_action_error = str(plan["problem"])
		return plan
	var price: int = int(plan["price"])
	if not world.cheats.unlimited_money:
		world.funds -= price
	var path: Array[Vector2i] = plan["path"] as Array[Vector2i]
	if kind == "highway":
		CityStart.place_highway_corridor(world, path, false)
	else:
		for t: Vector2i in path:
			world.wide.set_forest(t, false)
		world.transit.add_external_rail(side, path, false)
	refresh_connections(world)
	return plan


static func _connection_forbidden(world: SimWorld, kind: String) -> Dictionary:
	var forbidden: Dictionary = {}
	for t_v: Variant in world.road_graph.extras.historic.keys():
		forbidden[t_v as Vector2i] = true
	for r: Dictionary in world.transit.external_rails:
		for t_v: Variant in (r.get("path", []) as Array):
			forbidden[t_v as Vector2i] = true
	if kind == "rail":
		for t_v: Variant in world.road_graph.road_tiles.keys():
			forbidden[t_v as Vector2i] = true
	for b_v: Variant in world.buildings.values():
		var b: Dictionary = b_v as Dictionary
		var o: Vector2i = b["origin"] as Vector2i
		var sz: Vector2i = b["size"] as Vector2i
		for dy: int in range(sz.y):
			for dx: int in range(sz.x):
				forbidden[o + Vector2i(dx, dy)] = true
	for s_v: Variant in world.services.service_buildings.values():
		var s: Dictionary = s_v as Dictionary
		var o: Vector2i = s["origin"] as Vector2i
		var sz: Vector2i = s["size"] as Vector2i
		for dy: int in range(sz.y):
			for dx: int in range(sz.x):
				forbidden[o + Vector2i(dx, dy)] = true
	for u_v: Variant in world.utilities.utility_buildings.values():
		var u: Dictionary = u_v as Dictionary
		var o: Vector2i = u["origin"] as Vector2i
		var sz: Vector2i = u["size"] as Vector2i
		for dy: int in range(sz.y):
			for dx: int in range(sz.x):
				forbidden[o + Vector2i(dx, dy)] = true
	return forbidden


static func _pick_connection_target(world: SimWorld, side: String, forbidden: Dictionary) -> Vector2i:
	var site: Vector2i = CityStart.pick_town_site(world)
	# Aim slightly toward the chosen edge from the town site so new connections stay light and direct.
	var inward_x: int = clampi(site.x + (-world.width / 6 if side == "west" else (world.width / 6 if side == "east" else 0)), 4, world.width - 5)
	var inward_y: int = clampi(site.y + (-world.height / 6 if side == "north" else (world.height / 6 if side == "south" else 0)), 4, world.height - 5)
	var anchor: Vector2i = Vector2i(inward_x, inward_y)
	for r: int in range(0, 14):
		for dy: int in range(-r, r + 1):
			for dx: int in range(-r, r + 1):
				if r > 0 and absi(dx) != r and absi(dy) != r:
					continue
				var t: Vector2i = anchor + Vector2i(dx, dy)
				if t.x < 3 or t.y < 3 or t.x >= world.width - 3 or t.y >= world.height - 3:
					continue
				if forbidden.has(t) or world.terrain.is_water_tile(t.x, t.y):
					continue
				return t
	return Vector2i(-1, -1)
