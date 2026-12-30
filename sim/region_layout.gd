class_name RegionLayout
extends RefCounted
## The region of nine separate city plots. A plot is 2x2 cells of land with a strip of land on each side that its city may buy.
## Between the plots run corridors one cell wide: a highway and a railway, side by side. Nobody builds in a corridor, so the
## cities never touch each other; they are joined only by the highway and the railway.
##
## Cells (128 tiles each), along one axis:  margin | 3 cells of zone 0 | corridor | 4 cells of zone 1 | corridor | 3 cells of zone 2 | margin
## Zone 0 holds plot cells 1-2 and may buy cell 3; zone 1 holds plot cells 6-7 and may buy 5 and 8; zone 2 holds 11-12 and may buy 10.

const CELL_TILES: int = 128
const CELLS: int = 14
const TILES: int = CELLS * CELL_TILES
const PLOT_CELLS: int = 2
const PLOT_START: Array[int] = [1, 6, 11]
const CORRIDOR_CELLS: Array[int] = [4, 9]
## Where the two routes lie inside a corridor cell, in tiles from its start.
const RAIL_AT: float = 34.0
const HIGHWAY_AT: float = 94.0


## The zone (0, 1 or 2) a cell coordinate belongs to along one axis, or -1 for a corridor or the margin.
static func zone(c: int) -> int:
	if c >= 1 and c <= 3:
		return 0
	if c >= 5 and c <= 8:
		return 1
	if c >= 10 and c <= 12:
		return 2
	return -1


## The id of the only plot that may own this cell, or -1 for a corridor, the margin or outside the region.
static func owner_of(cell: Vector2i) -> int:
	var zx: int = zone(cell.x)
	var zy: int = zone(cell.y)
	if zx < 0 or zy < 0:
		return -1
	return zy * 3 + zx


static func is_corridor(cell: Vector2i) -> bool:
	if cell.x < 0 or cell.y < 0 or cell.x >= CELLS or cell.y >= CELLS:
		return false
	return CORRIDOR_CELLS.has(cell.x) or CORRIDOR_CELLS.has(cell.y)


static func plot_rect(index: int) -> Rect2i:
	return Rect2i(PLOT_START[index % 3], PLOT_START[index / 3], PLOT_CELLS, PLOT_CELLS)


## The straight lines of the network in tile coordinates: [{"kind": "road"|"rail", "a": Vector2, "b": Vector2}], four of each.
static func corridor_lines() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var lo: float = float(CELL_TILES)
	var hi: float = float(TILES - CELL_TILES)
	for c: int in CORRIDOR_CELLS:
		var start: float = float(c * CELL_TILES)
		for pair: Array in [["rail", RAIL_AT], ["road", HIGHWAY_AT]]:
			var at: float = start + float(pair[1])
			out.append({"kind": str(pair[0]), "a": Vector2(at, lo * 0.0), "b": Vector2(at, float(TILES)), "axis": "x"})
			out.append({"kind": str(pair[0]), "a": Vector2(0.0, at), "b": Vector2(float(TILES), at), "axis": "y"})
	return out
