class_name CarSampler
extends Node3D
## Spawns and animates 1 visual car per N trips along TrafficSystem paths via a single MultiMeshInstance3D.

const CAR_PALETTE: Array[Color] = [
	Color(0.88, 0.22, 0.20),
	Color(0.22, 0.55, 0.90),
	Color(0.92, 0.88, 0.82),
	Color(0.25, 0.28, 0.32),
	Color(0.92, 0.72, 0.18),
]

var sim_world: SimWorld
var _mmi: MultiMeshInstance3D
var _cars: Array[Dictionary] = [] # {"points": PackedVector3Array, "progress": float, "speed": float}
var _max_cars: int = 2500


func setup(p_world: SimWorld) -> void:
	sim_world = p_world
	_ensure_node()
	sim_world.traffic_updated.connect(rebuild_from_traffic)
	rebuild_from_traffic()


func rebuild_from_traffic() -> void:
	if sim_world == null:
		return
	_ensure_node()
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
		var pts: PackedVector3Array = _tiles_to_world_points(tiles)
		for k: int in range(num_cars):
			if _cars.size() >= _max_cars:
				break
			_cars.append({
				"points": pts,
				"progress": float(k) / float(num_cars),
				"speed": 0.18 + rng.randf() * 0.08,
			})
		if _cars.size() >= _max_cars:
			break

	_allocate_multimesh()
	step_animation(0.0)


func populate_synthetic(count: int, path_points: PackedVector3Array) -> void:
	_ensure_node()
	_cars.clear()
	for i: int in range(count):
		_cars.append({
			"points": path_points,
			"progress": fmod(float(i) * 0.013, 1.0),
			"speed": 0.2,
		})
	_allocate_multimesh()
	step_animation(0.0)


func get_car_count() -> int:
	return _cars.size()


func _process(delta: float) -> void:
	if not _cars.is_empty():
		step_animation(delta)


func step_animation(delta: float) -> void:
	if _mmi == null or _cars.is_empty():
		return
	var mm: MultiMesh = _mmi.multimesh
	var n: int = mini(_cars.size(), mm.instance_count)
	for i: int in range(n):
		var car: Dictionary = _cars[i]
		var prog: float = fmod(float(car["progress"]) + float(car["speed"]) * delta, 1.0)
		car["progress"] = prog
		var pts: PackedVector3Array = car["points"] as PackedVector3Array
		var seg_count: int = pts.size() - 1
		if seg_count <= 0:
			continue
		var scaled: float = prog * float(seg_count)
		var idx: int = mini(floori(scaled), seg_count - 1)
		var frac: float = scaled - float(idx)
		var p0: Vector3 = pts[idx]
		var p1: Vector3 = pts[idx + 1]
		var pos: Vector3 = p0.lerp(p1, frac)
		var dir: Vector3 = (p1 - p0)
		dir.y = 0.0
		var basis: Basis = Basis.IDENTITY
		if dir.length_squared() > 0.0001:
			basis = Basis.looking_at(dir.normalized(), Vector3.UP)
		mm.set_instance_transform(i, Transform3D(basis, pos))


func _tiles_to_world_points(tiles: Array[Vector2i]) -> PackedVector3Array:
	var pts: PackedVector3Array = PackedVector3Array()
	pts.resize(tiles.size())
	for i: int in range(tiles.size()):
		var p: Vector3 = sim_world.terrain.tile_to_world(tiles[i].x, tiles[i].y)
		p.y = maxf(p.y, sim_world.terrain.sea_level) + 0.55
		pts[i] = p
	return pts


func _allocate_multimesh() -> void:
	var mm: MultiMesh = _mmi.multimesh
	mm.instance_count = _cars.size()
	for i: int in range(_cars.size()):
		mm.set_instance_color(i, CAR_PALETTE[i % CAR_PALETTE.size()])


func _ensure_node() -> void:
	if _mmi != null:
		return
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.4
	var box: BoxMesh = BoxMesh.new()
	box.size = Vector3(1.5, 0.9, 2.8)
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = box
	_mmi = MultiMeshInstance3D.new()
	_mmi.name = "SampledCars"
	_mmi.multimesh = mm
	_mmi.material_override = mat
	add_child(_mmi)
