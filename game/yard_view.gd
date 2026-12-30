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
## Garden and courtyard trees are the owner's tree models close by and one simple crown farther off, like street trees.
## TreeModels species (index into OwnerModels.TREE_SPECIES): the round tree and, now and then, the small flowering one.
const YARD_SPECIES: Array[int] = [1, 3]
const FLOWERING_SHARE: float = 0.25
const TREE_NEAR_M: float = 40.0
const SIMPLE_TREE_H: float = 5.0 ## Height of TreeModels.simple_street_tree.
const BLOCK_REACH: int = 10 ## Tiles looked at each way for a street around open land.
const TOWN_COAL: int = 1
const TOWN_OIL: int = 2
const TOWN_TRADE: int = 4
const TOWN_CHECK_S: float = 2.0
const CARGO: Array[Color] = [Color(0.66, 0.20, 0.14), Color(0.18, 0.36, 0.58), Color(0.86, 0.62, 0.18), Color(0.22, 0.50, 0.34), Color(0.80, 0.80, 0.78)]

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
## A style number the building shader reads as "boards for walls, wooden shingles on the roof".
const WOODEN: float = 0.12
var _chunks: Dictionary = {} # Vector2i -> MeshInstance3D
var _dirty: Dictionary = {}
var _job: Dictionary = {} # the chunk being drawn: {"chunk", "st", "i", "any", "trees", "sites"}
var _near_meshes: Array[Mesh] = [] # one per YARD_SPECIES; empty if the models are missing
var _far_mesh: Mesh
var _far_material: Material
var town: int = 0 # what the city lives from, as TOWN_ bits: its industry yards show it
var _town_check: float = 0.0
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
	town = town_of(sim_world)
	_load_trees()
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


func _load_trees() -> void:
	_near_meshes.clear()
	for sp: int in YARD_SPECIES:
		var pair: Dictionary = OwnerModels.tree_species(sp)
		if pair.is_empty():
			_near_meshes.clear()
			break
		_near_meshes.append(pair["mid"] as Mesh)
	_far_mesh = TreeModels.simple_street_tree()
	_far_material = ShaderNoise.make_material("res://game/shaders/foliage.gdshader")


## Stands the trees noted while a chunk was drawn, each with a turn of its own and a size from the height asked for.
## They hang from the chunk's yard mesh, so they are redrawn and freed with it. One group per 128 m square,
## so the detailed model is used only near the camera.
func _place_trees(yard: MeshInstance3D, sites: Array) -> void:
	var groups: Dictionary = {} # Vector3i(cell x, cell z, 0 = simple crown, 1.. = species + 1) -> Array[Transform3D]
	for site: Array in sites:
		var base: Vector3 = site[0] as Vector3
		var h: float = float(site[1])
		var turn: Basis = Basis(Vector3.UP, tree_turn(base))
		var cell: Vector2i = ChunkedMultiMesh.cell_of(base)
		_add_to(groups, Vector3i(cell.x, cell.y, 0), Transform3D(turn.scaled(Vector3.ONE * (h / SIMPLE_TREE_H)), base))
		if not _near_meshes.is_empty():
			var kind: int = 1 if float(site[2]) < FLOWERING_SHARE else 0
			var model_h: float = float(OwnerModels.TREE_SPECIES[YARD_SPECIES[kind]]["height"])
			_add_to(groups, Vector3i(cell.x, cell.y, kind + 1), Transform3D(turn.scaled(Vector3.ONE * (h / model_h)), base))
	for key_v: Variant in groups.keys():
		var key: Vector3i = key_v as Vector3i
		var list: Array[Transform3D] = groups[key] as Array[Transform3D]
		var mm: MultiMesh = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _far_mesh if key.z == 0 else _near_meshes[key.z - 1]
		mm.instance_count = list.size()
		var y_min: float = INF
		var y_max: float = -INF
		for i: int in range(list.size()):
			mm.set_instance_transform(i, list[i])
			y_min = minf(y_min, list[i].origin.y)
			y_max = maxf(y_max, list[i].origin.y)
		var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
		mmi.name = "Trees_%d_%d_%d" % [key.x, key.y, key.z]
		mmi.multimesh = mm
		mmi.material_override = _far_material if key.z == 0 else null
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# The near and far groups of a square share these bounds, so they swap at the same distance.
		var side: float = ChunkedMultiMesh.CELL_M
		mmi.custom_aabb = AABB(Vector3(float(key.x) * side - 6.0, y_min - 2.0, float(key.y) * side - 6.0), Vector3(side + 12.0, y_max - y_min + 16.0, side + 12.0))
		if key.z == 0:
			ViewScale.set_range(mmi, 0.0 if _near_meshes.is_empty() else TREE_NEAR_M, VISIBLE_M)
		else:
			ViewScale.set_range(mmi, 0.0, TREE_NEAR_M)
		yard.add_child(mmi)


## Which way a garden tree at this spot faces: fixed by the spot, so a redraw does not spin it.
static func tree_turn(at: Vector3) -> float:
	return float(absi(hash(Vector2i(roundi(at.x * 10.0), roundi(at.z * 10.0)))) % 628) / 100.0


static func _add_to(groups: Dictionary, key: Vector3i, xf: Transform3D) -> void:
	if not groups.has(key):
		var fresh: Array[Transform3D] = []
		groups[key] = fresh
	(groups[key] as Array[Transform3D]).append(xf)


## A coal or oil town has its mine or well standing; a trade town really ships goods out.
static func town_of(world: SimWorld) -> int:
	var kinds: int = 0
	for u_v: Variant in world.utilities.utility_buildings.values():
		match str((u_v as Dictionary)["def_id"]):
			"coal_mine":
				kinds |= TOWN_COAL
			"oil_well":
				kinds |= TOWN_OIL
	if world.specialisations.level("trade") > 0:
		kinds |= TOWN_TRADE
	return kinds


## Every yard is drawn again when the city takes up or gives up one of these trades.
func refresh_town() -> void:
	var now: int = town_of(sim_world)
	if now != town:
		town = now
		mark_all()


func _process(delta: float) -> void:
	_town_check -= delta
	if sim_world != null and _town_check <= 0.0:
		_town_check = TOWN_CHECK_S
		refresh_town()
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
		_job = {"chunk": next, "st": fresh, "i": 0, "any": false, "trees": 0, "sites": []}
	var chunk: Vector2i = _job["chunk"] as Vector2i
	var st: SurfaceTool = _job["st"] as SurfaceTool
	var i: int = int(_job["i"])
	O.tree_sink = _job["sites"]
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
			O.tree_sink = null
			return
	O.tree_sink = null
	var sites: Array = _job["sites"] as Array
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
	_place_trees(mi, sites)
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
		and sim_world.utilities.tile_to_utility[i] < 0 and not TransitSystem.RAILWAY_MODES.any(func(m: String) -> bool: return (sim_world.transit.tracks.get(m, {}) as Dictionary).has(Vector2i(x, y)))


## True when streets close this tile in on at least three sides, so it reads as the middle of a block and not as countryside.
func _is_inside_block(x: int, y: int) -> bool:
	var sides: int = 0
	for d: Vector2i in RoadGraph.DIRS:
		for k: int in range(1, BLOCK_REACH + 1):
			if sim_world.road_graph.has_road(Vector2i(x, y) + d * k):
				sides += 1
				break
	return sides >= 3


func _is_waiting_plot(x: int, y: int) -> bool:
	if x < 0 or y < 0 or x >= sim_world.width or y >= sim_world.height:
		return false
	return _is_open(x, y) and int(sim_world.zone_layer.get_value(x, y)) != Zones.Type.NONE


## Zoned land that waits for its building: turned earth joining seamlessly across contiguous zoned tiles,
## with perimeter surveyor stakes, boundary frames, and deliveries of sand or drainage pipes.
func _draw_plot(st: SurfaceTool, t: Vector2i) -> void:
	var ts: float = sim_world.terrain.tile_size
	var base: Vector3 = Vector3((float(t.x) + 0.5) * ts, UtilityView.footprint_ground(sim_world, t, Vector2i.ONE), (float(t.y) + 0.5) * ts)
	var sd: float = _rnd(t.x, t.y, 11)
	var cat: int = Zones.category_of(int(sim_world.zone_layer.get_value(t.x, t.y)))
	var earth: Color = Color(0.46, 0.36, 0.24).darkened(0.08 * sd)
	if cat == Zones.Category.COMMERCIAL:
		earth = Color(0.48, 0.41, 0.30).darkened(0.06 * sd)
	elif cat == Zones.Category.INDUSTRIAL:
		earth = Color(0.44, 0.42, 0.38).darkened(0.06 * sd)
	var flag: Color = Color(0.36, 0.78, 0.40) if cat == Zones.Category.RESIDENTIAL else (Color(0.34, 0.62, 0.95) if cat == Zones.Category.COMMERCIAL else Color(0.95, 0.76, 0.25))

	var has_w: bool = _is_waiting_plot(t.x - 1, t.y)
	var has_e: bool = _is_waiting_plot(t.x + 1, t.y)
	var has_n: bool = _is_waiting_plot(t.x, t.y - 1)
	var has_s: bool = _is_waiting_plot(t.x, t.y + 1)

	# Join adjacent waiting tiles into a unified plot rather than an isolated brown grid.
	var span_x: float = (ts + 0.06) if (has_w and has_e) else (ts - 0.28)
	var span_z: float = (ts + 0.06) if (has_n and has_s) else (ts - 0.28)
	var off_x: float = 0.0 if (has_w == has_e) else (0.14 if has_w else -0.14)
	var off_z: float = 0.0 if (has_n == has_s) else (0.14 if has_n else -0.14)
	O.add_flat_slab(st, base + Vector3(off_x, 0.09, off_z), span_x, span_z, earth, O.MAT_STONE, 1.0, sd)

	# Surveyor stakes with zone ribbons: place only on actual perimeter corners/edges, avoiding cluttering internal fields.
	var corners: Array[Dictionary] = [
		{"dir": Vector2(-1.0, -1.0), "is_corner": (!has_w and !has_n) or (has_w and has_n and !_is_waiting_plot(t.x - 1, t.y - 1))},
		{"dir": Vector2(1.0, -1.0), "is_corner": (!has_e and !has_n) or (has_e and has_n and !_is_waiting_plot(t.x + 1, t.y - 1))},
		{"dir": Vector2(1.0, 1.0), "is_corner": (!has_e and !has_s) or (has_e and has_s and !_is_waiting_plot(t.x + 1, t.y + 1))},
		{"dir": Vector2(-1.0, 1.0), "is_corner": (!has_w and !has_s) or (has_w and has_s and !_is_waiting_plot(t.x - 1, t.y + 1))},
	]
	for c_data: Dictionary in corners:
		if bool(c_data["is_corner"]):
			var c: Vector2 = c_data["dir"] as Vector2
			var peg: Vector3 = base + Vector3(c.x * (ts * 0.5 - 0.55), 0.45, c.y * (ts * 0.5 - 0.55))
			O.add_box(st, peg, Vector3(0.12, 0.9, 0.12), Color(0.86, 0.80, 0.66), O.MAT_TRIM, 0.0, sd)
			O.add_box(st, peg + Vector3(0.0, 0.45, 0.0), Vector3(0.32, 0.20, 0.32), flag, O.MAT_TRIM, 0.0, sd)

	# Site materials and groundwork details
	var pick: float = _rnd(t.x, t.y, 12)
	if pick < 0.14:
		# Excavated sand/gravel pile
		LandmarkBuilder.add_frustum(st, base + Vector3(1.2, 0.1, -0.8), 1.6, 0.2, 1.2, 8, Color(0.76, 0.66, 0.46), O.MAT_STONE)
	elif pick < 0.24:
		# Stack of precast drainage pipes
		for k: int in range(3):
			O.add_box(st, base + Vector3(-1.2 + 0.6 * float(k), 0.32, 1.0), Vector3(0.42, 0.42, 2.8), Color(0.66, 0.66, 0.64), O.MAT_TRIM, 0.0, sd)
	elif pick < 0.32:
		# Stack of foundation masonry blocks with protective yellow tarp
		O.add_box(st, base + Vector3(0.8, 0.42, 0.9), Vector3(1.6, 0.65, 1.4), Color(0.58, 0.54, 0.48), O.MAT_TRIM, 0.0, sd)
		O.add_box(st, base + Vector3(0.8, 0.78, 0.9), Vector3(1.4, 0.08, 1.2), Color(0.90, 0.75, 0.22), O.MAT_TRIM, 0.0, sd)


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
	var tier: int = clampi(int(bld.get("tier", 2)), 1, 3)
	match cat:
		Zones.Category.RESIDENTIAL:
			if small and tier != 2:
				if tier >= 3:
					trees = _rich_garden(st, t, lot, base, lawn, paving, allow_trees, sd)
				else:
					trees = _poor_garden(st, t, lot, base, lawn, allow_trees, sd)
			elif small:
				var g: Color = lawn.lightened(0.05 * sd)
				O.add_flat_slab(st, base + Vector3(0.0, 0.1, 0.0), edge, edge, g, O.MAT_LAWN, 0.0, sd)
				if _rnd(t.x, t.y, 2) < 0.16:
					# A vegetable bed
					for r: int in range(3):
						O.add_box(st, base + Vector3(-1.5 + 1.5 * float(r), 0.25, 1.0), Vector3(0.9, 0.3, 3.2), Color(0.32, 0.24, 0.14), O.MAT_LAWN, 0.0, sd)
				if _rnd(t.x, t.y, 3) < 0.15:
					O.add_box(st, base + Vector3(-2.0, 1.0, -2.0), Vector3(2.4, 2.0, 2.0), Color(0.62, 0.52, 0.38), O.MAT_TRIM, WOODEN, sd, O.MAT_ROOF)
					O.add_gable_roof(st, base + Vector3(-2.0, 2.0, -2.0), 2.4, 2.0, 0.7, Color(0.38, 0.33, 0.30), Color(0.62, 0.52, 0.38), O.MAT_TRIM, WOODEN, sd, 0.15)
				elif allow_trees and _rnd(t.x, t.y, 4) < 0.7:
					O.add_mini_tree(st, base + Vector3((_rnd(t.x, t.y, 5) - 0.5) * 4.0, 0.1, (_rnd(t.x, t.y, 6) - 0.5) * 4.0), 3.8 + 2.0 * _rnd(t.x, t.y, 7), Color(0.22, 0.31 + 0.06 * sd, 0.12), sd)
					trees = 1
				_fence(st, t, lot, base, fence_col, fence_h, ts)
			else:
				# A shared courtyard: lawn with a few paths that run on from tile to tile, trees and benches.
				O.add_flat_slab(st, base + Vector3(0.0, 0.1, 0.0), edge, edge, _dry(lawn) if tier == 1 else lawn, O.MAT_LAWN, 0.0, sd)
				if tier >= 3 and _rnd(t.x, t.y, 75) < 0.4:
					_flower_bed(st, base + Vector3(2.0, 0.0, -2.0), sd)
				var path_x: bool = posmod(t.y, 3) == 1
				var path_z: bool = posmod(t.x, 5) == 2
				if path_x:
					O.add_flat_slab(st, base + Vector3(0.0, 0.13, 0.0), edge, 1.7, paving, O.MAT_STONE, 0.3, sd)
				if path_z:
					O.add_flat_slab(st, base + Vector3(0.0, 0.14, 0.0), 1.7, edge, paving, O.MAT_STONE, 0.3, sd)
				if path_x and _rnd(t.x, t.y, 8) < 0.35:
					O.add_box(st, base + Vector3(1.6, 0.35, 1.4), Vector3(1.8, 0.5, 0.6), Color(0.45, 0.32, 0.20), O.MAT_TRIM, 0.0, sd)
				if allow_trees and _rnd(t.x, t.y, 4) < (0.2 if tier == 1 else (0.9 if tier >= 3 else 0.65)):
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
			var ground: Color = Color(0.50, 0.50, 0.49)
			if town & TOWN_COAL:
				ground = Color(0.31, 0.30, 0.29)
			elif town & TOWN_OIL:
				ground = Color(0.43, 0.39, 0.33)
			O.add_flat_slab(st, base + Vector3(0.0, 0.1, 0.0), edge, edge, ground, O.MAT_STONE, 1.0, sd)
			if town != 0 and _rnd(t.x, t.y, 60) < 0.8:
				_town_yard(st, t, base, sd)
			elif _rnd(t.x, t.y, 2) < 0.65:
				var c: Color = CARGO[int(_rnd(t.x, t.y, 3) * 4.0) % 4]
				O.add_box(st, base + Vector3(0.0, 1.3, -1.5), Vector3(5.6, 2.6, 2.4), c, O.MAT_TRIM, 1.0, sd, O.MAT_ROOF)
				if _rnd(t.x, t.y, 5) < 0.4:
					O.add_box(st, base + Vector3(0.0, 3.9, -1.5), Vector3(5.6, 2.6, 2.4), CARGO[int(_rnd(t.x, t.y, 6) * 4.0) % 4], O.MAT_TRIM, 1.0, sd, O.MAT_ROOF)
			elif _rnd(t.x, t.y, 7) < 0.3:
				LandmarkBuilder.add_frustum(st, base + Vector3(0.0, 0.1, 0.0), 1.9, 1.9, 4.5, 12, Color(0.78, 0.78, 0.76), O.MAT_STONE)
			else:
				for k: int in range(4):
					O.add_box(st, base + Vector3(-2.4 + 1.6 * float(k), 0.3, 1.8), Vector3(1.3, 0.5, 1.3), Color(0.60, 0.46, 0.28), O.MAT_TRIM, 1.0, sd)
			_fence(st, t, lot, base, Color(0.56, 0.58, 0.60), 1.5, ts)
	return trees


## Worn grass with earth showing through.
static func _dry(lawn: Color) -> Color:
	return lawn.lerp(Color(0.34, 0.27, 0.15), 0.6)


## A poor home's back yard: worn grass, bare earth, a rough low fence, washing or a tin shed, hardly a tree.
func _poor_garden(st: SurfaceTool, t: Vector2i, lot: Dictionary, base: Vector3, lawn: Color, allow_trees: bool, sd: float) -> int:
	var ts: float = sim_world.terrain.tile_size
	var trees: int = 0
	O.add_flat_slab(st, base + Vector3(0.0, 0.1, 0.0), ts + 0.05, ts + 0.05, _dry(lawn), O.MAT_LAWN, 0.0, sd)
	if _rnd(t.x, t.y, 70) < 0.6:
		O.add_flat_slab(st, base + Vector3((_rnd(t.x, t.y, 71) - 0.5) * 3.0, 0.12, (_rnd(t.x, t.y, 72) - 0.5) * 3.0), 3.4, 2.6, Color(0.40, 0.31, 0.20), O.MAT_STONE, 0.3, sd)
	var use: float = _rnd(t.x, t.y, 73)
	if use < 0.35:
		# A washing line.
		for x: float in [-2.6, 2.6]:
			O.add_box(st, base + Vector3(x, 1.0, 1.2), Vector3(0.12, 1.9, 0.12), Color(0.35, 0.28, 0.20), O.MAT_TRIM, 0.0, sd)
		O.add_box(st, base + Vector3(0.0, 1.9, 1.2), Vector3(5.2, 0.05, 0.05), Color(0.25, 0.22, 0.18), O.MAT_TRIM, 0.0, sd)
		var cloth: Array[Color] = [Color(0.85, 0.84, 0.80), Color(0.66, 0.26, 0.22), Color(0.24, 0.40, 0.62), Color(0.80, 0.66, 0.28)]
		for k: int in range(4):
			O.add_box(st, base + Vector3(-1.8 + 1.2 * float(k), 1.45, 1.2), Vector3(0.8, 0.8, 0.06), cloth[(k + int(sd * 4.0)) % 4], O.MAT_TRIM, 0.0, sd)
	elif use < 0.65:
		O.add_box(st, base + Vector3(-2.0, 0.9, -2.0), Vector3(2.6, 1.8, 2.2), Color(0.46, 0.40, 0.33), O.MAT_TRIM, 0.0, sd, O.MAT_ROOF)
		O.add_box(st, base + Vector3(-2.0, 1.86, -2.0), Vector3(2.9, 0.12, 2.5), Color(0.50, 0.30, 0.20), O.MAT_TRIM, 0.0, sd)
	elif allow_trees and use > 0.88:
		O.add_mini_tree(st, base + Vector3(1.8, 0.1, -1.8), 3.0, Color(0.30, 0.32, 0.14), sd)
		trees = 1
	_fence(st, t, lot, base, Color(0.36, 0.27, 0.18), 0.7, ts)
	return trees


## A rich home's garden: mown lawn, a clipped hedge round it, flower beds, a terrace or a pool, and trees.
func _rich_garden(st: SurfaceTool, t: Vector2i, lot: Dictionary, base: Vector3, lawn: Color, paving: Color, allow_trees: bool, sd: float) -> int:
	var ts: float = sim_world.terrain.tile_size
	var trees: int = 0
	O.add_flat_slab(st, base + Vector3(0.0, 0.1, 0.0), ts + 0.05, ts + 0.05, Color(lawn.r * 0.9, minf(1.0, lawn.g * 1.18), lawn.b * 0.9), O.MAT_LAWN, 0.0, sd)
	var use: float = _rnd(t.x, t.y, 74)
	if use < 0.22:
		# A swimming pool in a pale stone rim.
		O.add_flat_slab(st, base + Vector3(0.4, 0.14, 0.4), 4.6, 3.4, Color(0.86, 0.84, 0.78), O.MAT_STONE, 0.3, sd)
		O.add_flat_slab(st, base + Vector3(0.4, 0.17, 0.4), 3.8, 2.6, Color(0.14, 0.55, 0.78), O.MAT_TRIM, 0.3, sd)
	elif use < 0.45:
		# A terrace with a parasol.
		O.add_flat_slab(st, base + Vector3(0.8, 0.14, 0.8), 3.8, 3.8, paving.lightened(0.1), O.MAT_STONE, 0.6, sd)
		O.add_box(st, base + Vector3(0.8, 1.1, 0.8), Vector3(0.1, 2.0, 0.1), Color(0.30, 0.30, 0.32), O.MAT_TRIM, 0.0, sd)
		LandmarkBuilder.add_frustum(st, base + Vector3(0.8, 2.0, 0.8), 1.5, 0.05, 0.6, 8, Color(0.90, 0.88, 0.80) if sd < 0.5 else Color(0.62, 0.16, 0.16), O.MAT_TRIM)
	else:
		_flower_bed(st, base + Vector3(0.6, 0.0, 0.8), sd)
	if allow_trees and _rnd(t.x, t.y, 4) < 0.9:
		O.add_mini_tree(st, base + Vector3(-2.4, 0.1, -2.2 + 1.4 * _rnd(t.x, t.y, 6)), 4.4 + 1.8 * _rnd(t.x, t.y, 7), Color(0.18, 0.33 + 0.06 * sd, 0.12), sd)
		trees = 1
	_fence(st, t, lot, base, Color(0.13, 0.27, 0.10), 1.25, ts)
	return trees


func _flower_bed(st: SurfaceTool, at: Vector3, sd: float) -> void:
	var bloom: Array[Color] = [Color(0.88, 0.22, 0.28), Color(0.96, 0.78, 0.18), Color(0.70, 0.36, 0.78), Color(0.96, 0.95, 0.92)]
	LandmarkBuilder.add_frustum(st, at + Vector3(0.0, 0.08, 0.0), 1.5, 1.35, 0.28, 8, Color(0.34, 0.23, 0.14), O.MAT_TRIM)
	for k: int in range(7):
		var a: float = TAU * float(k) / 6.0
		var off: Vector3 = Vector3(cos(a), 0.0, sin(a)) * (0.85 if k < 6 else 0.0)
		O.add_box(st, at + off + Vector3(0.0, 0.48, 0.0), Vector3(0.45, 0.28, 0.45), bloom[(int(sd * 4.0) + k / 3) % 4], O.MAT_TRIM, 0.0, sd)


## An industry yard in a coal, oil or trade town. Tiles near each other do the same work, so it reads as one site.
func _town_yard(st: SurfaceTool, t: Vector2i, base: Vector3, sd: float) -> void:
	var kinds: Array[int] = []
	for k: int in [TOWN_COAL, TOWN_OIL, TOWN_TRADE]:
		if town & k:
			kinds.append(k)
	var kind: int = kinds[absi(hash(Vector3i(t.x / 3, t.y / 3, 61))) % kinds.size()]
	var pick: float = _rnd(t.x, t.y, 62)
	var steel: Color = Color(0.46, 0.49, 0.52)
	match kind:
		TOWN_COAL:
			var coal: Color = Color(0.07, 0.07, 0.08)
			if pick < 0.6:
				LandmarkBuilder.add_frustum(st, base + Vector3(-0.8, 0.1, -0.6), 3.1, 0.3, 2.8 + sd, 10, coal, O.MAT_STONE)
				LandmarkBuilder.add_frustum(st, base + Vector3(2.0, 0.1, 1.9), 1.7, 0.2, 1.4, 8, coal, O.MAT_STONE)
			else:
				# Loaded tipper wagons
				for k: int in range(2):
					var at: Vector3 = base + Vector3(-1.8 + 3.6 * float(k), 1.0, 1.2)
					O.add_box(st, at, Vector3(3.0, 1.4, 2.0), Color(0.34, 0.22, 0.18), O.MAT_TRIM, 1.0, sd)
					O.add_box(st, at + Vector3(0.0, 0.9, 0.0), Vector3(2.6, 0.5, 1.6), coal, O.MAT_STONE, 1.0, sd)
				# A conveyor on legs
				O.add_box(st, base + Vector3(0.0, 3.4, -2.0), Vector3(6.4, 0.35, 0.8), Color(0.24, 0.25, 0.27), O.MAT_TRIM, 1.0, sd)
				for x: float in [-2.6, 2.6]:
					O.add_box(st, base + Vector3(x, 1.7, -2.0), Vector3(0.3, 3.4, 0.3), steel, O.MAT_TRIM, 1.0, sd)
		TOWN_OIL:
			if pick < 0.55:
				var shell: Color = Color(0.86, 0.85, 0.80) if sd < 0.7 else Color(0.62, 0.32, 0.20)
				LandmarkBuilder.add_frustum(st, base + Vector3(-1.2, 0.1, -0.8), 2.4, 2.4, 3.6 + 1.6 * sd, 12, shell, O.MAT_STONE)
				LandmarkBuilder.add_frustum(st, base + Vector3(2.2, 0.1, -1.8), 1.3, 1.3, 2.6, 10, shell, O.MAT_STONE)
			else:
				for x: float in [-2.4, 0.0, 2.4]:
					O.add_box(st, base + Vector3(x, 1.0, -0.6), Vector3(0.25, 1.8, 2.6), steel.darkened(0.2), O.MAT_TRIM, 1.0, sd)
			# Pipes that run on from tile to tile
			var ts: float = sim_world.terrain.tile_size
			O.add_box(st, base + Vector3(0.0, 2.05, 0.2), Vector3(ts + 0.05, 0.32, 0.32), Color(0.20, 0.46, 0.62), O.MAT_TRIM, 1.0, sd)
			O.add_box(st, base + Vector3(0.0, 1.55, -1.3), Vector3(ts + 0.05, 0.28, 0.28), Color(0.82, 0.56, 0.18), O.MAT_TRIM, 1.0, sd)
		TOWN_TRADE:
			if pick < 0.45:
				for row: int in range(2):
					for tier: int in range(1 + int(_rnd(t.x, t.y, 63 + row) * 3.0)):
						var col: Color = CARGO[int(_rnd(t.x + tier, t.y + row, 65) * 5.0) % 5]
						O.add_box(st, base + Vector3(0.0, 1.2 + 2.3 * float(tier), -1.7 + 2.8 * float(row)), Vector3(5.8, 2.25, 2.3), col, O.MAT_TRIM, 1.0, sd, O.MAT_ROOF)
			elif pick < 0.75:
				# A warehouse with a row of loading doors
				O.add_box(st, base + Vector3(0.0, 2.0, -0.8), Vector3(7.0, 4.0, 4.8), Color(0.80, 0.78, 0.72), O.MAT_TRIM, 1.0, sd, O.MAT_ROOF)
				O.add_gable_roof(st, base + Vector3(0.0, 4.0, -0.8), 7.0, 4.8, 1.2, Color(0.56, 0.60, 0.66), Color(0.80, 0.78, 0.72), O.MAT_TRIM, 1.0, sd)
				for x: float in [-2.2, 0.0, 2.2]:
					O.add_box(st, base + Vector3(x, 1.3, 1.65), Vector3(1.6, 2.4, 0.15), Color(0.28, 0.32, 0.38), O.MAT_TRIM, 1.0, sd)
			else:
				# A yellow gantry crane lifting one container
				var yellow: Color = Color(0.95, 0.72, 0.12)
				for x: float in [-3.1, 3.1]:
					for z: float in [-1.4, 1.4]:
						O.add_box(st, base + Vector3(x, 3.8, z), Vector3(0.35, 7.6, 0.35), yellow, O.MAT_TRIM, 1.0, sd)
				for z: float in [-1.4, 1.4]:
					O.add_box(st, base + Vector3(0.0, 7.7, z), Vector3(7.0, 0.5, 0.4), yellow, O.MAT_TRIM, 1.0, sd)
				O.add_box(st, base + Vector3(-0.8 + 1.6 * sd, 7.9, 0.0), Vector3(1.0, 0.7, 3.0), yellow.darkened(0.15), O.MAT_TRIM, 1.0, sd)
				O.add_box(st, base + Vector3(-0.8 + 1.6 * sd, 5.4, 0.0), Vector3(0.1, 4.6, 0.1), steel.darkened(0.4), O.MAT_TRIM, 1.0, sd)
				O.add_box(st, base + Vector3(-0.8 + 1.6 * sd, 2.4, 0.0), Vector3(2.4, 2.0, 2.2), CARGO[int(sd * 5.0) % 5], O.MAT_TRIM, 1.0, sd, O.MAT_ROOF)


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
