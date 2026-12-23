class_name SideWalks
extends RefCounted
## A footpath widened into the outside lane, one side of a straight stretch at a time, and what stands on it. The cars on that side
## lose a lane; the street is nicer for it. Kept in extras.side as bits 0-3 for the widened sides (RoadGraph.DIRS) and above them what
## stands there.

const DECOR_SHIFT: int = 4
const WIDEN_COST: int = 60 # per tile and side
## "value" is added to land value along the stretch.
const DECOR: Dictionary = {
	"plain": {"label": "Plain paving", "cost": 0, "value": 20.0},
	"trees": {"label": "Trees", "cost": 30, "value": 35.0},
	"benches": {"label": "Benches", "cost": 20, "value": 25.0},
	"statue": {"label": "Statues", "cost": 70, "value": 45.0},
	"fountain": {"label": "Fountains", "cost": 50, "value": 45.0},
}
const NAMES: Array[String] = ["north", "east", "south", "west"] # in the order of RoadGraph.DIRS


static func decor_of(value: int) -> String:
	return str(DECOR.keys()[clampi(value >> DECOR_SHIFT, 0, DECOR.size() - 1)])


## The two sides of a straight piece of road, as indexes into RoadGraph.DIRS. Empty for bends, junctions and ends.
static func sides_of(rg: RoadGraph, t: Vector2i) -> Array[int]:
	match rg.get_neighbor_mask(t):
		5: # runs north to south
			return [1, 3]
		10:
			return [0, 2]
	return []


## Whether the cars can give up the outside lane on this many sides and still have one each way.
static func _room_for(rg: RoadGraph, t: Vector2i, count: int) -> bool:
	var road_type: String = rg.get_road_type(t)
	if RoadGraph.is_highway(road_type) or rg.extras.roundabout.has(t):
		return false
	var lanes: int = int(LaneControl.LANES_OF.get(road_type, 1))
	var taken: int = int(rg.extras.middle.has(t) and not RoadReshape.covered(rg, t)) + int(rg.has_bus_lane(t))
	if rg.extras.one_way.has(t):
		return lanes * 2 - count - taken * 2 >= 1
	return lanes - 1 - taken >= 1


## What one change to the stretch holding `from` would do: {"problem", "values", "cost"}. "use" widens those sides ("plain"), puts
## something on the widened sides, or gives the lanes back ("remove"). "values" is what each tile that changes will hold.
static func plan(rg: RoadGraph, from: Vector2i, dirs: Array, use: String) -> Dictionary:
	var values: Dictionary = {}
	var out: Dictionary = {"problem": "", "values": values, "cost": 0}
	var narrow: bool = false
	var cost: int = 0
	for eid: int in BusLanes.stretches(rg, from, from):
		for t: Vector2i in rg.edges[eid]["tiles"] as Array[Vector2i]:
			if rg.is_junction(t) or rg.extras.rail.has(t) or rg.get_level(t) != 0:
				continue
			var now: int = int(rg.extras.side.get(t, 0))
			var bits: int = now & 15
			var decor: int = now >> DECOR_SHIFT
			var sides: Array[int] = sides_of(rg, t)
			if use == "remove":
				bits = 0
			elif use == "plain":
				for dir_v: Variant in dirs:
					if sides.has(int(dir_v)):
						bits |= 1 << int(dir_v)
				if bits != (now & 15) and not _room_for(rg, t, _count(bits)):
					narrow = true
					continue
			elif bits != 0 and DECOR.has(use):
				decor = DECOR.keys().find(use)
			var next: int = 0 if bits == 0 else bits | (decor << DECOR_SHIFT)
			if next == now:
				continue
			values[t] = next
			if use == "plain":
				cost += WIDEN_COST * _count(bits & ~(now & 15))
			elif use != "remove":
				cost += int((DECOR[use] as Dictionary)["cost"]) * _count(bits)
	out["cost"] = cost
	if values.is_empty():
		out["problem"] = "Too narrow. It needs an avenue or wider, or a one-way road" if narrow else "Nothing to change here"
	return out


static func _count(bits: int) -> int:
	var n: int = 0
	for i: int in range(4):
		n += (bits >> i) & 1
	return n


static func apply(world: SimWorld, payload: Dictionary) -> bool:
	var rg: RoadGraph = world.road_graph
	var use: String = str(payload.get("use", ""))
	if use != "remove" and not DECOR.has(use):
		return world._fail_action("Unknown footpath change")
	var todo: Dictionary = plan(rg, payload.get("from", Vector2i(-1, -1)) as Vector2i, payload.get("dirs", []) as Array, use)
	if not str(todo["problem"]).is_empty():
		return world._fail_action(str(todo["problem"]))
	var cost: int = int(todo["cost"])
	if world.funds < cost:
		return world._fail_action("Not enough funds (need $%d, have $%d)" % [cost, world.funds])
	world.funds -= cost
	var changed: Array[Vector2i] = []
	changed.assign((todo["values"] as Dictionary).keys())
	rg.set_side(todo["values"] as Dictionary)
	rg.refresh_lanes()
	world.traffic.dirty = true
	world.road_tiles_changed.emit(changed)
	world.last_action_error = ""
	return true


## The share of its room a stretch keeps: each widened side takes one lane of all there are, counted tile by tile.
static func room_kept(rg: RoadGraph, road_type: String, tiles: Array[Vector2i]) -> float:
	var sides: int = 0
	for t: Vector2i in tiles:
		sides += _count(int(rg.extras.side.get(t, 0)) & 15)
	if sides == 0:
		return 1.0
	var share: float = float(sides) / float(maxi(1, tiles.size() - 2))
	return 1.0 - share / float(int(LaneControl.LANES_OF.get(road_type, 1)) * 2)
