class_name AmbientView
extends Node3D
## Sailing boats on open water and circling gulls near the shore. Paths come from the map itself, so any seed works.

const MAX_BOATS: int = 10
const BIRDS_PER_FLOCK: int = 7
const MAX_FLOCKS: int = 4
const CELL_TILES: int = 8
## Boats try the widest circle first, so lakes get small loops and the open sea gets long ones.
const BOAT_RADII_TILES: Array[float] = [8.0, 5.0, 3.0]
const BOAT_STEP_TILES: int = 4
const HULL_MARGIN_M: float = 3.0

var sim_world: SimWorld
var _boats: Array[Dictionary] = []
var _birds: Array[Dictionary] = []
var _boat_mmi: MultiMeshInstance3D
var _bird_mmi: MultiMeshInstance3D
var _time: float = 0.0


func setup(p_world: SimWorld) -> void:
	sim_world = p_world
	_ensure_nodes()
	_boats.clear()
	_birds.clear()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = sim_world.seed_value + 6007
	var ts: float = sim_world.terrain.tile_size
	var sea: float = sim_world.terrain.sea_level
	var open_water: Array[Vector2i] = []
	var shore: Array[Vector2i] = []
	for cy: int in range(1, sim_world.height / CELL_TILES - 1):
		for cx: int in range(1, sim_world.width / CELL_TILES - 1):
			var t: Vector2i = Vector2i(cx, cy) * CELL_TILES
			var wet: int = _count_water_around(t)
			if wet >= 3 and wet <= 6:
				shore.append(t)
	for ty: int in range(BOAT_STEP_TILES, sim_world.height, BOAT_STEP_TILES):
		for tx: int in range(BOAT_STEP_TILES, sim_world.width, BOAT_STEP_TILES):
			if sim_world.terrain.is_water_tile(tx, ty):
				open_water.append(Vector2i(tx, ty))
	_shuffle(open_water, rng)
	_shuffle(shore, rng)
	for t: Vector2i in open_water:
		if _boats.size() >= MAX_BOATS:
			break
		var center: Vector3 = Vector3((float(t.x) + 0.5) * ts, sea + 0.05, (float(t.y) + 0.5) * ts)
		for radius_tiles: float in BOAT_RADII_TILES:
			if _route_is_free(center, radius_tiles * ts):
				_boats.append({
					"center": center,
					"radius": radius_tiles * ts,
					"speed": rng.randf_range(2.0, 3.2) / (radius_tiles * ts) * (1.0 if rng.randf() < 0.5 else -1.0),
					"phase": rng.randf() * TAU,
				})
				break
	for f: int in range(mini(MAX_FLOCKS, shore.size())):
		var t: Vector2i = shore[f]
		var c: Vector3 = Vector3(float(t.x) * ts, sea + rng.randf_range(30.0, 48.0), float(t.y) * ts)
		for _b: int in range(BIRDS_PER_FLOCK):
			_birds.append({
				"center": c + Vector3(rng.randf_range(-14.0, 14.0), rng.randf_range(-6.0, 8.0), rng.randf_range(-14.0, 14.0)),
				"radius": rng.randf_range(18.0, 46.0),
				"speed": rng.randf_range(0.22, 0.42),
				"phase": rng.randf() * TAU,
			})
	_boat_mmi.multimesh.instance_count = _boats.size()
	_bird_mmi.multimesh.instance_count = _birds.size()
	_update_transforms()


func get_boat_positions() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for b: Dictionary in _boats:
		out.append(_orbit(b, 0.0).origin)
	return out


func get_bird_count() -> int:
	return _birds.size()


func _process(delta: float) -> void:
	_time += delta
	_update_transforms()


func _update_transforms() -> void:
	for i: int in range(_boats.size()):
		_boat_mmi.multimesh.set_instance_transform(i, _orbit(_boats[i], 0.10))
	for i: int in range(_birds.size()):
		_bird_mmi.multimesh.set_instance_transform(i, _orbit(_birds[i], 1.6))


func _orbit(d: Dictionary, bob: float) -> Transform3D:
	var speed: float = float(d["speed"])
	var a: float = _time * speed + float(d["phase"])
	var r: float = float(d["radius"])
	var pos: Vector3 = (d["center"] as Vector3) + Vector3(cos(a) * r, sin(_time * 1.3 + a * 3.0) * bob, sin(a) * r)
	var heading: Vector3 = Vector3(-sin(a), 0.0, cos(a)) * signf(speed)
	return Transform3D(Basis.looking_at(heading, Vector3.UP), pos)


func _count_water_around(t: Vector2i) -> int:
	var n: int = 0
	for dy: int in range(-1, 2):
		for dx: int in range(-1, 2):
			if sim_world.terrain.is_water_tile(t.x + dx * CELL_TILES, t.y + dy * CELL_TILES):
				n += 1
	return n


## The whole circle must be water, checked closer together than one tile, and clear of every other boat's circle.
func _route_is_free(c: Vector3, r: float) -> bool:
	for b: Dictionary in _boats:
		if c.distance_to(b["center"] as Vector3) < r + float(b["radius"]) + 6.0:
			return false
	var ts: float = sim_world.terrain.tile_size
	var steps: int = ceili(TAU * r / (ts * 0.4))
	for i: int in range(steps):
		var a: float = TAU * float(i) / float(steps)
		# Both edges of the hull's path, so neither a tile corner nor the beach is clipped.
		for edge: float in [r - HULL_MARGIN_M, r + HULL_MARGIN_M]:
			if not sim_world.terrain.is_water_tile(floori((c.x + cos(a) * edge) / ts), floori((c.z + sin(a) * edge) / ts)):
				return false
	return true


func _shuffle(list: Array[Vector2i], rng: RandomNumberGenerator) -> void:
	for i: int in range(list.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var tmp: Vector2i = list[i]
		list[i] = list[j]
		list[j] = tmp


func _ensure_nodes() -> void:
	if _boat_mmi != null:
		return
	_boat_mmi = _make_mmi("Boats", _build_boat(), 1800.0)
	_bird_mmi = _make_mmi("Birds", _build_bird(), 700.0)


func _make_mmi(n: String, mesh: Mesh, range_end: float) -> MultiMeshInstance3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = 0.7
	mat.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER
	mat.distance_fade_min_distance = range_end
	mat.distance_fade_max_distance = range_end * 0.8
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mmi.name = n
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)
	return mmi


## Forward is -Z. Hull with a pointed bow, a small cabin, a mast, a mainsail and a jib.
func _build_boat() -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hull: Color = Color(0.92, 0.92, 0.90)
	var deck: Color = Color(0.62, 0.46, 0.30)
	var sail: Color = Color(0.96, 0.95, 0.91)
	var ring_top: Array[Vector3] = [Vector3(0.0, 1.05, -4.4), Vector3(1.25, 0.95, -1.4), Vector3(1.15, 0.95, 3.2), Vector3(-1.15, 0.95, 3.2), Vector3(-1.25, 0.95, -1.4)]
	var ring_low: Array[Vector3] = [Vector3(0.0, -0.3, -3.4), Vector3(0.8, -0.4, -1.2), Vector3(0.8, -0.4, 2.9), Vector3(-0.8, -0.4, 2.9), Vector3(-0.8, -0.4, -1.2)]
	for i: int in range(ring_top.size()):
		var j: int = (i + 1) % ring_top.size()
		_tri(st, ring_top[i], ring_top[j], ring_low[j], hull)
		_tri(st, ring_top[i], ring_low[j], ring_low[i], hull)
	for i: int in range(1, ring_top.size() - 1):
		_tri(st, ring_top[0], ring_top[i], ring_top[i + 1], deck)
	var cab: Color = Color(0.86, 0.87, 0.88)
	var a: Vector3 = Vector3(-0.7, 1.55, 0.2)
	var b: Vector3 = Vector3(0.7, 1.55, 0.2)
	var c: Vector3 = Vector3(0.7, 1.55, 2.0)
	var d: Vector3 = Vector3(-0.7, 1.55, 2.0)
	var down: Vector3 = Vector3(0.0, -0.65, 0.0)
	_quad(st, a, b, c, d, cab)
	_quad(st, a, d, d + down, a + down, cab)
	_quad(st, c, b, b + down, c + down, cab)
	_quad(st, b, a, a + down, b + down, cab.darkened(0.5))
	_quad(st, d, c, c + down, d + down, cab.darkened(0.5))
	_quad(st, Vector3(-0.06, 0.9, -0.6), Vector3(0.06, 0.9, -0.6), Vector3(0.06, 10.2, -0.6), Vector3(-0.06, 10.2, -0.6), Color(0.45, 0.46, 0.48))
	_quad(st, Vector3(0.0, 0.9, -0.66), Vector3(0.0, 0.9, -0.54), Vector3(0.0, 10.2, -0.54), Vector3(0.0, 10.2, -0.66), Color(0.45, 0.46, 0.48))
	_tri(st, Vector3(0.0, 1.9, -0.45), Vector3(0.0, 9.9, -0.45), Vector3(0.45, 1.9, 3.0), sail)
	_tri(st, Vector3(0.0, 1.5, -4.1), Vector3(0.0, 8.6, -0.75), Vector3(0.35, 1.7, -0.9), sail.darkened(0.04))
	st.generate_normals()
	return st.commit()


func _build_bird() -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var body: Color = Color(0.88, 0.88, 0.88)
	var tip: Color = Color(0.38, 0.39, 0.42)
	for s: float in [-1.0, 1.0]:
		_tri(st, Vector3(0.0, 0.0, -0.35), Vector3(0.62 * s, 0.22, -0.12), Vector3(0.0, 0.0, 0.18), body)
		_tri(st, Vector3(0.62 * s, 0.22, -0.12), Vector3(1.25 * s, 0.10, 0.22), Vector3(0.30 * s, 0.10, 0.12), tip)
	_tri(st, Vector3(-0.09, 0.0, -0.5), Vector3(0.09, 0.0, -0.5), Vector3(0.0, 0.02, 0.55), body)
	st.generate_normals()
	return st.commit()


func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, col: Color) -> void:
	st.set_smooth_group(-1)
	for v: Vector3 in [a, b, c]:
		st.set_color(col)
		st.add_vertex(v)


func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	_tri(st, a, b, c, col)
	_tri(st, a, c, d, col)
