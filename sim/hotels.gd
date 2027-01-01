class_name Hotels
extends RefCounted
## Hotels that open by themselves on shop zones: where visitors have no bed, near a sight, the airport or the cruise port,
## a hotel is worth more than one more shop or office, and takes the plot.
## Extended for JOB 21 (Tourism): recognizes cruise_port and airport as hotel magnets and exposes hotel road tiles for visitor routing.

const NEAR: int = 16 # tiles from a sight, the airport or the cruise port
const WANTED: float = 30.0 # beds missing before anyone builds
const GATEWAYS: Array[String] = ["airport", "cruise_port"]


## True where a sight, the airport, or the cruise port is close by.
static func near_sight(world: SimWorld, tile: Vector2i) -> bool:
	for s_v: Variant in world.services.service_buildings.values():
		var s: Dictionary = s_v as Dictionary
		if s.has("unfinished") or s.has("broken"):
			continue
		var def_id: String = str(s["def_id"])
		var attr: float = float(world.services.get_def(def_id).get("attraction", 0.0))
		if attr <= 0.0 and not GATEWAYS.has(def_id):
			continue
		var from: Vector2i = s["origin"] as Vector2i
		var to: Vector2i = from + (s["size"] as Vector2i) - Vector2i.ONE
		var off: Vector2i = tile - tile.clamp(from, to)
		if off.length_squared() <= NEAR * NEAR:
			return true
	return false


## Road tiles beside every active hotel (both plopped landmark hotels and zoned commercial hotels).
static func hotel_tiles(world: SimWorld) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for s_v: Variant in world.services.service_buildings.values():
		var s: Dictionary = s_v as Dictionary
		if s.has("unfinished") or s.has("broken"):
			continue
		var beds: float = float(world.services.get_def(str(s["def_id"])).get("hotel_beds", 0.0))
		if beds <= 0.0:
			continue
		var at: Vector2i = world.traffic.road_beside(world, s["origin"] as Vector2i, s["size"] as Vector2i)
		if at.x >= 0 and not out.has(at):
			out.append(at)
	var ids: Array = world.buildings.keys()
	ids.sort()
	for bid_v: Variant in ids:
		var b: Dictionary = world.buildings[int(bid_v)] as Dictionary
		if bool(b.get("abandoned", false)) or int(b.get("zone_cat", 0)) != Zones.Category.COMMERCIAL:
			continue
		var beds: float = float(world.building_registry.get_def(str(b["def_id"])).get("hotel_beds", 0.0))
		if beds <= 0.0:
			continue
		var at: Vector2i = world.road_graph.nearest_road_tile(b["origin"] as Vector2i)
		if at.x >= 0 and not out.has(at):
			out.append(at)
	return out


## Opens a hotel on this shop plot if one is wanted there. Returns true when it did.
static func try_open(world: SimWorld, lot: Dictionary, density: int, existing: Dictionary, max_stage: int) -> bool:
	var spec: Specialisations = world.specialisations
	# Most towns have too few visitors to look any further.
	if float(spec.amounts.get("tourism", 0.0)) * 0.6 < WANTED:
		return false
	var short: float = float(spec.amounts.get("tourism", 0.0)) * 0.6 - world.services.sum_bonus("hotel_beds") - spec.zoned_beds(world)
	if short < WANTED or not near_sight(world, lot["origin"] as Vector2i):
		return false
	if not existing.is_empty() and float(world.building_registry.get_def(str(existing["def_id"])).get("hotel_beds", 0.0)) > 0.0:
		return false
	var room: Vector2i = lot["size"] as Vector2i
	var best: Dictionary = {}
	for def: Dictionary in world.building_registry.ordered_defs:
		var sz: Array = def.get("size", [1, 1]) as Array
		if float(def.get("hotel_beds", 0.0)) <= 0.0 or int(def.get("density", 1)) > density or int(def.get("stage", 1)) > max_stage or int(sz[0]) > room.x or int(sz[1]) > room.y:
			continue
		# A hotel never leaves fewer people working on the plot than were there before.
		if int(def.get("jobs", 0)) < int(existing.get("jobs", 0)):
			continue
		if best.is_empty() or float(def["hotel_beds"]) > float(best["hotel_beds"]):
			best = def
	if best.is_empty() or not GrowthSystem._has_supply(world, best, existing):
		return false
	GrowthSystem._replace(world, int(lot["id"]), Zones.Category.COMMERCIAL, best, existing)
	spec.add_beds(float(best["hotel_beds"]))
	return true
