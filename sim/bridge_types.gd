class_name BridgeTypes
extends RefCounted
## A style is a construction option, not a traffic capacity change. Bridges without a stored type use an automatic rendering look.
const DEFAULT: String = "beam"
const AUTO: String = "auto"
# Extra construction cost in units of the underlying road tile cost.
const TYPES: Dictionary = {
	"beam": {"name": "Beam", "extra": 0},
	"stone": {"name": "Stone", "extra": 1},
	"truss": {"name": "Truss", "extra": 2},
	"arch": {"name": "Arch", "extra": 2},
	"suspension": {"name": "Suspension", "extra": 4},
	"cable": {"name": "Cable-stayed", "extra": 4},
	"trestle": {"name": "Timber trestle", "extra": 1},
	"drawbridge": {"name": "Drawbridge", "extra": 3},
	"lift": {"name": "Lift bridge", "extra": 3},
	"cantilever": {"name": "Cantilever", "extra": 3},
	"viaduct": {"name": "Viaduct", "extra": 2},
	"causeway": {"name": "Causeway", "extra": 1},
}


static func valid(id: String) -> bool:
	return id == AUTO or TYPES.has(id)


static func name_of(id: String) -> String:
	return "Automatic" if id == AUTO else str((TYPES.get(id, TYPES[DEFAULT]) as Dictionary)["name"])


static func unit_extra(rg: RoadGraph, road_type: String, id: String) -> int:
	return int(rg.get_road_def(road_type).get("cost", 0)) * int((TYPES.get(id, TYPES[DEFAULT]) as Dictionary)["extra"])


static func build_extra(rg: RoadGraph, line: Array[Vector2i], road_type: String, level: int, id: String) -> int:
	if level != RoadGraph.LEVEL_BRIDGE:
		return 0
	return maxi(0, line.size() - 2) * unit_extra(rg, road_type, id)


## Find the bridge deck (including tiles over another road) without changing connecting ground roads.
static func deck_tiles(rg: RoadGraph, tile: Vector2i) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	if rg.get_level(tile) != RoadGraph.LEVEL_BRIDGE:
		return result
	var road_type: String = rg.get_road_type(tile)
	var seen: Dictionary = {tile: true}
	result.append(tile)
	var i: int = 0
	while i < result.size():
		var t: Vector2i = result[i]
		i += 1
		for d: Vector2i in RoadGraph.DIRS:
			var n: Vector2i = t + d
			if seen.has(n):
				continue
			if rg.get_level(n) == RoadGraph.LEVEL_BRIDGE and rg.get_road_type(n) == road_type:
				seen[n] = true
				result.append(n)
			elif rg.extras.span.has(n):
				var flanks: Array[Vector2i] = rg.span_flanks(n)
				if flanks.has(t) and flanks.size() == 2:
					var other: Vector2i = flanks[1] if flanks[0] == t else flanks[0]
					if rg.get_level(other) == RoadGraph.LEVEL_BRIDGE and rg.get_road_type(other) == road_type:
						seen[n] = true
						# The deck crosses a different road here; do not walk its ground neighbours.
						if not seen.has(other):
							seen[other] = true
							result.append(other)
	for t: Vector2i in seen:
		if not result.has(t):
			result.append(t)
	return result


static func retrofit_cost(rg: RoadGraph, tile: Vector2i, id: String) -> int:
	var price: int = 0
	for t: Vector2i in deck_tiles(rg, tile):
		if str(rg.extras.bridge_style.get(t, AUTO)) != id:
			price += int(rg.get_road_def(rg.get_road_type(tile)).get("cost", 0)) + unit_extra(rg, rg.get_road_type(tile), id)
	return price


static func retrofit(world: SimWorld, tile: Vector2i, id: String) -> bool:
	var rg: RoadGraph = world.road_graph
	var tiles: Array[Vector2i] = deck_tiles(rg, tile)
	if not valid(id) or tiles.is_empty():
		return world._fail_action("Select a bridge deck and a valid type.")
	var cost: int = retrofit_cost(rg, tile, id)
	if cost <= 0:
		return world._fail_action("This bridge already uses that type.")
	if world.funds < cost:
		return world._fail_action("Not enough funds to change this bridge.")
	world.funds -= cost
	for t: Vector2i in tiles:
		rg.extras.bridge_style[t] = id
	world.road_tiles_changed.emit(tiles)
	return true
