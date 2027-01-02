class_name NetworkTouch
extends RefCounted
## Whether a building about to be placed (or just placed) really reaches the roads, power lines and water pipes, and what to tell the player
## when it only touches a highway. A highway joins streets by ramps only: it serves no building and carries no power or water.


## True when one of the tiles has an ordinary road, a power line or a water pipe beside it. Plants and water towers also reach a street
## a few tiles away by themselves.
static func touches(world: SimWorld, tiles: Array[Vector2i], kind: String) -> bool:
	if tiles.is_empty():
		return false
	if kind in ["power_plant", "water_source"] and _street_near(world, tiles):
		return true
	for t: Vector2i in tiles:
		for d: Vector2i in RoadGraph.DIRS:
			var n: Vector2i = t + d
			if world.road_graph.has_road(n):
				if not _is_highway(world, n):
					return true
				continue
			if n.x >= 0 and n.y >= 0 and n.x < world.width and n.y < world.height:
				if int(world.utilities.power_lines.get_value(n.x, n.y)) == 1 or int(world.utilities.water_pipes.get_value(n.x, n.y)) == 1:
					return true
	return false


## True when the only road beside the tiles is a highway.
static func only_highway_beside(world: SimWorld, tiles: Array[Vector2i]) -> bool:
	var highway: bool = false
	for t: Vector2i in tiles:
		for d: Vector2i in RoadGraph.DIRS:
			var n: Vector2i = t + d
			if world.road_graph.has_road(n):
				if not _is_highway(world, n):
					return false
				highway = true
	return highway


## The hint beside the mouse when the spot does not reach the network.
static func preview_hint(world: SimWorld, tiles: Array[Vector2i]) -> String:
	if only_highway_beside(world, tiles):
		return "Only a highway is beside it, and a highway serves nobody. Build a street here and drag it onto the highway edge to join them"
	return "Not beside a road yet, so it won't reach anyone"


## What to add to the text after a building was placed without a connection.
static func highway_advice() -> String:
	return " A highway serves no buildings: build a street beside it, and drag that street onto the highway edge to join the two."


static func _is_highway(world: SimWorld, tile: Vector2i) -> bool:
	return RoadGraph.is_highway(world.road_graph.get_road_type(tile))


static func _street_near(world: SimWorld, tiles: Array[Vector2i]) -> bool:
	var reach: Rect2i = TilePicking.rect_between(tiles[0], tiles[tiles.size() - 1], Rect2i(0, 0, world.width, world.height)).grow(UtilitiesSystem.HOOKUP_TILES)
	for y: int in range(reach.position.y, reach.end.y):
		for x: int in range(reach.position.x, reach.end.x):
			var t: Vector2i = Vector2i(x, y)
			if world.road_graph.has_road(t) and not _is_highway(world, t):
				return true
	return false
