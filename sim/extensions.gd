class_name Extensions
extends RefCounted
## Wings, bays and halls that are added to a public building: each stands on a free tile right beside it and makes it reach
## further, hold more or run cleaner. A building remembers them as "extensions": [{"id", "tile"}] and "extra": {field: amount}.

const DEFAULT_PATH: String = "res://data/extensions.json"

static var _defs: Dictionary = {}
static var _defs_read: bool = false
const AUTO_SPOT: Vector2i = Vector2i(-1, -1)
const MAX_LEVELS: int = 12
## Upgrade levels have no last one. Each holds 20% more than the level before it, so the numbers stop growing after
## this many levels, far past any city, only so that they cannot run off the end.
const LEVEL_GROWTH_STOPS: int = 80
const LEVEL_SHARE: float = 0.2
const LEVEL_STEP: float = 1.2
const LEVEL_PRICE: float = 1.3
const LEVEL_UPKEEP: float = 1.1
const LEVEL_REACH: int = 8
const LEVEL_PLACES: Array[String] = ["capacity", "school_places", "high_places", "college_places", "hospital_places"]
## How far apart two towers can be for a sky bridge, in tiles.
const BRIDGE_REACH: float = 30.0


const DEF_SHAPE: Dictionary = {"id": TYPE_STRING, "name": TYPE_STRING, "for": TYPE_ARRAY,
	"cost": TYPE_FLOAT, "upkeep": TYPE_FLOAT, "share": TYPE_DICTIONARY, "add": TYPE_DICTIONARY, "max": TYPE_FLOAT, "text": TYPE_STRING}


static func read_definitions(path: String) -> Dictionary:
	var raw: Variant = DefinitionJson.read(path)
	if not raw is Array:
		return {}
	# ModLoader expects dictionaries with IDs in its base array.
	var base: Array[Dictionary] = DefinitionJson.rows(raw, DEF_SHAPE)
	var result: Dictionary = {}
	for d: Dictionary in DefinitionJson.rows(ModLoader.changed("extensions", base), DEF_SHAPE):
		if DefinitionJson.numeric_values(d["share"]) and DefinitionJson.numeric_values(d["add"]):
			result[str(d["id"])] = d
	return result


static func defs() -> Dictionary:
	if not _defs_read:
		_defs = read_definitions(DEFAULT_PATH)
		_defs_read = true
	return _defs


## The public building on this tile, or an empty dictionary.
static func building_at(world: SimWorld, tile: Vector2i) -> Dictionary:
	if tile.x < 0 or tile.y < 0 or tile.x >= world.width or tile.y >= world.height:
		return {}
	var i: int = tile.y * world.width + tile.x
	if world.services.tile_to_service[i] >= 0:
		return world.services.service_buildings[world.services.tile_to_service[i]] as Dictionary
	if world.utilities.tile_to_utility[i] >= 0:
		return world.utilities.utility_buildings[world.utilities.tile_to_utility[i]] as Dictionary
	return {}


static func is_utility(world: SimWorld, tile: Vector2i) -> bool:
	return world.utilities.tile_to_utility[tile.y * world.width + tile.x] >= 0


static func options_for(def_id: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for d_v: Variant in defs().values():
		if ((d_v as Dictionary)["for"] as Array).has(def_id):
			out.append(d_v as Dictionary)
	return out


static func count(b: Dictionary, id: String) -> int:
	var n: int = 0
	for e_v: Variant in (b.get("extensions", []) as Array):
		n += 1 if str((e_v as Dictionary)["id"]) == id else 0
	return n


static func extra(b: Dictionary, field: String) -> float:
	return float((b.get("extra", {}) as Dictionary).get(field, 0.0))


## Why this extension can't be added now; empty when it can.
static func problem(world: SimWorld, tile: Vector2i, id: String, spot: Vector2i = AUTO_SPOT) -> String:
	var b: Dictionary = building_at(world, tile)
	if b.is_empty() or not defs().has(id):
		return "There is nothing to extend here"
	var def: Dictionary = defs()[id] as Dictionary
	if not (def["for"] as Array).has(str(b["def_id"])):
		return "%s doesn't fit this building" % str(def["name"])
	var research: String = str(def.get("research", ""))
	if not research.is_empty() and not world.research.is_researched(research):
		return "Complete the %s research first" % str(world.research.branch_def(research).get("name", research))
	if not is_level(def) and count(b, id) >= int(def["max"]):
		return "This building has all the space for that it can use"
	if def.has("group"):
		for other: Dictionary in options_for(str(b["def_id"])):
			if str(other.get("group", "")) == str(def["group"]) and count(b, str(other["id"])) > 0:
				return "A tower has one crown"
	elif bool(def.get("stack", false)) and levels(b) >= MAX_LEVELS:
		return "The tower is as tall as it can be (%d levels)" % MAX_LEVELS
	var total: int = price(world, b, def) + world.deposits.materials_bill(world, def)
	if world.funds < total:
		return "Not enough funds (need $%d, have $%d)" % [total, world.funds]
	if not bool(def.get("stack", false)):
		if spot != AUTO_SPOT and not _valid_spot(world, Rect2i(b["origin"], b["size"]), spot):
			return "That position is no longer free. Choose another side."
		if find_spot(world, b).x < 0:
			return "No free tile next to it. Clear one first"
	return ""


## Each side has its best free tile; sides are relative to the building's street-facing front.
static func side_spots(world: SimWorld, b: Dictionary) -> Dictionary:
	var area: Rect2i = Rect2i(b["origin"], b["size"])
	var front: Vector2i = Vector2i.DOWN
	var best_road: int = 0
	for dir: Vector2i in [Vector2i.DOWN, Vector2i.RIGHT, Vector2i.UP, Vector2i.LEFT]:
		var road_score: int = 0
		for t: Vector2i in _edge(area, dir):
			if world.road_graph.has_road(t):
				var kind: String = world.road_graph.get_road_type(t)
				road_score += 4 if RoadGraph.is_avenue(kind) else (3 if kind == "road" else 2)
		if road_score > best_road:
			best_road = road_score
			front = dir
	var left: Vector2i = Vector2i(-front.y, front.x)
	var spots: Dictionary = {}
	var directions: Dictionary = {"Left": left, "Right": -left, "Behind": -front, "Front": front}
	for side: String in directions:
		var best: Vector2i = AUTO_SPOT
		var score: int = -1
		for t: Vector2i in _edge(area, directions[side]):
			if _is_free(world, t) and _spot_score(world, t) > score:
				best = t
				score = _spot_score(world, t)
		if best != AUTO_SPOT:
			spots[side] = best
	return spots


static func _edge(area: Rect2i, dir: Vector2i) -> Array[Vector2i]:
	var tiles: Array[Vector2i] = []
	for i: int in range(area.size.x if dir.x == 0 else area.size.y):
		if dir.x == 0:
			tiles.append(Vector2i(area.position.x + i, area.end.y if dir.y > 0 else area.position.y - 1))
		else:
			tiles.append(Vector2i(area.end.x if dir.x > 0 else area.position.x - 1, area.position.y + i))
	return tiles


static func _valid_spot(world: SimWorld, area: Rect2i, t: Vector2i) -> bool:
	if not _is_free(world, t):
		return false
	for dir: Vector2i in RoadGraph.DIRS:
		if area.has_point(t + dir):
			return true
	return false


static func _spot_score(world: SimWorld, t: Vector2i) -> int:
	var score: int = 1
	for d: Vector2i in RoadGraph.DIRS:
		score += 0 if world.road_graph.has_road(t + d) else 1
	return score + (4 if int(world.zone_layer.get_value(t.x, t.y)) == Zones.Type.NONE else 0)


## Legacy automatic placement keeps its original preference and tie order.
static func find_spot(world: SimWorld, b: Dictionary) -> Vector2i:
	var area: Rect2i = Rect2i(b["origin"], b["size"])
	var best: Vector2i = AUTO_SPOT
	var best_score: int = -1
	var ring: Rect2i = area.grow(1)
	for y: int in range(ring.position.y, ring.end.y):
		for x: int in range(ring.position.x, ring.end.x):
			var t: Vector2i = Vector2i(x, y)
			if _valid_spot(world, area, t) and _spot_score(world, t) > best_score:
				best = t
				best_score = _spot_score(world, t)
	return best


static func _is_free(world: SimWorld, t: Vector2i) -> bool:
	if t.x < 0 or t.y < 0 or t.x >= world.width or t.y >= world.height:
		return false
	var i: int = t.y * world.width + t.x
	if world.terrain.is_water_tile(t.x, t.y) or world.road_graph.has_road(t):
		return false
	return world.tile_to_building[i] < 0 and world.utilities.tile_to_utility[i] < 0 and world.services.tile_to_service[i] < 0


## Builds it and pays for it. Returns the reason when it isn't possible.
static func build(world: SimWorld, tile: Vector2i, id: String, chosen: Vector2i = AUTO_SPOT) -> String:
	var why: String = problem(world, tile, id, chosen)
	if not why.is_empty():
		return why
	var b: Dictionary = building_at(world, tile)
	var def: Dictionary = defs()[id] as Dictionary
	var stacked: bool = bool(def.get("stack", false))
	var spot: Vector2i = AUTO_SPOT if stacked else (find_spot(world, b) if chosen == AUTO_SPOT else chosen)
	var utility: bool = is_utility(world, tile)
	world.funds -= price(world, b, def) + world.deposits.take_materials(world, def)
	var list: Array = b.get("extensions", []) as Array
	var changes: Dictionary = _next_changes(world, b, def)
	list.append({"id": id, "tile": spot, "changes": changes})
	b["extensions"] = list
	if stacked:
		# A section built upwards takes no land; it goes with the building.
		_apply(b, changes, 1.0)
		if id == "sky_transport":
			link_towers(world, b)
		return ""
	var i: int = spot.y * world.width + spot.x
	if utility:
		world.utilities.tile_to_utility[i] = int(b["id"])
	else:
		world.services.tile_to_service[i] = int(b["id"])
	if int(world.zone_layer.get_value(spot.x, spot.y)) != Zones.Type.NONE:
		world.zone_layer.set_value(spot.x, spot.y, float(Zones.Type.NONE))
	# Use the same footprint clearing path as a new public building, even
	# when the tile wasn't zoned. Otherwise trees can obscure the new part.
	var area: Rect2i = Rect2i(spot, Vector2i.ONE)
	world.wide.clear_trees_in_rect(area)
	world.clear_lots_in(area)
	_apply(b, changes, 1.0)
	return ""


static func _base_def(world: SimWorld, b: Dictionary) -> Dictionary:
	var id: String = str(b["def_id"])
	return world.services.get_def(id) if world.services.has_def(id) else world.utilities.get_def(id)


static func is_level(def: Dictionary) -> bool:
	return bool(def.get("level", false))


## The upgrade level this building has reached; 0 for one that was never upgraded.
static func level_of(b: Dictionary) -> int:
	for def: Dictionary in options_for(str(b.get("def_id", ""))):
		if is_level(def):
			return count(b, str(def["id"]))
	return 0


## How big level n is, as a share of the building it started as.
static func _level_factor(n: int) -> float:
	return LEVEL_SHARE * pow(LEVEL_STEP, float(mini(n, LEVEL_GROWTH_STOPS) - 1))


## What adding this to this building costs now, without materials.
static func price(world: SimWorld, b: Dictionary, def: Dictionary) -> int:
	if not is_level(def):
		return int(def["cost"])
	var base: Dictionary = _base_def(world, b)
	return roundi(_level_factor(count(b, str(def["id"])) + 1) * LEVEL_PRICE * float(base.get("cost", 0)))


## What it adds to the monthly running cost.
static func monthly(world: SimWorld, b: Dictionary, def: Dictionary) -> int:
	return roundi(float(_next_changes(world, b, def)["upkeep"]))


static func _next_changes(world: SimWorld, b: Dictionary, def: Dictionary) -> Dictionary:
	var base: Dictionary = _base_def(world, b)
	if not is_level(def):
		return _changes(def, base)
	var factor: float = _level_factor(count(b, str(def["id"])) + 1)
	var out: Dictionary = {"radius_tiles": float(LEVEL_REACH), "upkeep": float(roundi(factor * LEVEL_UPKEEP * float(base.get("upkeep", 0))))}
	for key: String in LEVEL_PLACES:
		if base.has(key):
			out[key] = float(roundi(factor * float(base[key])))
	return out


## What this extension changes on this building, in plain amounts.
static func _changes(def: Dictionary, base: Dictionary) -> Dictionary:
	var out: Dictionary = (def["add"] as Dictionary).duplicate()
	out["upkeep"] = float(def["upkeep"])
	for key: Variant in (def["share"] as Dictionary).keys():
		out[key] = float(out.get(key, 0.0)) + float((def["share"] as Dictionary)[key]) * float(base.get(key, 0.0))
	return out


static func _apply(b: Dictionary, changes: Dictionary, sign_f: float) -> void:
	for key_v: Variant in changes.keys():
		var key: String = str(key_v)
		var amount: float = float(changes[key_v]) * sign_f
		# These are read straight from the building; everything else is asked for through extra().
		if key == "capacity" or key == "radius_tiles" or key == "upkeep":
			b[key] = int(b.get(key, 0)) + roundi(amount)
		elif key == "pollution":
			b[key] = maxf(0.0, float(b.get(key, 0.0)) + amount)
		else:
			var more: Dictionary = b.get("extra", {}) as Dictionary
			more[key] = float(more.get(key, 0.0)) + amount
			b["extra"] = more


## Takes down the extension on this tile. False when the tile belongs to the building itself.
static func remove_at(b: Dictionary, tile: Vector2i, tile_ids: PackedInt32Array, width: int) -> bool:
	var list: Array = b.get("extensions", []) as Array
	for k: int in range(list.size()):
		var e: Dictionary = list[k] as Dictionary
		if (e["tile"] as Vector2i) == tile:
			_apply(b, e["changes"] as Dictionary, -1.0)
			list.remove_at(k)
			tile_ids[tile.y * width + tile.x] = -1
			return true
	return false


static func release_tiles(b: Dictionary, tile_ids: PackedInt32Array, width: int) -> void:
	for e_v: Variant in (b.get("extensions", []) as Array):
		var t: Vector2i = (e_v as Dictionary)["tile"] as Vector2i
		if t.x >= 0 and tile_ids[t.y * width + t.x] == int(b["id"]):
			tile_ids[t.y * width + t.x] = -1


## Levels stacked on a tower, not counting its crown.
static func levels(b: Dictionary) -> int:
	var n: int = 0
	for e_v: Variant in (b.get("extensions", []) as Array):
		var id: String = str((e_v as Dictionary)["id"])
		n += 1 if FutureLandmarks.SECTIONS.has(id) else 0
	return n


## The tile of a tower that its sky bridge stops at.
static func bridge_tile(b: Dictionary) -> Vector2i:
	return (b["origin"] as Vector2i) + (b["size"] as Vector2i) / 2


## A sky bridge from this tower's transport level to the nearest other tower that has one, when one stands close enough.
static func link_towers(world: SimWorld, b: Dictionary) -> void:
	var from: Vector2i = bridge_tile(b)
	var best: Vector2i = Vector2i(-1, -1)
	var best_d: float = BRIDGE_REACH + 0.5
	for other_v: Variant in world.services.service_buildings.values():
		var other: Dictionary = other_v as Dictionary
		if int(other["id"]) == int(b["id"]) or count(other, "sky_transport") == 0:
			continue
		var d: float = Vector2(bridge_tile(other) - from).length()
		if d < best_d:
			best_d = d
			best = bridge_tile(other)
	if best.x >= 0:
		world.transit.add_bridge(world, from, best)


## The levels of a tower in the order they were added, and its crown, packed into one number for the picture.
static func stack_variant(b: Dictionary) -> int:
	var order: Array[int] = []
	var crown: int = 0
	for e_v: Variant in (b.get("extensions", []) as Array):
		var id: String = str((e_v as Dictionary)["id"])
		if FutureLandmarks.SECTIONS.has(id):
			order.append(FutureLandmarks.SECTIONS.find(id))
		elif FutureLandmarks.CROWNS.has(id):
			crown = FutureLandmarks.CROWNS.find(id) + 1
	return FutureLandmarks.pack_levels(order, crown)
