class_name ResourceSystem
extends RefCounted
## Natural resources in the ground: coal, oil, ore and farmland. Each map hides deposits (how rich depends on the plot in the
## region), the player puts mines, wells and farms on them, the output piles up in stock, coal and oil plants burn their own
## stock instead of buying fuel, and the rest is sold to the neighbours. Pure simulation: no rendering.
## Deposits are made on first use, so worlds that never look at them cost nothing.

signal changed(rect: Rect2i)
## Something the player should hear about: a mine that ran dry, a plant that stands idle. `key` stops the same warning coming every month.
signal warning(key: String, text: String)

const KINDS: Array[String] = ["coal", "oil", "ore", "farmland"]
## Everything that can sit in stock: the four deposits plus gas, which comes out of oil wells as a by-product.
const STOCKS: Array[String] = ["coal", "oil", "ore", "farmland", "gas", "steel", "plastics", "electronics", "fuel"]
## Made in processing plants from the raw stocks (see "recipe" in data/utilities.json). The futuristic buildings are built from them.
const GOODS: Array[String] = ["steel", "plastics", "electronics"]
## Refined stock that ordinary factories use as well: sold above a small reserve, never a new requirement to build.
const REFINED: Array[String] = GOODS + ["fuel"]
const GAS_SHARE: float = 0.3
const BUY_MARKUP: float = 1.5
const MAX_AMOUNT: int = 255
const STORE_CAP: int = 4000
const CATCHMENT: int = 2
const MIN_CATCH_TOTAL: int = 60
const SELL_MODES: Array[String] = ["off", "reserve", "all"]
const RESERVE: int = 150
## What one unit is called in the stock list.
const PRODUCT: Dictionary = {"coal": "coal", "oil": "oil", "ore": "ore", "farmland": "crops", "gas": "gas", "steel": "steel", "plastics": "plastics", "electronics": "electronics", "fuel": "fuel"}
const BASE_PRICE: Dictionary = {"coal": 6.0, "oil": 14.0, "ore": 9.0, "farmland": 4.0, "gas": 8.0, "steel": 22.0, "plastics": 20.0, "electronics": 55.0, "fuel": 16.0}
## Plants that need fuel: stock kind and units burnt per month for each unit of capacity. Own stock is used first; what is
## missing is bought at once at BUY_MARKUP times the market price.
const FUEL: Dictionary = {
	"coal_plant": {"kind": "coal", "per_capacity": 0.05},
	"oil_plant": {"kind": "oil", "per_capacity": 0.033},
	"gas_plant": {"kind": "gas", "per_capacity": 0.02},
}

var _terrain: TerrainMap
var _width: int = 0
var _height: int = 0
var _seed: int = 0
var layers: Dictionary = {} # kind -> PackedByteArray, units left in each tile
var stock: Dictionary = {}
var sell_mode: Dictionary = {}
var made_last: Dictionary = {}
var sold_last: Dictionary = {}
var _pending_deal_sold: Dictionary = {}
var _pending_deal_wanted: Dictionary = {}
var drift: TradePrices = TradePrices.new() ## Prices fall when the city floods a market and rise when it sells little
## Stock kinds whose price drifts, and their names in TradePrices.
const DRIFTS: Dictionary = {"coal": "coal", "oil": "oil", "ore": "ore", "farmland": "food"}
var income_last: int = 0
var supply_saved_last: int = 0 # money factories saved by using our own steel, plastics and fuel instead of importing
var fuel_saved_last: int = 0
const CARGO_TYPES: Dictionary = {
	"coal": "bulk", "ore": "bulk", "gas": "bulk", "steel": "bulk",
	"farmland": "perishable",
	"oil": "standard", "plastics": "standard", "electronics": "standard", "fuel": "standard",
}
var fuel_bought_last: int = 0
# Actual automatic plant purchases by product in the last settlement; absent on old saves.
var fuel_units_last: Dictionary = {}
var fuel_cost_last: Dictionary = {}
var fuel_records_available: bool = false
var upkeep_last: int = 0
var trade_jam_loss_last: int = 0 # money lost last month when export trucks or trains were delayed by jams
var trade_truck_trips_last: int = 0 # daily export truck trips last month
var trade_train_trips_last: int = 0 # daily export train trips last month
var trade_blockers_last: Array = [] # blocker dicts from TradeTraffic for the latest month
var richness: Dictionary = {} # kind -> 0..3, set before first use to override the seed's own luck
var _generated: bool = false
var _warned: Dictionary = {} # key -> month it was last said
const WARN_EVERY_MONTHS: int = 12


func setup(world: SimWorld) -> void:
	_terrain = world.terrain
	_width = world.width
	_height = world.height
	_seed = world.seed_value
	for k: String in STOCKS:
		stock[k] = 0
		# Finished goods are sold above a small reserve from the start, or the plants fill the store and stop; raw stuff is kept.
		sell_mode[k] = "reserve" if REFINED.has(k) else "off"
		made_last[k] = 0
		sold_last[k] = 0


## How rich a map with this seed is in each kind, 0 (none) to 3 (very rich). Region plots use the same function, so the region
## screen can show what a plot holds before the player founds a city there.
static func richness_for_seed(plot_seed: int) -> Dictionary:
	var out: Dictionary = {}
	var best: int = 0
	for i: int in range(KINDS.size()):
		var h: int = absi(hash([plot_seed, i, 31337]))
		var level: int = h % 4
		out[KINDS[i]] = level
		best = maxi(best, level)
	if best < 2:
		out[KINDS[absi(hash([plot_seed, 7])) % KINDS.size()]] = 2
	return out


func has_layers() -> bool:
	return _generated


func ensure() -> void:
	if _generated or _terrain == null:
		return
	_generated = true
	var rich: Dictionary = richness if not richness.is_empty() else richness_for_seed(_seed)
	var max_rel: float = 0.001
	for y: int in range(_height):
		for x: int in range(_width):
			max_rel = maxf(max_rel, _terrain.get_tile_height(x, y) - _terrain.sea_level)
	for i: int in range(KINDS.size()):
		var kind: String = KINDS[i]
		var arr: PackedByteArray = PackedByteArray()
		arr.resize(_width * _height)
		var level: int = int(rich.get(kind, 0))
		if level > 0:
			_fill(kind, i, level, arr, max_rel)
		layers[kind] = arr


func _fill(kind: String, index: int, level: int, arr: PackedByteArray, max_rel: float) -> void:
	var noise: FastNoiseLite = FastNoiseLite.new()
	noise.seed = _seed * 13 + index * 7919 + 5
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	noise.frequency = 0.03 if kind != "farmland" else 0.012
	noise.fractal_octaves = 2
	var thr: float = [0.0, 0.72, 0.62, 0.52][level] if kind != "farmland" else [0.0, 0.40, 0.25, 0.10][level]
	for y: int in range(_height):
		for x: int in range(_width):
			if _terrain.is_water_tile(x, y):
				continue
			var rel: float = _terrain.get_tile_height(x, y) - _terrain.sea_level
			if (kind == "coal" or kind == "ore") and rel < max_rel * 0.25:
				continue
			if kind == "farmland" and _slope(x, y) > 1.2:
				continue
			var n: float = noise.get_noise_2d(float(x), float(y))
			if n <= thr:
				continue
			arr[y * _width + x] = clampi(40 + roundi(clampf((n - thr) / 0.28, 0.0, 1.0) * 160.0), 0, MAX_AMOUNT)


func _slope(x: int, y: int) -> float:
	var a: float = _terrain.get_corner_height(x, y)
	var hi: float = a
	var lo: float = a
	for c: Vector2i in [Vector2i(x + 1, y), Vector2i(x, y + 1), Vector2i(x + 1, y + 1)]:
		var v: float = _terrain.get_corner_height(c.x, c.y)
		hi = maxf(hi, v)
		lo = minf(lo, v)
	return hi - lo


func amount(kind: String, tile: Vector2i) -> float:
	ensure()
	if not layers.has(kind) or tile.x < 0 or tile.y < 0 or tile.x >= _width or tile.y >= _height:
		return 0.0
	return float((layers[kind] as PackedByteArray)[tile.y * _width + tile.x])


func total(kind: String) -> int:
	ensure()
	var n: int = 0
	for v: int in (layers[kind] as PackedByteArray):
		n += v
	return n


## Puts back what the ground held at the start. Whatever is richer now stays as it is.
func refill() -> void:
	ensure()
	var used: Dictionary = layers
	layers = {}
	_generated = false
	ensure()
	for kind: String in KINDS:
		var arr: PackedByteArray = layers[kind] as PackedByteArray
		var now: PackedByteArray = used[kind] as PackedByteArray
		for i: int in range(arr.size()):
			if now[i] > arr[i]:
				arr[i] = now[i]
		layers[kind] = arr
	changed.emit(Rect2i(0, 0, _width, _height))


## Adds `amt` units to every land tile within `radius` of `tile` (a negative amount takes them away). False when nothing could
## change: unknown kind, outside the map, or only water.
func paint(kind: String, tile: Vector2i, radius: int, amt: float) -> bool:
	if not KINDS.has(kind) or tile.x < 0 or tile.y < 0 or tile.x >= _width or tile.y >= _height:
		return false
	ensure()
	var arr: PackedByteArray = layers[kind] as PackedByteArray
	var r: int = maxi(0, radius)
	var changed_any: bool = false
	var rect: Rect2i = Rect2i(tile.x, tile.y, 1, 1)
	for y: int in range(maxi(0, tile.y - r), mini(_height, tile.y + r + 1)):
		for x: int in range(maxi(0, tile.x - r), mini(_width, tile.x + r + 1)):
			if (x - tile.x) * (x - tile.x) + (y - tile.y) * (y - tile.y) > r * r + r:
				continue
			if _terrain.is_water_tile(x, y):
				continue
			var idx: int = y * _width + x
			var now: int = clampi(int(arr[idx]) + roundi(amt), 0, MAX_AMOUNT)
			if now != int(arr[idx]):
				arr[idx] = now
				changed_any = true
				rect = rect.expand(Vector2i(x, y)).expand(Vector2i(x + 1, y + 1))
	if changed_any:
		layers[kind] = arr
		changed.emit(rect)
	return changed_any


func catchment(origin: Vector2i, size: Vector2i, further: int = 0) -> Rect2i:
	return Rect2i(origin, size).grow(CATCHMENT + further).intersection(Rect2i(0, 0, _width, _height))


func catchment_total(kind: String, origin: Vector2i, size: Vector2i, further: int = 0) -> int:
	ensure()
	if not layers.has(kind):
		return 0
	var arr: PackedByteArray = layers[kind] as PackedByteArray
	var n: int = 0
	var rect: Rect2i = catchment(origin, size, further)
	for y: int in range(rect.position.y, rect.end.y):
		for x: int in range(rect.position.x, rect.end.x):
			n += int(arr[y * _width + x])
	return n


## Whether an extractor with this definition can stand here: there must be something to dig or grow within its reach.
func can_extract(def: Dictionary, origin: Vector2i, size: Vector2i) -> bool:
	return catchment_total(str(def.get("resource", "")), origin, size) >= MIN_CATCH_TOTAL


func problem(def: Dictionary, origin: Vector2i, size: Vector2i) -> String:
	var kind: String = str(def.get("resource", ""))
	if catchment_total(kind, origin, size) >= MIN_CATCH_TOTAL:
		return ""
	return "Not enough %s in the ground here" % kind.replace("farmland", "fertile land")


func extractor_reach(kind: String, origin: Vector2i, size: Vector2i) -> int:
	return catchment_total(kind, origin, size)


## Monthly work: mines and farms fill the stock, plants burn their own fuel, surplus is sold. Returns the money made minus the
## fuel bought and the running costs of mines and farms; the budget adds it to the month's trade with the neighbours, so it shows up in the books.
func settle_month(world: SimWorld) -> int:
	_drift_prices(world) # from the month that has just ended, hand sales included
	for k: String in STOCKS:
		made_last[k] = 0
		sold_last[k] = 0
	income_last = 0
	supply_saved_last = 0
	fuel_saved_last = 0
	fuel_bought_last = 0
	fuel_units_last.clear()
	fuel_cost_last.clear()
	fuel_records_available = true
	upkeep_last = 0
	trade_jam_loss_last = 0
	trade_truck_trips_last = 0
	trade_train_trips_last = 0
	trade_blockers_last.clear()
	var has_extractors: bool = false
	for u_v: Variant in world.utilities.utility_buildings.values():
		var u: Dictionary = u_v as Dictionary
		if not UtilitiesSystem.is_operational(u):
			continue
		var def: Dictionary = world.utilities.get_def(str(u["def_id"]))
		if str(def.get("kind", "")) == "extractor":
			has_extractors = true
			upkeep_last += int(u.get("upkeep", 0))
			_extract(world, u, def)
	for tier_i: int in range(1, 4):
		for u_v: Variant in world.utilities.utility_buildings.values():
			var pu: Dictionary = u_v as Dictionary
			if not UtilitiesSystem.is_operational(pu):
				continue
			var pdef: Dictionary = world.utilities.get_def(str(pu["def_id"]))
			if str(pdef.get("kind", "")) == "processor" and int(pdef.get("tier", 1)) == tier_i:
				has_extractors = true
				upkeep_last += int(pu.get("upkeep", 0))
				_process(world, pu, pdef)
	for u_v: Variant in world.utilities.utility_buildings.values():
		var u2: Dictionary = u_v as Dictionary
		if not UtilitiesSystem.is_operational(u2):
			continue
		var fuel: Dictionary = FUEL.get(str(u2["def_id"]), {}) as Dictionary
		if not fuel.is_empty():
			_burn(world, u2, fuel)
	_supply_industry(world)
	if has_extractors or _any_stock():
		_sell(world)
	return income_last + supply_saved_last - fuel_bought_last - upkeep_last


func _warn(world: SimWorld, key: String, text: String) -> void:
	if _warned.has(key) and world.month_count - int(_warned[key]) < WARN_EVERY_MONTHS:
		return
	_warned[key] = world.month_count
	warning.emit(key, text)


func _any_stock() -> bool:
	for k: String in STOCKS:
		if int(stock[k]) > 0:
			return true
	return false


## Fields grow back, so farmland lasts for ever. The rest runs out unless the player switched that off.
static func runs_out(world: SimWorld, kind: String) -> bool:
	return kind != "farmland" and world.options.resources_run_out


func _district_production(world: SimWorld, tile: Vector2i) -> float:
	var districts: DistrictsSystem = world.wide.districts
	return 1.0 + districts.area_bonus(districts.district_at(tile), "industry", "industry_capacity")


func _extract(world: SimWorld, u: Dictionary, def: Dictionary) -> void:
	var kind: String = str(def.get("resource", ""))
	if not layers.has(kind) and _generated == false:
		ensure()
	if not layers.has(kind):
		return
	var room: int = STORE_CAP - int(stock[kind])
	var want: int = mini(roundi(float(int(u.get("capacity", def.get("capacity", 0)))) * world.utilities.wear(u, world.month_count) * _district_production(world, u["origin"]) * ServicesSystem.strength(u)), room)
	if want <= 0:
		if room <= 0:
			_warn(world, "full:%s:%s" % [kind, str(u["origin"])], "The %s store is full, so the %s stops. Sell some in World > Resources." % [String(PRODUCT[kind]), str(def.get("name", "mine")).to_lower()])
		return
	var arr: PackedByteArray = layers[kind] as PackedByteArray
	var rect: Rect2i = catchment(u["origin"] as Vector2i, u["size"] as Vector2i, roundi(Extensions.extra(u, "reach")))
	var got: int = 0
	var empties: bool = runs_out(world, kind) and Extensions.extra(u, "deep_supply") <= 0.0
	# With a deep drill less of what is dug up is lost, so the ground gives more.
	var keeps: float = 1.0 - clampf(Extensions.extra(u, "saving"), 0.0, 0.9)
	var left: int = ceili(float(want) * keeps)
	for pass_i: int in range(3):
		var live: Array[int] = []
		for y: int in range(rect.position.y, rect.end.y):
			for x: int in range(rect.position.x, rect.end.x):
				if arr[y * _width + x] > 0:
					live.append(y * _width + x)
		if live.is_empty() and pass_i == 0:
			_warn(world, "dry:%s" % str(u["origin"]), "A %s has run dry: nothing is left under it. Bulldoze it and build where the ground is richer (World > Resources shows it)." % str(def.get("name", "mine")).to_lower())
		if live.is_empty() or left <= 0:
			break
		if not empties:
			got = want
			break
		var share: int = maxi(1, left / live.size())
		for idx: int in live:
			var take: int = mini(mini(share, int(arr[idx])), left)
			arr[idx] = int(arr[idx]) - take
			left -= take
			got += take
			if left <= 0:
				break
	if empties:
		got = mini(want, roundi(float(got) / keeps))
	if got > 0:
		layers[kind] = arr
		stock[kind] = int(stock[kind]) + got
		made_last[kind] = int(made_last[kind]) + got
		if kind == "oil":
			var gas: int = mini(roundi(float(got) * GAS_SHARE), STORE_CAP - int(stock["gas"]))
			stock["gas"] = int(stock["gas"]) + gas
			made_last["gas"] = int(made_last["gas"]) + gas
		changed.emit(rect)


## A processing plant turns what is in stock into goods, as much as its capacity, its wear, the stock of every input and the room
## in the store allow. It never buys inputs: with no coal or ore a steel mill simply stands idle.
func _process(world: SimWorld, u: Dictionary, def: Dictionary) -> void:
	var recipe: Dictionary = def.get("recipe", {}) as Dictionary
	var ins: Dictionary = recipe.get("in", {}) as Dictionary
	var outs: Dictionary = recipe.get("out", {}) as Dictionary
	if ins.is_empty() or outs.is_empty():
		return
	var runs: int = roundi(float(int(u.get("capacity", def.get("capacity", 0)))) * world.utilities.wear(u, world.month_count) * _district_production(world, u["origin"]) * ServicesSystem.strength(u)) * world.research.capacity_factor("industry")
	for k: Variant in ins.keys():
		runs = mini(runs, int(stock.get(str(k), 0)) / maxi(1, int(ins[k])))
	for k: Variant in outs.keys():
		runs = mini(runs, (STORE_CAP - int(stock.get(str(k), 0))) / maxi(1, int(outs[k])))
	if runs <= 0:
		var name: String = str(def.get("name", "plant")).to_lower()
		for k: Variant in outs.keys():
			if STORE_CAP - int(stock.get(str(k), 0)) < int(outs[k]):
				_warn(world, "idle_full:%s:%s" % [str(k), str(u["origin"])], "The %s stands idle: the store of %s is full. Sell some in World > Resources." % [name, String(PRODUCT[str(k)])])
				return
		for k: Variant in ins.keys():
			if int(stock.get(str(k), 0)) < int(ins[k]):
				_warn(world, "idle_in:%s:%s" % [str(k), str(u["origin"])], "The %s stands idle: it has no %s. Mine more, or stop selling it." % [name, String(PRODUCT[str(k)])])
				return
		return
	for k: Variant in ins.keys():
		stock[str(k)] = int(stock[str(k)]) - runs * int(ins[k])
	for k: Variant in outs.keys():
		stock[str(k)] = int(stock[str(k)]) + runs * int(outs[k])
		made_last[str(k)] = int(made_last[str(k)]) + runs * int(outs[k])

## Ordinary industry may use our own steel, plastics and fuel instead of importing them: when the city has them in stock, a
## share of what factories would have paid for imports stays in the city instead. Nothing here is a new requirement: a city
## with none loses nothing.
func _supply_industry(world: SimWorld) -> void:
	var tuning: Dictionary = world.tuning.get("industry_supply", {}) as Dictionary
	var inputs_raw: Array = tuning.get("inputs", ["steel", "plastics", "fuel"]) as Array
	var units_per_job: float = float(tuning.get("units_per_job", 0.02))
	var bonus_per_input: float = float(tuning.get("tax_bonus_per_input", 0.04))
	var max_bonus: float = float(tuning.get("max_tax_bonus", 0.12))
	var import_saving: float = float(tuning.get("import_saving", 0.5))
	var dm: DemandModel = world.demand_model
	var bonus: float = 0.0
	var saved_total: int = 0
	var jobs: int = int(dm.jobs_i) # ordinary industrial jobs that would otherwise import their inputs
	if jobs > 0:
		for raw: Variant in inputs_raw:
			var kind: String = str(raw)
			var want: int = maxi(1, roundi(float(jobs) * units_per_job))
			var have: int = int(stock.get(kind, 0))
			var take: int = mini(want, have)
			if take <= 0:
				continue
			var price: float = market_price(world, kind)
			var saved: int = roundi(float(take) * price * import_saving)
			stock[kind] = int(stock[kind]) - take
			saved_total += saved
			bonus += bonus_per_input
	bonus = clampf(bonus, 0.0, max_bonus)
	supply_saved_last = saved_total
	world.demand_model.industry_supply_bonus = bonus


## What the missing part of a building's materials would cost right now, bought at once at BUY_MARKUP times the market price.
func materials_bill(world: SimWorld, def: Dictionary) -> int:
	var bill: int = 0
	var need: Dictionary = def.get("materials", {}) as Dictionary
	for k: Variant in need.keys():
		var short: int = maxi(0, int(need[k]) - int(stock.get(str(k), 0)))
		bill += roundi(float(short) * market_price(world, str(k)) * BUY_MARKUP)
	return bill


## Uses the materials a building needs, own stock first, and returns the money to pay for what was missing.
func take_materials(world: SimWorld, def: Dictionary) -> int:
	var bill: int = materials_bill(world, def)
	var need: Dictionary = def.get("materials", {}) as Dictionary
	for k: Variant in need.keys():
		stock[str(k)] = maxi(0, int(stock.get(str(k), 0)) - int(need[k]))
	return bill


func materials_text(world: SimWorld, def: Dictionary) -> String:
	var need: Dictionary = def.get("materials", {}) as Dictionary
	if need.is_empty():
		return ""
	var parts: PackedStringArray = PackedStringArray()
	for k: Variant in need.keys():
		parts.append("%d %s (%d in stock)" % [int(need[k]), str(PRODUCT.get(str(k), str(k))), int(stock.get(str(k), 0))])
	var bill: int = materials_bill(world, def)
	return "Needs " + ", ".join(parts) + (". Anything missing is bought for $%d." % bill if bill > 0 else ".")


func _burn(world: SimWorld, u: Dictionary, fuel: Dictionary) -> void:
	var kind: String = str(fuel["kind"])
	var units: int = ceili(float(int(u["capacity"])) * float(fuel["per_capacity"]) * world.utilities.wear(u, world.month_count))
	var burnt: int = mini(units, int(stock[kind]))
	if burnt > 0:
		stock[kind] = int(stock[kind]) - burnt
		fuel_saved_last += roundi(float(burnt) * market_price(world, kind) * BUY_MARKUP)
	var short: int = units - burnt
	if short > 0:
		var cost: int = roundi(float(short) * market_price(world, kind) * BUY_MARKUP)
		fuel_bought_last += cost
		fuel_units_last[kind] = int(fuel_units_last.get(kind, 0)) + short
		fuel_cost_last[kind] = int(fuel_cost_last.get(kind, 0)) + cost


## What the plants pay and what the neighbours would pay before the road and demand effects.
func market_price(world: SimWorld, kind: String) -> float:
	var wobble: float = 1.0 + 0.12 * sin(float(world.month_count) * 0.9 + float(STOCKS.find(kind)) * 2.0)
	return float(BASE_PRICE[kind]) * wobble


## Price per unit this month: the world price, better with roads to the neighbours, better when partner towns lack the stuff.
func price(world: SimWorld, kind: String) -> float:
	var outlets: int = world.neighbours.roads_out + world.wide.region_bonus
	var outlet_factor: float = 0.5 if outlets <= 0 else minf(1.0 + 0.1 * float(outlets), 1.6)
	var demand: float = float((world.wide.region_demand as Dictionary).get(kind, 1.0))
	return market_price(world, kind) * outlet_factor * demand * price_drift(kind)


## 1.0 is the usual price; between 0.7 (flooded) and 1.3 (scarce).
func price_drift(kind: String) -> float:
	return drift.multiplier(str(DRIFTS[kind])) if DRIFTS.has(kind) else 1.0


## Moves prices after a month's sales. The towns comfortably take half of what they could buy; more pushes the price down.
## Neighbour settlement contributes volume to the same monthly price tick as ordinary sales.
func queue_deal_drift(sold: Dictionary, wanted: Dictionary) -> void:
	for good: Variant in sold:
		_pending_deal_sold[good] = float(_pending_deal_sold.get(good, 0.0)) + float(sold[good])
	for good: Variant in wanted:
		_pending_deal_wanted[good] = float(_pending_deal_wanted.get(good, 0.0)) + float(wanted[good])


func _drift_prices(world: SimWorld) -> void:
	var sold: Dictionary = _pending_deal_sold.duplicate()
	var wanted: Dictionary = _pending_deal_wanted.duplicate()
	_pending_deal_sold.clear()
	_pending_deal_wanted.clear()
	for kind: String in DRIFTS:
		if int(sold_last.get(kind, 0)) > 0:
			var good: String = str(DRIFTS[kind])
			sold[good] = float(sold.get(good, 0.0)) + float(sold_last[kind])
			wanted[good] = float(wanted.get(good, 0.0)) + float(market_room(world, kind) / 2)
	drift.step_month(sold, wanted)


func ship_limit(world: SimWorld) -> int:
	# A mine makes 50 to 60 a month, so one road out should carry a handful of them: 17 coal mines used to pile up unsold.
	return 200 + 500 * (world.neighbours.roads_out + world.wide.region_bonus)


## What the towns next door can still take of one kind this month. Falls back to the data-driven cap
## from data/tuning.json when no neighbour town has a computed capacity, so selling is never unlimited.
func market_room(world: SimWorld, kind: String) -> int:
	var cap: Dictionary = world.wide.market_capacity
	if cap.is_empty() or not cap.has(kind):
		var tuning: Dictionary = world.tuning.get("market_capacity", {}) as Dictionary
		return maxi(0, int(tuning.get(kind, 0)))
	return maxi(0, int(cap[kind]))


func _sell(world: SimWorld) -> void:
	var left_ship: int = ship_limit(world)
	var sold_plan: Array[Dictionary] = []
	for k: String in STOCKS:
		var mode: String = str(sell_mode[k])
		if mode == "off":
			continue
		var have: int = int(stock[k])
		var keep: int = RESERVE if mode == "reserve" else 0
		var n: int = mini(maxi(have - keep, 0), left_ship)
		n = mini(n, market_room(world, k))
		if n > 0:
			var unit_price: float = price(world, k)
			sell(world, k, n, false)
			sold_plan.append({"kind": k, "units": float(n), "unit_price": unit_price})
			left_ship -= n
	if not sold_plan.is_empty():
		_apply_trade_traffic(world, sold_plan)


## Highest congestion ratio seen by exporting trucks: city-wide freight delay scaled into TradeTraffic's range,
## or the busiest road edge connected to a map edge / port / depot. Zero on empty roads.
static func _export_congestion(world: SimWorld) -> float:
	var cong: float = maxf(0.0, world.traffic.freight_late * 1.5)
	if not world.traffic.edge_volumes.is_empty() and not world.road_graph.edges.is_empty():
		var rg: RoadGraph = world.road_graph
		for gate: Vector2i in Freight.ways_out(world):
			var eid: int = rg.get_edge_for_tile(gate)
			if eid < 0 or eid >= rg.edges.size():
				continue
			var cap: float = maxf(1.0, float((rg.edges[eid] as Dictionary).get("capacity", 400.0)))
			var vol: float = maxf(0.0, float(world.traffic.edge_volumes.get(eid, 0.0)))
			cong = maxf(cong, vol / cap)
	return cong


func _apply_trade_traffic(world: SimWorld, sold_plan: Array[Dictionary]) -> void:
	var has_rail: bool = Freight.road_share(world) < 1.0
	var cong: float = _export_congestion(world)
	var deals: Array = []
	for item: Dictionary in sold_plan:
		var kind: String = str(item["kind"])
		var units: float = float(item["units"])
		var unit_price: float = float(item["unit_price"])
		deals.append({
			"id": "export_" + kind,
			"direction": "export",
			"commodity": kind,
			"cargo_type": str(CARGO_TYPES.get(kind, "standard")),
			"monthly_units": units,
			"unit_price": unit_price,
			"mode": "auto",
			"zone_type": "industrial",
		})
	var roads: Array = [
		{"id": "trade_road", "congestion": cong, "is_broken": false, "has_rail_track": false},
	]
	var borders: Array = [
		{"id": "border_road", "mode": "truck", "road_id": "trade_road", "connected": true, "has_track": false},
	]
	if has_rail:
		roads.append({"id": "trade_rail", "congestion": 0.0, "is_broken": false, "has_rail_track": true})
		borders.append({"id": "border_rail", "mode": "train", "road_id": "trade_rail", "connected": true, "has_track": true})
	var buildings: Array = [
		{
			"id": "city_export",
			"zone_type": "industrial",
			"capacity_units_per_day": 1000.0,
			"connected_road_id": "trade_road",
			"connected_station_id": "trade_rail" if has_rail else "",
		},
	]
	var res: Dictionary = TradeTraffic.simulate_trade_traffic_improved(deals, buildings, borders, roads, {}, true, true)
	trade_truck_trips_last = int(res.get("daily_truck_trips", 0))
	trade_train_trips_last = int(res.get("daily_train_trips", 0))
	trade_blockers_last = (res.get("blockers", []) as Array).duplicate(true)
	var loss: int = mini(roundi(maxf(0.0, float(res.get("lost_monthly_money", 0.0)))), maxi(0, income_last))
	trade_jam_loss_last = loss
	income_last = maxi(0, income_last - loss)


## Sells up to `units` of one kind now. Returns the money made. The monthly sale passes pay_now = false because the budget
## books the money with the rest of the month.
func sell(world: SimWorld, kind: String, units: int, pay_now: bool = true) -> int:
	var n: int = mini(units, int(stock.get(kind, 0)))
	if n <= 0:
		return 0
	var money: int = roundi(float(n) * price(world, kind))
	stock[kind] = int(stock[kind]) - n
	sold_last[kind] = int(sold_last[kind]) + n
	income_last += money
	if pay_now:
		world.funds += money
	return money


func set_sell_mode(kind: String, mode: String) -> bool:
	if not STOCKS.has(kind) or not SELL_MODES.has(mode):
		return false
	sell_mode[kind] = mode
	return true


func to_dict() -> Dictionary:
	var out: Dictionary = {
		"stock": stock.duplicate(), "sell": sell_mode.duplicate(), "made": made_last.duplicate(), "sold": sold_last.duplicate(),
		"income": income_last, "saved": fuel_saved_last, "bought": fuel_bought_last, "upkeep": upkeep_last, "drift": drift.to_dict(), "supply": supply_saved_last, "rich": richness.duplicate(), "generated": _generated,
		"trade_jam_loss": trade_jam_loss_last, "trade_truck_trips": trade_truck_trips_last, "trade_train_trips": trade_train_trips_last, "trade_blockers": trade_blockers_last.duplicate(true),
	}
	if fuel_records_available:
		out["fuel_units"] = fuel_units_last.duplicate()
		out["fuel_cost"] = fuel_cost_last.duplicate()
	if _generated:
		var l: Dictionary = {}
		for k: String in KINDS:
			l[k] = layers[k]
		out["layers"] = l
	return out


func from_dict(d: Dictionary) -> void:
	for k: String in STOCKS:
		stock[k] = int((d.get("stock", {}) as Dictionary).get(k, 0))
		sell_mode[k] = str((d.get("sell", {}) as Dictionary).get(k, "off"))
		made_last[k] = int((d.get("made", {}) as Dictionary).get(k, 0))
		sold_last[k] = int((d.get("sold", {}) as Dictionary).get(k, 0))
	income_last = int(d.get("income", 0))
	fuel_saved_last = int(d.get("saved", 0))
	fuel_bought_last = int(d.get("bought", 0))
	fuel_records_available = d.has("fuel_units") and d.has("fuel_cost")
	fuel_units_last = (d.get("fuel_units", {}) as Dictionary).duplicate()
	fuel_cost_last = (d.get("fuel_cost", {}) as Dictionary).duplicate()
	supply_saved_last = int(d.get("supply", 0))
	upkeep_last = int(d.get("upkeep", 0))
	drift = TradePrices.from_dict(d.get("drift", {}) as Dictionary)
	trade_jam_loss_last = int(d.get("trade_jam_loss", 0))
	trade_truck_trips_last = int(d.get("trade_truck_trips", 0))
	trade_train_trips_last = int(d.get("trade_train_trips", 0))
	var saved_blockers: Variant = d.get("trade_blockers", [])
	trade_blockers_last = (saved_blockers as Array).duplicate(true) if saved_blockers is Array else []
	richness = (d.get("rich", {}) as Dictionary).duplicate()
	_generated = bool(d.get("generated", false))
	layers.clear()
	if _generated:
		var l: Dictionary = d.get("layers", {}) as Dictionary
		for k: String in KINDS:
			layers[k] = l.get(k, PackedByteArray()) as PackedByteArray
	changed.emit(Rect2i(0, 0, _width, _height))
