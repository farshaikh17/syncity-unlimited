class_name StreetFurniture
extends RefCounted
## What the player wants beside a stretch of street. Benches, bins and flower beds place themselves (see RoadFurniture); here the player
## puts them on a stretch, clears it, or hands it back. Kept in extras.furniture: road tile -> key of USES. No entry means automatic.

## "cost" is per tile. "value" is added to the land value of the tile: a small effect.
const USES: Dictionary = {
	"benches": {"label": "Benches and bins", "cost": 15, "value": 4.0},
	"flowers": {"label": "Flower beds", "cost": 25, "value": 6.0},
	"none": {"label": "Clear the pavement", "cost": 0, "value": 0.0},
}
## The most road tiles that may carry benches or flower beds: this many, and one more for every RESIDENTS_PER_TILE people.
const BASE_LIMIT: int = 60
const RESIDENTS_PER_TILE: int = 100


static func limit(world: SimWorld) -> int:
	return BASE_LIMIT + world.demand_model.pop_total / RESIDENTS_PER_TILE


## Road tiles that carry benches or flower beds now.
static func used(rg: RoadGraph) -> int:
	var n: int = 0
	for use_v: Variant in rg.extras.furniture.values():
		if str(use_v) != "none":
			n += 1
	return n


## Straight road on the ground, not a highway: where there is a pavement with room for things.
static func fits(rg: RoadGraph, t: Vector2i) -> bool:
	var mask: int = rg.get_neighbor_mask(t)
	return (mask == 5 or mask == 10) and rg.get_level(t) == 0 and not RoadGraph.is_highway(rg.get_road_type(t)) \
		and not rg.extras.roundabout.has(t) and not rg.extras.line.has(t)


## What one change to the stretch holding `from` would do: {"problem", "tiles", "cost"}. "use" is a key of USES, or "auto".
static func plan(world: SimWorld, from: Vector2i, use: String) -> Dictionary:
	var rg: RoadGraph = world.road_graph
	var tiles: Array[Vector2i] = []
	var out: Dictionary = {"problem": "", "tiles": tiles, "cost": 0}
	if use != "auto" and not USES.has(use):
		out["problem"] = "Unknown pavement change"
		return out
	var added: int = 0
	for eid: int in BusLanes.stretches(rg, from, from):
		for t: Vector2i in rg.edges[eid]["tiles"] as Array[Vector2i]:
			var now: String = str(rg.extras.furniture.get(t, "auto"))
			if now == use or not fits(rg, t) or tiles.has(t):
				continue
			tiles.append(t)
			if use == "benches" or use == "flowers":
				out["cost"] = int(out["cost"]) + int((USES[use] as Dictionary)["cost"])
				if now != "benches" and now != "flowers":
					added += 1
	if tiles.is_empty():
		out["problem"] = "Nothing to change here"
	elif added > 0 and used(rg) + added > limit(world):
		out["problem"] = "Limit reached: benches and flower beds on %d of %d road squares. A bigger city may have more" % [used(rg), limit(world)]
	return out


static func apply(world: SimWorld, payload: Dictionary) -> bool:
	var use: String = str(payload.get("use", ""))
	var todo: Dictionary = plan(world, payload.get("from", Vector2i(-1, -1)) as Vector2i, use)
	if not str(todo["problem"]).is_empty():
		return world._fail_action(str(todo["problem"]))
	var cost: int = int(todo["cost"])
	if world.funds < cost:
		return world._fail_action("Not enough funds (need $%d, have $%d)" % [cost, world.funds])
	world.funds -= cost
	var changed: Array[Vector2i] = todo["tiles"] as Array[Vector2i]
	for t: Vector2i in changed:
		if use == "auto":
			world.road_graph.extras.furniture.erase(t)
		else:
			world.road_graph.extras.furniture[t] = use
	world.road_tiles_changed.emit(changed)
	world.last_action_error = ""
	return true
