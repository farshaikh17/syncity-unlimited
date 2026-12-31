class_name RegionCorridors
extends RefCounted
## Deterministic, simulation-only starter routes in region tile coordinates.
## Each base-cell boundary chooses its pair of entrances from the same land,
## independent of the city plot, its seed or which neighbour is founded first.
## The region screen can draw these exact paths before a new city is created.

const CELL: int = RegionLand.CELL_TILES
const MARGIN: int = 6
const SEPARATION: int = 8


## Returns arrays of tile paths, local to the plot. Adjacent cell paths are
## joined; an unbuildable sea boundary ends a path instead of inventing a bridge.
static func plan(land: RegionLand, origin: Vector2i, dims: Vector2i) -> Dictionary:
	var highways: Array[Array] = []
	var rails: Array[Array] = []
	if dims.x <= 0 or dims.y <= 0 or dims.x % CELL != 0 or dims.y % CELL != 0:
		return {"highways": highways, "rails": rails}
	for x: int in range(0, dims.x, CELL):
		var highway: Array[Vector2i] = []
		var rail: Array[Vector2i] = []
		for y: int in range(0, dims.y, CELL):
			var offset: Vector2i = Vector2i(x, y)
			var paths: Dictionary = _cell(land, origin + offset)
			_join(highways, highway, paths["highway"], offset)
			_join(rails, rail, paths["rail"], offset)
		_flush(highways, highway)
		_flush(rails, rail)
	return {"highways": highways, "rails": rails}


## Entry point for the title screen: saved player cities must be drawn
## from their recorded roads, never this new-city plan.
static func preview_plot(region: RegionMap, plot_id: int) -> Dictionary:
	if region == null or plot_id < 0 or plot_id >= region.plots.size():
		return {"highways": [], "rails": []}
	if str(region.plots[plot_id]["status"]) == "player":
		return {"highways": [], "rails": []}
	return plan(RegionLand.new(region.seed_value, region.land_version), region.plot_origin(plot_id), region.plot_dims(plot_id))


static func _flush(paths: Array[Array], current: Array[Vector2i]) -> void:
	if current.size() >= 2:
		paths.append(current.duplicate())
	current.clear()


static func _join(paths: Array[Array], current: Array[Vector2i], piece: Array[Vector2i], offset: Vector2i) -> void:
	if piece.is_empty():
		_flush(paths, current)
		return
	if not current.is_empty() and current.back().distance_squared_to(piece[0] + offset) != 1:
		_flush(paths, current)
	for t: Vector2i in piece:
		current.append(t + offset)


## A boundary pair is only valid where both banks have dry land. Sample the
## two tiles touching the line as well as their slope; never choose a port
## solely because the middle of the line is dry.
static func _portal(land: RegionLand, origin: Vector2i, y: int) -> Vector2i:
	var best: Vector2i = Vector2i(-1, -1)
	var best_cost: float = INF
	for x: int in range(MARGIN, CELL - MARGIN - SEPARATION):
		var a: float = _bank_cost(land, origin + Vector2i(x, y))
		var b: float = _bank_cost(land, origin + Vector2i(x + SEPARATION, y))
		var cost: float = a + b + absf(x + SEPARATION * 0.5 - CELL * 0.5) * 0.08
		if cost < best_cost:
			best_cost = cost
			best = Vector2i(x, x + SEPARATION)
	return best


static func _bank_cost(land: RegionLand, p: Vector2i) -> float:
	var heights: Array[float] = [land.height(p.x, p.y - 1), land.height(p.x + 1, p.y - 1),
		land.height(p.x, p.y), land.height(p.x + 1, p.y),
		land.height(p.x, p.y + 1), land.height(p.x + 1, p.y + 1)]
	var north: float = (heights[0] + heights[1] + heights[2] + heights[3]) * 0.25
	var south: float = (heights[2] + heights[3] + heights[4] + heights[5]) * 0.25
	if minf(north, south) <= 0.0:
		return INF
	var rise: float = float(heights.max()) - float(heights.min())
	return rise * 6.0 + (12.0 if minf(north, south) < CityStart.SHORE_HEIGHT else 0.0)


static func _cell(land: RegionLand, origin: Vector2i) -> Dictionary:
	var north: Vector2i = _portal(land, origin, 0)
	var south: Vector2i = _portal(land, origin, CELL)
	var first_y: int = 0
	var last_y: int = CELL - 1
	var empty: Dictionary = {"highway": [] as Array[Vector2i], "rail": [] as Array[Vector2i]}
	if north.x < 0 and south.x < 0:
		return empty
	# Coastline terminal: stop near inland dry land when the opposite edge
	# has no pair of entrances. Entirely isolated plots retain local CityStart.
	if north.x < 0 or south.x < 0:
		var towards: int = 1 if north.x < 0 else -1
		var row: int = CELL / 2
		var middle: Vector2i = Vector2i(-1, -1)
		# A narrow coastal peninsula may have dry land only near the
		# entrance. Find the deepest dry terminus up to the shared edge.
		while row >= MARGIN * 2 and row < CELL - MARGIN * 2:
			middle = _portal(land, origin, row)
			if middle.x >= 0:
				break
			row += towards
		if middle.x < 0:
			return empty
		if north.x < 0:
			north = middle
			first_y = row
		else:
			south = middle
			last_y = row
	var terrain: TerrainMap = TerrainMap.new(CELL, CELL)
	land.fill(terrain, origin)
	var grid: AStarGrid2D = AStarGrid2D.new()
	grid.region = Rect2i(0, 0, CELL, CELL)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_MANHATTAN
	grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_MANHATTAN
	grid.update()
	for y: int in range(CELL):
		for x: int in range(CELL):
			var t: Vector2i = Vector2i(x, y)
			var h: float = terrain.get_tile_height(x, y)
			var weight: float = 1.0 + terrain.tile_rise(x, y) * 2.0
			if h < 0.0:
				weight += CityStart.WATER_STEP_COST
			elif h < CityStart.SHORE_HEIGHT:
				weight += CityStart.SHORE_STEP_COST
			grid.set_point_weight_scale(t, weight)
			# Enter/leave only via the shared boundary tiles. A one-tile
			# border keeps unrelated roads in neighbouring cells apart.
			if x == 0 or x == CELL - 1 or y == 0 or y == CELL - 1:
				grid.set_point_solid(t)
	var hw_from: Vector2i = Vector2i(north.x, first_y)
	var hw_to: Vector2i = Vector2i(south.x, last_y)
	var rail_from: Vector2i = Vector2i(north.y, first_y)
	var rail_to: Vector2i = Vector2i(south.y, last_y)
	grid.set_point_solid(rail_from)
	grid.set_point_solid(rail_to)
	var rail_lead: Array[Vector2i] = []
	for step: int in range(1, MARGIN):
		rail_lead.append(rail_from + Vector2i(0, step))
		rail_lead.append(rail_to - Vector2i(0, step))
	for t: Vector2i in rail_lead:
		grid.set_point_solid(t)
	grid.set_point_solid(hw_from, false)
	grid.set_point_solid(hw_to, false)
	var highway: Array[Vector2i] = grid.get_id_path(hw_from, hw_to)
	for t: Vector2i in highway:
		grid.set_point_solid(t)
	for t: Vector2i in rail_lead:
		grid.set_point_solid(t, false)
	grid.set_point_solid(rail_from, false)
	grid.set_point_solid(rail_to, false)
	var rail: Array[Vector2i] = grid.get_id_path(rail_from, rail_to)
	if highway.size() < 2 or rail.size() < 2:
		return empty
	return {"highway": highway, "rail": rail}
