class_name FireView
extends Node3D
## Shows burning buildings (flames, dark smoke, a flickering glow, fire engines once they arrive) and rubbish bags left on the
## pavements when nobody collects them.

const FLAMES_PER_FIRE: int = 14
const CREW: int = 3
const PUFFS_PER_FIRE: int = 9
const MAX_GLOWS: int = 6
const MAX_BAG_PILES: int = 400
const BAG_VIEW_M: float = 250.0
const FIRE_VIEW_M: float = 2600.0

var sim_world: SimWorld
var _flames: MultiMeshInstance3D
var _smoke: MultiMeshInstance3D
var _engines: MultiMeshInstance3D
var _crews: MultiMeshInstance3D
var _water: MultiMeshInstance3D
var _bags: ChunkedMultiMesh
var _glows: Array[OmniLight3D] = []
var _time: float = 0.0
var _shown: String = ""
var _bag_level: int = -1
var _bags_due: bool = false # a new month: look at the rubbish again as soon as a frame has room


func setup(p_world: SimWorld) -> void:
	sim_world = p_world
	_ensure_nodes()
	_shown = ""
	_bag_level = -1
	sim_world.tick_passed.connect(func(_t: int) -> void: refresh())
	sim_world.month_passed.connect(func(_m: int, _t: int) -> void: _bags_due = true)
	refresh()
	_refresh_bags()


func get_fire_count() -> int:
	return _flames.multimesh.instance_count / FLAMES_PER_FIRE


func get_crew_count() -> int:
	return _crews.multimesh.instance_count


func get_bag_count() -> int:
	return _bags.get_instance_total()


## Rebuilds only when a fire started, ended or its engines arrived.
func refresh() -> void:
	var key: String = ""
	for bid_v: Variant in sim_world.fires.burning.keys():
		var f: Dictionary = sim_world.fires.burning[bid_v] as Dictionary
		key += "%d:%s;" % [int(bid_v), str(_engine_here(f))]
	if key == _shown:
		return
	_shown = key
	var flame_x: Array[Transform3D] = []
	var flame_c: Array[Color] = []
	var smoke_x: Array[Transform3D] = []
	var smoke_c: Array[Color] = []
	var engine_x: Array[Transform3D] = []
	var crew_x: Array[Transform3D] = []
	var water_x: Array[Transform3D] = []
	var glow_at: Array[Vector3] = []
	var ts: float = sim_world.terrain.tile_size
	for bid_v: Variant in sim_world.fires.burning.keys():
		var f: Dictionary = sim_world.fires.burning[bid_v] as Dictionary
		var origin: Vector2i = f["origin"] as Vector2i
		var sz: Vector2i = f["size"] as Vector2i
		var top: float = maxf(4.0, float(f["height"]))
		var mid: Vector2 = (Vector2(origin) + Vector2(sz) * 0.5) * ts
		var ground: float = _ground(mid.x, mid.y)
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = int(bid_v)
		var half: Vector2 = Vector2(sz) * ts * 0.36
		for i: int in range(FLAMES_PER_FIRE):
			# Most flames come through the roof, some lick out of the walls.
			var p: Vector3 = Vector3(rng.randf_range(-half.x, half.x), top * 0.94, rng.randf_range(-half.y, half.y))
			if i % 3 == 0:
				p.y = rng.randf_range(0.3, 0.85) * top
				if rng.randf() < 0.5:
					p.x = half.x * (1.0 if rng.randf() < 0.5 else -1.0) * 1.1
				else:
					p.z = half.y * (1.0 if rng.randf() < 0.5 else -1.0) * 1.1
			flame_x.append(Transform3D(Basis.IDENTITY, Vector3(mid.x, ground, mid.y) + p))
			flame_c.append(Color(rng.randf(), 0.0, rng.randf_range(2.2, 4.2), rng.randf_range(1.5, 3.5)))
		for i: int in range(PUFFS_PER_FIRE):
			smoke_x.append(Transform3D(Basis.IDENTITY, Vector3(mid.x + rng.randf_range(-2.0, 2.0), ground + top, mid.y + rng.randf_range(-2.0, 2.0))))
			smoke_c.append(Color(float(i) / float(PUFFS_PER_FIRE) + rng.randf() * 0.05, 1.0, 1.25, 46.0))
		glow_at.append(Vector3(mid.x, ground + top + 3.0, mid.y))
		if _engine_here(f):
			var road: Vector2i = _road_beside(origin, sz)
			if road.x >= 0:
				var along_x: bool = sim_world.road_graph.has_road(road + Vector2i(1, 0)) or sim_world.road_graph.has_road(road - Vector2i(1, 0))
				var at: Vector3 = Vector3((float(road.x) + 0.5) * ts, 0.0, (float(road.y) + 0.5) * ts)
				at.y = _ground(at.x, at.z) + 0.12
				engine_x.append(Transform3D(Basis(Vector3.UP, PI * 0.5 if along_x else 0.0), at))
				# The crew stands between the engine and the fire and plays water on it.
				var toward: Vector3 = Vector3(mid.x - at.x, 0.0, mid.y - at.z).normalized()
				var side: Vector3 = Vector3(-toward.z, 0.0, toward.x)
				for n: int in range(CREW):
					var p: Vector3 = at + toward * (ts * 0.45) + side * (float(n) - float(CREW - 1) * 0.5) * 2.6
					p.y = _ground(p.x, p.z) + 0.1
					var to: Vector3 = Vector3(mid.x, 0.0, mid.y) - Vector3(p.x, 0.0, p.z)
					var face: Basis = Basis(Vector3.UP, atan2(to.x, to.z))
					crew_x.append(Transform3D(face, p))
					water_x.append(Transform3D(face * Basis.from_scale(Vector3(1.0, maxf(3.0, top * 0.9), maxf(2.0, to.length() * 0.8))), p + Vector3(0.0, 1.4, 0.0)))
	_fill(_flames, flame_x, flame_c)
	_fill(_smoke, smoke_x, smoke_c)
	_fill(_engines, engine_x, [])
	_fill(_crews, crew_x, [])
	_fill(_water, water_x, [])
	for i: int in range(_glows.size()):
		_glows[i].visible = i < glow_at.size()
		if i < glow_at.size():
			_glows[i].position = glow_at[i]


func _process(delta: float) -> void:
	if _bags_due and FrameShare.claim():
		_bags_due = false
		_refresh_bags()
	if _shown.is_empty():
		return
	_time += delta
	for i: int in range(_glows.size()):
		if _glows[i].visible:
			_glows[i].light_energy = 5.0 + 1.6 * sin(_time * 11.0 + float(i)) + 1.1 * sin(_time * 23.0 + float(i) * 2.0)


func _ground(x: float, z: float) -> float:
	var ts: float = sim_world.terrain.tile_size
	return sim_world.terrain.get_tile_height(clampi(floori(x / ts), 0, sim_world.width - 1), clampi(floori(z / ts), 0, sim_world.height - 1))


func _engine_here(f: Dictionary) -> bool:
	return int(f["arrive"]) >= 0 and int(f["days"]) >= int(f["arrive"])


func _road_beside(origin: Vector2i, sz: Vector2i) -> Vector2i:
	for x: int in range(origin.x, origin.x + sz.x):
		for y: int in [origin.y + sz.y, origin.y - 1] as Array[int]:
			if sim_world.road_graph.has_road(Vector2i(x, y)):
				return Vector2i(x, y)
	for y: int in range(origin.y, origin.y + sz.y):
		for x: int in [origin.x + sz.x, origin.x - 1] as Array[int]:
			if sim_world.road_graph.has_road(Vector2i(x, y)):
				return Vector2i(x, y)
	return Vector2i(-1, -1)


## Bags pile up in front of homes and shops in ten steps, so the view is rebuilt rarely.
func _refresh_bags() -> void:
	var level: int = roundi(sim_world.civics.garbage_stress * 10.0)
	if level == _bag_level and level == 0:
		return
	_bag_level = level
	var spots: Array[Transform3D] = []
	if level > 0:
		var ts: float = sim_world.terrain.tile_size
		var ids: Array = sim_world.buildings.keys()
		var wanted: int = mini(MAX_BAG_PILES, ids.size() * level / 10)
		var step: int = maxi(1, ids.size() / maxi(1, wanted))
		for k: int in range(0, ids.size(), step):
			var b: Dictionary = sim_world.buildings[ids[k]] as Dictionary
			var road: Vector2i = _road_beside(b["origin"] as Vector2i, b["size"] as Vector2i)
			if road.x < 0:
				continue
			var mid: Vector2 = (Vector2(b["origin"] as Vector2i) + Vector2(b["size"] as Vector2i) * 0.5) * ts
			var r: Vector2 = (Vector2(road) + Vector2(0.5, 0.5)) * ts
			var to_house: Vector2 = Vector2(0.0, signf(mid.y - r.y)) if absf(mid.y - r.y) > absf(mid.x - r.x) else Vector2(signf(mid.x - r.x), 0.0)
			var p: Vector2 = r + to_house * ts * 0.40 + Vector2(to_house.y, to_house.x) * (float((k * 7) % 5) - 2.0) * 0.9
			var y: float = _ground(p.x, p.y) + 0.12
			spots.append(Transform3D(Basis(Vector3.UP, float(k)).scaled(Vector3.ONE * (0.8 + 0.05 * float(level))), Vector3(p.x, y, p.y)))
	_bags.set_instances(spots)


func _fill(mmi: MultiMeshInstance3D, xforms: Array[Transform3D], custom: Array[Color]) -> void:
	var mm: MultiMesh = mmi.multimesh
	mm.instance_count = xforms.size()
	for i: int in range(xforms.size()):
		mm.set_instance_transform(i, xforms[i])
		if mm.use_custom_data:
			mm.set_instance_custom_data(i, custom[i])
	mmi.visible = not xforms.is_empty()


func _ensure_nodes() -> void:
	if _flames != null:
		return
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(1.0, 1.0)
	_flames = _make("Flames", quad, _shader_material("res://game/shaders/flame.gdshader"), true)
	_smoke = _make("FireSmoke", quad, _shader_material("res://game/shaders/smoke_puff.gdshader"), true)
	_smoke.extra_cull_margin = 60.0
	var paint: StandardMaterial3D = StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.roughness = 0.5
	_engines = _make("FireEngines", _engine_mesh(), paint, false)
	_crews = _make("Firefighters", _firefighter_mesh(), paint, false)
	var spray: StandardMaterial3D = StandardMaterial3D.new()
	spray.albedo_color = Color(0.75, 0.88, 1.0, 0.6)
	spray.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	spray.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	spray.cull_mode = BaseMaterial3D.CULL_DISABLED
	_water = _make("FireWater", _water_mesh(), spray, false)
	_bags = ChunkedMultiMesh.create("RubbishBags", _bag_mesh(), paint, 0.0, BAG_VIEW_M, false)
	add_child(_bags)
	for i: int in range(MAX_GLOWS):
		var glow: OmniLight3D = OmniLight3D.new()
		glow.light_color = Color(1.0, 0.48, 0.16)
		glow.omni_range = 34.0
		glow.shadow_enabled = false
		glow.distance_fade_enabled = true
		glow.distance_fade_begin = 500.0
		glow.visible = false
		add_child(glow)
		_glows.append(glow)


func _shader_material(path: String) -> ShaderMaterial:
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = load(path) as Shader
	return mat


func _make(node_name: String, mesh: Mesh, mat: Material, with_custom: bool) -> MultiMeshInstance3D:
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = with_custom
	mm.mesh = mesh
	var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mmi.name = node_name
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ViewScale.set_range(mmi, 0.0, FIRE_VIEW_M)
	mmi.visible = false
	add_child(mmi)
	return mmi


func _engine_mesh() -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var red: Color = Color(0.70, 0.12, 0.09)
	LandmarkBuilder._vehicle(st, Vector3.ZERO, 7.4, 2.4, 2.8, red, LandmarkBuilder.WHITE, Color(0.4, 0.6, 1.0))
	LandmarkBuilder.add_beam(st, Vector3(0.0, 3.3, -3.0), Vector3(0.0, 5.6, 3.4), 0.34, LandmarkBuilder.STEEL)
	return st.commit()


## One firefighter in a dark coat and yellow helmet. A stand-in.
func _firefighter_mesh() -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	LandmarkBuilder.OPS.add_box(st, Vector3(0.0, 0.9, 0.0), Vector3(0.6, 1.5, 0.45), Color(0.16, 0.15, 0.13), 0.92, 1.0, 0.2)
	LandmarkBuilder.OPS.add_box(st, Vector3(0.0, 1.1, 0.0), Vector3(0.63, 0.16, 0.48), Color(0.90, 0.75, 0.10), 0.92, 1.0, 0.2)
	LandmarkBuilder.OPS.add_box(st, Vector3(0.0, 1.9, 0.0), Vector3(0.42, 0.36, 0.42), Color(0.95, 0.80, 0.12), 0.92, 1.0, 0.2)
	LandmarkBuilder.OPS.add_box(st, Vector3(0.0, 1.35, 0.42), Vector3(0.18, 0.18, 0.7), Color(0.55, 0.57, 0.60), 0.92, 1.0, 0.2)
	return st.commit()


## A jet of water arcing up and over, one unit long (+Z) and one unit high; scaled to each fire.
func _water_mesh() -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var last: Vector3 = Vector3.ZERO
	for i: int in range(1, 9):
		var t: float = float(i) / 8.0
		var p: Vector3 = Vector3(0.0, sin(t * PI * 0.6), t)
		var w0: Vector3 = Vector3(0.08 + 0.45 * (t - 0.125), 0.0, 0.0)
		var w1: Vector3 = Vector3(0.08 + 0.45 * t, 0.0, 0.0)
		for v: Vector3 in [last - w0, p - w1, p + w1, last - w0, p + w1, last + w0]:
			st.add_vertex(v)
		last = p
	return st.commit()


func _bag_mesh() -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cols: Array[Color] = [Color(0.10, 0.10, 0.11), Color(0.14, 0.15, 0.17), Color(0.20, 0.30, 0.20), Color(0.55, 0.43, 0.28)]
	var at: Array[Vector3] = [Vector3(0.0, 0.3, 0.0), Vector3(0.6, 0.28, 0.2), Vector3(-0.5, 0.26, 0.25), Vector3(0.1, 0.7, 0.1)]
	for i: int in range(at.size()):
		LandmarkBuilder.add_frustum(st, at[i] - Vector3(0.0, 0.3, 0.0), 0.32, 0.38, 0.3, 5, cols[i], 0.92, false)
		LandmarkBuilder.add_frustum(st, at[i], 0.38, 0.0, 0.40, 5, cols[i], 0.92)
	LandmarkBuilder.OPS.add_box(st, Vector3(-0.9, 0.25, -0.3), Vector3(0.6, 0.5, 0.5), cols[3], 0.92, 1.0, 0.2)
	return st.commit()
