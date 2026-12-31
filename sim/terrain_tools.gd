class_name TerrainTools
extends RefCounted
## P5-5 Terrain tools: raise, lower, level, smooth, slope, river, lake and forest brush.
## Free until the city is founded (first road, zone, building or day), paid afterwards. Land that is already built on is never
## touched, so a brush can't break roads, lots or buildings.

enum Tool { RAISE, LOWER, LEVEL, SMOOTH, SLOPE, RIVER, LAKE, FOREST }

## How fast a dug bank rises, in metres a tile, and how far beyond the shore it is still shaped.
const BANK_SLOPE: float = 1.6
const BANK_REACH: float = 2.0
const TOOL_IDS: Array[String] = ["raise", "lower", "level", "smooth", "slope", "river", "lake", "forest"]
const TOOL_NAMES: Array[String] = ["Raise land", "Lower land", "Level land", "Smooth land", "Slope", "River", "Lake", "Plant forest"]
const MIN_HEIGHT: float = -14.0
const MAX_HEIGHT: float = 120.0

const DEFAULT_RULES: Dictionary = {
	"cost_per_tile": {"raise": 8, "lower": 8, "level": 6, "smooth": 4, "slope": 6, "river": 14, "lake": 14, "forest": 3},
	"raise_step": 1.5,
	"max_radius": 8,
	"river_depth": 3.0,
	"lake_depth": 4.0,
	"river_width": 2,
}


static func tool_from_id(id: String) -> int:
	return TOOL_IDS.find(id)


## True once anything has been built, so terrain work costs money.
static func is_founded(world: SimWorld) -> bool:
	return world.wide.founded or world.tick_count > world.start_tick or not world.buildings.is_empty()


static func rules(world: SimWorld) -> Dictionary:
	var out: Dictionary = DEFAULT_RULES.duplicate(true)
	var custom: Dictionary = world.tuning.get("terrain_tools", {}) as Dictionary
	for key: Variant in custom.keys():
		out[key] = custom[key]
	return out


## Levels a new, empty map and clears its forests, so the player can shape the land from nothing.
static func flatten(world: SimWorld) -> void:
	var cfg: Dictionary = world.tuning.get("terrain", {}) as Dictionary
	world.terrain.heights.fill(float(cfg.get("base_elevation", 2.0)))
	for y: int in range(world.height):
		for x: int in range(world.width):
			world.wide.set_forest(Vector2i(x, y), false)
	commit_change(world, {Vector2i(0, 0): true, Vector2i(world.width - 1, world.height - 1): true})


## Corners that touch a built tile stay as they are.
static func _is_occupied(world: SimWorld, tx: int, ty: int) -> bool:
	if not world.terrain.in_tile_bounds(tx, ty):
		return false
	var idx: int = ty * world.width + tx
	return world.road_graph.has_road(Vector2i(tx, ty)) or world.transit.is_historic_rail(Vector2i(tx, ty)) or world.tile_to_building[idx] >= 0 \
		or world.utilities.tile_to_utility[idx] >= 0 or world.services.tile_to_service[idx] >= 0


static func corner_locked(world: SimWorld, cx: int, cy: int) -> bool:
	for oy: int in range(-1, 1):
		for ox: int in range(-1, 1):
			if _is_occupied(world, cx + ox, cy + oy):
				return true
	return false


## What a brush stroke would cost, for the hint next to the mouse.
static func estimate_cost(world: SimWorld, tool_id: int, tiles: Array[Vector2i], strength: float = 1.0) -> int:
	if tool_id < 0 or tool_id >= TOOL_IDS.size() or not is_founded(world):
		return 0
	if (tool_id == Tool.RIVER or tool_id == Tool.LAKE) and not tiles.is_empty() \
			and tiles.all(func(t: Vector2i) -> bool: return world.terrain.is_water_tile(t.x, t.y)):
		return 0  # already dug: nothing to pay for
	if tool_id != Tool.SLOPE and tool_id != Tool.FOREST:
		return int(_brush_plan(world, tool_id, tiles, strength)["cost"])
	var per: int = int((rules(world)["cost_per_tile"] as Dictionary).get(TOOL_IDS[tool_id], 5))
	return per * tiles.size()


## Shared quote for terrain editing and the existing cost hint.
static func _brush_plan(world: SimWorld, tool_id: int, tiles: Array[Vector2i], strength: float = 1.0) -> Dictionary:
	var cfg: Dictionary = rules(world)
	return TerrainBrushPlan.make(world.terrain, TOOL_IDS[tool_id], tiles, strength,
		int((cfg["cost_per_tile"] as Dictionary).get(TOOL_IDS[tool_id], 5)),
		not is_founded(world), func(x: int, y: int) -> bool: return corner_locked(world, x, y),
		float(cfg["raise_step"]), float(cfg["river_depth"] if tool_id == Tool.RIVER else cfg["lake_depth"]),
		MIN_HEIGHT, MAX_HEIGHT)


## Tiles of a round brush, clipped to the map.
static func brush_tiles(world: SimWorld, center: Vector2i, radius: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var r: int = clampi(radius, 0, int(rules(world)["max_radius"]))
	for dy: int in range(-r, r + 1):
		for dx: int in range(-r, r + 1):
			if dx * dx + dy * dy <= r * r + r / 2:
				var t: Vector2i = center + Vector2i(dx, dy)
				if world.terrain.in_tile_bounds(t.x, t.y):
					out.append(t)
	return out


## Applies one brush stroke. `from_tile` is the other end for river and slope. Returns {ok, reason, cost, rect}.
static func apply(world: SimWorld, tool_id: int, center: Vector2i, radius: int = 3, from_tile: Vector2i = Vector2i(-1, -1), strength: float = 1.0) -> Dictionary:
	world.finish_day()
	var result: Dictionary = {"ok": false, "reason": "", "cost": 0, "rect": Rect2i()}
	if tool_id < 0 or tool_id >= TOOL_IDS.size():
		result["reason"] = "Unknown terrain tool"
		return result
	if not world.terrain.in_tile_bounds(center.x, center.y):
		result["reason"] = "Outside the map"
		return result
	if tool_id == Tool.FOREST:
		return _plant_forest(world, center, radius, result)
	var tiles: Array[Vector2i] = []
	if (tool_id == Tool.RIVER or tool_id == Tool.SLOPE) and world.terrain.in_tile_bounds(from_tile.x, from_tile.y) and from_tile != center:
		tiles = _line_tiles(world, from_tile, center, radius if tool_id == Tool.SLOPE else int(rules(world)["river_width"]))
	else:
		tiles = brush_tiles(world, center, radius)
	var plan: Dictionary = {}
	var cost: int = 0
	if tool_id == Tool.SLOPE:
		cost = estimate_cost(world, tool_id, tiles)
	else:
		plan = _brush_plan(world, tool_id, tiles, strength)
		cost = int(plan["cost"])
	if cost > world.funds:
		result["reason"] = "Not enough funds (need $%d, have $%d)" % [cost, world.funds]
		return result
	var changed: Dictionary = {}
	# Water is dug around a line (a river) or a point (a lake); `edge` is how far from it the new shore runs, in tiles.
	var dragged: bool = tool_id == Tool.RIVER and world.terrain.in_tile_bounds(from_tile.x, from_tile.y) and from_tile != center
	var water_a: Vector2 = Vector2(from_tile if dragged else center) + Vector2(0.5, 0.5)
	var water_b: Vector2 = Vector2(center) + Vector2(0.5, 0.5)
	var edge: float = 1.5 + float(int(rules(world)["river_width"]) / 2 if dragged else clampi(radius, 0, int(rules(world)["max_radius"])))
	if tool_id == Tool.SLOPE:
		_slope(world, center, from_tile, tiles, changed)
	elif tool_id == Tool.RIVER:
		_carve(world, water_a, water_b, edge, float(rules(world)["river_depth"]), changed)
	elif tool_id == Tool.LAKE:
		_carve(world, water_a, water_b, edge, float(rules(world)["lake_depth"]), changed)
	elif TerrainBrushPlan.apply(world.terrain, plan, func(x: int, y: int) -> bool: return corner_locked(world, x, y)):
		changed = plan["after"]
	if changed.is_empty():
		result["reason"] = str(plan.get("reason", ""))
		if str(result["reason"]).is_empty():
			result["reason"] = "Nothing changed. Built-up land can't be reshaped"
		return result
	var rect: Rect2i = commit_change(world, changed)
	world.funds -= cost
	result["ok"] = true
	result["cost"] = cost
	result["rect"] = rect
	return result


static func _line_tiles(world: SimWorld, a: Vector2i, b: Vector2i, width: int) -> Array[Vector2i]:
	var seen: Dictionary = {}
	var out: Array[Vector2i] = []
	var steps: int = maxi(absi(b.x - a.x), absi(b.y - a.y))
	var half: int = maxi(0, width / 2)
	for i: int in range(steps + 1):
		var t: float = float(i) / float(maxi(1, steps))
		var p: Vector2i = Vector2i(roundi(lerpf(float(a.x), float(b.x), t)), roundi(lerpf(float(a.y), float(b.y), t)))
		for dy: int in range(-half, half + 1):
			for dx: int in range(-half, half + 1):
				var q: Vector2i = p + Vector2i(dx, dy)
				if world.terrain.in_tile_bounds(q.x, q.y) and not seen.has(q):
					seen[q] = true
					out.append(q)
	return out


## Every corner of the given tiles that may change, once.
static func _corners(world: SimWorld, tiles: Array[Vector2i]) -> Array[Vector2i]:
	var seen: Dictionary = {}
	var out: Array[Vector2i] = []
	for t: Vector2i in tiles:
		for oy: int in range(2):
			for ox: int in range(2):
				var c: Vector2i = t + Vector2i(ox, oy)
				if not seen.has(c):
					seen[c] = true
					if not corner_locked(world, c.x, c.y):
						out.append(c)
	return out


static func put_corner(world: SimWorld, c: Vector2i, h: float, changed: Dictionary) -> void:
	var nh: float = clampf(h, MIN_HEIGHT, MAX_HEIGHT)
	if not is_equal_approx(world.terrain.get_corner_height(c.x, c.y), nh):
		world.terrain.set_corner_height(c.x, c.y, nh)
		changed[c] = true


static func _shift(world: SimWorld, tiles: Array[Vector2i], delta: float, changed: Dictionary) -> void:
	var center: Vector2 = Vector2.ZERO
	for t: Vector2i in tiles:
		center += Vector2(t)
	center /= float(maxi(1, tiles.size()))
	var reach: float = 1.0
	for t: Vector2i in tiles:
		reach = maxf(reach, Vector2(t).distance_to(center))
	for c: Vector2i in _corners(world, tiles):
		var fall: float = 1.0 - 0.6 * clampf(Vector2(c).distance_to(center) / (reach + 1.0), 0.0, 1.0)
		put_corner(world, c, world.terrain.get_corner_height(c.x, c.y) + delta * fall, changed)


static func _level(world: SimWorld, tiles: Array[Vector2i], changed: Dictionary) -> void:
	var corners: Array[Vector2i] = _corners(world, tiles)
	if corners.is_empty():
		return
	var sum: float = 0.0
	for c: Vector2i in corners:
		sum += world.terrain.get_corner_height(c.x, c.y)
	var avg: float = sum / float(corners.size())
	for c: Vector2i in corners:
		put_corner(world, c, avg, changed)


static func _smooth(world: SimWorld, tiles: Array[Vector2i], changed: Dictionary) -> void:
	var corners: Array[Vector2i] = _corners(world, tiles)
	var next: Dictionary = {}
	for c: Vector2i in corners:
		var sum: float = 0.0
		for oy: int in range(-1, 2):
			for ox: int in range(-1, 2):
				sum += world.terrain.get_corner_height(c.x + ox, c.y + oy)
		next[c] = lerpf(world.terrain.get_corner_height(c.x, c.y), sum / 9.0, 0.6)
	for c_v: Variant in next.keys():
		put_corner(world, c_v as Vector2i, float(next[c_v]), changed)


## A smooth ramp between the height where the stroke began and where it ended.
static func _slope(world: SimWorld, to_tile: Vector2i, from_tile: Vector2i, tiles: Array[Vector2i], changed: Dictionary) -> void:
	if not world.terrain.in_tile_bounds(from_tile.x, from_tile.y) or from_tile == to_tile:
		_smooth(world, tiles, changed)
		return
	var h_a: float = world.terrain.get_tile_height(from_tile.x, from_tile.y)
	var h_b: float = world.terrain.get_tile_height(to_tile.x, to_tile.y)
	var a: Vector2 = Vector2(from_tile)
	var ab: Vector2 = Vector2(to_tile) - a
	var len2: float = maxf(1.0, ab.length_squared())
	for c: Vector2i in _corners(world, tiles):
		var t: float = clampf((Vector2(c) - a).dot(ab) / len2, 0.0, 1.0)
		put_corner(world, c, lerpf(h_a, h_b, smoothstep(0.0, 1.0, t)), changed)


## Digs below sea level so water fills it. A corner's height follows how far it is from the middle line of the water, so the
## shore comes out as a straight bank beside a river and a round one round a lake, not a saw tooth of tile corners.
## Land is only ever lowered, and built-up corners are left alone.
static func _carve(world: SimWorld, a: Vector2, b: Vector2, edge: float, depth: float, changed: Dictionary) -> void:
	var sea: float = world.terrain.sea_level
	var reach: int = ceili(edge + BANK_REACH)
	var lo: Vector2i = Vector2i(floori(minf(a.x, b.x)), floori(minf(a.y, b.y))) - Vector2i(reach, reach)
	var hi: Vector2i = Vector2i(ceili(maxf(a.x, b.x)), ceili(maxf(a.y, b.y))) + Vector2i(reach, reach)
	for y: int in range(maxi(0, lo.y), mini(world.height, hi.y) + 1):
		for x: int in range(maxi(0, lo.x), mini(world.width, hi.x) + 1):
			var at: Vector2 = Vector2(x, y)
			var away: float = at.distance_to(Geometry2D.get_closest_point_to_segment(at, a, b)) - edge
			if away >= BANK_REACH or corner_locked(world, x, y):
				continue
			var h: float = world.terrain.get_corner_height(x, y)
			put_corner(world, Vector2i(x, y), minf(h, sea + maxf(away * BANK_SLOPE, -depth * 0.75)), changed)


## Fixes everything that depends on the shape of the land after a change. Returns the changed rectangle in tiles.
static func commit_change(world: SimWorld, changed: Dictionary) -> Rect2i:
	var lo: Vector2i = Vector2i(world.width, world.height)
	var hi: Vector2i = Vector2i.ZERO
	for c_v: Variant in changed.keys():
		var c: Vector2i = c_v as Vector2i
		lo = Vector2i(mini(lo.x, c.x - 1), mini(lo.y, c.y - 1))
		hi = Vector2i(maxi(hi.x, c.x + 1), maxi(hi.y, c.y + 1))
	var rect: Rect2i = Rect2i(lo, hi - lo + Vector2i.ONE).intersection(Rect2i(0, 0, world.width, world.height))
	# Land that became water can't stay zoned or have lots.
	var cleared: bool = false
	for y: int in range(rect.position.y, rect.end.y):
		for x: int in range(rect.position.x, rect.end.x):
			if world.terrain.is_water_tile(x, y) and int(world.zone_layer.get_value(x, y)) != Zones.Type.NONE:
				world.zone_layer.set_value(x, y, float(Zones.Type.NONE))
				cleared = true
			if world.terrain.is_water_tile(x, y):
				world.wide.set_forest(Vector2i(x, y), false)
	if cleared:
		world._refresh_lots_in_rect(rect)
		world.zones_changed.emit(rect)
	var lv_cfg: Dictionary = world.tuning.get("land_value", {}) as Dictionary
	world.water_bonus_layer = LandValueSystem.build_water_bonus_layer(world.terrain, float(lv_cfg.get("water_bonus", 40.0)), int(lv_cfg.get("water_radius", 4)))
	world.wide.terrain_changed.emit(rect)
	return rect


const TREE_MODES: Array[String] = ["single", "row", "forest"]
const DEFAULT_FOREST_RADIUS: int = 2


## True when a tree can stand here: dry land, not on roads, water, or buildings.
static func can_plant_tree(world: SimWorld, t: Vector2i) -> bool:
	if not world.terrain.in_tile_bounds(t.x, t.y):
		return false
	if world.terrain.is_water_tile(t.x, t.y) or _is_occupied(world, t.x, t.y):
		return false
	if world.terrain.get_tile_height(t.x, t.y) < world.terrain.sea_level + 0.7:
		return false
	return true


## A single-tile-wide line of tiles for planting a row of trees.
static func tree_line_tiles(world: SimWorld, a: Vector2i, b: Vector2i) -> Array[Vector2i]:
	return _line_tiles(world, a, b, 1)


## Plans a tree-planting stroke (single, row, or forest), returning plantable tiles and total price.
static func plan_trees(world: SimWorld, tiles: Array[Vector2i], kind: int = WideWorld.TREE_SINGLE) -> Dictionary:
	var seen: Dictionary = {}
	var plantable: Array[Vector2i] = []
	var target_kind: int = WideWorld.TREE_FOREST if kind == WideWorld.TREE_FOREST else WideWorld.TREE_SINGLE
	for t: Vector2i in tiles:
		if seen.has(t):
			continue
		seen[t] = true
		if not can_plant_tree(world, t):
			continue
		if world.wide.tree_kind(t) == target_kind:
			continue
		plantable.append(t)
	var cost: int = estimate_cost(world, Tool.FOREST, plantable)
	var reason: String = ""
	if plantable.is_empty():
		reason = "Can't plant on roads, water or buildings"
	elif cost > world.funds:
		reason = "Not enough funds (need $%d, have $%d)" % [cost, world.funds]
	return {"tiles": plantable, "cost": cost, "ok": reason.is_empty(), "reason": reason, "kind": target_kind}


## Applies a full tree-planting stroke in one step (used by CommandBus so Undo takes back the whole stroke).
static func apply_trees(world: SimWorld, tiles: Array[Vector2i], kind: int = WideWorld.TREE_SINGLE) -> Dictionary:
	var plan: Dictionary = plan_trees(world, tiles, kind)
	var result: Dictionary = {"ok": false, "reason": str(plan["reason"]), "cost": 0, "rect": Rect2i(), "planted": 0}
	if not bool(plan["ok"]):
		return result
	var plantable: Array[Vector2i] = plan["tiles"] as Array[Vector2i]
	var cost: int = int(plan["cost"])
	var target_kind: int = int(plan["kind"])
	var lo: Vector2i = Vector2i(world.width, world.height)
	var hi: Vector2i = Vector2i(-1, -1)
	for t: Vector2i in plantable:
		world.wide.set_tree_kind(t, target_kind)
		lo = Vector2i(mini(lo.x, t.x), mini(lo.y, t.y))
		hi = Vector2i(maxi(hi.x, t.x), maxi(hi.y, t.y))
	world.funds -= cost
	var rect: Rect2i = Rect2i(lo, hi - lo + Vector2i.ONE)
	world.wide.forest_changed.emit(rect)
	result["ok"] = true
	result["cost"] = cost
	result["rect"] = rect
	result["planted"] = plantable.size()
	return result


static func _plant_forest(world: SimWorld, center: Vector2i, radius: int, result: Dictionary) -> Dictionary:
	var tiles: Array[Vector2i] = brush_tiles(world, center, radius)
	var res: Dictionary = apply_trees(world, tiles, WideWorld.TREE_FOREST)
	result["ok"] = res["ok"]
	result["reason"] = res["reason"]
	result["cost"] = res["cost"]
	result["rect"] = res["rect"]
	return result
