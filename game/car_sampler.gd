class_name CarSampler
extends Node3D
## Spawns 8 distinct vehicle body types following smoothed right-hand curved paths with night headlights/taillights.

const CAR_PALETTE: Array[Color] = [
	Color(0.58, 0.18, 0.17),
	Color(0.19, 0.31, 0.48),
	Color(0.76, 0.77, 0.78),
	Color(0.22, 0.24, 0.27),
	Color(0.28, 0.38, 0.30),
	Color(0.68, 0.56, 0.36),
	Color(0.42, 0.44, 0.47),
	Color(0.18, 0.28, 0.24),
]

const LANE_OFFSET_M: float = 1.85

var sim_world: SimWorld
var _veh_mat: ShaderMaterial
var _type_mmis: Array[MultiMeshInstance3D] = []
var _type_counts: PackedInt32Array = PackedInt32Array()
var _cars: Array[Dictionary] = []
var _max_cars: int = 2500
var _night_mode: bool = false


func get_vehicle_material() -> ShaderMaterial:
	_ensure_nodes()
	return _veh_mat


func set_night(enabled: bool) -> void:
	_night_mode = enabled
	if _veh_mat != null:
		_veh_mat.set_shader_parameter("night_factor", 1.0 if enabled else 0.0)


func setup(p_world: SimWorld) -> void:
	sim_world = p_world
	_ensure_nodes()
	if not sim_world.traffic_updated.is_connected(rebuild_from_traffic):
		sim_world.traffic_updated.connect(rebuild_from_traffic)
	rebuild_from_traffic()


func rebuild_from_traffic() -> void:
	if sim_world == null:
		return
	_ensure_nodes()
	_cars.clear()
	var t_cfg: Dictionary = sim_world.tuning.get("traffic", {}) as Dictionary
	var per_car: int = maxi(1, int(t_cfg.get("cars_per_trips", 20)))
	var remainder: int = 0
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = sim_world.seed_value + sim_world.tick_count

	for entry: Dictionary in sim_world.traffic.trip_paths:
		var tiles: Array[Vector2i] = entry["tiles"] as Array[Vector2i]
		var trips: int = int(entry["trips"])
		if tiles.size() < 2 or trips <= 0:
			continue
		remainder += trips
		var num_cars: int = remainder / per_car
		remainder = remainder % per_car
		if num_cars <= 0:
			continue
		var pts: PackedVector3Array = _tiles_to_curved_lane_points(tiles)
		for k: int in range(num_cars):
			if _cars.size() >= _max_cars:
				break
			var type_idx: int = _pick_vehicle_type(rng)
			var col: Color = Color(0.76, 0.72, 0.30) if type_idx == 6 else CAR_PALETTE[rng.randi_range(0, CAR_PALETTE.size() - 1)]
			_cars.append({
				"points": pts,
				"progress": fmod(float(k) / float(num_cars) + rng.randf() * 0.04, 1.0),
				"speed": (0.14 if type_idx >= 5 else 0.19) + rng.randf() * 0.07,
				"type": type_idx,
				"slot": 0,
				"color": col,
			})
		if _cars.size() >= _max_cars:
			break

	_allocate_multimeshes()
	step_animation(0.0)


func populate_synthetic(count: int, path_points: PackedVector3Array) -> void:
	_ensure_nodes()
	_cars.clear()
	for i: int in range(count):
		_cars.append({
			"points": path_points,
			"progress": fmod(float(i) * 0.013, 1.0),
			"speed": 0.2,
			"type": i % VehicleMeshBuilder.TYPE_NAMES.size(),
			"slot": 0,
			"color": CAR_PALETTE[i % CAR_PALETTE.size()],
		})
	_allocate_multimeshes()
	step_animation(0.0)


func get_car_count() -> int:
	return _cars.size()


func _process(delta: float) -> void:
	if not _cars.is_empty():
		step_animation(delta)


func step_animation(delta: float) -> void:
	if _type_mmis.is_empty() or _cars.is_empty():
		return
	for i: int in range(_cars.size()):
		var car: Dictionary = _cars[i]
		var pts: PackedVector3Array = car["points"] as PackedVector3Array
		var seg_count: int = pts.size() - 1
		if seg_count <= 0:
			continue
		var prev_prog: float = float(car["progress"])
		var prev_idx: int = mini(floori(prev_prog * float(seg_count)), seg_count - 1)
		var is_turn: bool = (prev_idx + 1 < pts.size()) and (pts[prev_idx].distance_to(pts[prev_idx + 1]) < 3.6)
		var spd_mult: float = 0.55 if is_turn else 1.0
		var prog: float = fmod(prev_prog + float(car["speed"]) * spd_mult * delta, 1.0)
		car["progress"] = prog
		var scaled: float = prog * float(seg_count)
		var idx: int = mini(floori(scaled), seg_count - 1)
		var frac: float = scaled - float(idx)
		var p0: Vector3 = pts[idx]
		var p1: Vector3 = pts[idx + 1]
		var pos: Vector3 = p0.lerp(p1, frac)
		var dir: Vector3 = p1 - p0
		dir.y = 0.0
		var basis: Basis = Basis.IDENTITY
		if dir.length_squared() > 0.0001:
			basis = Basis.looking_at(dir.normalized(), Vector3.UP)
		var t_idx: int = int(car["type"])
		var slot: int = int(car["slot"])
		_type_mmis[t_idx].multimesh.set_instance_transform(slot, Transform3D(basis, pos))


func _pick_vehicle_type(rng: RandomNumberGenerator) -> int:
	var r: float = rng.randf()
	if r < 0.28: return 0 # sedan
	if r < 0.44: return 1 # hatchback
	if r < 0.62: return 2 # suv
	if r < 0.72: return 3 # pickup
	if r < 0.80: return 4 # van
	if r < 0.88: return 5 # box_truck
	if r < 0.93: return 6 # bus
	return 7 # sports


func _tiles_to_curved_lane_points(tiles: Array[Vector2i]) -> PackedVector3Array:
	var raw: PackedVector3Array = PackedVector3Array()
	raw.resize(tiles.size())
	for i: int in range(tiles.size()):
		var p: Vector3 = sim_world.terrain.tile_to_world(tiles[i].x, tiles[i].y)
		p.y = maxf(p.y, sim_world.terrain.sea_level) + 0.16
		raw[i] = p
	if raw.size() < 2:
		return raw

	# Offset right-hand lane & insert quadratic Bezier fillets at every corner.
	var out: PackedVector3Array = PackedVector3Array()
	var n: int = raw.size()
	for i: int in range(n):
		var d_prev: Vector3 = (raw[i] - raw[maxi(0, i - 1)])
		var d_next: Vector3 = (raw[mini(n - 1, i + 1)] - raw[i])
		d_prev.y = 0.0
		d_next.y = 0.0
		var has_p: bool = d_prev.length_squared() > 0.01
		var has_n: bool = d_next.length_squared() > 0.01
		var u_prev: Vector3 = d_prev.normalized() if has_p else d_next.normalized()
		var u_next: Vector3 = d_next.normalized() if has_n else u_prev
		var r_prev: Vector3 = Vector3(-u_prev.z, 0.0, u_prev.x) * LANE_OFFSET_M
		var r_next: Vector3 = Vector3(-u_next.z, 0.0, u_next.x) * LANE_OFFSET_M
		var corner: bool = has_p and has_n and u_prev.dot(u_next) < 0.92
		if corner:
			var a: Vector3 = raw[i] - u_prev * 2.4 + r_prev
			var ctrl: Vector3 = raw[i] + (r_prev + r_next) * 0.5
			var b: Vector3 = raw[i] + u_next * 2.4 + r_next
			for s: int in range(4):
				var t: float = float(s) / 3.0
				var omt: float = 1.0 - t
				out.append(a * (omt * omt) + ctrl * (2.0 * omt * t) + b * (t * t))
		else:
			out.append(raw[i] + (r_prev if has_p else r_next))
	return out


func _allocate_multimeshes() -> void:
	var n_types: int = _type_mmis.size()
	_type_counts.resize(n_types)
	_type_counts.fill(0)
	for car: Dictionary in _cars:
		var t_idx: int = int(car["type"])
		car["slot"] = _type_counts[t_idx]
		_type_counts[t_idx] += 1
	for t_idx: int in range(n_types):
		var mm: MultiMesh = _type_mmis[t_idx].multimesh
		mm.instance_count = _type_counts[t_idx]
		_type_mmis[t_idx].visible = (_type_counts[t_idx] > 0)
	for car: Dictionary in _cars:
		var t_idx: int = int(car["type"])
		var slot: int = int(car["slot"])
		var col: Color = car["color"] as Color
		_type_mmis[t_idx].multimesh.set_instance_custom_data(slot, Color(col.r, col.g, col.b, 1.0))


func _ensure_nodes() -> void:
	if not _type_mmis.is_empty():
		return
	_veh_mat = ShaderMaterial.new()
	_veh_mat.shader = load("res://game/shaders/vehicle.gdshader") as Shader
	_veh_mat.set_shader_parameter("night_factor", 1.0 if _night_mode else 0.0)
	var meshes: Array[ArrayMesh] = VehicleMeshBuilder.build_all()
	for i: int in range(meshes.size()):
		var mm: MultiMesh = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = meshes[i]
		var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
		mmi.name = "Veh_%s" % VehicleMeshBuilder.TYPE_NAMES[i]
		mmi.multimesh = mm
		mmi.material_override = _veh_mat
		mmi.visibility_range_end = 900.0
		add_child(mmi)
		_type_mmis.append(mmi)
