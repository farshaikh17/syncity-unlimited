class_name ParkRecreation
extends RefCounted
## Recreation-only need report. Schools, jobs and healthcare remain in AgingSystem.
## All new capacity and reach numbers are configurable initial balancing values.

const GROUPS: Array[String] = ["children", "adults", "elderly"]
const CONFIG_PATH: String = "res://data/park_recreation.json"


static var _cached_config: Dictionary = {}


static func config() -> Dictionary:
	if not _cached_config.is_empty():
		return _cached_config
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(CONFIG_PATH))
	_cached_config = parsed if parsed is Dictionary else {}
	return _cached_config


static func clear_cache() -> void:
	_cached_config.clear()


static func profile(park: ParkArea, cfg: Dictionary) -> Dictionary:
	var tile_count: float = park.area_sqm() / (ParkLayout.TILE_SIZE_M * ParkLayout.TILE_SIZE_M)
	var reach: int = mini(int(cfg["max_reach_tiles"]), int(cfg["base_reach_tiles"]) + floori(sqrt(tile_count / float(cfg["area_tiles_per_reach_step"]))))
	var capacity: Dictionary = {}
	for group: String in GROUPS:
		capacity[group] = tile_count * float(cfg["area_places_per_tile"][group])
	for feature: Dictionary in park.features.values():
		var kind: String = str(feature["kind"])
		var places: Dictionary = cfg["feature_places"].get(kind, {})
		for group: String in GROUPS:
			capacity[group] += float(places.get(group, 0)) * int(feature["grade"])
	return {"tiles": park.tiles, "reach": reach, "capacity": capacity}


## Distance to nearest park tile, not its centre: large parks serve their edges.
static func reaches(park_profile: Dictionary, tile: Vector2i) -> bool:
	var rect: Rect2i = park_profile["tiles"]
	var nearest: Vector2i = tile.clamp(rect.position, rect.end - Vector2i.ONE)
	return Vector2(tile - nearest).length() <= float(park_profile["reach"])


## homes [{tile: Vector2i, district: String, mix: Dictionary}].
## rates are places per person, matching the existing aging tuning.
## A park first serves homes without another usable park, then proportionally
## shares remaining places. Overlaps cannot exceed a household's total demand.
static func report(profiles: Array[Dictionary], homes: Array[Dictionary], rates: Dictionary) -> Dictionary:
	var requested: Array[Dictionary] = []
	var received: Array[Dictionary] = []
	var districts: Dictionary = {}
	for home: Dictionary in homes:
		var demand: Dictionary = {}
		var served: Dictionary = {}
		for group: String in GROUPS:
			demand[group] = maxf(0.0, float(home["mix"].get(group, 0)) * float(rates.get(group, 0.0)))
			served[group] = 0.0
		requested.append(demand)
		received.append(served)
	# Count usable alternatives per age group. Reserve a park's places first
	# for households that cannot use any other park, before sharing the rest.
	var alternatives: Array[Dictionary] = []
	var catchments: Array[Array] = []
	for _home: Dictionary in homes:
		alternatives.append({"children": 0, "adults": 0, "elderly": 0})
	for p: Dictionary in profiles:
		var nearby: Array[int] = []
		for i: int in range(homes.size()):
			if reaches(p, homes[i]["tile"]):
				nearby.append(i)
				for group: String in GROUPS:
					if float(p["capacity"][group]) > 0.0:
						alternatives[i][group] += 1
		catchments.append(nearby)
	for park_index: int in range(profiles.size()):
		var p: Dictionary = profiles[park_index]
		var nearby: Array = catchments[park_index]
		for group: String in GROUPS:
			var remaining: float = maxf(0.0, float(p["capacity"][group]))
			if remaining <= 0.0:
				continue
			# Two passes preserve proportional sharing among households with
			# equally limited access; park order does not affect the result.
			for exclusive: bool in [true, false]:
				var total: float = 0.0
				for i: int in nearby:
					if (int(alternatives[i][group]) == 1) == exclusive:
						total += float(requested[i][group])
				if total <= 0.0:
					continue
				var share: float = minf(1.0, remaining / total)
				for i: int in nearby:
					if (int(alternatives[i][group]) == 1) == exclusive:
						received[i][group] += float(requested[i][group]) * share
				remaining = maxf(0.0, remaining - total * share)
	for i: int in range(homes.size()):
		var district: String = str(homes[i].get("district", ""))
		if not districts.has(district):
			var record: Dictionary = {}
			for group: String in GROUPS:
				record[group] = {"demand": 0.0, "served": 0.0, "shortfall": 0.0}
			districts[district] = record
		for group: String in GROUPS:
			var row: Dictionary = districts[district][group]
			row["demand"] += float(requested[i][group])
			row["served"] += minf(float(requested[i][group]), float(received[i][group]))
	for district: Dictionary in districts.values():
		for group: String in GROUPS:
			var row: Dictionary = district[group]
			row["shortfall"] = 1.0 - float(row["served"]) / float(row["demand"]) if float(row["demand"]) > 0.0 else 0.0
	return districts


static func tile_cost(cfg: Dictionary = {}) -> int:
	if cfg.is_empty():
		cfg = config()
	return int(cfg.get("tile_cost", 25))


static func feature_cost(kind: String, cfg: Dictionary = {}) -> int:
	if cfg.is_empty():
		cfg = config()
	var costs: Dictionary = cfg.get("feature_costs", {})
	return int(costs.get(kind, 50))


static func upgrade_cost(kind: String, cfg: Dictionary = {}) -> int:
	if cfg.is_empty():
		cfg = config()
	var costs: Dictionary = cfg.get("upgrade_costs", {})
	return int(costs.get(kind, 30))


static func move_cost(cfg: Dictionary = {}) -> int:
	if cfg.is_empty():
		cfg = config()
	return int(cfg.get("move_cost", 10))


