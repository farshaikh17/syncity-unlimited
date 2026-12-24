class_name Consequences
extends RefCounted
## Works out what placing one building or action would cost, bring and risk.
## Numbers come from data and the place itself (height, water, neighbours),
## never invented text. Extends the planner's cost() and upkeep_change()
## without building a second estimator.

## A placement costing at least this much is "big": it gets the confirm card
## instead of only the one-line hover text.
const BIG_PRICE: int = 20000
## Tiles around the placed tile that are checked for neighbours and water.
const NEIGHBOUR_REACH: int = 2

## What placing `service_id` at `tile` would cost, bring and risk.
## `world` may be the real city or the planner's draft.
static func of(world: SimWorld, service_id: String, tile: Vector2i) -> Dictionary:
	var def: Dictionary = _definition(world, service_id)
	var price: int = int(def.get("cost", 0))
	var upkeep: int = int(def.get("upkeep", 0))
	return {
		"price": price,
		"monthly_upkeep": upkeep,
		"benefits": _benefits(def, service_id),
		"risks": _risks(world, def, service_id, tile),
		"big": price >= BIG_PRICE,
	}

## The build-card definition for a service, utility or zoned building id.
static func _definition(world: SimWorld, service_id: String) -> Dictionary:
	if world.services.has_def(service_id):
		return world.services.get_def(service_id)
	if world.utilities.has_def(service_id):
		return world.utilities.get_def(service_id)
	var building: Dictionary = _building_by_id(service_id)
	if not building.is_empty():
		return building
	return {}

## Benefits the placement would bring, from the definition alone.
static func _benefits(def: Dictionary, service_id: String) -> Dictionary:
	var kind: String = str(def.get("kind", ""))
	var power: int = 0
	var water: int = 0
	if kind == "power_plant":
		power = int(def.get("capacity", 0))
	elif kind == "water_source":
		water = int(def.get("capacity", 0))
	var building: Dictionary = _building_by_id(service_id)
	if not building.is_empty():
		power -= int(building.get("power_use", 0))
		water -= int(building.get("water_use", 0))
	var jobs: int = 0
	if def.has("jobs"):
		jobs = int(def.get("jobs"))
	elif building.has("jobs"):
		jobs = int(building.get("jobs"))
	var visitors: int = int(def.get("attraction", 0))
	var land_value: int = int(def.get("bonus", 0))
	var happiness: int = int(def.get("bonus", 0))
	if def.has("rating"):
		happiness = maxi(happiness, int(def.get("rating")))
	var homes_reached: int = int(def.get("capacity", 0))
	if building.has("residents"):
		homes_reached = int(building.get("residents"))
	return {
		"power": power,
		"water": water,
		"jobs": jobs,
		"visitors": visitors,
		"land_value": land_value,
		"happiness": happiness,
		"homes_reached": homes_reached,
	}

## Risks computed from the place: height, water and neighbours. Never invented.
static func _risks(world: SimWorld, def: Dictionary, service_id: String, tile: Vector2i) -> Array[Dictionary]:
	var risks: Array[Dictionary] = []
	var height: float = world.terrain.get_tile_height(tile.x, tile.y)
	var sea: float = world.terrain.sea_level
	# Flood risk from low-lying ground.
	if height < sea + 2.0:
		risks.append(_risk("Flood", "high", "the building and the land around it"))
	elif height < sea + 5.0:
		risks.append(_risk("Flood", "medium", "the building and the land around it"))
	elif height < sea + 10.0:
		risks.append(_risk("Flood", "low", "the building and the land around it"))
	# Water damage right beside open water.
	var beside_water: bool = false
	for d: Vector2i in world.road_graph.DIRS:
		if world.terrain.is_water_tile(tile.x + d.x, tile.y + d.y):
			beside_water = true
			break
	if beside_water:
		risks.append(_risk("Water damage", "medium", "the building"))
	# The building itself polluting nearby homes.
	var pollution: float = float(def.get("pollution", 0.0))
	if pollution > 0.0 and _homes_near(world, tile):
		risks.append(_risk("Air pollution", "high" if pollution > 60.0 else "medium", "nearby homes and people"))
	# Fire risk for heavy industry, fuel and extractors.
	var kind: String = str(def.get("kind", ""))
	if kind in ["heavy", "extractor", "processor"] or service_id in ["coal_plant", "oil_plant", "gas_plant", "nuclear_plant"]:
		risks.append(_risk("Fire", "medium", "the building and anything right beside it"))
	return risks

static func _risk(name: String, chance: String, what: String) -> Dictionary:
	return {"name": name, "chance": chance, "what": what}

## True when any home stands within reach of the tile.
static func _homes_near(world: SimWorld, tile: Vector2i) -> bool:
	for y: int in range(tile.y - NEIGHBOUR_REACH, tile.y + NEIGHBOUR_REACH + 1):
		for x: int in range(tile.x - NEIGHBOUR_REACH, tile.x + NEIGHBOUR_REACH + 1):
			if x < 0 or x >= world.width or y < 0 or y >= world.height:
				continue
			var b: Dictionary = world.get_building_at(x, y)
			if not b.is_empty() and int(b.get("zone_cat", 0)) == Zones.Category.RESIDENTIAL:
				return true
	return false

## Zoned building data by id, loaded once.
static var _buildings: Array = []

const BUILDINGS_PATH: String = "res://data/buildings.json"

static func _building_by_id(service_id: String) -> Dictionary:
	if _buildings.is_empty():
		var file: FileAccess = FileAccess.open(BUILDINGS_PATH, FileAccess.READ)
		if file != null:
			var parsed: Variant = JSON.parse_string(file.get_as_text())
			if typeof(parsed) == TYPE_ARRAY:
				_buildings = parsed as Array
			file.close()
	for b_v: Variant in _buildings:
		var b: Dictionary = b_v as Dictionary
		if b.has("id") and str(b.get("id", "")) == service_id:
			return b
	return {}
