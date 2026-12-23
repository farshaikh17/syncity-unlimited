class_name YardView
extends Node3D
## Draws what lies behind and beside the buildings, plots that wait for a building and the open middle of blocks: back gardens, sheds and fences behind homes, car parks and bins behind shops,
## storage and containers behind industry, plazas and planters behind towers. It covers the yard tiles a plot owns
## (LotSubdivider.tile_to_yard) and the part of a plot its building does not cover. One mesh per terrain chunk, redrawn when the
## land around a change in zones, roads or buildings is new.

const O := preload("res://game/buildinggen/building_mesh_ops.gd")
const SMALL_BUILDING_M: float = 13.0 ## Lower than this is a house or a small shop, with a garden or a car park.
const VISIBLE_M: float = 260.0
const MAX_TREES_PER_CHUNK: int = 90
const BLOCK_REACH: int = 10 ## Tiles looked at each way for a street around open land.

## Yard colours that follow the look of the building they belong to: lawn, paving, fence and car-park surface.
const LOOKS: Dictionary = {
	"": {"lawn": Color(0.30, 0.47, 0.18), "paving": Color(0.70, 0.68, 0.64), "fence": Color(0.80, 0.76, 0.66), "park": Color(0.27, 0.27, 0.29), "fence_h": 0.9},
	"american": {"lawn": Color(0.32, 0.52, 0.20), "paving": Color(0.74, 0.73, 0.70), "fence": Color(0.95, 0.95, 0.92), "park": Color(0.25, 0.25, 0.27), "fence_h": 1.0},
	"european": {"lawn": Color(0.24, 0.40, 0.19), "paving": Color(0.55, 0.52, 0.47), "fence": Color(0.20, 0.34, 0.17), "park": Color(0.46, 0.44, 0.41), "fence_h": 1.3},
	"indian": {"lawn": Color(0.40, 0.46, 0.20), "paving": Color(0.78, 0.66, 0.50), "fence": Color(0.86, 0.76, 0.58), "park": Color(0.55, 0.47, 0.38), "fence_h": 1.6},
	"glass": {"lawn": Color(0.34, 0.52, 0.30), "paving": Color(0.82, 0.84, 0.86), "fence": Color(0.70, 0.76, 0.80), "park": Color(0.36, 0.38, 0.40), "fence_h": 0.7},
	"future": {"lawn": Color(0.26, 0.60, 0.42), "paving": Color(0.90, 0.93, 0.95), "fence": Color(0.70, 0.90, 0.95), "park": Color(0.70, 0.76, 0.80), "fence_h": 0.5},
}

var sim_world: SimWorld
var facade_material: Material
var _chunks: Dictionary = {} # Vector2i -> MeshInstance3D
var _dirty: Dictionary = {}
var _job: Dictionary = {} # the chunk being drawn: {"chunk", "st", "i", "any", "trees"}
var tile_count: int = 0
var _rects: Dictionary = {} # building id -> Rect2i, because a removed building is already gone from the world when its signal arrives


func setup(p_world: SimWorld, p_facade_material: Material) -> void:
	sim_world = p_world
	facade_material = p_facade_material
	UtilityView.clear_children(self)
	_chunks.clear()
	_dirty.clear()
	_job.clear()
	_rects.clear()
	for id_v: Variant in sim_world.buildings.keys():
		var b: Dictionary = sim_world.buildings[id_v] as Dictionary
		_rects[int(id_v)] = Rect2i(b["origin"] as Vector2i, b["size"] as Vector2i)
	if not sim_world.zones_changed.is_connected(_on_zones_changed):
		sim_world.zones_changed.connect(_on_zones_changed)
		sim_world.building_added.connect(_on_building_changed)
		sim_world.building_removed.connect(_on_building_changed)
		sim_world.road_tiles_changed.connect(_on_roads_changed)
		sim_world.building_state_changed.connect(_on_building_changed)
	mark_all()
	flush()


func _process(_delta: float) -> void:
	if (_dirty.is_empty() and _job.is_empty()) or not FrameShare.claim():
		return
	_draw_on(FrameShare.deadline())


func mark_all() -> void:
	for cy: int in range(sim_world.terrain.get_chunk_count_y()):
		for cx: int in range(sim_world.terrain.get_chunk_count_x()):
			_dirty[Vector2i(cx, cy)] = true


func _mark_rect(rect: Rect2i) -> void:
	var cs: int = sim_world.terrain.chunk_size
	var r: Rect2i = rect.grow(LotSubdivider.YARD_DEPTH + 1).intersection(Rect2i(0, 0, sim_world.width, sim_world.height))
	if not r.has_area():
		return
	for cy: int in range(r.position.y / cs, (r.end.y - 1) / cs + 1):
		for cx: int in range(r.position.x / cs, (r.end.x - 1) / cs + 1):
			_dirty[Vector2i(cx, cy)] = true


func _on_zones_changed(rect: Rect2i) -> void:
	_mark_rect(rect)


func _on_building_changed(building_id: int) -> void:
	var b: Dictionary = sim_world.buildings.get(building_id, {}) as Dictionary
	if b.is_empty():
		if _rects.has(building_id):
			_mark_rect(_rects[building_id] as Rect2i)
			_rects.erase(building_id)
		return
	_rects[building_id] = Rect2i(b["origin"] as Vector2i, b["size"] as Vector2i)
	_mark_rect(_rects[building_id] as Rect2i)


func _on_roads_changed(tiles: Array[Vector2i]) -> void:
	for t: Vector2i in tiles:
		_mark_rect(Rect2i(t, Vector2i.ONE).grow(BLOCK_REACH))


## Draws everything that is out of date at once.
func flush() -> void:
	while not (_dirty.is_empty() and _job.is_empty()):
		_draw_on(-1)


## Goes on drawing until the deadline (-1: until the current chunk is finished). A chunk can take several frames; what stood there stays visible.
func _draw_on(deadline: int) -> void:
	var cs: int = sim_world.terrain.chunk_size
	if _job.is_empty():
		var next: Vector2i = _dirty.keys()[0] as Vector2i
		_dirty.erase(next)
		var fresh: SurfaceTool = SurfaceTool.new()
		fresh.begin(Mesh.PRIMITIVE_TRIANGLES)
		_job = {"chunk": next, "st": fresh, "i": 0, "any": false, "trees": 0}
	var chunk: Vector2i = _job["chunk"] as Vector2i
	var st: SurfaceTool = _job["st"] as SurfaceTool
	var i: int = int(_job["i"])
	while i < cs * cs:
		var x: int = chunk.x * cs + i % cs
		var y: int = chunk.y * cs + i / cs
		i += 1
		if x < sim_world.width and y < sim_world.height:
			var lot: Dictionary = _lot_for_yard_tile(x, y)
			if not lot.is_empty():
				_job["any"] = true
				_job["trees"] = int(_job["trees"]) + _draw_tile(st, Vector2i(x, y), lot, int(_job["trees"]) < MAX_TREES_PER_CHUNK)
			elif _is_open(x, y):
				if int(sim_world.zone_layer.get_value(x, y)) != Zones.Type.NONE:
					_job["any"] = true
					_draw_plot(st, Vector2i(x, y))
				elif _is_inside_block(x, y):
					_job["any"] = true
					_draw_green(st, Vector2i(x, y))
		if deadline >= 0 and i % 8 == 0 and Time.get_ticks_usec() > deadline:
			_job["i"] = i
			return
	var any: bool = bool(_job["any"])
	_job.clear()
	var old: MeshInstance3D = _chunks.get(chunk, null) as MeshInstance3D
	if old != null:
		old.queue_free()
		_chunks.erase(chunk)
	if not any:
		return
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "Yards_%d_%d" % [chunk.x, chunk.y]
	mi.mesh = st.commit()
	mi.material_override = facade_material
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ViewScale.set_range(mi, 0.0, VISIBLE_M)
	add_child(mi)
	_chunks[chunk] = mi


## The plot that owns this tile as a yard, or the plot whose building leaves this tile uncovered. Empty if it is neither.
func _lot_for_yard_tile(x: int, y: int) -> Dictionary:
	var ls: LotSubdivider = sim_world.lot_subdivider
	var i: int = y * sim_world.width + x
	if sim_world.tile_to_building[i] >= 0 or sim_world.road_graph.has_road(Vector2i(x, y)) or sim_world.terrain.is_water_tile(x, y):
		return {}
	if ls.tile_to_yard[i] >= 0:
		var yl: Dictionary = ls.yard_owner(x, y)
		if not yl.is_empty() and _is_built(yl):
			return yl
		return {}
	var lid: int = ls.tile_to_lot[i]
	if lid >= 0:
		var lot: Dictionary = ls.lots.get(lid, {}) as Dictionary
		if not lot.is_empty() and _is_built(lot):
			return lot
	return {}


## Land with nothing on it: no road, water, building or station.
func _is_open(x: int, y: int) -> bool:
	var i: int = y * sim_world.width + x
	return sim_world.tile_to_building[i] < 0 and not sim_world.road_graph.has_road(Vector2i(x, y)) and not sim_world.wide.disasters.repairs.is_hole(sim_world, Vector2i(x, y)) \
		and not sim_world.terrain.is_water_tile(x, y) and sim_world.services.tile_to_service[i] < 0 \
		and sim_world.utilities.tile_to_utility[i] < 0 and not (sim_world.transit.tracks.get("train", {}) as Dictionary).has(Vector2i(x, y))


## True when streets close this tile in on at least three sides, so it reads as the middle of a block and not as countryside.
func _is_inside_block(x: int, y: int) -> bool:
	var sides: int = 0
	for d: Vector2i in RoadGraph.DIRS:
		for k: int in range(1, BLOCK_REACH + 1):
			if sim_world.road_graph.has_road(Vector2i(x, y) + d * k):
				sides += 1
				break
	return sides >= 3


## Zoned land that waits for its building: turned earth inside corner pegs, sometimes with a delivery of sand or pipes.
func _draw_plot(st: SurfaceTool, t: Vector2i) -> void:
	var ts: float = sim_world.terrain.tile_size
	var base: Vector3 = Vector3((float(t.x) + 0.5) * ts, UtilityView.footprint_ground(sim_world, t, Vector2i.ONE), (float(t.y) + 0.5) * ts)
	var sd: float = _rnd(t.x, t.y, 11)
	var cat: int = Zones.category_of(int(sim_world.zone_layer.get_value(t.x, t.y)))
	var earth: Color = Color(0.52, 0.42, 0.29).darkened(0.08 * sd)
	var flag: Color = Color(0.36, 0.78, 0.40) if cat == Zones.Category.RESIDENTIAL else (Color(0.34, 0.62, 0.95) if cat == Zones.Category.COMMERCIAL else Color(0.95, 0.76, 0.25))
	O.add_flat_slab(st, base + Vector3(0.0, 0.09, 0.0), ts - 0.7, ts - 0.7, earth, O.MAT_STONE, 1.0, sd)
	for c: Vector2 in [Vector2(-1.0, -1.0), Vector2(1.0, -1.0), Vector2(1.0, 1.0), Vector2(-1.0, 1.0)]:
		var peg: Vector3 = base + Vector3(c.x * (ts * 0.5 - 0.7), 0.45, c.y * (ts * 0.5 - 0.7))
		O.add_box(st, peg, Vector3(0.14, 0.9, 0.14), Color(0.86, 0.80, 0.66), O.MAT_TRIM, 0.0, sd)
		O.add_box(st, peg + Vector3(0.0, 0.45, 0.0), Vector3(0.36, 0.22, 0.36), flag, O.MAT_TRIM, 0.0, sd)
	var pick: float = _rnd(t.x, t.y, 12)
	if pick < 0.12:
		LandmarkBuilder.add_frustum(st, base + Vector3(1.2, 0.1, -0.8), 1.5, 0.15, 1.1, 8, Color(0.80, 0.68, 0.44), O.MAT_STONE)
	elif pick < 0.2:
		for k: int in range(4):
			O.add_box(st, base + Vector3(-1.4 + 0.55 * float(k), 0.32, 1.1), Vector3(0.4, 0.4, 2.6), Color(0.62, 0.63, 0.64), O.MAT_TRIM, 0.0, sd)


## The middle of a block: a path that runs on from tile to tile, flower beds, hedges, benches and vegetable patches.
func _draw_green(st: SurfaceTool, t: Vector2i) -> void:
	var ts: float = sim_world.terrain.tile_size
	var base: Vector3 = Vector3((float(t.x) + 0.5) * ts, UtilityView.footprint_ground(sim_world, t, Vector2i.ONE), (float(t.y) + 0.5) * ts)
	var sd: float = _rnd(t.x, t.y, 13)
	var gravel: Color = Color(0.74, 0.68, 0.55)
	var path: bool = posmod(t.y, 4) == 1
	if path:
		O.add_flat_slab(st, base + Vector3(0.0, 0.1, 0.0), ts + 0.05, 1.5, gravel, O.MAT_STONE, 0.3, sd)
		if sd < 0.3:
			O.add_box(st, base + Vector3(1.2, 0.35, 1.2), Vector3(1.8, 0.5, 0.6), Color(0.45, 0.32, 0.20), O.MAT_TRIM, 0.0, sd)
		return
	var pick: float = _rnd(t.x, t.y, 14)
	if pick < 0.14:
		# Allotments: rows of dug soil with green on top.
		for r: int in range(4):
			var row: Vector3 = base + Vector3(0.0, 0.18, -2.4 + 1.6 * float(r))
			O.add_box(st, row, Vector3(ts - 1.6, 0.2, 0.8), Color(0.36, 0.26, 0.16), O.MAT_TRIM, 0.0, sd)
			O.add_box(st, row + Vector3(0.0, 0.2, 0.0), Vector3(ts - 2.0, 0.2, 0.4), Color(0.30, 0.52, 0.18), O.MAT_LAWN, 0.0, sd)
	elif pick < 0.26:
		var bloom: Array[Color] = [Color(0.86, 0.26, 0.28), Color(0.95, 0.76, 0.20), Color(0.72, 0.40, 0.74), Color(0.95, 0.94, 0.90)]
		LandmarkBuilder.add_frustum(st, base + Vector3(0.0, 0.08, 0.0), 1.7, 1.5, 0.3, 8, Color(0.36, 0.26, 0.16), O.MAT_TRIM)
		for k: int in range(7):
			var a: float = TAU * float(k) / 6.0
			var off: Vector3 = Vector3(cos(a), 0.0, sin(a)) * (0.95 if k < 6 else 0.0)
			O.add_box(st, base + off + Vector3(0.0, 0.5, 0.0), Vector3(0.45, 0.28, 0.45), bloom[int(sd * 4.0) % 4], O.MAT_TRIM, 0.0, sd)
	elif pick < 0.40:
		var turned: bool = sd < 0.5
		O.add_box(st, base + Vector3(0.0, 0.45, 0.0), Vector3(ts * 0.7, 0.75, 0.55) if turned else Vector3(0.55, 0.75, ts * 0.7), Color(0.20, 0.34, 0.13), O.MAT_LAWN, 0.0, sd)
	elif pick < 0.72:
		# A clump of shrubs.
		for k: int in range(2 + int(sd * 3.0)):
			var at: Vector3 = base + Vector3((_rnd(t.x, t.y, 20 + k) - 0.5) * (ts - 2.0), 0.05, (_rnd(t.x, t.y, 30 + k) - 0.5) * (ts - 2.0))
			O.add_oct_prism(st, at, 0.5 + 0.35 * _rnd(t.x, t.y, 40 + k), 0.6 + 0.5 * _rnd(t.x, t.y, 50 + k), 6, Color(0.24, 0.40 + 0.08 * sd, 0.14), O.MAT_LAWN, 0.0, sd)


## The look table entry for the building on this plot: its city look, or the classic one.
func _look(lot: Dictionary) -> Dictionary:
	var b: Dictionary = sim_world.buildings.get(int(lot.get("building_id", -1)), {}) as Dictionary
	var theme: String = CityThemes.base_of(str(b.get("theme", "")))
	if theme == "mono":
		var c: Color = Color(CityThemes.colour_of(str(b.get("theme", ""))))
		var out: Dictionary = (LOOKS[""] as Dictionary).duplicate()
		out["paving"] = c.lightened(0.15)
		out["fence"] = c.darkened(0.1)
		out["park"] = c.darkened(0.45)
		return out
	return LOOKS.get(theme, LOOKS[""]) as Dictionary


func _is_built(lot: Dictionary) -> bool:
	var bid: int = int(lot.get("building_id", -1))
	return bid >= 0 and sim_world.buildings.has(bid)


func _rnd(x: int, y: int, salt: int) -> float:
	return float(absi(hash(Vector3i(x, y, salt))) % 10000) / 10000.0


## One tile: returns how many trees it drew so the chunk can keep a budget.
func _draw_tile(st: SurfaceTool, t: Vector2i, lot: Dictionary, allow_trees: bool) -> int:
	var ts: float = sim_world.terrain.tile_size
	var cx: float = (float(t.x) + 0.5) * ts
	var cz: float = (float(t.y) + 0.5) * ts
	var gy: float = UtilityView.footprint_ground(sim_world, t, Vector2i.ONE)
	var base: Vector3 = Vector3(cx, gy, cz)
	var z_type: int = int(lot["zone_type"])
	var cat: int = Zones.category_of(z_type)
	# What stands there now decides, not what may grow later: a cottage on land zoned for towers still has a garden.
	var bld: Dictionary = sim_world.buildings.get(int(lot.get("building_id", -1)), {}) as Dictionary
	var small: bool = float(bld.get("height_m", 6.0)) < SMALL_BUILDING_M
	var sd: float = _rnd(t.x, t.y, 1)
	var trees: int = 0
	var edge: float = ts + 0.05 # Neighbouring tiles join into one garden, without a grid of gaps.
	var look: Dictionary = _look(lot)
	var lawn: Color = (look["lawn"] as Color) * Color(0.78, 0.66, 0.55) # close to the grass of the land around it
	var paving: Color = look["paving"] as Color
	var park: Color = look["park"] as Color
	var fence_col: Color = look["fence"] as Color
	var fence_h: float = float(look["fence_h"])
	match cat:
		Zones.Category.RESIDENTIAL:
			if small:
				var g: Color = lawn.lightened(0.05 * sd)
				O.add_flat_slab(st, base + Vector3(0.0, 0.1, 0.0), edge, edge, g, O.MAT_LAWN, 0.0, sd)
				if _rnd(t.x, t.y, 2) < 0.16:
					# A vegetable bed
					for r: int in range(3):
						O.add_box(st, base + Vector3(-1.5 + 1.5 * float(r), 0.25, 1.0), Vector3(0.9, 0.3, 3.2), Color(0.32, 0.24, 0.14), O.MAT_LAWN, 0.0, sd)
				if _rnd(t.x, t.y, 3) < 0.15:
					O.add_box(st, base + Vector3(-2.0, 1.0, -2.0), Vector3(2.4, 2.0, 2.0), Color(0.62, 0.52, 0.38), O.MAT_TRIM, 0.0, sd, O.MAT_ROOF)
					O.add_gable_roof(st, base + Vector3(-2.0, 2.0, -2.0), 2.4, 2.0, 0.7, Color(0.38, 0.33, 0.30), Color(0.62, 0.52, 0.38), O.MAT_TRIM, 0.0, sd, 0.15)
				elif allow_trees and _rnd(t.x, t.y, 4) < 0.7:
					O.add_mini_tree(st, base + Vector3((_rnd(t.x, t.y, 5) - 0.5) * 4.0, 0.1, (_rnd(t.x, t.y, 6) - 0.5) * 4.0), 3.8 + 2.0 * _rnd(t.x, t.y, 7), Color(0.22, 0.31 + 0.06 * sd, 0.12), sd)
					trees = 1
				_fence(st, t, lot, base, fence_col, fence_h, ts)
			else:
				# A shared courtyard: lawn with a few paths that run on from tile to tile, trees and benches.
				O.add_flat_slab(st, base + Vector3(0.0, 0.1, 0.0), edge, edge, lawn, O.MAT_LAWN, 0.0, sd)
				var path_x: bool = posmod(t.y, 3) == 1
				var path_z: bool = posmod(t.x, 5) == 2
				if path_x:
					O.add_flat_slab(st, base + Vector3(0.0, 0.13, 0.0), edge, 1.7, paving, O.MAT_STONE, 0.3, sd)
				if path_z:
					O.add_flat_slab(st, base + Vector3(0.0, 0.14, 0.0), 1.7, edge, paving, O.MAT_STONE, 0.3, sd)
				if path_x and _rnd(t.x, t.y, 8) < 0.35:
					O.add_box(st, base + Vector3(1.6, 0.35, 1.4), Vector3(1.8, 0.5, 0.6), Color(0.45, 0.32, 0.20), O.MAT_TRIM, 0.0, sd)
				if allow_trees and _rnd(t.x, t.y, 4) < 0.65:
					O.add_mini_tree(st, base + Vector3(-2.3 + 0.8 * sd, 0.1, 2.2 - 0.8 * _rnd(t.x, t.y, 5)), 4.2 + 2.0 * _rnd(t.x, t.y, 7), Color(0.22, 0.31 + 0.06 * sd, 0.12), sd)
					trees = 1
		Zones.Category.COMMERCIAL:
			if small:
				O.add_flat_slab(st, base + Vector3(0.0, 0.1, 0.0), edge, edge, park, O.MAT_STONE, 0.3, sd)
				for k: int in range(3):
					O.add_box(st, base + Vector3(-2.4 + 2.4 * float(k), 0.13, 0.5), Vector3(0.12, 0.04, 4.2), Color(0.9, 0.9, 0.86), O.MAT_TRIM, 0.0, sd)
				if _rnd(t.x, t.y, 2) < 0.5:
					O.add_mini_car(st, base + Vector3(-1.2 + 2.4 * float(int(_rnd(t.x, t.y, 8) * 2.0)), 0.1, 0.5), Color.from_hsv(_rnd(t.x, t.y, 9), 0.5, 0.65), sd)
				if _rnd(t.x, t.y, 3) < 0.3:
					O.add_box(st, base + Vector3(-3.0, 0.7, -3.0), Vector3(2.4, 1.3, 1.4), Color(0.22, 0.40, 0.28), O.MAT_TRIM, 0.0, sd, O.MAT_ROOF)
			else:
				O.add_flat_slab(st, base + Vector3(0.0, 0.1, 0.0), edge, edge, paving, O.MAT_STONE, 0.85, sd)
				var planter: bool = posmod(t.x + t.y * 2, 5) == 0
				if planter:
					O.add_box(st, base + Vector3(0.0, 0.3, 0.0), Vector3(3.6, 0.5, 3.6), paving.darkened(0.25), O.MAT_STONE, 0.3, sd)
					O.add_flat_slab(st, base + Vector3(0.0, 0.57, 0.0), 3.1, 3.1, lawn, O.MAT_LAWN, 0.0, sd)
				if allow_trees and planter:
					O.add_mini_tree(st, base + Vector3(0.0, 0.5, 0.0), 4.6, Color(0.26, 0.42, 0.16), sd)
					trees = 1
		Zones.Category.INDUSTRIAL:
			O.add_flat_slab(st, base + Vector3(0.0, 0.1, 0.0), edge, edge, Color(0.50, 0.50, 0.49), O.MAT_STONE, 1.0, sd)
			if _rnd(t.x, t.y, 2) < 0.65:
				var pal: Array[Color] = [Color(0.62, 0.20, 0.16), Color(0.20, 0.34, 0.55), Color(0.78, 0.58, 0.20), Color(0.26, 0.46, 0.34)]
				var c: Color = pal[int(_rnd(t.x, t.y, 3) * 4.0) % 4]
				O.add_box(st, base + Vector3(0.0, 1.3, -1.5), Vector3(5.6, 2.6, 2.4), c, O.MAT_TRIM, 1.0, sd, O.MAT_ROOF)
				if _rnd(t.x, t.y, 5) < 0.4:
					O.add_box(st, base + Vector3(0.0, 3.9, -1.5), Vector3(5.6, 2.6, 2.4), pal[int(_rnd(t.x, t.y, 6) * 4.0) % 4], O.MAT_TRIM, 1.0, sd, O.MAT_ROOF)
			elif _rnd(t.x, t.y, 7) < 0.3:
				LandmarkBuilder.add_frustum(st, base + Vector3(0.0, 0.1, 0.0), 1.9, 1.9, 4.5, 12, Color(0.78, 0.78, 0.76), O.MAT_STONE)
			else:
				for k: int in range(4):
					O.add_box(st, base + Vector3(-2.4 + 1.6 * float(k), 0.3, 1.8), Vector3(1.3, 0.5, 1.3), Color(0.60, 0.46, 0.28), O.MAT_TRIM, 1.0, sd)
			_fence(st, t, lot, base, Color(0.56, 0.58, 0.60), 1.5, ts)
	return trees


## A fence along the edges of this tile that border land of another plot (or no plot), but never the street side.
func _fence(st: SurfaceTool, t: Vector2i, lot: Dictionary, base: Vector3, col: Color, h: float, ts: float) -> void:
	var ls: LotSubdivider = sim_world.lot_subdivider
	var own: int = int(lot["id"])
	for d: Vector2i in RoadGraph.DIRS:
		var n: Vector2i = t + d
		if n.x < 0 or n.y < 0 or n.x >= sim_world.width or n.y >= sim_world.height:
			continue
		if sim_world.road_graph.has_road(n):
			continue
		var i: int = n.y * sim_world.width + n.x
		var nid: int = ls.tile_to_lot[i] if ls.tile_to_lot[i] >= 0 else ls.tile_to_yard[i]
		if nid == own or (nid >= 0 and nid < own):
			continue
		var pos: Vector3 = base + Vector3(float(d.x) * (ts * 0.5 - 0.2), h * 0.5, float(d.y) * (ts * 0.5 - 0.2))
		var sz: Vector3 = Vector3(0.1, h, ts - 0.6) if d.x != 0 else Vector3(ts - 0.6, h, 0.1)
		O.add_box(st, pos, sz, col, O.MAT_TRIM, 0.0, 0.3)
