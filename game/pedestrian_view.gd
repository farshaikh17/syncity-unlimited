class_name PedestrianView
extends Node3D
## People strolling on pavements beside occupied buildings and parks. Walking runs in the shader, so the CPU cost is only the rebuild.

const CHUNK: int = 16
const VISIBLE_M: float = 190.0
## Beyond this people are drawn without separate arms and legs.
const DETAIL_M: float = 70.0
const MAX_PEOPLE: int = 3000
## The graphics setting People and cars lowers this.
var max_people: int = MAX_PEOPLE
## One figure on a side of a tile for this many walkers a day.
const WALKERS_PER_FIGURE: float = 14.0
const CLOTHES: Array[Color] = [
	Color(0.51, 0.29, 0.25), Color(0.26, 0.36, 0.48), Color(0.75, 0.70, 0.61), Color(0.34, 0.42, 0.31),
	Color(0.25, 0.26, 0.28), Color(0.60, 0.49, 0.29), Color(0.44, 0.34, 0.42), Color(0.48, 0.53, 0.57),
]

## The same numbers as in the walking shader (keep_left and turn_m).
const KEEP_LEFT_M: float = 0.28
const TURN_M: float = 0.5
## Walkers turn round this far inside their tile.
const END_M: float = 0.3

## Game speed for everything that moves: 0 while paused. Set by main.gd.
static var speed: float = 1.0

var sim_world: SimWorld
var _material: ShaderMaterial
var _count: int = 0
var _walk_time: float = 0.0
var _foot: Dictionary = {} # road tile -> walkers a day, from FootTraffic
var _dirty: bool = false
var _tiles: Array = [] # road tiles still to look at in a refresh that is spread over several frames
var _next_tile: int = 0
var _refreshing: bool = false
var _buckets: Dictionary = {} # Vector2i -> {"x": Array[Transform3D], "c": PackedColorArray, "k": PackedColorArray}
var _to_show: Array = [] # chunks whose people still have to be put in place
var _shown: Dictionary = {} # chunk -> {"sum": int, "nodes": Array[Node]}


func setup(p_world: SimWorld) -> void:
	sim_world = p_world
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = load("res://game/shaders/pedestrian.gdshader") as Shader
	sim_world.month_passed.connect(func(_m: int, _t: int) -> void: _dirty = true)
	sim_world.road_tiles_changed.connect(func(_tiles: Array[Vector2i]) -> void: _dirty = true)
	rebuild()


func get_person_count() -> int:
	return _count


func _process(delta: float) -> void:
	_walk_time += delta * minf(speed, 2.0)
	if _material != null:
		_material.set_shader_parameter("walk_time", _walk_time)
	if sim_world == null or (not _dirty and not _refreshing) or not FrameShare.claim():
		return
	if not _refreshing:
		_begin()
	_advance(FrameShare.deadline())


## Does the whole refresh at once.
func rebuild() -> void:
	if sim_world == null:
		return
	_begin()
	_advance(-1)


func _begin() -> void:
	_dirty = false
	_refreshing = true
	_foot = FootTraffic.of(sim_world)
	_tiles = sim_world.road_graph.road_tiles.keys()
	_next_tile = 0
	_count = 0
	_buckets.clear()
	_to_show.clear()


## Goes on with the refresh until the deadline; -1 means until it is finished.
func _advance(deadline: int) -> void:
	while _next_tile < _tiles.size() and _count < max_people:
		_place_people(_tiles[_next_tile] as Vector2i)
		_next_tile += 1
		if deadline >= 0 and _next_tile % 16 == 0 and Time.get_ticks_usec() > deadline:
			return
	if _to_show.is_empty():
		# Chunks that had people before and have none now must be emptied too.
		_to_show = _buckets.keys()
		for cc_v: Variant in _shown.keys():
			if not _buckets.has(cc_v):
				_to_show.append(cc_v)
	while not _to_show.is_empty():
		_show_chunk(_to_show.pop_back() as Vector2i)
		if deadline >= 0 and not _to_show.is_empty() and Time.get_ticks_usec() > deadline:
			return
	_refreshing = false
	_buckets.clear()
	_tiles.clear()


## Adds the people who walk along both sides of one road tile.
func _place_people(t: Vector2i) -> void:
	if not sim_world.road_graph.has_road(t):
		return
	var ts: float = sim_world.terrain.tile_size
	var mask: int = sim_world.road_graph.get_neighbor_mask(t)
	if (mask != 10 and mask != 5) or sim_world.terrain.is_water_tile(t.x, t.y) or sim_world.road_graph.get_level(t) != RoadGraph.LEVEL_GROUND or sim_world.road_graph.get_road_type(t) in RoadGraph.HIGHWAY_TYPES or sim_world.road_graph.is_roundabout(t):
		return
	var run: Vector2i = Vector2i(1, 0) if mask == 10 else Vector2i(0, 1)
	var r_type: String = sim_world.road_graph.get_road_type(t)
	var off: float = ts * (0.465 if RoadGraph.is_avenue(r_type) else (0.415 if r_type == "road" else 0.39))
	for side: int in [-1, 1]:
		var beside: Vector2i = t + Vector2i(run.y, run.x) * side
		var people: int = _people_beside(beside, hash(t) + side, float(_foot.get(t, 0.0)))
		# Everybody on one side of a street walks at one pace, spread along the way there and back: nobody walks into the one ahead.
		var pace: float = 1.0 + float(posmod(hash(Vector2i(hash(t), side)), 7)) * 0.09
		for k: int in range(people):
			var h: int = absi(hash(Vector3i(t.x, t.y, side * 10 + k)))
			# They turn round short of the tile's end, so walkers of the next tile never meet them.
			var a: Vector2 = (Vector2(t) + Vector2(0.5, 0.5) - Vector2(run) * 0.5) * ts + Vector2(run) * END_M
			var b: Vector2 = a + Vector2(run) * (ts - END_M * 2.0)
			var across: Vector2 = Vector2(run.y, run.x) * float(side) * (off + 0.1)
			var ya: float = _ground(a + across) + StreetEdges.WALK_TOP
			var yb: float = _ground(b + across) + StreetEdges.WALK_TOP
			var fwd: Vector3 = Vector3(float(run.x), 0.0, float(run.y))
			var back: Vector3 = -fwd
			var size: float = 0.92 + float(h % 9) * 0.02
			var basis: Basis = Basis(Vector3.UP.cross(back), Vector3.UP, back) * Basis.from_scale(Vector3(size, size, 1.0))
			var cc: Vector2i = Vector2i(t.x / CHUNK, t.y / CHUNK)
			if not _buckets.has(cc):
				var fresh: Array[Transform3D] = []
				_buckets[cc] = {"x": fresh, "c": PackedColorArray(), "k": PackedColorArray()}
			var bucket: Dictionary = _buckets[cc] as Dictionary
			(bucket["x"] as Array[Transform3D]).append(Transform3D(basis, Vector3(a.x + across.x, ya, a.y + across.y)))
			var cloth: Color = CLOTHES[h % CLOTHES.size()]
			cloth = cloth.lightened(float(h / 8 % 5) * 0.03)
			var colors: PackedColorArray = bucket["c"] as PackedColorArray
			colors.append(cloth)
			bucket["c"] = colors
			var custom: PackedColorArray = bucket["k"] as PackedColorArray
			custom.append(Color((float(k) + float(h % 101) / 101.0 * 0.3) / float(people), pace, ts - END_M * 2.0, (yb - ya) / size))
			bucket["k"] = custom
			_count += 1


## Puts the people of one chunk in place, unless they are the same as before.
func _show_chunk(cc: Vector2i) -> void:
	var bucket: Dictionary = _buckets.get(cc, {}) as Dictionary
	var sum: int = hash(bucket)
	var before: Dictionary = _shown.get(cc, {}) as Dictionary
	if not before.is_empty():
		if int(before["sum"]) == sum:
			return
		for n_v: Variant in (before["nodes"] as Array):
			(n_v as Node).queue_free()
		_shown.erase(cc)
	if bucket.is_empty():
		return
	var nodes: Array[Node] = []
	var xforms: Array[Transform3D] = bucket["x"] as Array[Transform3D]
	var colors: PackedColorArray = bucket["c"] as PackedColorArray
	var custom: PackedColorArray = bucket["k"] as PackedColorArray
	for simple: bool in [false, true]:
		var mm: MultiMesh = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = true
		mm.mesh = VehicleModels.get_pedestrian_mesh(simple)
		mm.instance_count = xforms.size()
		for i: int in range(xforms.size()):
			mm.set_instance_transform(i, xforms[i])
			mm.set_instance_color(i, colors[i])
			mm.set_instance_custom_data(i, custom[i])
		var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
		mmi.name = "People%s_%d_%d" % ["Far" if simple else "", cc.x, cc.y]
		mmi.multimesh = mm
		mmi.material_override = _material
		ViewScale.set_range(mmi, DETAIL_M if simple else 0.0, VISIBLE_M if simple else DETAIL_M)
		mmi.extra_cull_margin = sim_world.terrain.tile_size
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)
		nodes.append(mmi)
	_shown[cc] = {"sum": sum, "nodes": nodes, "x": xforms, "k": custom}


## Busiest where people walk to and from (FootTraffic), a few beside every lived-in building and park, nobody beside empty land.
func _people_beside(tile: Vector2i, roll_seed: int, walkers: float = 0.0) -> int:
	if tile.x < 0 or tile.y < 0 or tile.x >= sim_world.width or tile.y >= sim_world.height:
		return 0
	var idx: int = tile.y * sim_world.width + tile.x
	var roll: float = float(posmod(hash(roll_seed), 1000)) / 1000.0
	var expected: float = 0.0
	if sim_world.services.tile_to_service[idx] >= 0:
		expected = 1.2
	else:
		var bid: int = sim_world.tile_to_building[idx]
		if bid < 0 or not sim_world.buildings.has(bid):
			return 0
		var b: Dictionary = sim_world.buildings[bid] as Dictionary
		if bool(b.get("abandoned", false)):
			return 0
		var density: float = float(int(b.get("density", 1)))
		# Footfall adds the crowd; the building alone gives only a few.
		match int(b.get("zone_cat", 0)):
			Zones.Category.COMMERCIAL:
				expected = 0.45 * density
			Zones.Category.RESIDENTIAL:
				expected = 0.18 * density
			_:
				expected = 0.05
	return mini(5, floori(expected + walkers / WALKERS_PER_FIGURE + roll))


func _ground(p: Vector2) -> float:
	var t: TerrainMap = sim_world.terrain
	var tx: int = clampi(floori(p.x / t.tile_size), 0, t.width - 1)
	var ty: int = clampi(floori(p.y / t.tile_size), 0, t.height - 1)
	var fx: float = clampf(p.x / t.tile_size - float(tx), 0.0, 1.0)
	var fy: float = clampf(p.y / t.tile_size - float(ty), 0.0, 1.0)
	return maxf(lerpf(lerpf(t.get_corner_height(tx, ty), t.get_corner_height(tx + 1, ty), fx), lerpf(t.get_corner_height(tx, ty + 1), t.get_corner_height(tx + 1, ty + 1), fx), fy), t.sea_level)


## Where one of the people is now. The walk itself runs in the shader, so this repeats its sum on the CPU (only when a click needs it).
func person_position(xf: Transform3D, k: Color) -> Vector3:
	var len: float = maxf(k.b, 0.5)
	var travelled: float = _walk_time * k.g + k.r * len * 2.0
	var cycle: float = fposmod(travelled, len * 2.0)
	var back: bool = cycle > len
	var along: float = 2.0 * len - cycle if back else cycle
	var aside: float = (KEEP_LEFT_M if back else -KEEP_LEFT_M) * smoothstep(0.0, TURN_M, along) * smoothstep(0.0, TURN_M, len - along)
	return xf.origin - xf.basis.z.normalized() * along + xf.basis.x * aside + Vector3(0.0, k.a * along / len, 0.0)


## The person under a screen point, or {}. People far away are specks, so then the click goes to whatever is behind them.
## `behind` is the tile under the mouse: somebody whose street is further off is hidden behind a building.
func pick_person(cam: Camera3D, screen: Vector2, behind: Vector2i) -> Dictionary:
	var best: Dictionary = {}
	var best_d: float = INF
	for cc_v: Variant in _shown.keys():
		var entry: Dictionary = _shown[cc_v] as Dictionary
		if not entry.has("x"):
			continue
		var xs: Array[Transform3D] = entry["x"] as Array[Transform3D]
		var ks: PackedColorArray = entry["k"] as PackedColorArray
		for i: int in range(xs.size()):
			var tile: Vector2i = Vector2i(floori(xs[i].origin.x / sim_world.terrain.tile_size), floori(xs[i].origin.z / sim_world.terrain.tile_size))
			if maxi(absi(tile.x - behind.x), absi(tile.y - behind.y)) > 1:
				continue
			var p: Vector3 = person_position(xs[i], ks[i])
			if cam.is_position_behind(p):
				continue
			var foot: Vector2 = cam.unproject_position(p)
			var head: Vector2 = cam.unproject_position(p + Vector3(0.0, 1.7, 0.0))
			var height_px: float = foot.distance_to(head)
			if height_px < 14.0:
				continue
			var d: float = Geometry2D.get_closest_point_to_segment(screen, foot, head).distance_to(screen)
			if d > maxf(8.0, height_px * 0.2) or d >= best_d:
				continue
			best_d = d
			best = {"pos": p, "tile": tile, "seed": absi(hash(Vector2i(roundi(xs[i].origin.x * 10.0), roundi(xs[i].origin.z * 10.0))))}
	return best
