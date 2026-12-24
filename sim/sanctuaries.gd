class_name SanctuarySystem
extends RefCounted

const PROTECTED: String = "A nature sanctuary is in the way. Go around it or remove its protection first."
const ALLOWED: Array[String] = ["footpath", "cycle_path", "visitor_centre"]

var cost_per_tile: int = 0
var attraction_per_tile: float = 0.0
var attraction_limit: float = 0.0


func read_tuning(world: SimWorld) -> void:
	var settings: Dictionary = world.tuning.get("sanctuary", {}) as Dictionary
	cost_per_tile = int(settings.get("cost_per_tile", 0))
	attraction_per_tile = float(settings.get("attraction_per_tile", 0.0))
	attraction_limit = float(settings.get("attraction_limit", 0.0))


func can_build(layer: GridLayer, def_id: String, tile: Vector2i) -> bool:
	return ALLOWED.has(def_id) or layer.get_value(tile.x, tile.y) == 0.0


func blocks_area(layer: GridLayer, def_id: String, rect: Rect2i) -> bool:
	if ALLOWED.has(def_id):
		return false
	var clipped: Rect2i = rect.intersection(Rect2i(0, 0, layer.width, layer.height))
	for y: int in range(clipped.position.y, clipped.end.y):
		for x: int in range(clipped.position.x, clipped.end.x):
			if not can_build(layer, def_id, Vector2i(x, y)):
				return true
	return false


func attraction(layer: GridLayer) -> float:
	return minf(attraction_limit, layer.raw_bytes().count(1) * attraction_per_tile)


func paint(world: SimWorld, rect: Rect2i, protect: bool) -> bool:
	var clipped: Rect2i = rect.intersection(Rect2i(0, 0, world.width, world.height))
	var changes: Array[Vector2i] = []
	for y: int in range(clipped.position.y, clipped.end.y):
		for x: int in range(clipped.position.x, clipped.end.x):
			if (world.sanctuary_layer.get_value(x, y) != 0.0) == protect:
				continue
			var tile: Vector2i = Vector2i(x, y)
			if protect and _occupied(world, tile):
				return world._fail_action("Choose land without roads, zones or other buildings for the sanctuary")
			changes.append(tile)
	if changes.is_empty():
		return world._fail_action("No sanctuary tiles would change")
	var cost: int = changes.size() * cost_per_tile
	if world.funds < cost:
		return world._fail_action("Changing sanctuary protection costs $%d" % cost)
	for tile: Vector2i in changes:
		world.sanctuary_layer.set_value(tile.x, tile.y, 1.0 if protect else 0.0)
	world.funds -= cost
	return true


func _occupied(world: SimWorld, tile: Vector2i) -> bool:
	var index: int = tile.y * world.width + tile.x
	if world.road_graph.has_road(tile) or int(world.zone_layer.get_value(tile.x, tile.y)) != Zones.Type.NONE \
			or world.tile_to_building[index] >= 0 or world.utilities.tile_to_utility[index] >= 0:
		return true
	var sid: int = world.services.tile_to_service[index]
	return sid >= 0 and not ALLOWED.has(str(world.services.service_buildings[sid]["def_id"]))
