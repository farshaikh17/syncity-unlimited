class_name CityLifeView
extends Node3D
## Ambient living-city details driven by simulation state: pedestrians, smokestack smoke, soaring birds, and bay boats.

var sim_world: SimWorld
var _ped_mmi: MultiMeshInstance3D
var _smoke_mmi: MultiMeshInstance3D
var _bird_mmi: MultiMeshInstance3D
var _boat_mmi: MultiMeshInstance3D

var _peds: Array[Dictionary] = []
var _smoke_puffs: Array[Dictionary] = []
var _birds: Array[Dictionary] = []
var _boats: Array[Dictionary] = []
var _time_sec: float = 0.0


func setup(p_world: SimWorld) -> void:
	sim_world = p_world
	_ensure_nodes()
	if not sim_world.buildings.is_empty() or not sim_world.utilities.utility_buildings.is_empty():
		rebuild()
	if not sim_world.utilities_changed.is_connected(rebuild):
		sim_world.utilities_changed.connect(rebuild)
	if not sim_world.building_added.is_connected(func(_id: int) -> void: rebuild()):
		sim_world.building_added.connect(func(_id: int) -> void: rebuild())


func rebuild() -> void:
	if sim_world == null:
		return
	_ensure_nodes()
	_build_pedestrians()
	_build_smoke()
	_build_birds()
	_build_boats()
	_process(0.0)


func _build_pedestrians() -> void:
	_peds.clear()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = sim_world.seed_value + 701
	var ts: float = sim_world.terrain.tile_size
	var road_tiles: Array[Vector2i] = []
	for t_v: Variant in sim_world.road_graph.road_tiles.keys():
		var t: Vector2i = t_v as Vector2i
		if sim_world.terrain.is_water_tile(t.x, t.y):
			continue
		if _near_active_building(t):
			road_tiles.append(t)
	var count: int = mini(140, road_tiles.size() * 2)
	for i: int in range(count):
		var rt: Vector2i = road_tiles[i % road_tiles.size()]
		var c: Vector3 = sim_world.terrain.tile_to_world(rt.x, rt.y)
		var gy: float = maxf(c.y, sim_world.terrain.sea_level) + 0.16
		var horiz: bool = (i % 2 == 0)
		var dir: Vector3 = Vector3(1.0, 0.0, 0.0) if horiz else Vector3(0.0, 0.0, 1.0)
		var off: Vector3 = Vector3(0.0, 0.0, 3.35) if horiz else Vector3(3.35, 0.0, 0.0)
		if rng.randf() < 0.5:
			off = -off
		_peds.append({
			"base": Vector3(c.x, gy, c.z) + off,
			"dir": dir,
			"phase": rng.randf() * TAU,
			"speed": 0.45 + rng.randf() * 0.35,
			"span": ts * 0.44,
		})
	var mm: MultiMesh = _ped_mmi.multimesh
	mm.instance_count = _peds.size()
	var jackets: Array[Color] = [
		Color(0.62, 0.24, 0.22), Color(0.22, 0.36, 0.56), Color(0.28, 0.46, 0.32),
		Color(0.68, 0.54, 0.24), Color(0.32, 0.32, 0.36), Color(0.76, 0.72, 0.66),
	]
	for i: int in range(_peds.size()):
		mm.set_instance_color(i, jackets[i % jackets.size()])


func _build_smoke() -> void:
	_smoke_puffs.clear()
	var ts: float = sim_world.terrain.tile_size
	var sources: Array[Vector3] = []
	for u_v: Variant in sim_world.utilities.utility_buildings.values():
		var u: Dictionary = u_v as Dictionary
		var def_id: String = str(u.get("def_id", ""))
		if def_id != "coal_plant" and def_id != "gas_plant":
			continue
		var origin: Vector2i = u["origin"] as Vector2i
		var sz: Vector2i = u["size"] as Vector2i
		var gy: float = maxf(sim_world.terrain.get_tile_height(origin.x, origin.y), sim_world.terrain.sea_level)
		var cx: float = (float(origin.x) + float(sz.x) * 0.5) * ts
		var cz: float = (float(origin.y) + float(sz.y) * 0.5) * ts
		if def_id == "coal_plant":
			sources.append(Vector3(cx - 3.4, gy + 22.8, cz - 4.4))
			sources.append(Vector3(cx + 0.8, gy + 22.8, cz - 4.4))
		else:
			sources.append(Vector3(cx - 3.8, gy + 17.2, cz - 3.2))
			sources.append(Vector3(cx + 0.2, gy + 17.2, cz - 3.2))
	for b_v: Variant in sim_world.buildings.values():
		var b: Dictionary = b_v as Dictionary
		if int(b.get("zone_cat", 0)) == Zones.Category.INDUSTRIAL and float(b.get("height_m", 0.0)) >= 10.0 and not bool(b.get("abandoned", false)):
			var origin: Vector2i = b["origin"] as Vector2i
			var sz: Vector2i = b["size"] as Vector2i
			var gy: float = maxf(sim_world.terrain.get_tile_height(origin.x, origin.y), sim_world.terrain.sea_level)
			sources.append(Vector3((float(origin.x) + float(sz.x) * 0.5) * ts + 2.5, gy + float(b.get("height_m", 10.0)) + 9.5, (float(origin.y) + float(sz.y) * 0.5) * ts - 1.5))
			if sources.size() >= 24:
				break
	for s_idx: int in range(sources.size()):
		for k: int in range(4):
			_smoke_puffs.append({
				"src": sources[s_idx],
				"phase": float(k) * 0.25 + fmod(float(s_idx) * 0.17, 1.0),
			})
	_smoke_mmi.multimesh.instance_count = _smoke_puffs.size()


func _build_birds() -> void:
	_birds.clear()
	var ts: float = sim_world.terrain.tile_size
	var centers: Array[Vector3] = [
		Vector3(60.0 * ts, 36.0, 56.0 * ts),
		Vector3(68.0 * ts, 32.0, 88.0 * ts),
	]
	for i: int in range(18):
		var c: Vector3 = centers[i % centers.size()]
		_birds.append({
			"center": c + Vector3(0.0, float(i % 5) * 3.0, 0.0),
			"radius": 26.0 + float(i % 4) * 11.0,
			"speed": 0.28 + float(i % 3) * 0.08,
			"phase": float(i) * 0.72,
		})
	_bird_mmi.multimesh.instance_count = _birds.size()


func _build_boats() -> void:
	_boats.clear()
	var ts: float = sim_world.terrain.tile_size
	var sea_y: float = sim_world.terrain.sea_level + 0.12
	var lanes: Array[Dictionary] = [
		{"origin": Vector3(52.0 * ts, sea_y, 102.0 * ts), "amp": 120.0, "speed": 0.075, "phase": 0.2},
		{"origin": Vector3(76.0 * ts, sea_y, 110.0 * ts), "amp": 160.0, "speed": 0.06, "phase": 1.6},
		{"origin": Vector3(44.0 * ts, sea_y, 116.0 * ts), "amp": 140.0, "speed": 0.085, "phase": 3.0},
		{"origin": Vector3(88.0 * ts, sea_y, 104.0 * ts), "amp": 110.0, "speed": 0.07, "phase": 4.4},
	]
	for l: Dictionary in lanes:
		_boats.append(l)
	_boat_mmi.multimesh.instance_count = _boats.size()


func _process(delta: float) -> void:
	_time_sec += delta
	if _ped_mmi != null and not _peds.is_empty():
		var pmm: MultiMesh = _ped_mmi.multimesh
		for i: int in range(_peds.size()):
			var p: Dictionary = _peds[i]
			var s: float = sin(_time_sec * float(p["speed"]) + float(p["phase"]))
			var pos: Vector3 = (p["base"] as Vector3) + (p["dir"] as Vector3) * (s * float(p["span"]))
			pos.y += absf(sin(_time_sec * 5.2 + float(p["phase"]))) * 0.08
			pmm.set_instance_transform(i, Transform3D(Basis.IDENTITY, pos))

	if _smoke_mmi != null and not _smoke_puffs.is_empty():
		var smm: MultiMesh = _smoke_mmi.multimesh
		for i: int in range(_smoke_puffs.size()):
			var sp: Dictionary = _smoke_puffs[i]
			var age: float = fmod(_time_sec * 0.14 + float(sp["phase"]), 1.0)
			var pos: Vector3 = (sp["src"] as Vector3) + Vector3(age * 16.0 + sin(_time_sec + float(i)) * 0.8, age * 20.0, age * 6.0)
			var sc: float = 0.9 + age * 2.9
			smm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * sc), pos))

	if _bird_mmi != null and not _birds.is_empty():
		var bmm: MultiMesh = _bird_mmi.multimesh
		for i: int in range(_birds.size()):
			var bd: Dictionary = _birds[i]
			var ang: float = _time_sec * float(bd["speed"]) + float(bd["phase"])
			var rad: float = float(bd["radius"])
			var pos: Vector3 = (bd["center"] as Vector3) + Vector3(cos(ang) * rad, sin(ang * 2.0) * 1.8, sin(ang) * rad)
			var dir: Vector3 = Vector3(-sin(ang), 0.0, cos(ang))
			bmm.set_instance_transform(i, Transform3D(Basis.looking_at(dir, Vector3.UP), pos))

	if _boat_mmi != null and not _boats.is_empty():
		var btmm: MultiMesh = _boat_mmi.multimesh
		for i: int in range(_boats.size()):
			var bt: Dictionary = _boats[i]
			var ang: float = _time_sec * float(bt["speed"]) + float(bt["phase"])
			var amp: float = float(bt["amp"])
			var pos: Vector3 = (bt["origin"] as Vector3) + Vector3(sin(ang) * amp, sin(_time_sec * 1.5 + float(i)) * 0.12, cos(ang) * 18.0)
			var dir: Vector3 = Vector3(cos(ang) * amp, 0.0, -sin(ang) * 18.0).normalized()
			btmm.set_instance_transform(i, Transform3D(Basis.looking_at(dir, Vector3.UP), pos))


func _near_active_building(t: Vector2i) -> bool:
	for d: Vector2i in RoadGraph.DIRS:
		var nb: Vector2i = t + d
		if nb.x < 0 or nb.x >= sim_world.width or nb.y < 0 or nb.y >= sim_world.height:
			continue
		var bid: int = sim_world.tile_to_building[nb.y * sim_world.width + nb.x]
		if bid >= 0 and not bool(sim_world.buildings.get(bid, {}).get("abandoned", false)):
			return true
	return false


func _ensure_nodes() -> void:
	if _ped_mmi != null:
		return
	# Pedestrians (1.75m simple stylized person)
	var ped_mat: StandardMaterial3D = StandardMaterial3D.new()
	ped_mat.vertex_color_use_as_albedo = true
	ped_mat.roughness = 0.85
	var ped_mesh: CapsuleMesh = CapsuleMesh.new()
	ped_mesh.radius = 0.24
	ped_mesh.height = 1.65
	var pmm: MultiMesh = MultiMesh.new()
	pmm.transform_format = MultiMesh.TRANSFORM_3D
	pmm.use_colors = true
	pmm.mesh = ped_mesh
	_ped_mmi = MultiMeshInstance3D.new()
	_ped_mmi.name = "Pedestrians"
	_ped_mmi.multimesh = pmm
	_ped_mmi.material_override = ped_mat
	_ped_mmi.visibility_range_end = 220.0
	add_child(_ped_mmi)

	# Smokestack plumes with soft Fresnel edge fade
	var smk_mat: ShaderMaterial = ShaderMaterial.new()
	smk_mat.shader = load("res://game/shaders/smoke_puff.gdshader") as Shader
	var smk_mesh: SphereMesh = SphereMesh.new()
	smk_mesh.radius = 1.25
	smk_mesh.height = 2.0
	smk_mesh.radial_segments = 12
	smk_mesh.rings = 6
	var smm: MultiMesh = MultiMesh.new()
	smm.transform_format = MultiMesh.TRANSFORM_3D
	smm.mesh = smk_mesh
	_smoke_mmi = MultiMeshInstance3D.new()
	_smoke_mmi.name = "SmokePlumes"
	_smoke_mmi.multimesh = smm
	_smoke_mmi.material_override = smk_mat
	_smoke_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_smoke_mmi)

	# Soaring V-wing birds
	var bst: SurfaceTool = SurfaceTool.new()
	bst.begin(Mesh.PRIMITIVE_TRIANGLES)
	bst.set_normal(Vector3.UP)
	bst.add_vertex(Vector3(0.0, 0.0, -0.45)); bst.add_vertex(Vector3(-0.9, 0.18, 0.35)); bst.add_vertex(Vector3(0.0, 0.0, 0.15))
	bst.add_vertex(Vector3(0.0, 0.0, -0.45)); bst.add_vertex(Vector3(0.0, 0.0, 0.15)); bst.add_vertex(Vector3(0.9, 0.18, 0.35))
	var bird_mat: StandardMaterial3D = StandardMaterial3D.new()
	bird_mat.albedo_color = Color(0.18, 0.19, 0.21)
	bird_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var bmm: MultiMesh = MultiMesh.new()
	bmm.transform_format = MultiMesh.TRANSFORM_3D
	bmm.mesh = bst.commit()
	_bird_mmi = MultiMeshInstance3D.new()
	_bird_mmi.name = "SoaringBirds"
	_bird_mmi.multimesh = bmm
	_bird_mmi.material_override = bird_mat
	_bird_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_bird_mmi)

	# Sailboats cruising the waterfront bay
	var btst: SurfaceTool = SurfaceTool.new()
	btst.begin(Mesh.PRIMITIVE_TRIANGLES)
	BuildingMeshOps.add_box(btst, Vector3(0.0, 0.55, 0.0), Vector3(3.2, 1.2, 9.6), Color(0.86, 0.86, 0.84), BuildingMeshOps.MAT_TRIM, 0.0, 0.0)
	BuildingMeshOps.add_box(btst, Vector3(0.0, 1.45, 0.6), Vector3(2.1, 1.1, 3.6), Color(0.24, 0.38, 0.52), BuildingMeshOps.MAT_TRIM, 0.0, 0.0)
	BuildingMeshOps.add_box(btst, Vector3(0.0, 5.2, -0.5), Vector3(0.18, 8.2, 0.18), Color(0.62, 0.64, 0.66), BuildingMeshOps.MAT_TRIM, 0.0, 0.0)
	btst.set_normal(Vector3(1.0, 0.0, 0.0)); btst.set_color(Color(0.95, 0.94, 0.90))
	btst.add_vertex(Vector3(0.1, 2.0, -0.5)); btst.add_vertex(Vector3(0.1, 8.8, -0.5)); btst.add_vertex(Vector3(0.1, 2.0, -4.4))
	var boat_mat: StandardMaterial3D = StandardMaterial3D.new()
	boat_mat.vertex_color_use_as_albedo = true
	boat_mat.vertex_color_is_srgb = true
	boat_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var btmm: MultiMesh = MultiMesh.new()
	btmm.transform_format = MultiMesh.TRANSFORM_3D
	btmm.mesh = btst.commit()
	_boat_mmi = MultiMeshInstance3D.new()
	_boat_mmi.name = "BayBoats"
	_boat_mmi.multimesh = btmm
	_boat_mmi.material_override = boat_mat
	add_child(_boat_mmi)
