class_name WaterfrontSystem
extends RefCounted
## Waterfront drawn along the shore (V3-705): beach, promenade, riverfront walk, marina, pier,
## lifeguard post and cafe. Rules only - no drawing. Nothing can be placed away from water, every
## tile carries a price and upkeep from data, undo works through the CommandBus, and a beach the
## water pollutes is closed with one plain warning that says what to do.

const NONE: int = 0
const BEACH: int = 1
const PROMENADE: int = 2
const RIVERFRONT: int = 3
const MARINA: int = 4
const PIER: int = 5
const LIFEGUARD: int = 6
const CAFE: int = 7

## Kind id -> services def id string.
const KIND_DEF: Dictionary = {
	BEACH: "beach", PROMENADE: "promenade", RIVERFRONT: "riverfront_walk",
	MARINA: "marina", PIER: "pier", LIFEGUARD: "lifeguard_post", CAFE: "cafe",
}

## One tile of waterfront: its kind id (NONE when empty).
var layer: GridLayer = null
## Upkeep charged every month for every placed tile.
var upkeep_per_month: int = 0
## Visitors drawn this month (season changes it).
var visitors: int = 0
## Tourism points added this month (marinas, piers, cruise).
var tourism_points: float = 0.0
## How many beaches are closed because the water is polluted.
var closed_beaches: int = 0
## One plain warning for the player, empty when there is none.
var last_warning: String = ""
## True when the water is polluted (set by sewage/water pollution). Closes beaches.
var water_polluted: bool = false

## Price and upkeep per tile for each waterfront kind.
const COST: Dictionary = {
	BEACH: 60, PROMENADE: 140, RIVERFRONT: 100,
	MARINA: 9000, PIER: 4000, LIFEGUARD: 1500, CAFE: 3000,
}
const UPKEEP: Dictionary = {
	BEACH: 2, PROMENADE: 5, RIVERFRONT: 4,
	MARINA: 180, PIER: 70, LIFEGUARD: 30, CAFE: 90,
}
## Visitors drawn per tile per month for each waterfront kind.
const VISITOR_DRAW: Dictionary = {
	BEACH: 6, PROMENADE: 10, RIVERFRONT: 8,
	MARINA: 14, PIER: 10, LIFEGUARD: 2, CAFE: 12,
}
## Tourism points per tile per month for each waterfront kind.
const TOURISM: Dictionary = {
	BEACH: 1, PROMENADE: 2, RIVERFRONT: 1,
	MARINA: 6, PIER: 3, LIFEGUARD: 0, CAFE: 2,
}

func _init() -> void:
	pass


func setup(world: SimWorld) -> void:
	layer = GridLayer.new(world.width, world.height, GridLayer.DataType.BYTE, 0.0)


## The services def id for a kind id, or "" when unknown.
func kind_def(kind: int) -> String:
	return KIND_DEF.get(kind, "")


## Why the kind cannot go on this tile. Empty when it can.
func problem(world: SimWorld, tile: Vector2i, kind: int) -> String:
	if kind == NONE:
		return "No waterfront kind"
	var name: String = KIND_DEF.get(kind, "")
	var cost: int = COST[kind]
	var x: int = tile.x
	var y: int = tile.y
	if not layer.in_bounds(x, y):
		return "Outside the map"
	if world.terrain.is_water_tile(x, y):
		return "The %s must stand beside the water, not in it" % name
	if not _is_shore(world, x, y):
		return "The %s must be right beside the water" % name
	if world.terrain.is_too_steep(x, y):
		return "The shore is too steep for the %s" % name
	if world.road_graph.has_road(tile):
		return "A road is in the way"
	var idx: int = y * world.width + x
	if world.tile_to_building[idx] >= 0 or world.utilities.tile_to_utility[idx] >= 0 or world.services.tile_to_service[idx] >= 0 or int(layer.get_value(x, y)) != 0:
		return "Something already stands there"
	if world.funds < cost:
		return "Not enough funds (need $%d, have $%d)" % [cost, world.funds]
	return ""


## Place the kind on this shore tile. Returns true when placed.
func place(world: SimWorld, tile: Vector2i, kind: int) -> bool:
	var why: String = problem(world, tile, kind)
	if not why.is_empty():
		world.last_action_error = why
		return false
	var x: int = tile.x
	var y: int = tile.y
	var cost: int = COST[kind]
	layer.set_value(x, y, float(kind))
	upkeep_per_month += UPKEEP[kind]
	world.funds -= cost
	world.services_changed.emit()
	return true


## Remove the waterfront on this tile and refund its cost. Returns true when something was removed.
func remove(world: SimWorld, tile: Vector2i) -> bool:
	var x: int = tile.x
	var y: int = tile.y
	if not layer.in_bounds(x, y):
		return false
	var kind: int = int(layer.get_value(x, y))
	if kind == NONE:
		return false
	layer.set_value(x, y, 0.0)
	upkeep_per_month -= UPKEEP[kind]
	world.funds += COST[kind]
	world.services_changed.emit()
	return true


## The kind on this tile, or NONE.
func kind_at(tile: Vector2i) -> int:
	if not layer.in_bounds(tile.x, tile.y):
		return NONE
	return int(layer.get_value(tile.x, tile.y))


## True when this tile is drawn waterfront.
func is_waterfront(tile: Vector2i) -> bool:
	return kind_at(tile) != NONE


## True when the tile is on land beside water (not in the water).
func _is_shore(world: SimWorld, x: int, y: int) -> bool:
	for dy: int in range(-1, 2):
		for dx: int in range(-1, 2):
			if dx == 0 and dy == 0:
				continue
			var nx: int = x + dx
			var ny: int = y + dy
			if layer.in_bounds(nx, ny) and world.terrain.is_water_tile(nx, ny):
				return true
	return false


## One month of running: charge upkeep, count visitors, add tourism, close polluted beaches.
func step_month(world: SimWorld) -> void:
	world.funds -= upkeep_per_month
	visitors = 0
	tourism_points = 0.0
	closed_beaches = 0
	last_warning = ""
	var season: float = 1.0
	if _is_summer(world):
		season = float(world.tuning.get("waterfront", {}).get("season_summer", 1.5))
	var width: int = world.width
	var height: int = world.height
	for y: int in range(height):
		for x: int in range(width):
			var kind: int = int(layer.get_value(x, y))
			if kind == NONE:
				continue
			var draw: float = float(VISITOR_DRAW[kind])
			var tour: float = float(TOURISM[kind])
			if kind == BEACH and water_polluted:
				closed_beaches += 1
				continue # a polluted beach draws nobody
			visitors += roundi(draw * season)
			tourism_points += tour * season
	if closed_beaches > 0:
		last_warning = "The beach is closed: the water is polluted. Clean the water to reopen it."
		world.funds -= roundi(float(world.tuning.get("waterfront", {}).get("unhappiness_when_closed", 4.0)) * float(closed_beaches))


## True when the date is in summer (roughly June to August).
func _is_summer(world: SimWorld) -> bool:
	var month: int = world.month_count % 12
	return month == 5 or month == 6 or month == 7


## How much the waterfront raises land value beside it, for a tile.
func land_bonus(world: SimWorld, tile: Vector2i) -> float:
	var bonus: float = 0.0
	var radius: int = int(world_tuning_get(world, "view_radius", 3))
	for dy: int in range(-radius, radius + 1):
		for dx: int in range(-radius, radius + 1):
			if dx * dx + dy * dy > radius * radius:
				continue
			var nx: int = tile.x + dx
			var ny: int = tile.y + dy
			if layer.in_bounds(nx, ny) and int(layer.get_value(nx, ny)) != 0:
				bonus += float(world_tuning_get(world, "land_bonus", 10.0))
	return clampf(bonus, 0.0, 40.0)


func world_tuning_get(world: SimWorld, key: String, fallback: Variant) -> Variant:
	return (world.tuning.get("waterfront", {}) as Dictionary).get(key, fallback)
