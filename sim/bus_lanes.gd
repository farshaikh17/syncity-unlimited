class_name BusLanes
extends RefCounted
## Bus lanes: one lane each way kept for buses. Buses there pass every queue; cars have less room. Only roads with a lane to spare can have
## one: avenues, highways and one-way roads. How much room is left for cars is "bus_lane_keeps" in data/roads.json.


## The stretches of road from one tile to another. The same tile twice means the stretch between its two junctions.
static func stretches(rg: RoadGraph, from: Vector2i, to: Vector2i) -> Array[int]:
	var out: Array[int] = []
	if not rg.has_road(from) or not rg.has_road(to):
		return out
	if from == to:
		if rg.get_edge_for_tile(from) >= 0:
			out.append(rg.get_edge_for_tile(from))
		return out
	var found: Dictionary = rg.find_shortest_path(from, to)
	if not bool(found["reachable"]):
		found = rg.find_shortest_path(to, from) # drawn against a one-way street
	for eid_v: Variant in found["edge_ids"] as Array:
		if not out.has(int(eid_v)):
			out.append(int(eid_v))
	return out


## What one use of the tool would do: {"problem", "edges", "add"}. It adds a lane, or takes it away when the first stretch has one.
static func plan(rg: RoadGraph, from: Vector2i, to: Vector2i) -> Dictionary:
	var all: Array[int] = stretches(rg, from, to)
	var fit: Array[int] = []
	for eid: int in all:
		var tiles: Array[Vector2i] = rg.edges[eid]["tiles"] as Array[Vector2i]
		for t: Vector2i in tiles:
			if rg.extras.historic.has(t):
				return {"problem": CityStart.HISTORIC_HIGHWAY_MSG, "edges": [], "add": true}
		if rg.can_have_bus_lane(eid):
			fit.append(eid)
	if all.is_empty():
		return {"problem": "Click a road between two junctions, or drag along it", "edges": fit, "add": true}
	if fit.is_empty():
		return {"problem": "Too narrow for a bus lane. It needs an avenue, a highway or a one-way road", "edges": fit, "add": true}
	return {"problem": "", "edges": fit, "add": not bool(rg.edges[fit[0]]["bus_lane"])}


static func apply(world: SimWorld, payload: Dictionary) -> bool:
	var from: Vector2i = payload.get("from", Vector2i(-1, -1)) as Vector2i
	var rg: RoadGraph = world.road_graph
	var todo: Dictionary = plan(rg, from, payload.get("to", from) as Vector2i)
	if not str(todo["problem"]).is_empty():
		return world._fail_action(str(todo["problem"]))
	var changed: Array[Vector2i] = []
	for eid: int in todo["edges"] as Array[int]:
		changed.append_array(rg.set_bus_lane(eid, bool(todo["add"])))
	rg.refresh_lanes()
	world.transit.on_bus_lanes_changed(world)
	world.road_tiles_changed.emit(changed)
	world.last_action_error = ""
	return true
