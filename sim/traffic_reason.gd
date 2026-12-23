class_name TrafficReason
extends RefCounted
## Why someone travels to work the way they do, worked out with the same choice the traffic step makes
## between driving and public transport. `tiles` is the way they drive, home first, as counted by traffic.


## Minutes to drive along `tiles` as full as the roads are now. A road used in part counts in part.
static func car_minutes(world: SimWorld, tiles: Array[Vector2i]) -> float:
	var rg: RoadGraph = world.road_graph
	var used: Dictionary = {} # edge id -> tiles of the way on it
	for t: Vector2i in tiles:
		var eid: int = rg.get_edge_for_tile(t)
		if eid >= 0 and eid < rg.edges.size():
			used[eid] = int(used.get(eid, 0)) + 1
	var total: float = 0.0
	for eid: int in used:
		var length: int = maxi(1, (rg.edges[eid]["tiles"] as Array).size())
		total += rg.get_edge_minutes(eid, float(world.traffic.edge_volumes.get(eid, 0.0))) * minf(1.0, float(used[eid]) / float(length))
	return total


## A few plain sentences. The same person (`seed_v`) always makes the same choice while the city stays as it is.
static func explain(world: SimWorld, tiles: Array[Vector2i], seed_v: int) -> String:
	if tiles.size() < 2:
		return ""
	var transit: TransitSystem = world.transit
	var home: Vector2i = tiles[0]
	var work: Vector2i = tiles[tiles.size() - 1]
	var car: float = car_minutes(world, tiles)
	var by_car: String = "Drives to work, about %d min." % maxi(1, roundi(car))
	if not transit.has_lines():
		return by_car + " There are no transit lines yet."
	if transit.nearby(world, home).is_empty():
		return by_car + " No stop is close enough to home to walk to."
	if transit.nearby(world, work).is_empty():
		return by_car + " No stop is close enough to work."
	var ride: Dictionary = transit.consider(world, home, work, car)
	if ride.is_empty():
		return by_car + " The lines near home do not connect to the lines near work."
	var names: PackedStringArray = PackedStringArray()
	var full: bool = false
	for leg_v: Variant in ride["rides"] as Array:
		var line: Dictionary = transit.lines[int((leg_v as Array)[0])] as Dictionary
		names.append(str(line["name"]))
		full = full or float(line["load"]) > 1.0
	var way: String = " then ".join(names)
	var minutes: int = maxi(1, roundi(transit.travel_minutes(ride)))
	var percent: int = roundi(float(ride["share"]) * 100.0)
	var crowded: String = " The line is full, so more vehicles would help." if full else ""
	var park: int = roundi(float(transit.cfg.get("car_fixed_minutes", 4.0)))
	if absi(seed_v) % 100 < percent:
		return "Takes %s to work, about %d min. Driving would be %d min plus %d to park. %d%% on this trip ride.%s" % [way, minutes, maxi(1, roundi(car)), park, percent, crowded]
	return by_car + " %s would take %d min, against %d by car with parking. %d%% on this trip ride.%s" % [way, minutes, maxi(1, roundi(car)) + park, percent, crowded]
