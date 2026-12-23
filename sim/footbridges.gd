class_name Footbridges
extends RefCounted
## A footbridge over a junction: people cross overhead, so the cars do not wait for them and more get through.

const COST: int = 600
const RELIEF: float = 1.15 # the junction passes this many times the cars


## {"problem", "add", "cost"} for one click: a second click on a footbridge takes it down.
static func plan(rg: RoadGraph, t: Vector2i) -> Dictionary:
	var out: Dictionary = {"problem": "", "add": not rg.extras.footbridge.has(t), "cost": 0}
	if not bool(out["add"]):
		return out
	if not rg.has_road(t) or not rg.is_junction(t) or rg.extras.roundabout.has(t) or RoadGraph.is_highway(rg.get_road_type(t)):
		out["problem"] = "Click a city junction, where three or more roads meet"
	elif Flyovers.level_at(rg, t, Flyovers.EAST_WEST) > 0 or Flyovers.level_at(rg, t, Flyovers.NORTH_SOUTH) > 0:
		out["problem"] = "A flyover is in the way"
	else:
		out["cost"] = COST
	return out


static func apply(world: SimWorld, payload: Dictionary) -> bool:
	var t: Vector2i = payload.get("tile", Vector2i(-1, -1)) as Vector2i
	var rg: RoadGraph = world.road_graph
	var todo: Dictionary = plan(rg, t)
	if not str(todo["problem"]).is_empty():
		return world._fail_action(str(todo["problem"]))
	var cost: int = int(todo["cost"])
	if world.funds < cost:
		return world._fail_action("Not enough funds (need $%d, have $%d)" % [cost, world.funds])
	world.funds -= cost
	rg.set_footbridge(t, bool(todo["add"]))
	world.traffic.dirty = true
	var changed: Array[Vector2i] = [t]
	world.road_tiles_changed.emit(changed)
	world.last_action_error = ""
	return true
