class_name UtilityView
extends Node3D
## Renders detailed power plants, spinning wind turbines, water towers/pumps, lattice power pylons with sagging cables, and underground pipes.

var sim_world: SimWorld
var underground_mode: bool = false
var _facade_material: ShaderMaterial
var _cable_material: StandardMaterial3D
var _batches: Dictionary = {}
var _mesh_cache: Dictionary = {}
var _rotor_mmi: MultiMeshInstance3D
var _rotor_bases: Array[Vector3] = []
var _rotor_angle: float = 0.0
var _cable_mesh_inst: MeshInstance3D
var _underground_pipes: MultiMeshInstance3D


func get_facade_material() -> ShaderMaterial:
	_ensure_nodes()
	return _facade_material


func setup(p_world: SimWorld) -> void:
	sim_world = p_world
	_ensure_nodes()
	if not sim_world.utilities_changed.is_connected(rebuild):
		sim_world.utilities_changed.connect(rebuild)
	rebuild()


func set_underground_mode(enabled: bool) -> void:
	underground_mode = enabled
	if _underground_pipes != null:
		_underground_pipes.visible = underground_mode


func _process(delta: float) -> void:
	if _rotor_mmi == null or _rotor_bases.is_empty():
		return
	_rotor_angle = fmod(_rotor_angle + delta * 1.45, TAU)
	var mm: MultiMesh = _rotor_mmi.multimesh
	for i: int in range(_rotor_bases.size()):
		var rot_y: Basis = Basis(Vector3.UP, deg_to_rad(28.0))
		var spin: Basis = Basis(Vector3.FORWARD, _rotor_angle + float(i) * 0.9)
		mm.set_instance_transform(i, Transform3D(rot_y * spin, _rotor_bases[i]))


func rebuild() -> void:
	if sim_world == null:
		return
	_ensure_nodes()
	for old_v: Variant in _batches.values():
		(old_v as MultiMeshInstance3D).queue_free()
	_batches.clear()
	_rotor_bases.clear()

	var ts: float = sim_world.terrain.tile_size
	var grouped: Dictionary = {}
	for u_v: Variant in sim_world.utilities.utility_buildings.values():
		var u: Dictionary = u_v as Dictionary
		var origin: Vector2i = u["origin"] as Vector2i
		var sz: Vector2i = u["size"] as Vector2i
		var uid: String = str(u.get("def_id", "coal_plant"))
		var lw: float = float(sz.x) * ts
		var ld: float = float(sz.y) * ts
		var key: String = "%s_%dx%d" % [uid, sz.x, sz.y]
		if not _mesh_cache.has(key):
			_mesh_cache[key] = LandmarkGenerator.build_utility_mesh(uid, lw, ld)
		if not grouped.has(key):
			grouped[key] = []
		var cx: float = (float(origin.x) + float(sz.x) * 0.5) * ts
		var cz: float = (float(origin.y) + float(sz.y) * 0.5) * ts
		var gy: float = maxf(sim_world.terrain.get_tile_height(origin.x, origin.y), sim_world.terrain.sea_level)
		var yaw: float = deg_to_rad(28.0) if uid == "wind_turbine" else 0.0
		(grouped[key] as Array).append(Transform3D(Basis(Vector3.UP, yaw), Vector3(cx, gy, cz)))
		if uid == "wind_turbine":
			var forward: Vector3 = Basis(Vector3.UP, yaw) * Vector3(0.0, 0.0, 1.0)
			_rotor_bases.append(Vector3(cx, gy + 22.0, cz) + forward * 1.15)

	var pylon_xforms: Array[Transform3D] = []
	var pole_xforms: Array[Transform3D] = []
	var pole_tops: Dictionary = {} # Vector2i -> Vector3
	var pipe_xforms: Array[Transform3D] = []
	var w: int = sim_world.width
	var h: int = sim_world.height
	var pl_grid: GridLayer = sim_world.utilities.power_lines

	for y: int in range(h):
		for x: int in range(w):
			var has_pl: bool = int(pl_grid.get_value(x, y)) == 1
			var has_pipe: bool = int(sim_world.utilities.water_pipes.get_value(x, y)) == 1
			if not has_pl and not has_pipe:
				continue
			var gy: float = maxf(sim_world.terrain.get_tile_height(x, y), sim_world.terrain.sea_level)
			var c: Vector3 = sim_world.terrain.tile_to_world(x, y)
			if has_pl:
				var t: Vector2i = Vector2i(x, y)
				var on_road: bool = sim_world.road_graph.has_road(t)
				var nb_count: int = _count_pl_neighbors(x, y, pl_grid)
				var is_corner: bool = _is_pl_corner(x, y, pl_grid)
				var show_support: bool = (nb_count <= 1) or is_corner or (((x + y) % 2) == 0)
				if on_road:
					# Shift sleek street utility pole onto the sidewalk shoulder so roads remain clear.
					var off: Vector3 = Vector3(ts * 0.42, 0.0, ts * 0.42)
					var pos: Vector3 = Vector3(c.x + off.x, gy, c.z + off.z)
					if show_support:
						pole_xforms.append(Transform3D(Basis.IDENTITY, pos))
						pole_tops[t] = pos + Vector3(0.0, 7.82, 0.0)
				else:
					var pos2: Vector3 = Vector3(c.x, gy, c.z)
					if show_support:
						pylon_xforms.append(Transform3D(Basis.IDENTITY, pos2))
						pole_tops[t] = pos2 + Vector3(0.0, 8.3, 0.0)
			if has_pipe:
				pipe_xforms.append(Transform3D(Basis.from_scale(Vector3(ts * 0.35, 0.4, ts * 0.35)), Vector3(c.x, gy + 0.35, c.z)))

	for key_v: Variant in grouped.keys():
		var key: String = str(key_v)
		_spawn_mmi("Util_%s" % key, _mesh_cache[key] as ArrayMesh, _facade_material, grouped[key] as Array)

	if not _mesh_cache.has("pylon"):
		_mesh_cache["pylon"] = LandmarkGenerator.build_pylon_mesh()
	if not _mesh_cache.has("pole"):
		_mesh_cache["pole"] = LandmarkGenerator.build_street_pole_mesh()
	if not pylon_xforms.is_empty():
		_spawn_mmi("PowerPylons", _mesh_cache["pylon"] as ArrayMesh, _facade_material, pylon_xforms)
	if not pole_xforms.is_empty():
		_spawn_mmi("StreetPowerPoles", _mesh_cache["pole"] as ArrayMesh, _facade_material, pole_xforms)

	_rebuild_cables(pole_tops, pl_grid)

	var rmm: MultiMesh = _rotor_mmi.multimesh
	rmm.instance_count = _rotor_bases.size()
	_process(0.0)

	var mm_pipes: MultiMesh = _underground_pipes.multimesh
	mm_pipes.instance_count = pipe_xforms.size()
	for i: int in range(pipe_xforms.size()):
		mm_pipes.set_instance_transform(i, pipe_xforms[i])


func _rebuild_cables(tops: Dictionary, pl_grid: GridLayer) -> void:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var has_seg: bool = false
	for t_v: Variant in tops.keys():
		var t: Vector2i = t_v as Vector2i
		var p0: Vector3 = tops[t] as Vector3
		for dir: Vector2i in [Vector2i(1, 0), Vector2i(0, 1)]:
			var nxt: Vector2i = _find_next_support(t, dir, pl_grid, tops)
			if nxt.x >= 0:
				has_seg = true
				var p1: Vector3 = tops[nxt] as Vector3
				var side: Vector3 = Vector3(0.0, 0.0, 0.72) if dir.x != 0 else Vector3(0.72, 0.0, 0.0)
				_add_catenary(st, p0 - side, p1 - side, 0.65)
				_add_catenary(st, p0 + side, p1 + side, 0.65)
	_cable_mesh_inst.mesh = st.commit() if has_seg else null


func _find_next_support(start: Vector2i, dir: Vector2i, pl_grid: GridLayer, tops: Dictionary) -> Vector2i:
	for step: int in range(1, 4):
		var c: Vector2i = start + dir * step
		if c.x < 0 or c.x >= sim_world.width or c.y < 0 or c.y >= sim_world.height:
			return Vector2i(-1, -1)
		if int(pl_grid.get_value(c.x, c.y)) != 1:
			return Vector2i(-1, -1)
		if tops.has(c):
			return c
	return Vector2i(-1, -1)


func _add_catenary(st: SurfaceTool, a: Vector3, b: Vector3, sag: float) -> void:
	var segs: int = 4
	var r: float = 0.055
	st.set_normal(Vector3.UP)
	for i: int in range(segs):
		var t0: float = float(i) / float(segs)
		var t1: float = float(i + 1) / float(segs)
		var p0: Vector3 = a.lerp(b, t0) - Vector3(0.0, 4.0 * sag * t0 * (1.0 - t0), 0.0)
		var p1: Vector3 = a.lerp(b, t1) - Vector3(0.0, 4.0 * sag * t1 * (1.0 - t1), 0.0)
		st.add_vertex(p0 + Vector3(0.0, r, 0.0))
		st.add_vertex(p1 + Vector3(0.0, r, 0.0))
		st.add_vertex(p1 - Vector3(0.0, r, 0.0))
		st.add_vertex(p0 + Vector3(0.0, r, 0.0))
		st.add_vertex(p1 - Vector3(0.0, r, 0.0))
		st.add_vertex(p0 - Vector3(0.0, r, 0.0))


func _count_pl_neighbors(x: int, y: int, pl_grid: GridLayer) -> int:
	var n: int = 0
	for d: Vector2i in RoadGraph.DIRS:
		var nx: int = x + d.x
		var ny: int = y + d.y
		if nx >= 0 and nx < sim_world.width and ny >= 0 and ny < sim_world.height:
			if int(pl_grid.get_value(nx, ny)) == 1:
				n += 1
	return n


func _is_pl_corner(x: int, y: int, pl_grid: GridLayer) -> bool:
	var l: bool = x > 0 and int(pl_grid.get_value(x - 1, y)) == 1
	var r: bool = x < sim_world.width - 1 and int(pl_grid.get_value(x + 1, y)) == 1
	var u: bool = y > 0 and int(pl_grid.get_value(x, y - 1)) == 1
	var d: bool = y < sim_world.height - 1 and int(pl_grid.get_value(x, y + 1)) == 1
	return (l or r) and (u or d)


func _spawn_mmi(node_name: String, mesh: ArrayMesh, mat: Material, xforms: Array) -> void:
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i: int in range(xforms.size()):
		mm.set_instance_transform(i, xforms[i] as Transform3D)
	var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mmi.name = node_name
	mmi.multimesh = mm
	mmi.material_override = mat
	add_child(mmi)
	_batches[node_name] = mmi


func _ensure_nodes() -> void:
	if _facade_material != null:
		return
	_facade_material = ShaderMaterial.new()
	_facade_material.shader = load("res://game/shaders/building_facade.gdshader") as Shader
	_facade_material.set_shader_parameter("abandoned_mode", 0.0)

	_cable_material = StandardMaterial3D.new()
	_cable_material.albedo_color = Color(0.10, 0.11, 0.12)
	_cable_material.roughness = 0.85
	_cable_material.cull_mode = BaseMaterial3D.CULL_DISABLED

	_cable_mesh_inst = MeshInstance3D.new()
	_cable_mesh_inst.name = "PowerCables"
	_cable_mesh_inst.material_override = _cable_material
	_cable_mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_cable_mesh_inst)

	var rmm: MultiMesh = MultiMesh.new()
	rmm.transform_format = MultiMesh.TRANSFORM_3D
	rmm.mesh = LandmarkGenerator.build_turbine_rotor_mesh()
	_rotor_mmi = MultiMeshInstance3D.new()
	_rotor_mmi.name = "WindTurbineRotors"
	_rotor_mmi.multimesh = rmm
	_rotor_mmi.material_override = _facade_material
	add_child(_rotor_mmi)

	var box: BoxMesh = BoxMesh.new()
	box.size = Vector3.ONE
	var pipe_mat: StandardMaterial3D = StandardMaterial3D.new()
	pipe_mat.albedo_color = Color(0.15, 0.65, 1.0, 0.85)
	pipe_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pipe_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var mm_p: MultiMesh = MultiMesh.new()
	mm_p.transform_format = MultiMesh.TRANSFORM_3D
	mm_p.mesh = box
	_underground_pipes = MultiMeshInstance3D.new()
	_underground_pipes.multimesh = mm_p
	_underground_pipes.material_override = pipe_mat
	_underground_pipes.visible = underground_mode
	add_child(_underground_pipes)
