class_name UtilityView
extends Node3D
## Renders power plants, wind turbines, water buildings, poles/pylons with sagging wires, plant smoke, and the underground pipe view.

const CHUNK: int = 32
const POLE_SPACING: int = 4
const WIRE_SEGMENTS: int = 6
const PUFFS_PER_CHIMNEY: int = 12
const WIRE_VISIBLE_M: float = 380.0
const LANDMARK_CELL_M: float = 128.0
const LANDMARK_FULL_M: float = 75.0
const LANDMARK_SHADOW_M: float = 500.0
## Parks are low and numerous: their shadows cost a lot of triangles and hardly show from above.
const NO_SHADOW_DEFS: Array[String] = ["park", "large_park", "plaza"]
const POLE_VISIBLE_M: float = 1100.0
const ROTOR_RADIANS_PER_SECOND: float = 1.3

var sim_world: SimWorld
var underground_mode: bool = false
var facade_material: Material
var _buildings_root: Node3D
var _lines_root: Node3D
var _underground_pipes: MultiMeshInstance3D
var _wire_material: StandardMaterial3D
var _rotor_material: ShaderMaterial
var _rotor_angle: float = 0.0
var _smoke_material: ShaderMaterial
var _last_buildings_key: int = 0
var _last_lines_key: int = 0
var _last_pipes_key: int = 0
var _pole_count: int = 0
var _wire_span_count: int = 0
var _landmark_count: int = 0


func setup(p_world: SimWorld, p_facade_material: Material = null) -> void:
	sim_world = p_world
	if p_facade_material != null:
		facade_material = p_facade_material
	_ensure_nodes()
	sim_world.utilities_changed.connect(rebuild)
	sim_world.rules_changed.connect(func() -> void:
		var smoke: Node3D = _buildings_root.get_node_or_null("PlantSmoke") as Node3D
		if smoke != null:
			smoke.visible = sim_world.options.smoke)
	sim_world.road_tiles_changed.connect(func(_tiles: Array[Vector2i]) -> void:
		_last_lines_key = 0
		_last_buildings_key = 0
		rebuild()
	)
	_last_buildings_key = 0
	_last_lines_key = 0
	_last_pipes_key = 0
	rebuild()


func set_underground_mode(enabled: bool) -> void:
	underground_mode = enabled
	if _underground_pipes != null:
		_underground_pipes.visible = underground_mode


func advance_turbines(scaled_delta: float) -> void:
	if scaled_delta <= 0.0 or _rotor_material == null:
		return
	_rotor_angle = fposmod(_rotor_angle + scaled_delta * ROTOR_RADIANS_PER_SECOND, TAU)
	_rotor_material.set_shader_parameter("rotor_angle", _rotor_angle)


func get_landmark_count() -> int:
	return _landmark_count


func get_pole_count() -> int:
	return _pole_count


func get_wire_span_count() -> int:
	return _wire_span_count


## utilities_changed also fires for zoning and growth, so each layer rebuilds only when its own data changed.
func rebuild() -> void:
	if sim_world == null:
		return
	_ensure_nodes()
	var b_key: int = hash(sim_world.utilities.utility_buildings) + 1
	if b_key != _last_buildings_key:
		_last_buildings_key = b_key
		_rebuild_buildings()
	var l_key: int = hash(sim_world.utilities.power_lines.raw_bytes()) + 1
	if l_key != _last_lines_key:
		_last_lines_key = l_key
		_rebuild_lines()
	var p_key: int = hash(sim_world.utilities.water_pipes.raw_bytes()) + 1
	if p_key != _last_pipes_key:
		_last_pipes_key = p_key
		_rebuild_pipes()


## Yaw that turns a model's +Z front toward the busiest adjacent road.
static func yaw_toward_road(world: SimWorld, origin: Vector2i, size: Vector2i) -> float:
	var best_yaw: float = 0.0
	var best: int = 0
	var sides: Array[Array] = [[Vector2i(0, 1), 0.0], [Vector2i(1, 0), PI * 0.5], [Vector2i(0, -1), PI], [Vector2i(-1, 0), -PI * 0.5]]
	for side: Array in sides:
		var dir: Vector2i = side[0] as Vector2i
		var score: int = 0
		for i: int in range(size.x if dir.x == 0 else size.y):
			var t: Vector2i
			if dir.x == 0:
				t = Vector2i(origin.x + i, origin.y + (size.y if dir.y > 0 else -1))
			else:
				t = Vector2i(origin.x + (size.x if dir.x > 0 else -1), origin.y + i)
			if world.road_graph.has_road(t):
				var kind: String = world.road_graph.get_road_type(t)
				score += 4 if RoadGraph.is_avenue(kind) else (3 if kind == "road" else 2)
		if score > best:
			best = score
			best_yaw = float(side[1])
	return best_yaw


## Buildings sit at their footprint's average ground height so slopes neither bury nor float them.
static func footprint_ground(world: SimWorld, origin: Vector2i, size: Vector2i) -> float:
	var total: float = 0.0
	for y: int in range(origin.y, origin.y + size.y):
		for x: int in range(origin.x, origin.x + size.x):
			total += world.terrain.get_tile_height(x, y)
	return maxf(total / float(maxi(1, size.x * size.y)), world.terrain.sea_level)


static func fill_multimesh(parent: Node3D, node_name: String, mesh: Mesh, mat: Material, xforms: Array[Transform3D], custom: PackedColorArray = PackedColorArray()) -> MultiMeshInstance3D:
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = not custom.is_empty()
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i: int in range(xforms.size()):
		mm.set_instance_transform(i, xforms[i])
		if not custom.is_empty():
			mm.set_instance_custom_data(i, custom[i])
	var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mmi.name = node_name
	mmi.multimesh = mm
	mmi.material_override = mat
	parent.add_child(mmi)
	return mmi


## Public buildings in squares of the map: the full model up close, the simple one from further away, and the simple one for shadows.
## The simple models of one square are joined into a single mesh, so a whole square costs one draw call from far away.
## Each entry is {"def": String, "size": Vector2i, "variant": int, "xforms": Array[Transform3D]}.
static func add_landmarks(parent: Node3D, node_name: String, entries: Array[Dictionary], ts: float, mat: Material) -> void:
	var cells: Dictionary = {} # Vector2i -> {"near": Array[MultiMeshInstance3D], "far": SurfaceTool, "shade": SurfaceTool, "bounds": AABB}
	for i: int in range(entries.size()):
		var e: Dictionary = entries[i]
		var def_id: String = str(e["def"])
		var size: Vector2i = e["size"] as Vector2i
		var variant: int = int(e["variant"])
		var full: ArrayMesh = LandmarkBuilder.get_mesh(def_id, size, ts, variant)
		var simple: ArrayMesh = LandmarkBuilder.get_far_mesh(def_id, size, ts, variant)
		var by_cell: Dictionary = {} # Vector2i -> Array[Transform3D]
		for xf: Transform3D in e["xforms"] as Array[Transform3D]:
			var cell: Vector2i = Vector2i(floori(xf.origin.x / LANDMARK_CELL_M), floori(xf.origin.z / LANDMARK_CELL_M))
			if not by_cell.has(cell):
				var fresh: Array[Transform3D] = []
				by_cell[cell] = fresh
			(by_cell[cell] as Array[Transform3D]).append(xf)
		for cell_v: Variant in by_cell.keys():
			var near: MultiMeshInstance3D = fill_multimesh(parent, "%s_%d_%d_%d" % [node_name, i, (cell_v as Vector2i).x, (cell_v as Vector2i).y], full, mat, by_cell[cell_v] as Array[Transform3D])
			near.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if not cells.has(cell_v):
				var joined: SurfaceTool = SurfaceTool.new()
				joined.begin(Mesh.PRIMITIVE_TRIANGLES)
				var shade: SurfaceTool = SurfaceTool.new()
				shade.begin(Mesh.PRIMITIVE_TRIANGLES)
				var nodes: Array[MultiMeshInstance3D] = []
				cells[cell_v] = {"near": nodes, "far": joined, "shade": shade, "bounds": near.get_aabb()}
			var c: Dictionary = cells[cell_v] as Dictionary
			(c["near"] as Array[MultiMeshInstance3D]).append(near)
			c["bounds"] = (c["bounds"] as AABB).merge(near.get_aabb())
			if simple.get_surface_count() > 0:
				for xf: Transform3D in by_cell[cell_v] as Array[Transform3D]:
					(c["far"] as SurfaceTool).append_from(simple, 0, xf)
					if not def_id in NO_SHADOW_DEFS:
						(c["shade"] as SurfaceTool).append_from(simple, 0, xf)
	for cell_v: Variant in cells.keys():
		var c: Dictionary = cells[cell_v] as Dictionary
		# The same bounds for everything in the square, so it all switches at exactly the same distance.
		var bounds: AABB = c["bounds"] as AABB
		for near: MultiMeshInstance3D in c["near"] as Array[MultiMeshInstance3D]:
			near.custom_aabb = bounds
			ViewScale.set_range(near, 0.0, LANDMARK_FULL_M)
		for shadow: bool in [false, true]:
			var mesh: ArrayMesh = (c["shade" if shadow else "far"] as SurfaceTool).commit()
			if mesh.get_surface_count() == 0:
				continue
			var mi: MeshInstance3D = MeshInstance3D.new()
			mi.name = "%s_%s_%d_%d" % [node_name, "shadow" if shadow else "far", (cell_v as Vector2i).x, (cell_v as Vector2i).y]
			mi.mesh = mesh
			mi.material_override = mat
			mi.custom_aabb = bounds
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			ViewScale.set_range(mi, 0.0 if shadow else LANDMARK_FULL_M, LANDMARK_SHADOW_M if shadow else 0.0)
			parent.add_child(mi)


static func clear_children(node: Node3D) -> void:
	for c: Node in node.get_children():
		node.remove_child(c)
		c.queue_free()


func _rebuild_buildings() -> void:
	clear_children(_buildings_root)
	var ts: float = sim_world.terrain.tile_size
	var by_def: Dictionary = {} # def_id -> Array[Transform3D]
	var sizes: Dictionary = {}
	var smoke_x: Array[Transform3D] = []
	var smoke_c: PackedColorArray = PackedColorArray()
	var model_batches: Dictionary = {} # model id -> Array[Transform3D], for definitions drawn from a model (ModelDefs)
	var model_sizes: Dictionary = {}
	_landmark_count = 0
	for u_v: Variant in sim_world.utilities.utility_buildings.values():
		var u: Dictionary = u_v as Dictionary
		var origin: Vector2i = u["origin"] as Vector2i
		var sz: Vector2i = u["size"] as Vector2i
		var def_id: String = str(u.get("def_id", u.get("kind", "")))
		var pos: Vector3 = Vector3((float(origin.x) + float(sz.x) * 0.5) * ts, footprint_ground(sim_world, origin, sz), (float(origin.y) + float(sz.y) * 0.5) * ts)
		# Turbines all face the same wind; everything else faces its road.
		var yaw: float = 0.5 if def_id == "wind_turbine" else yaw_toward_road(sim_world, origin, sz)
		var xf: Transform3D = Transform3D(Basis(Vector3.UP, yaw), pos)
		var variant: int = posmod(origin.x * 7 + origin.y * 13 + origin.x / 3, 100)
		var model_id: String = ModelDefs.pick_model(def_id, variant)
		if model_id.is_empty():
			model_id = ModelDefs.model_of(def_id)
		if not model_id.is_empty() and not OwnerModels.street_building(model_id).is_empty():
			var batch_key: String = "%s|%dx%d" % [model_id, sz.x, sz.y]
			if not model_batches.has(batch_key):
				var list_m: Array[Transform3D] = []
				model_batches[batch_key] = list_m
				model_sizes[batch_key] = sz
			(model_batches[batch_key] as Array[Transform3D]).append(xf)
			_landmark_count += 1
			continue
		if not by_def.has(def_id):
			var fresh: Array[Transform3D] = []
			by_def[def_id] = fresh
			sizes[def_id] = sz
		(by_def[def_id] as Array[Transform3D]).append(xf)
		_landmark_count += 1
		for top: Vector3 in LandmarkBuilder.get_chimney_tops(def_id, sz, ts):
			for k: int in range(PUFFS_PER_CHIMNEY):
				smoke_x.append(Transform3D(Basis.IDENTITY, xf * top))
				var jitter: float = fposmod(float(k) * 0.618 + float(origin.x) * 0.13, 1.0) * 0.05
				var dark: float = 0.55 if def_id == "coal_plant" else 0.0
				smoke_c.append(Color(float(k) / float(PUFFS_PER_CHIMNEY) + jitter, dark, 1.0 if def_id == "coal_plant" else 0.55, 34.0 if def_id == "coal_plant" else 18.0))

	var entries: Array[Dictionary] = []
	for def_v: Variant in by_def.keys():
		var def_id: String = str(def_v)
		var xforms: Array[Transform3D] = by_def[def_v] as Array[Transform3D]
		entries.append({"def": def_id, "size": sizes[def_v], "variant": 0, "xforms": xforms})
		if def_id == "wind_turbine":
			var hubs: Array[Transform3D] = []
			var phases: PackedColorArray = PackedColorArray()
			for i: int in range(xforms.size()):
				hubs.append(xforms[i] * Transform3D(Basis.IDENTITY, Vector3(0.0, LandmarkBuilder.TURBINE_HUB_HEIGHT, 1.9)))
				phases.append(Color(fposmod(float(i) * 0.371, 1.0), 0.0, 0.0, 0.0))
			fill_multimesh(_buildings_root, "TurbineRotors", LandmarkBuilder.get_mesh("turbine_rotor", Vector2i.ONE, ts), _rotor_material, hubs, phases)
	add_landmarks(_buildings_root, "Utility", entries, ts, facade_material)
	ModelBuildings.add(_buildings_root, "Model", model_batches, model_sizes, ts)
	if not smoke_x.is_empty():
		var quad: QuadMesh = QuadMesh.new()
		quad.size = Vector2.ONE
		var smoke: MultiMeshInstance3D = fill_multimesh(_buildings_root, "PlantSmoke", quad, _smoke_material, smoke_x, smoke_c)
		smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		smoke.extra_cull_margin = 60.0
		smoke.visible = sim_world.options.smoke


func _is_line(x: int, y: int) -> bool:
	return x >= 0 and y >= 0 and x < sim_world.width and y < sim_world.height and sim_world.utilities.power_lines.raw_bytes()[y * sim_world.width + x] == 1


func _rebuild_lines() -> void:
	clear_children(_lines_root)
	_pole_count = 0
	_wire_span_count = 0
	var w: int = sim_world.width
	var bytes: PackedByteArray = sim_world.utilities.power_lines.raw_bytes()
	var poles: Dictionary = {} # tile index -> {"pos", "axis", "pylon"}
	var idx: int = bytes.find(1)
	while idx >= 0:
		var t: Vector2i = Vector2i(idx % w, idx / w)
		var info: Dictionary = _pole_at(t)
		if not info.is_empty():
			poles[idx] = info
		idx = bytes.find(1, idx + 1)

	var chunks: Dictionary = {} # Vector2i -> {"wood": [], "transformer": [], "pylon": [], "wires": PackedVector3Array}
	for i_v: Variant in poles.keys():
		var i: int = int(i_v)
		var t: Vector2i = Vector2i(i % w, i / w)
		var cc: Vector2i = Vector2i(t.x / CHUNK, t.y / CHUNK)
		if not chunks.has(cc):
			var a: Array[Transform3D] = []
			var b: Array[Transform3D] = []
			var c: Array[Transform3D] = []
			chunks[cc] = {"wood": a, "transformer": b, "pylon": c, "wires": PackedVector3Array()}
		var bucket: Dictionary = chunks[cc] as Dictionary
		var p: Dictionary = poles[i] as Dictionary
		var axis: Vector3 = p["axis"] as Vector3
		var kind: String = "pylon" if bool(p["pylon"]) else ("transformer" if (t.x * 3 + t.y * 5) % 7 == 0 else "wood")
		(bucket[kind] as Array[Transform3D]).append(Transform3D(Basis(axis, Vector3.UP, axis.cross(Vector3.UP)), p["pos"] as Vector3))
		_pole_count += 1
		var wires: PackedVector3Array = bucket["wires"] as PackedVector3Array
		for step: Vector2i in [Vector2i(1, 0), Vector2i(0, 1)]:
			var n: Vector2i = t + step
			while n.x < w and n.y < sim_world.height and bytes[n.y * w + n.x] == 1:
				if poles.has(n.y * w + n.x):
					_add_span(wires, p, poles[n.y * w + n.x] as Dictionary)
					_wire_span_count += 1
					break
				n += step
		bucket["wires"] = wires

	for cc_v: Variant in chunks.keys():
		var bucket: Dictionary = chunks[cc_v] as Dictionary
		var root: Node3D = Node3D.new()
		_lines_root.add_child(root)
		for spec: Array in [["wood", "wood_pole", 0], ["transformer", "wood_pole", 1], ["pylon", "steel_pylon", 0]]:
			var xforms: Array[Transform3D] = bucket[spec[0]] as Array[Transform3D]
			if xforms.is_empty():
				continue
			var mmi: MultiMeshInstance3D = fill_multimesh(root, str(spec[0]), LandmarkBuilder.get_mesh(str(spec[1]), Vector2i.ONE, 8.0, int(spec[2])), facade_material, xforms)
			ViewScale.set_range(mmi, 0.0, POLE_VISIBLE_M)
		var pts: PackedVector3Array = bucket["wires"] as PackedVector3Array
		if pts.is_empty():
			continue
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = pts
		var mesh: ArrayMesh = ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_LINES, arrays)
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.name = "Wires"
		mi.mesh = mesh
		mi.material_override = _wire_material
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ViewScale.set_range(mi, 0.0, WIRE_VISIBLE_M)
		root.add_child(mi)


## Returns {} when this line tile carries wire only. Poles stand at ends, corners and junctions, and every few tiles on straights.
func _pole_at(t: Vector2i) -> Dictionary:
	var l: bool = _is_line(t.x - 1, t.y)
	var r: bool = _is_line(t.x + 1, t.y)
	var u: bool = _is_line(t.x, t.y - 1)
	var d: bool = _is_line(t.x, t.y + 1)
	var along_x: bool = l and r and not u and not d
	var along_y: bool = u and d and not l and not r
	if along_x and posmod(t.x, POLE_SPACING) != 0:
		return {}
	if along_y and posmod(t.y, POLE_SPACING) != 0:
		return {}
	if l and r and u and d and _is_line(t.x + 1, t.y + 1) and _is_line(t.x - 1, t.y - 1):
		return {} # Inside a solid block of line tiles: the edge carries the poles.
	var on_road: bool = sim_world.road_graph.has_road(t)
	var axis: Vector3 = Vector3(0.0, 0.0, 1.0)
	if along_y or ((u or d) and not l and not r):
		axis = Vector3(1.0, 0.0, 0.0)
	elif (l or r) and (u or d) and not (l and r) and not (u and d):
		axis = (Vector3(1.0, 0.0, 1.0) if (r and u) or (l and d) else Vector3(1.0, 0.0, -1.0)).normalized()
	var pos: Vector3 = sim_world.terrain.tile_to_world(t.x, t.y)
	pos.y = maxf(pos.y, sim_world.terrain.sea_level)
	if on_road and sim_world.terrain.is_water_tile(t.x, t.y):
		pos.y = sim_world.terrain.sea_level + 2.8 # Bridge deck
	if on_road:
		# Stand on the pavement edge, never in the traffic lanes.
		var edge: float = sim_world.terrain.tile_size * 0.46
		if l or r:
			pos.z += edge
		if u or d or not (l or r):
			pos.x += edge
	var pylon: bool = not on_road and int(sim_world.zone_layer.get_value(t.x, t.y)) == Zones.Type.NONE
	if pylon:
		for n: Vector2i in RoadGraph.DIRS:
			if sim_world.road_graph.has_road(t + n):
				pylon = false
				break
	return {"pos": pos, "axis": axis, "pylon": pylon}


func _add_span(wires: PackedVector3Array, a: Dictionary, b: Dictionary) -> void:
	var a_pylon: bool = bool(a["pylon"])
	var b_pylon: bool = bool(b["pylon"])
	var a_axis: Vector3 = a["axis"] as Vector3
	var b_axis: Vector3 = b["axis"] as Vector3
	if a_axis.dot(b_axis) < 0.0:
		b_axis = -b_axis
	var a_off: Array[float] = LandmarkBuilder.get_wire_offsets(a_pylon)
	var b_off: Array[float] = LandmarkBuilder.get_wire_offsets(b_pylon)
	for k: int in range(a_off.size()):
		var p0: Vector3 = (a["pos"] as Vector3) + a_axis * a_off[k] + Vector3.UP * LandmarkBuilder.get_wire_height(a_pylon, k)
		var p1: Vector3 = (b["pos"] as Vector3) + b_axis * b_off[k] + Vector3.UP * LandmarkBuilder.get_wire_height(b_pylon, k)
		var sag: float = p0.distance_to(p1) * 0.03
		var prev: Vector3 = p0
		for s: int in range(1, WIRE_SEGMENTS + 1):
			var f: float = float(s) / float(WIRE_SEGMENTS)
			var q: Vector3 = p0.lerp(p1, f)
			q.y -= 4.0 * sag * f * (1.0 - f)
			wires.append(prev)
			wires.append(q)
			prev = q


func _rebuild_pipes() -> void:
	var ts: float = sim_world.terrain.tile_size
	var w: int = sim_world.width
	var bytes: PackedByteArray = sim_world.utilities.water_pipes.raw_bytes()
	var xforms: Array[Transform3D] = []
	var idx: int = bytes.find(1)
	while idx >= 0:
		var x: int = idx % w
		var y: int = idx / w
		var c: Vector3 = sim_world.terrain.tile_to_world(x, y)
		var gy: float = maxf(sim_world.terrain.get_tile_height(x, y), sim_world.terrain.sea_level)
		xforms.append(Transform3D(Basis.from_scale(Vector3(ts * 0.35, 0.4, ts * 0.35)), Vector3(c.x, gy + 0.35, c.z)))
		idx = bytes.find(1, idx + 1)
	var mm: MultiMesh = _underground_pipes.multimesh
	mm.instance_count = xforms.size()
	for i: int in range(xforms.size()):
		mm.set_instance_transform(i, xforms[i])


func _ensure_nodes() -> void:
	if _buildings_root != null:
		return
	_buildings_root = Node3D.new()
	_buildings_root.name = "UtilityBuildings"
	add_child(_buildings_root)
	_lines_root = Node3D.new()
	_lines_root.name = "PowerLines"
	add_child(_lines_root)
	if facade_material == null:
		var fallback: ShaderMaterial = ShaderNoise.make_material("res://game/shaders/building_facade.gdshader")
		facade_material = fallback
	_wire_material = StandardMaterial3D.new()
	_wire_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_wire_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_wire_material.albedo_color = Color(0.08, 0.08, 0.09, 0.45)
	_rotor_material = ShaderMaterial.new()
	_rotor_material.shader = load("res://game/shaders/turbine_rotor.gdshader") as Shader
	_smoke_material = ShaderMaterial.new()
	_smoke_material.shader = load("res://game/shaders/smoke_puff.gdshader") as Shader

	var pipe_mat: StandardMaterial3D = StandardMaterial3D.new()
	pipe_mat.albedo_color = Color(0.15, 0.65, 1.0, 0.85)
	pipe_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pipe_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var box: BoxMesh = BoxMesh.new()
	box.size = Vector3.ONE
	var mm_p: MultiMesh = MultiMesh.new()
	mm_p.transform_format = MultiMesh.TRANSFORM_3D
	mm_p.mesh = box
	_underground_pipes = MultiMeshInstance3D.new()
	_underground_pipes.multimesh = mm_p
	_underground_pipes.material_override = pipe_mat
	_underground_pipes.visible = underground_mode
	add_child(_underground_pipes)
