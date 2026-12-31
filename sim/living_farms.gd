class_name LivingFarms
extends RefCounted
## Seasonal stages, working months, modest earnings and nearby shop bonus for farms.
## Old farms use the original five-stage cycle; selected types can use their
## existing crop calendars, without inventing new prices or yields.

const TYPES: Dictionary = {
	"wheat": "Wheat",
	"vegetables": "Vegetables",
	"rice": "Rice paddy",
	"orchards": "Orchard",
	"vineyard": "Vineyard",
	"dairy": "Dairy",
}
const DEFAULT_TYPE: String = "wheat"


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


## Collects all active farm plots: both placed farm_estate utilities and zoned farming buildings.
static func collect_farms(world: SimWorld) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if world == null:
		return out
	if world.utilities != null:
		for u_v: Variant in world.utilities.utility_buildings.values():
			var site: Dictionary = u_v as Dictionary
			if str(site.get("def_id", "")) != "farm_estate":
				continue
			out.append({
				"id": "u:%s" % str(site.get("id", site.get("origin", Vector2i.ZERO))),
				"origin": site["origin"] as Vector2i,
				"size": site["size"] as Vector2i,
				"source": "utility",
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
		out.append({
			"id": "b:%s" % str(b.get("id", b.get("origin", Vector2i.ZERO))),
			"origin": b["origin"] as Vector2i,
			"size": b["size"] as Vector2i,
			"source": "zoned",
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


## Monthly modest income from active farms in the city.
static func monthly_income(world: SimWorld) -> int:
	var farms: Array[Dictionary] = collect_farms(world)
	if farms.is_empty():
		return 0
	var cfg: Dictionary = world.tuning.get("living_farms", {}) as Dictionary
	var per_tile: float = float(cfg.get("income_per_farm_tile", DEFAULT_INCOME_PER_TILE))
	var total: float = 0.0
	for f: Dictionary in farms:
		var sz: Vector2i = f["size"] as Vector2i
		total += float(maxi(1, sz.x * sz.y)) * per_tile * income_multiplier(stage_for_type(world, str(f["farm_type"])))
	return maxi(1, roundi(total))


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
