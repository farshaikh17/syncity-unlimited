# NOT RUN — statically verified against branch claude/final; not executed in Godot.
# Project path: res://sim/living_farms.gd
class_name LivingFarms
extends RefCounted
## Seasonal stages, working months, modest earnings, nearby shop bonus,
## annual good/bad harvest years, and storing/selling harvested crops.
## Connected with CropSeasons for multi-crop life cycles, water needs, and harvest yields.

const TYPES: Dictionary = {
	"wheat": "Wheat",
	"vegetables": "Vegetables",
	"rice": "Rice paddy",
	"orchards": "Orchard",
	"vineyard": "Vineyard",
	"dairy": "Dairy",
}
const DEFAULT_TYPE: String = "wheat"

const STORAGE_SELL_MODES: Array[String] = ["sell_all", "keep_reserve", "hold_for_high_price", "store_only"]
const BASE_SILO_CAPACITY: int = 800
const SILO_PER_FARM_TILE: int = 40
const DEPOT_BONUS_CAPACITY: int = 1200
const RESERVE_PER_CROP: int = 120
const HIGH_PRICE_THRESHOLD: float = 1.08


static func farm_at(world: SimWorld, tile: Vector2i) -> Dictionary:
	if not Rect2i(0, 0, world.width, world.height).has_point(tile):
		return {}
	var index: int = tile.y * world.width + tile.x
	var uid: int = world.utilities.tile_to_utility[index]
	var site: Dictionary = world.utilities.utility_buildings.get(uid, {})
	if str(site.get("def_id", "")) == "farm_estate":
		return site
	var bid: int = world.tile_to_building[index]
	site = world.buildings.get(bid, {})
	if int(site.get("zone_cat", Zones.Category.NONE)) == Zones.Category.INDUSTRIAL and DemandModel.kind_of(site, Zones.Category.INDUSTRIAL) == "farming":
		return site
	return {}


static func set_type(world: SimWorld, tile: Vector2i, farm_type: String) -> bool:
	if not TYPES.has(farm_type):
		return false
	var site: Dictionary = farm_at(world, tile)
	if site.is_empty() or str(site.get("farm_type", "")) == farm_type:
		return false
	site["farm_type"] = farm_type
	if str(site.get("def_id", "")) == "farm_estate":
		world.utilities_changed.emit()
	else:
		world.building_state_changed.emit(int(site["id"]))
	return true


## Use the existing climate/crop calendars where available. Other types and
## old saves keep the generic cycle until their own rules are supplied.
static func stage_for_type(world: SimWorld, farm_type: String) -> int:
	if not CropSeasons.is_valid_crop(farm_type):
		return stage_for_world(world)
	var climate: String = world.wide.climate
	if not CropSeasons.is_valid_climate(climate):
		climate = CropSeasons.DEFAULT_CLIMATE
	match str(CropSeasons.get_state(farm_type, world.month_count, climate)["stage"]):
		CropSeasons.STAGE_SOWN: return Stage.SOWN
		CropSeasons.STAGE_GROWING: return Stage.GREEN
		CropSeasons.STAGE_RIPE: return Stage.RIPE
		CropSeasons.STAGE_HARVESTED: return Stage.HARVESTED
		_: return Stage.BARE

enum Stage {
	BARE = 0,
	SOWN = 1,
	GREEN = 2,
	RIPE = 3,
	HARVESTED = 4,
}

const STAGE_NAMES: Array[String] = ["bare", "sown", "green", "ripe", "harvested"]

const DEFAULT_INCOME_PER_TILE: float = 4.0
const DEFAULT_SHOP_BONUS_RADIUS: int = 10
const DEFAULT_SHOP_BONUS_PER_FARM: float = 6.0
const DEFAULT_SHOP_BONUS_CAP: float = 12.0


## Maps 0-based month count (0 = January .. 11 = December) to one of the 5 crop stages.
static func stage_for_month(month_count: int) -> int:
	var m: int = posmod(month_count, 12)
	match m:
		2, 3:
			return Stage.SOWN
		4, 5, 6:
			return Stage.GREEN
		7, 8:
			return Stage.RIPE
		9, 10:
			return Stage.HARVESTED
		_:
			return Stage.BARE


static func stage_for_world(world: SimWorld) -> int:
	if world == null:
		return Stage.BARE
	return stage_for_month(world.month_count)


static func stage_name(stage: int) -> String:
	if stage < 0 or stage >= STAGE_NAMES.size():
		return "bare"
	return STAGE_NAMES[stage]


## Tractors work fields during sowing, growing, ripening and early harvest (March through October).
static func is_working_month(month_count: int) -> bool:
	var m: int = posmod(month_count, 12)
	return m >= 2 and m <= 9


## Resolves map climate from world ("cold", "hot", "dry" -> cold/hot, others -> mild)
static func climate_for_world(world: SimWorld) -> String:
	if world == null:
		return CropSeasons.DEFAULT_CLIMATE
	var raw_cl: String = ""
	if world.wide != null and not world.wide.climate.is_empty():
		raw_cl = world.wide.climate.to_lower().strip_edges()
	elif world.wide != null and world.wide.weather != null and not world.wide.weather.climate.is_empty():
		raw_cl = world.wide.weather.climate.to_lower().strip_edges()
	match raw_cl:
		"cold":
			return CropSeasons.CLIMATE_COLD
		"hot", "dry":
			return CropSeasons.CLIMATE_HOT
		_:
			return CropSeasons.CLIMATE_MILD


## Maps a farm building or site dictionary to its crop type.
static func crop_for_farm(site: Dictionary, world: SimWorld = null) -> String:
	if site.has("farm_type") and CropSeasons.is_valid_crop(str(site["farm_type"])):
		return str(site["farm_type"])
	if site.has("crop") and CropSeasons.is_valid_crop(str(site["crop"])):
		return str(site["crop"]).to_lower().strip_edges()
	var def_id: String = str(site.get("def_id", "")).to_lower().strip_edges()
	var name: String = str(site.get("name", "")).to_lower().strip_edges()
	if def_id == "ind_l_t1_2x2f" or name.contains("orchard"):
		return CropSeasons.CROP_ORCHARDS
	if def_id == "ind_l_t1_3x3" or name.contains("vegetable"):
		return CropSeasons.CROP_VEGETABLES
	if def_id == "ind_l_t1_4x4" or name.contains("grain"):
		return CropSeasons.CROP_WHEAT
	if def_id == "farm_estate":
		var orig: Vector2i = site.get("origin", Vector2i.ZERO) as Vector2i
		var sz: Vector2i = site.get("size", Vector2i(3, 3)) as Vector2i
		if world != null:
			var cl: String = climate_for_world(world)
			if (cl == CropSeasons.CLIMATE_HOT or (world.wide != null and world.wide.climate == "wet")) and _is_near_water(world, orig, sz, 3):
				return CropSeasons.CROP_RICE
		var pick: int = posmod(orig.x * 7 + orig.y * 13, 4)
		match pick:
			1: return CropSeasons.CROP_VEGETABLES
			2: return CropSeasons.CROP_ORCHARDS
			3: return CropSeasons.CROP_RICE
			_: return CropSeasons.CROP_WHEAT
	return CropSeasons.DEFAULT_CROP


static func _is_near_water(world: SimWorld, orig: Vector2i, sz: Vector2i, r: int) -> bool:
	if world == null or world.terrain == null:
		return false
	for dy: int in range(-r, sz.y + r):
		for dx: int in range(-r, sz.x + r):
			var tx: int = orig.x + dx
			var ty: int = orig.y + dy
			if world.terrain.in_tile_bounds(tx, ty) and world.terrain.is_water_tile(tx, ty):
				return true
	return false


## Crop stage for a specific crop, month, and climate.
static func stage_for_crop(crop: String, month_count: int, climate: String = "") -> int:
	var cl: String = climate if not climate.is_empty() else CropSeasons.DEFAULT_CLIMATE
	var st: Dictionary = CropSeasons.get_state(crop, month_count, cl)
	var stage_str: String = str(st.get("stage", CropSeasons.STAGE_BARE))
	match stage_str:
		CropSeasons.STAGE_SOWN:
			return Stage.SOWN
		CropSeasons.STAGE_GROWING:
			return Stage.GREEN
		CropSeasons.STAGE_RIPE:
			return Stage.RIPE
		CropSeasons.STAGE_HARVESTED:
			return Stage.HARVESTED
		_:
			return Stage.BARE


## Whether tractors and farm workers are active for a specific crop in this month and climate.
static func is_working_month_for_crop(crop: String, month_count: int, climate: String = "") -> bool:
	var cl: String = climate if not climate.is_empty() else CropSeasons.DEFAULT_CLIMATE
	var st: Dictionary = CropSeasons.get_state(crop, month_count, cl)
	var stage_str: String = str(st.get("stage", CropSeasons.STAGE_BARE))
	return bool(st.get("tractors_out", false)) or stage_str != CropSeasons.STAGE_BARE


## Collects all active farm plots: both placed farm_estate utilities and zoned farming buildings.
static func collect_farms(world: SimWorld) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if world == null:
		return out
	var cl: String = climate_for_world(world)
	var m: int = world.month_count
	if world.utilities != null:
		for u_v: Variant in world.utilities.utility_buildings.values():
			var site: Dictionary = u_v as Dictionary
			if str(site.get("def_id", "")) != "farm_estate" or bool(site.get("broken", false)) or site.has("unfinished"):
				continue
			var crop: String = crop_for_farm(site, world)
			var st_idx: int = stage_for_crop(crop, m, cl)
			out.append({
				"id": "u:%s" % str(site.get("id", site.get("origin", Vector2i.ZERO))),
				"uid": int(site.get("id", -1)),
				"def_id": "farm_estate",
				"name": str(site.get("name", "Farm Estate")),
				"crop": crop,
				"crop_name": CropSeasons.crop_name(crop),
				"origin": site["origin"] as Vector2i,
				"size": site["size"] as Vector2i,
				"source": "utility",
				"stage": st_idx,
				"stage_name": STAGE_NAMES[st_idx],
				"tractors_out": is_working_month_for_crop(crop, m, cl),
				"farm_type": str(site.get("farm_type", "")),
			})
	for b_v: Variant in world.buildings.values():
		var b: Dictionary = b_v as Dictionary
		if b.get("abandoned", false):
			continue
		if int(b.get("zone_cat", Zones.Category.NONE)) != Zones.Category.INDUSTRIAL:
			continue
		if DemandModel.kind_of(b, Zones.Category.INDUSTRIAL) != "farming":
			continue
		var crop: String = crop_for_farm(b, world)
		var st_idx: int = stage_for_crop(crop, m, cl)
		out.append({
			"id": "b:%s" % str(b.get("id", b.get("origin", Vector2i.ZERO))),
			"bid": int(b.get("id", -1)),
			"def_id": str(b.get("def_id", "")),
			"name": str(b.get("name", "Farm")),
			"crop": crop,
			"crop_name": CropSeasons.crop_name(crop),
			"origin": b["origin"] as Vector2i,
			"size": b["size"] as Vector2i,
			"source": "zoned",
			"stage": st_idx,
			"stage_name": STAGE_NAMES[st_idx],
			"tractors_out": is_working_month_for_crop(crop, m, cl),
			"farm_type": str(b.get("farm_type", "")),
		})
	return out


## Seasonal earnings multiplier: fields earn modestly year-round and a little more around harvest.
static func income_multiplier(stage: int) -> float:
	match stage:
		Stage.RIPE, Stage.HARVESTED:
			return 1.35
		Stage.GREEN:
			return 1.0
		Stage.SOWN:
			return 0.85
		_:
			return 0.6


## Water satisfaction ratio (0..1) for city farms from the water utility balance.
static func water_satisfaction(world: SimWorld) -> float:
	if world == null or world.utilities == null:
		return 1.0
	if world.cheats != null and world.cheats.unlimited_water:
		return 1.0
	var need: float = monthly_crop_water_need(world)
	if need <= 0.0:
		return 1.0
	var bal: Dictionary = world.utilities.get_balance(world, "water_source")
	var supply: float = float(bal.get("supply", 0))
	var use: float = float(bal.get("use", 0))
	if supply <= 0.0 and use <= 0.0:
		return 1.0
	var total_demand: float = maxf(1.0, use + need)
	return clampf(supply / total_demand, 0.0, 1.0)


## Good/normal/bad harvest year evaluation for the world's current year and climate.
static func current_year_quality(world: SimWorld) -> Dictionary:
	if world == null:
		return CropSeasons.year_quality(0, 0, CropSeasons.DEFAULT_CLIMATE, 1.0)
	@warning_ignore("integer_division")
	var year: int = world.month_count / CropSeasons.MONTHS_PER_YEAR
	return CropSeasons.year_quality(year, world.seed_value, climate_for_world(world), water_satisfaction(world))


## Calculates real crop harvests for the month across all city farms.
## Set `apply_year_quality = true` to scale output by the current good/bad harvest year.
static func monthly_harvest(world: SimWorld, apply_year_quality: bool = false) -> Dictionary:
	var farms: Array[Dictionary] = collect_farms(world)
	var cl: String = climate_for_world(world)
	var m: int = world.month_count if world != null else 0
	var out: Dictionary = {
		"total": 0,
		CropSeasons.CROP_WHEAT: 0,
		CropSeasons.CROP_VEGETABLES: 0,
		CropSeasons.CROP_ORCHARDS: 0,
		CropSeasons.CROP_RICE: 0,
	}
	var yield_mult: float = 1.0
	if world != null:
		var start_rules: Dictionary = world.tuning.get("starting_cities", {}) as Dictionary
		yield_mult = float(start_rules.get("farm_yield_mult", 1.0))
		if world.services != null:
			yield_mult *= (1.0 + world.services.sum_bonus("farm_yield"))
		if apply_year_quality:
			yield_mult *= float(current_year_quality(world).get("multiplier", 1.0))
	for f: Dictionary in farms:
		var crop: String = str(f.get("crop", CropSeasons.DEFAULT_CROP))
		var sz: Vector2i = f["size"] as Vector2i
		var tiles: int = maxi(1, sz.x * sz.y)
		var amt: int = roundi(float(CropSeasons.harvest_for_tiles(crop, m, cl, tiles)) * yield_mult)
		out[crop] = int(out.get(crop, 0)) + amt
		out["total"] = int(out["total"]) + amt
	return out


## Calculates water demand from crops according to seasonal growth stage and climate.
static func monthly_crop_water_need(world: SimWorld) -> float:
	var farms: Array[Dictionary] = collect_farms(world)
	var cl: String = climate_for_world(world)
	var m: int = world.month_count if world != null else 0
	var total_water: float = 0.0
	for f: Dictionary in farms:
		var crop: String = str(f.get("crop", CropSeasons.DEFAULT_CROP))
		var sz: Vector2i = f["size"] as Vector2i
		var tiles: int = maxi(1, sz.x * sz.y)
		var per_tile: float = CropSeasons.get_water_need(crop, m, cl)
		total_water += per_tile * float(tiles)
	return snappedf(total_water, 0.01)


## Default serializable state for storing and selling harvested crops.
static func default_storage_state() -> Dictionary:
	var stored: Dictionary = {}
	var zero_map: Dictionary = {}
	for c: String in CropSeasons.VALID_CROPS:
		stored[c] = 0
		zero_map[c] = 0
	return {
		"stored": stored,
		"sell_mode": "keep_reserve",
		"last_year_quality": {},
		"last_harvest": zero_map.duplicate(),
		"last_spoiled": zero_map.duplicate(),
		"last_sold": zero_map.duplicate(),
		"last_sale_income": 0,
		"last_overflow": 0,
	}


## Restores farm storage state cleanly from saved data (or returns defaults for old saves).
static func restore_storage_state(raw: Variant) -> Dictionary:
	var out: Dictionary = default_storage_state()
	if not (raw is Dictionary):
		return out
	var d: Dictionary = raw as Dictionary
	var mode: String = str(d.get("sell_mode", "keep_reserve"))
	if STORAGE_SELL_MODES.has(mode):
		out["sell_mode"] = mode
	var raw_stored: Variant = d.get("stored", {})
	if raw_stored is Dictionary:
		for c: String in CropSeasons.VALID_CROPS:
			(out["stored"] as Dictionary)[c] = maxi(0, int((raw_stored as Dictionary).get(c, 0)))
	for key: String in ["last_harvest", "last_spoiled", "last_sold"]:
		var raw_map: Variant = d.get(key, {})
		if raw_map is Dictionary:
			# Everything that was saved comes back, in the same order (a harvest also carries its "total").
			var map: Dictionary = {}
			for k: Variant in (raw_map as Dictionary).keys():
				map[str(k)] = maxi(0, int((raw_map as Dictionary)[k]))
			for c: String in CropSeasons.VALID_CROPS:
				if not map.has(c):
					map[c] = 0
			out[key] = map
	var raw_yq: Variant = d.get("last_year_quality", {})
	if raw_yq is Dictionary:
		out["last_year_quality"] = (raw_yq as Dictionary).duplicate()
	out["last_sale_income"] = maxi(0, int(d.get("last_sale_income", 0)))
	out["last_overflow"] = maxi(0, int(d.get("last_overflow", 0)))
	return out


static func set_storage_sell_mode(state: Dictionary, mode: String) -> bool:
	if not STORAGE_SELL_MODES.has(mode):
		return false
	state["sell_mode"] = mode
	return true


## Total silo/granary storage capacity across all city farms and trade depots.
static func storage_capacity(world: SimWorld) -> int:
	var cap: int = BASE_SILO_CAPACITY
	if world == null:
		return cap
	for f: Dictionary in collect_farms(world):
		var sz: Vector2i = f["size"] as Vector2i
		cap += maxi(1, sz.x * sz.y) * SILO_PER_FARM_TILE
	if world.services != null:
		cap += world.services.count_built("trade_depot") * DEPOT_BONUS_CAPACITY
	return cap


static func total_stored(state: Dictionary) -> int:
	var stored: Dictionary = state.get("stored", {}) as Dictionary
	var total: int = 0
	for c: String in CropSeasons.VALID_CROPS:
		total += maxi(0, int(stored.get(c, 0)))
	return total


## Unit sale price for a harvested crop, tracking moving TradePrices for food.
static func crop_unit_price(world: SimWorld, crop: String) -> float:
	var base: float = CropSeasons.crop_value(crop)
	var drift_mult: float = 1.0
	if world != null and world.deposits != null:
		drift_mult = world.deposits.price_drift("farmland")
	var season_bonus: float = 1.0
	if world != null:
		var st: int = stage_for_crop(crop, world.month_count, climate_for_world(world))
		# Off-season scarcity lifts stored crop prices modestly when fields are bare or just sown.
		if st == Stage.BARE or st == Stage.SOWN:
			season_bonus = 1.12
		elif st == Stage.HARVESTED:
			season_bonus = 0.92
	return snappedf(base * drift_mult * season_bonus, 0.01)


## Runs the monthly harvest cycle: evaluates good/bad year, applies spoilage to stored crops,
## stores newly harvested crops up to silo capacity, sells according to sell_mode, and syncs
## overflow into ResourceSystem.stock["farmland"] without duplicating stored or sold crops.
static func settle_harvest(world: SimWorld, state: Dictionary) -> Dictionary:
	if state.is_empty() or not state.has("stored"):
		var init_state: Dictionary = default_storage_state()
		for k: Variant in init_state.keys():
			state[k] = init_state[k]
	var stored: Dictionary = state["stored"] as Dictionary
	var yq: Dictionary = current_year_quality(world)
	var harvested: Dictionary = monthly_harvest(world, true)
	var spoiled: Dictionary = {}
	var sold: Dictionary = {}
	var cap: int = storage_capacity(world)
	var overflow: int = 0
	var sale_income: int = 0

	# 1. Spoilage on previously stored crops (grain lasts long; fresh produce spoils faster).
	for c: String in CropSeasons.VALID_CROPS:
		var prev: int = maxi(0, int(stored.get(c, 0)))
		var loss: int = int(floor(float(prev) * CropSeasons.spoilage_rate(c)))
		stored[c] = maxi(0, prev - loss)
		spoiled[c] = loss
		sold[c] = 0

	# 2. Store newly harvested crops up to city silo capacity.
	var used: int = total_stored(state)
	for c: String in CropSeasons.VALID_CROPS:
		var h_amt: int = maxi(0, int(harvested.get(c, 0)))
		if h_amt <= 0:
			continue
		var room: int = maxi(0, cap - used)
		var kept: int = mini(h_amt, room)
		stored[c] = int(stored.get(c, 0)) + kept
		used += kept
		overflow += (h_amt - kept)

	# 3. Sell stored crops according to the player's chosen storage sell mode.
	var mode: String = str(state.get("sell_mode", "keep_reserve"))
	var food_drift: float = world.deposits.price_drift("farmland") if (world != null and world.deposits != null) else 1.0
	for c: String in CropSeasons.VALID_CROPS:
		var have: int = maxi(0, int(stored.get(c, 0)))
		if have <= 0 or mode == "store_only":
			continue
		var to_sell: int = 0
		if mode == "sell_all":
			to_sell = have
		elif mode == "keep_reserve":
			to_sell = maxi(0, have - RESERVE_PER_CROP)
		elif mode == "hold_for_high_price":
			var uprice: float = crop_unit_price(world, c)
			var base_p: float = CropSeasons.crop_value(c)
			if food_drift >= HIGH_PRICE_THRESHOLD or uprice >= base_p * HIGH_PRICE_THRESHOLD:
				to_sell = maxi(0, have - RESERVE_PER_CROP / 2)
		if to_sell > 0:
			var unit_p: float = crop_unit_price(world, c)
			stored[c] = have - to_sell
			sold[c] = to_sell
			sale_income += roundi(float(to_sell) * unit_p)

	# 4. Route unsiloed harvest into commodity stock for regional trade.
	# Stored/sold crops never enter that stock as well.
	if world != null and world.deposits != null and overflow > 0:
		var cur_stock: int = int(world.deposits.stock.get("farmland", 0))
		world.deposits.stock["farmland"] = clampi(cur_stock + overflow, 0, ResourceSystem.STORE_CAP)

	state["last_year_quality"] = yq.duplicate()
	state["last_harvest"] = harvested.duplicate()
	state["last_spoiled"] = spoiled.duplicate()
	state["last_sold"] = sold.duplicate()
	state["last_sale_income"] = sale_income
	state["last_overflow"] = overflow

	return {
		"year_quality": yq,
		"harvested": harvested,
		"spoiled": spoiled,
		"sold": sold,
		"sale_income": sale_income,
		"stored_total": total_stored(state),
		"capacity": cap,
		"overflow": overflow,
	}


## Manually sells up to `units` of a stored crop immediately and adds proceeds to world.funds.
static func sell_stored_now(world: SimWorld, state: Dictionary, crop: String, units: int) -> int:
	if world == null or not state.has("stored") or not CropSeasons.is_valid_crop(crop) or units <= 0:
		return 0
	var stored: Dictionary = state["stored"] as Dictionary
	var have: int = maxi(0, int(stored.get(crop, 0)))
	var n: int = mini(units, have)
	if n <= 0:
		return 0
	var money: int = roundi(float(n) * crop_unit_price(world, crop))
	stored[crop] = have - n
	world.funds += money
	return money


## Monthly modest income from active farms in the city.
static func monthly_income(world: SimWorld) -> int:
	var farms: Array[Dictionary] = collect_farms(world)
	if farms.is_empty():
		return 0
	var cfg: Dictionary = world.tuning.get("living_farms", {}) as Dictionary
	var per_tile: float = float(cfg.get("income_per_farm_tile", DEFAULT_INCOME_PER_TILE))
	var cl: String = climate_for_world(world)
	var m: int = world.month_count
	var total_tiles: int = 0
	var stage_sum: float = 0.0
	var harvest_units: int = 0
	for f: Dictionary in farms:
		var sz: Vector2i = f["size"] as Vector2i
		var tiles: int = maxi(1, sz.x * sz.y)
		var crop: String = str(f.get("crop", CropSeasons.DEFAULT_CROP))
		var st_enum: int = stage_for_crop(crop, m, cl)
		var mult: float = income_multiplier(st_enum)
		total_tiles += tiles
		stage_sum += float(tiles) * mult
		harvest_units += CropSeasons.harvest_for_tiles(crop, m, cl, tiles)
	var avg_mult: float = stage_sum / float(maxi(1, total_tiles))
	var harvest_bonus: float = float(harvest_units) * 0.02
	var base_income: float = float(total_tiles) * per_tile * avg_mult + harvest_bonus
	var yield_mult: float = float((world.tuning.get("starting_cities", {}) as Dictionary).get("farm_yield_mult", 1.0))
	base_income *= yield_mult
	return maxi(1, roundi(base_income))


## Small capped commercial desirability bonus for shops located near active farms.
static func shop_bonus_at(world: SimWorld, tx: int, ty: int, farms: Array[Dictionary] = []) -> float:
	var list: Array[Dictionary] = farms if not farms.is_empty() else collect_farms(world)
	if list.is_empty():
		return 0.0
	var cfg: Dictionary = world.tuning.get("living_farms", {}) as Dictionary
	var radius: int = int(cfg.get("shop_bonus_radius", DEFAULT_SHOP_BONUS_RADIUS))
	var per_farm: float = float(cfg.get("shop_bonus_per_farm", DEFAULT_SHOP_BONUS_PER_FARM))
	var cap: float = float(cfg.get("shop_bonus_cap", DEFAULT_SHOP_BONUS_CAP))
	if radius <= 0 or per_farm <= 0.0 or cap <= 0.0:
		return 0.0
	var r2: int = radius * radius
	var bonus: float = 0.0
	for f: Dictionary in list:
		var orig: Vector2i = f["origin"] as Vector2i
		var sz: Vector2i = f["size"] as Vector2i
		var cx: int = clampi(tx, orig.x, orig.x + sz.x - 1)
		var cy: int = clampi(ty, orig.y, orig.y + sz.y - 1)
		var dx: int = tx - cx
		var dy: int = ty - cy
		if dx * dx + dy * dy <= r2:
			bonus += per_farm
			if bonus >= cap:
				return cap
	return bonus
