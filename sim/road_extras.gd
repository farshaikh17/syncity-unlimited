class_name RoadExtras
extends RefCounted
## What a road tile has beyond its type: the way traffic must flow, whether it is a bridge, tunnel or ramp, and whether it is part of a
## roundabout. Kept apart from the tile map so old saves load unchanged. Saved with the runtime state.

var one_way: Dictionary = {} # Vector2i tile -> direction index into RoadGraph.DIRS that traffic must follow
var levels: Dictionary = {} # Vector2i tile -> RoadGraph.LEVEL_*
var roundabout: Dictionary = {} # Vector2i tile -> true
var junction: Dictionary = {} # Vector2i tile -> "stop" or "lights", the player's choice for a junction (none = automatic)
var span: Dictionary = {} # Vector2i tile -> direction index (into RoadGraph.DIRS) of a bridge deck passing over the road on this tile
var no_trucks: Dictionary = {} # Vector2i tile -> true on a road where trucks are banned
var bus_lane: Dictionary = {} # Vector2i tile -> true on a road with a lane kept for buses
var toll: Dictionary = {} # Vector2i tile -> "booth" or "auto", see Tolls
var toll_price: int = 2 # dollars, the same on every tolled road
var lanes: Dictionary = {} # Vector2i junction -> [lanes of arm 0..3, bits of the arms it had]; see LaneControl
var lane_fit: Dictionary = {} # Vector2i junction -> how much more it passes with those lanes. Worked out, so undo leaves it alone
var auto_lanes: Dictionary = {} # Vector2i junction -> [lanes of arm 0..3, bits of the arms it had]; auto-set by the game
var signal_plans: Dictionary = {} # Vector2i junction -> Dictionary plan from SignalTiming
var signal_efficiency: Dictionary = {} # Vector2i junction -> float efficiency multiplier (1.0 .. 1.30)
var turned_away: Dictionary = {} # Vector2i junction -> cars a day that made a turn the player has forbidden, counted when it was forbidden
var rail: Dictionary = {} # Vector2i tile -> true on a road with a railway down the middle. Worked out from the train lines
var middle: Dictionary = {} # Vector2i tile -> what the middle of a reshaped road is used for, see RoadReshape.USES
var footbridge: Dictionary = {} # Vector2i junction -> true, see Footbridges
var side: Dictionary = {} # Vector2i -> int, widened footpaths, see SideWalks
var flyover: Dictionary = {} # Vector2i tile -> levels of the flyovers over it, see Flyovers
var furniture: Dictionary = {} # Vector2i -> String, what the player wants on the pavement, see StreetFurniture
var line: Dictionary = {} # Vector2i tile -> Vector2 offset (in tiles) to the true line of a free-angle or bent road
var bridge_style: Dictionary = {} # Tile -> bridge type; absent is beam.
var centers: Array = [] # [{"c": Vector2i, "r": int}] of built roundabouts, for drawing the island
var historic: Dictionary = {} # Vector2i tile -> true on the starting historic highway (cannot be edited or removed)


func erase_tile(t: Vector2i) -> void:
	one_way.erase(t)
	levels.erase(t)
	roundabout.erase(t)
	junction.erase(t)
	no_trucks.erase(t)
	bus_lane.erase(t)
	toll.erase(t)
	rail.erase(t)
	middle.erase(t)
	flyover.erase(t)
	footbridge.erase(t)
	side.erase(t)
	furniture.erase(t)
	lanes.erase(t)
	auto_lanes.erase(t)
	signal_plans.erase(t)
	signal_efficiency.erase(t)
	lane_fit.erase(t)
	turned_away.erase(t)
	line.erase(t)
	bridge_style.erase(t)


func is_empty() -> bool:
	return one_way.is_empty() and levels.is_empty() and roundabout.is_empty() and junction.is_empty() and span.is_empty() and no_trucks.is_empty() and bus_lane.is_empty() and rail.is_empty() and middle.is_empty() and toll.is_empty() and flyover.is_empty() and footbridge.is_empty() and side.is_empty() and furniture.is_empty() and lanes.is_empty() and auto_lanes.is_empty() and signal_plans.is_empty() and line.is_empty() and bridge_style.is_empty() and centers.is_empty() and historic.is_empty()


## Whether a tile lies on the island of a roundabout.
func inside_roundabout(t: Vector2i) -> bool:
	for entry_v: Variant in centers:
		var entry: Dictionary = entry_v as Dictionary
		if Vector2(t - (entry["c"] as Vector2i)).length() < float(int(entry["r"])) - 0.5 and not roundabout.has(t):
			return true
	return false


## Forgets the islands of roundabouts whose ring is no longer whole.
func drop_broken_roundabouts() -> void:
	var kept: Array = []
	for entry_v: Variant in centers:
		var entry: Dictionary = entry_v as Dictionary
		var whole: bool = true
		for t: Vector2i in RoadShapes.ring(entry["c"] as Vector2i, int(entry["r"]), Rect2i(-100000, -100000, 200000, 200000)):
			if not roundabout.has(t):
				whole = false
				break
		if whole:
			kept.append(entry)
	centers = kept


## Everything this keeps about one tile, so undo can put it back exactly.
func tile_state(t: Vector2i) -> Array:
	var state: Array = [one_way.get(t), levels.get(t), roundabout.get(t), junction.get(t), span.get(t), no_trucks.get(t), bus_lane.get(t), lanes.get(t), middle.get(t), toll.get(t), flyover.get(t), footbridge.get(t), side.get(t), line.get(t)]
	# Comes last and only where the player made a choice, so every other tile's state is as it was.
	if furniture.has(t) or bridge_style.has(t):
		state.append(furniture.get(t))
	if bridge_style.has(t):
		state.append(bridge_style[t])
	return state


## Adds every tile where this and an older copy differ to `into`. Maps that are the same cost almost nothing.
func add_changes(old: RoadExtras, into: Dictionary) -> void:
	var now: Array[Dictionary] = [one_way, levels, roundabout, junction, span, no_trucks, bus_lane, lanes, middle, toll, flyover, footbridge, side, line, furniture, bridge_style]
	var before: Array[Dictionary] = [old.one_way, old.levels, old.roundabout, old.junction, old.span, old.no_trucks, old.bus_lane, old.lanes, old.middle, old.toll, old.flyover, old.footbridge, old.side, old.line, old.furniture, old.bridge_style]
	for i: int in range(now.size()):
		if now[i] == before[i]:
			continue
		for t_v: Variant in now[i]:
			if now[i][t_v] != before[i].get(t_v):
				into[t_v] = true
		for t_v: Variant in before[i]:
			if not now[i].has(t_v):
				into[t_v] = true


func set_tile_state(t: Vector2i, state: Array) -> void:
	var maps: Array[Dictionary] = [one_way, levels, roundabout, junction, span, no_trucks, bus_lane, lanes, middle, toll, flyover, footbridge, side, line, furniture, bridge_style]
	for i: int in range(maps.size()):
		if i >= state.size() or state[i] == null:
			maps[i].erase(t)
		else:
			maps[i][t] = state[i]
	if not lanes.has(t):
		lane_fit.erase(t)
		turned_away.erase(t)


func copy() -> RoadExtras:
	var out: RoadExtras = RoadExtras.new()
	out.one_way = one_way.duplicate()
	out.levels = levels.duplicate()
	out.roundabout = roundabout.duplicate()
	out.junction = junction.duplicate()
	out.span = span.duplicate()
	out.no_trucks = no_trucks.duplicate()
	out.bus_lane = bus_lane.duplicate()
	out.toll = toll.duplicate()
	out.toll_price = toll_price
	out.lanes = lanes.duplicate()
	out.auto_lanes = auto_lanes.duplicate()
	out.signal_plans = signal_plans.duplicate(true)
	out.signal_efficiency = signal_efficiency.duplicate()
	out.rail = rail.duplicate()
	out.middle = middle.duplicate()
	out.flyover = flyover.duplicate()
	out.footbridge = footbridge.duplicate()
	out.side = side.duplicate()
	out.line = line.duplicate()
	out.furniture = furniture.duplicate()
	out.bridge_style = bridge_style.duplicate()
	out.lane_fit = lane_fit.duplicate()
	out.turned_away = turned_away.duplicate()
	out.centers = centers.duplicate(true)
	out.historic = historic.duplicate()
	return out
