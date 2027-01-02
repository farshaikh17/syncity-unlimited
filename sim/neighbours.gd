# NOT RUN — statically verified against branch claude/final; not executed in Godot.
# Project path: res://sim/neighbours.gd
class_name NeighbourSystem
extends RefCounted
## The four cities around the map. A road to the map edge connects you to one of them: more trade,
## standing resource deals (floating or fixed-price) with real freight delivery checks, and deals
## to buy or sell power and water, or to send garbage away.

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
const OFFER_EXPIRY_MONTHS: int = 4
const MAX_PENDING_OFFERS: int = 4
const DEFAULT_PROFILES: Array[Dictionary] = [
	{"id": "industrial_basin", "wants": ["coal", "ore"], "sells": ["oil"], "price_bias": 1.05},
	{"id": "coastal_port", "wants": ["food", "oil"], "sells": ["coal", "ore"], "price_bias": 1.02},
	{"id": "metro_market", "wants": ["food", "coal"], "sells": ["ore"], "price_bias": 1.06},
	{"id": "valley_refinery", "wants": ["oil", "ore"], "sells": ["food", "coal"], "price_bias": 0.98},
]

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
var last_trade_deal_deliveries: Array = []
var last_trade_traffic_report: Dictionary = {}
var _next_offer_id: int = 1


func setup(seed_value: int) -> void:
	var pool: Array[String] = NAMES.duplicate()
	for i: int in range(SIDES.size()):
		var pick: int = absi(hash(seed_value * 31 + i * 977)) % pool.size()
		city_names[SIDES[i]] = pool[pick]
		pool.remove_at(pick)


## Deterministic trade specialty for a neighbour side based on its assigned city name.
func neighbour_profile(side: String) -> Dictionary:
	var cname: String = str(city_names.get(side, side))
	var idx: int = absi(hash(cname)) % DEFAULT_PROFILES.size()
	var base: Dictionary = DEFAULT_PROFILES[idx] as Dictionary
	return {
		"side": side,
		"city": cname,
		"profile_id": str(base["id"]),
		"wants": (base["wants"] as Array).duplicate(),
		"sells": (base["sells"] as Array).duplicate(),
		"price_bias": float(base["price_bias"]),
	}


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


## Road tiles touching a specific cardinal edge ("north", "east", "south", "west").
func side_gate_tiles(world: SimWorld, side: String) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if world == null or not SIDES.has(side):
		return out
	var road_b: PackedByteArray = world.road_graph.tile_layer.raw_bytes()
	var w: int = world.width
	var h: int = world.height
	if side == "north":
		for x: int in range(w):
			if road_b[x] != 0:
				out.append(Vector2i(x, 0))
	elif side == "south":
		for x: int in range(w):
			if road_b[(h - 1) * w + x] != 0:
				out.append(Vector2i(x, h - 1))
	elif side == "west":
		for y: int in range(h):
			if road_b[y * w] != 0:
				out.append(Vector2i(0, y))
	elif side == "east":
		for y: int in range(h):
			if road_b[y * w + w - 1] != 0:
				out.append(Vector2i(w - 1, y))
	return out


## True if `side` has an external railway or a train/highspeed line reaching the map border.
func side_has_rail(world: SimWorld, side: String) -> bool:
	if world == null:
		return false
	if has_edge_connection(world, "rail", side):
		return true
	for id_v: Variant in world.transit.lines_next_door(world):
		var line: Dictionary = world.transit.lines.get(id_v, {}) as Dictionary
		if str(line.get("mode", "")) in ["train", "highspeed"]:
			return true
	return false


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
func offer_trade_deal(side: String, direction: String, good: String, amount: int, unit_price: int = 0, world: SimWorld = null, locked: bool = false, expires_month: int = -1) -> String:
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
		"locked": locked,
		"expires_month": expires_month,
		"priority": 0,
	})
	return offer_id


## Deterministically expires stale offers and generates fresh neighbour trade proposals based on
## connected cities, their specialties, city stock/output, and moving TradePrices.
func generate_monthly_offers(world: SimWorld, max_offers: int = MAX_PENDING_OFFERS) -> Array[Dictionary]:
	var created: Array[Dictionary] = []
	if world == null or connected.is_empty():
		return created
	var now_m: int = world.month_count
	for i: int in range(offered_deals.size() - 1, -1, -1):
		var exp: int = int((offered_deals[i] as Dictionary).get("expires_month", -1))
		if exp > 0 and now_m >= exp:
			offered_deals.remove_at(i)
	if offered_deals.size() >= max_offers:
		return created
	var existing_pairs: Dictionary = {}
	for o: Dictionary in offered_deals:
		existing_pairs["%s:%s:%s" % [str(o.get("side", "")), str(o.get("direction", "")), str(o.get("good", ""))]] = true
	for d: Dictionary in active_trade_deals():
		var s_id: String = str(d.get("seller_id", ""))
		var b_id: String = str(d.get("buyer_id", ""))
		var g_id: String = str(d.get("good", ""))
		if s_id == CITY_ID:
			existing_pairs["%s:sell:%s" % [b_id, g_id]] = true
		elif b_id == CITY_ID:
			existing_pairs["%s:buy:%s" % [s_id, g_id]] = true

	var cap: int = maxi(1, max_offers)
	for side_idx: int in range(connected.size()):
		if offered_deals.size() >= cap:
			break
		var side: String = connected[side_idx]
		var prof: Dictionary = neighbour_profile(side)
		var wants: Array = prof["wants"] as Array
		var sells: Array = prof["sells"] as Array
		var bias: float = float(prof["price_bias"])
		var roll: int = absi(hash([world.seed_value, now_m, side, 71]))
		var direction: String = "sell"
		var chosen_good: String = str(wants[roll % wants.size()]) if not wants.is_empty() else "coal"
		# Prefer buying from the player when the player has stock; otherwise offer to sell what the neighbour supplies.
		var chosen_stock_key: String = str(TRADE_GOOD_TO_STOCK.get(chosen_good, "coal"))
		var player_have: int = int(world.deposits.stock.get(chosen_stock_key, 0))
		if player_have < 40 and not sells.is_empty() and (roll % 2 == 1):
			direction = "buy"
			chosen_good = str(sells[roll % sells.size()])
			chosen_stock_key = str(TRADE_GOOD_TO_STOCK.get(chosen_good, "coal"))
		var pair_key: String = "%s:%s:%s" % [side, direction, chosen_good]
		if existing_pairs.has(pair_key):
			continue
		var base_amt: int = 40 + (roll % 6) * 20
		if direction == "sell" and player_have > 80:
			base_amt = clampi(int(player_have / 3), 40, 300)
		var spot: float = world.deposits.price(world, chosen_stock_key)
		var spread: float = (1.06 if direction == "sell" else 0.94) * bias
		var offer_price: int = maxi(1, roundi(spot * spread))
		var is_locked: bool = (roll % 3) != 0
		var oid: String = offer_trade_deal(side, direction, chosen_good, base_amt, offer_price, world, is_locked, now_m + OFFER_EXPIRY_MONTHS)
		if oid != "":
			existing_pairs[pair_key] = true
			created.append((offered_deals[offered_deals.size() - 1] as Dictionary).duplicate())
	return created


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
	var locked_price: int = int(offer.get("unit_price", 0)) if bool(offer.get("locked", false)) else 0
	var deal_id: String = td.create_deal(seller, buyer, str(offer.get("good", "")), int(offer.get("amount", 0)), int(offer.get("priority", 0)), locked_price)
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


## Read-only actual settled resource contract rows for the trade screen. Empty until
## a settlement is recorded; do not turn unmeasured contracts into zero deliveries.
func resource_delivery_rows() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for value: Variant in last_trade_deal_deliveries:
		if not value is Dictionary:
			continue
		var delivery: Dictionary = value as Dictionary
		var seller: String = str(delivery.get("seller_id", ""))
		var buyer: String = str(delivery.get("buyer_id", ""))
		if seller != CITY_ID and buyer != CITY_ID:
			continue
		var exporting: bool = seller == CITY_ID
		var side: String = buyer if exporting else seller
		var row: Dictionary = delivery.duplicate(true)
		row["direction"] = "Export" if exporting else "Import"
		row["neighbour"] = str(city_names.get(side, side))
		rows.append(row)
	return rows


func _settle_resource_deals(world: SimWorld) -> int:
	last_trade_deal_net = 0
	last_trade_deal_warnings.clear()
	last_trade_deal_ended.clear()
	last_trade_deal_deliveries.clear()
	last_trade_traffic_report.clear()
	if trade_deals_state.is_empty():
		return 0
	var td: TradeDeals = TradeDeals.from_dict(trade_deals_state)
	var active: Array[Dictionary] = td.get_active_deals()
	if active.is_empty():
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
	var traffic_eval: Dictionary = Freight.deal_delivery_ratios(world, active)
	var ratios: Dictionary = traffic_eval.get("ratios", {}) as Dictionary
	var report: Dictionary = td.step_month(city_stocks, city_money, prices, ratios)
	var updated_player_stock: Dictionary = city_stocks[CITY_ID] as Dictionary
	for good_key_v: Variant in TRADE_GOOD_TO_STOCK.keys():
		var good_key: String = str(good_key_v)
		var stock_key: String = str(TRADE_GOOD_TO_STOCK[good_key])
		world.deposits.stock[stock_key] = clampi(int(updated_player_stock.get(good_key, 0)), 0, ResourceSystem.STORE_CAP)
	# Feed settled deal volumes into TradePrices so large neighbour deals visibly move prices too.
	var sold_drift: Dictionary = {}
	var wanted_drift: Dictionary = {}
	for del_v: Variant in (report.get("deliveries", []) as Array):
		var del: Dictionary = del_v as Dictionary
		var g: String = str(del.get("good", ""))
		var amt: int = int(del.get("delivered", 0))
		if amt <= 0 or not TRADE_GOOD_TO_STOCK.has(g):
			continue
		if str(del.get("seller_id", "")) == CITY_ID:
			sold_drift[g] = float(sold_drift.get(g, 0.0)) + float(amt)
		elif str(del.get("buyer_id", "")) == CITY_ID:
			wanted_drift[g] = float(wanted_drift.get(g, 0.0)) + float(amt)
	if not sold_drift.is_empty() or not wanted_drift.is_empty():
		world.deposits.drift.step_month(sold_drift, wanted_drift)
	trade_deals_state = td.to_dict()
	last_trade_deal_deliveries = (report.get("deliveries", []) as Array).duplicate(true)
	last_trade_deal_warnings = (report.get("warnings", []) as Array).duplicate(true)
	last_trade_deal_ended = (report.get("ended", []) as Array).duplicate(true)
	last_trade_traffic_report = traffic_eval.duplicate(true)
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
