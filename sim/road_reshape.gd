class_name RoadReshape
extends RefCounted
## Takes a lane out of each side of a road and gives the middle another use. Roads with a lane to spare can do it: those with four lanes
## or more and one-way roads. The ground under a flyover is free, so any road can use it there at no cost in room. Otherwise traffic has less room; the street around it gets quieter or pleasanter. "open" gives the lanes back.

## "value" is added to land value on the road, "noise" scales the traffic noise there, "keeps" is the share of the lost room that
## people on bicycles give back.
const USES: Dictionary = {
	"park": {"label": "Park strip", "cost": 60, "value": 40.0, "noise": 0.4, "keeps": 0.0},
	"trees": {"label": "Trees", "cost": 30, "value": 20.0, "noise": 0.5, "keeps": 0.0},
	"cycle": {"label": "Cycle path", "cost": 40, "value": 15.0, "noise": 0.8, "keeps": 0.5},
	"pavement": {"label": "Wide pavement", "cost": 40, "value": 25.0, "noise": 0.9, "keeps": 0.0},
	"parking": {"label": "Parking", "cost": 20, "value": 8.0, "noise": 1.0, "keeps": 0.0},
}


## Lanes there are now on each side, counting both directions of a one-way road as one side.
static func side_lanes(road_type: String, one_way: bool) -> int:
	return int(LaneControl.LANES_OF.get(road_type, 1)) * (2 if one_way else 1)


## Whether a flyover stands high enough over this tile for the ground under it to be used.
static func covered(rg: RoadGraph, t: Vector2i) -> bool:
	for axis: int in [Flyovers.EAST_WEST, Flyovers.NORTH_SOUTH]:
		var rise: Vector2 = Flyovers.deck_heights(rg, t, axis)
		if minf(rise.x, rise.y) >= 2.0:
			return true
	return false


## Whether this tile of a road can have its middle used.
static func fits(rg: RoadGraph, t: Vector2i) -> bool:
	return covered(rg, t) or side_lanes(rg.get_road_type(t), rg.extras.one_way.has(t)) >= 2


static func can_reshape(rg: RoadGraph, eid: int) -> bool:
	var edge: Dictionary = rg.edges[eid]
	var road_type: String = str(edge["road_type"])
	if RoadGraph.is_highway(road_type) or bool(edge["roundabout"]) or (edge["tiles"] as Array).size() < 3:
		return false
	if side_lanes(road_type, int(edge["flow"]) != 0) >= 2:
		return true
	for t: Vector2i in edge["tiles"] as Array[Vector2i]:
		if covered(rg, t):
			return true
	return false


## The share of its room a reshaped road keeps.
static func room_kept(road_type: String, one_way: bool, use: String) -> float:
	var lanes: int = side_lanes(road_type, one_way)
	if lanes < 2 or not USES.has(use):
		return 1.0
	return 1.0 - (1.0 - float((USES[use] as Dictionary)["keeps"])) / float(lanes)


## What one use of the tool would do: {"problem", "edges", "tiles", "cost"}. Tiles are only those that would change.
static func plan(rg: RoadGraph, from: Vector2i, to: Vector2i, use: String) -> Dictionary:
	var all: Array[int] = BusLanes.stretches(rg, from, to)
	var fit: Array[int] = []
	var tiles: Array[Vector2i] = []
	var out: Dictionary = {"problem": "", "edges": fit, "tiles": tiles, "cost": 0}
	for eid: int in all:
		if not can_reshape(rg, eid):
			continue
		fit.append(eid)
		var spare: bool = side_lanes(str(rg.edges[eid]["road_type"]), int(rg.edges[eid]["flow"]) != 0) >= 2
		var path: Array[Vector2i] = rg.edges[eid]["tiles"] as Array[Vector2i]
		for i: int in range(path.size()):
			var t: Vector2i = path[i]
			if rg.is_junction(t) or rg.extras.rail.has(t) or rg.get_level(t) == RoadGraph.LEVEL_TUNNEL or tiles.has(t):
				continue
			if use != "open" and not spare and not covered(rg, t):
				continue
			if str(rg.extras.middle.get(t, "open")) != use:
				tiles.append(t)
	if all.is_empty():
		out["problem"] = "Click a road between two junctions, or drag along it"
	elif fit.is_empty():
		out["problem"] = "No lane to spare. It needs a road with four lanes or more, a one-way road or a flyover over it"
	elif tiles.is_empty():
		out["problem"] = "Nothing to change here"
	out["cost"] = tiles.size() * int((USES.get(use, {}) as Dictionary).get("cost", 0))
	return out


static func apply(world: SimWorld, payload: Dictionary) -> bool:
	var from: Vector2i = payload.get("from", Vector2i(-1, -1)) as Vector2i
	var use: String = str(payload.get("use", ""))
	if use != "open" and not USES.has(use):
		return world._fail_action("Unknown use for the middle of a road")
	var rg: RoadGraph = world.road_graph
	var todo: Dictionary = plan(rg, from, payload.get("to", from) as Vector2i, use)
	if not str(todo["problem"]).is_empty():
		return world._fail_action(str(todo["problem"]))
	var cost: int = int(todo["cost"])
	if world.funds < cost:
		return world._fail_action("Not enough funds (need $%d, have $%d)" % [cost, world.funds])
	world.funds -= cost
	var changed: Array[Vector2i] = todo["tiles"] as Array[Vector2i]
	rg.set_middle(changed, use)
	rg.refresh_lanes()
	world.traffic.dirty = true
	world.transit.on_bus_lanes_changed(world)
	world.road_tiles_changed.emit(changed)
	world.last_action_error = ""
	return true
