class_name Earthworks
extends RefCounted
## Cut and fill: where a new road runs over ground too rough for it, the land under it is shaped to an even climb, digging into the
## humps and banking up the hollows, the way a road is really built. The player pays for the earth moved.

## The land is shaped where the ground climbs more than this from one tile to the next.
const ROUGH_M: float = 2.5
## The steepest climb of the shaped road, in metres a tile.
const GRADE_M: float = 2.0
## No corner is dug or banked further than this; beyond it the road needs a tunnel or a bridge.
const MAX_MOVE_M: float = 8.0
const COST_PER_M: float = 6.0


## {"heights": {corner: new height}, "cost": int}. Empty heights mean nothing to shape, or the land is too much for it.
static func plan(world: SimWorld, line: Array[Vector2i]) -> Dictionary:
	var terrain: TerrainMap = world.terrain
	var nothing: Dictionary = {"heights": {}, "cost": 0}
	var rough: bool = false
	var ground: PackedFloat32Array = PackedFloat32Array()
	for i: int in range(line.size()):
		var t: Vector2i = line[i]
		if not terrain.in_tile_bounds(t.x, t.y) or terrain.is_water_tile(t.x, t.y):
			return nothing
		ground.append(terrain.get_tile_height(t.x, t.y))
		if world.road_graph.has_road(t):
			continue
		if world.road_graph._tile_slope(t, terrain) > RoadGraph.MAX_ROAD_SLOPE or (i > 0 and absf(ground[i] - ground[i - 1]) > ROUGH_M):
			rough = true
	if not rough:
		return nothing

	# Half way between only digging and only banking, so the earth dug out goes into the hollows.
	var low: PackedFloat32Array = ground.duplicate()
	var high: PackedFloat32Array = ground.duplicate()
	for i: int in range(1, line.size()):
		low[i] = minf(low[i], low[i - 1] + GRADE_M)
		high[i] = maxf(high[i], high[i - 1] - GRADE_M)
	for i: int in range(line.size() - 2, -1, -1):
		low[i] = minf(low[i], low[i + 1] + GRADE_M)
		high[i] = maxf(high[i], high[i + 1] - GRADE_M)
	var profile: PackedFloat32Array = PackedFloat32Array()
	for i: int in range(line.size()):
		profile.append(maxf((low[i] + high[i]) * 0.5, terrain.sea_level + 0.6))
	# Where there is a road already, the new one meets it at its height.
	for k: int in range(line.size()):
		if world.road_graph.has_road(line[k]):
			for i: int in range(line.size()):
				var room: float = GRADE_M * float(absi(i - k))
				profile[i] = clampf(profile[i], ground[k] - room, ground[k] + room)

	var sums: Dictionary = {} # corner -> [sum of the heights of the line tiles around it, how many]
	for i: int in range(line.size()):
		for oy: int in range(2):
			for ox: int in range(2):
				var c: Vector2i = line[i] + Vector2i(ox, oy)
				var s: Vector2 = sums.get(c, Vector2.ZERO) as Vector2
				sums[c] = s + Vector2(profile[i], 1.0)
	var heights: Dictionary = {}
	var moved: float = 0.0
	for c_v: Variant in sums:
		var c: Vector2i = c_v as Vector2i
		if TerrainTools.corner_locked(world, c.x, c.y):
			continue # something stands here; its ground stays
		var s: Vector2 = sums[c] as Vector2
		var target: float = s.x / s.y
		var change: float = absf(target - terrain.get_corner_height(c.x, c.y))
		if change > MAX_MOVE_M:
			return nothing
		if change > 0.05:
			heights[c] = target
			moved += change
	return {"heights": heights, "cost": roundi(moved * COST_PER_M)}


## Shapes the land and returns the old height of every corner that changed.
static func apply(world: SimWorld, heights: Dictionary) -> Dictionary:
	var before: Dictionary = {}
	for c_v: Variant in heights:
		var c: Vector2i = c_v as Vector2i
		before[c] = world.terrain.get_corner_height(c.x, c.y)
		world.terrain.set_corner_height(c.x, c.y, float(heights[c]))
	return before
