class_name AnimalView
extends Node3D

## Farm and park animals that wander near farms and parks. Looks only: no rules,
## no happiness. A cap on the number drawn, none far away, off on Low quality.

const MAX_ANIMALS: int = 24
const VISIBLE_M: float = 140.0
const SPAWN_INTERVAL_SEC: float = 2.5
const WANDER_RADIUS_TILES: float = 6.0
const WANDER_SPEED_MPS: float = 1.8
const WANDER_CHANGE_SEC: float = 4.0
const PAUSE_MIN_SEC: float = 0.8
const PAUSE_MAX_SEC: float = 2.0
const ANIMAL_LIFE_SEC: float = 90.0

const KIND_COW: int = 0
const KIND_SHEEP: int = 1
const KIND_PIG: int = 2
const KIND_COUNT: int = 3

var sim_world: SimWorld
var _enabled: bool = true
var _spawn_timer: float = 0.0
var _animals: Array = []
var _meshes: Array = []
var _paint_mat: StandardMaterial3D = null
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _next_id: int = 0


func setup(p_world: SimWorld, p_settings: GameSettings = null) -> void:
	sim_world = p_world
	_rng.seed = p_world.seed_value
	_ensure_meshes()
	var settings: GameSettings
	if p_settings != null:
		settings = p_settings
	else:
		settings = GameSettings.new()
		settings.load_from_file()
	# Animals cost frames, so they stay off on Low quality.
	_enabled = settings.quality_preset != GameSettings.QualityPreset.LOW
	_spawn_timer = 0.0
	_animals.clear()
	_next_id = 0


func set_quality_enabled(enabled: bool) -> void:
	_enabled = enabled
	if not _enabled:
		for u_v: Variant in _animals:
			var u: Dictionary = u_v as Dictionary
			var node: Node3D = u.get("node", null) as Node3D
			if node != null and is_instance_valid(node):
				node.queue_free()
		_animals.clear()


func _process(delta: float) -> void:
	if sim_world == null or not _enabled:
		return
	_spawn_timer += delta
	if _spawn_timer >= SPAWN_INTERVAL_SEC:
		_spawn_timer = 0.0
		_try_spawn()
	for i: int in range(_animals.size() - 1, -1, -1):
		var u: Dictionary = _animals[i]
		if not _update_animal(u, delta):
			var node: Node3D = u.get("node", null) as Node3D
			if node != null and is_instance_valid(node):
				node.queue_free()
			_animals.remove_at(i)


func _try_spawn() -> void:
	if _animals.size() >= MAX_ANIMALS:
		return
	var homes: Array[Vector2i] = _home_tiles()
	if homes.is_empty():
		return
	var home: Vector2i = homes[_rng.randi_range(0, homes.size() - 1)]
	var center: Vector3 = sim_world.terrain.tile_to_world(0, 0)
	var at: Vector3 = sim_world.terrain.tile_to_world(home.x, home.y)
	# None far away: only spawn near where the camera plays.
	if at.distance_to(center) > VISIBLE_M:
		return
	var kind: int = _rng.randi_range(0, KIND_COUNT - 1)
	var node: MeshInstance3D = MeshInstance3D.new()
	node.mesh = _meshes[kind]
	node.material_override = _paint_mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visibility_range_end = VISIBLE_M
	add_child(node)
	var pos: Vector3 = at + Vector3(_rng.randf_range(-3.0, 3.0), 0.0, _rng.randf_range(-3.0, 3.0))
	pos.y = sim_world.terrain.get_tile_height(home.x, home.y) + 0.5
	node.position = pos
	var target: Vector3 = pos + _wander_offset()
	var motion: Dictionary = LivingMotion.make_state(pos.y, 3.4, 0.07, 0.08, true)
	motion["phase"] = _rng.randf_range(0.0, TAU)
	_animals.append({
		"id": _next_id,
		"node": node,
		"home": home,
		"kind": kind,
		"pos": pos,
		"target": target,
		"timer": 0.0,
		"pause": 0.0,
		"life": 0.0,
		"motion": motion,
	})
	_next_id += 1


func _update_animal(u: Dictionary, delta: float) -> bool:
	var node: Node3D = u.get("node", null) as Node3D
	if node == null or not is_instance_valid(node):
		return false
	var home: Vector2i = u["home"] as Vector2i
	var pos: Vector3 = u["pos"] as Vector3
	var target: Vector3 = u["target"] as Vector3
	var motion: Dictionary = u.get("motion", LivingMotion.make_state(pos.y, 3.4, 0.07, 0.08, true)) as Dictionary
	u["motion"] = motion
	u["timer"] = float(u["timer"]) + delta
	u["life"] = float(u["life"]) + delta
	var pause_left: float = float(u.get("pause", 0.0))
	var speed: float = 0.0
	var move_dir: Vector3 = Vector3.ZERO

	if pause_left > 0.0:
		u["pause"] = maxf(0.0, pause_left - delta)
	else:
		if float(u["timer"]) >= WANDER_CHANGE_SEC or pos.distance_to(target) < 0.7:
			u["timer"] = 0.0
			var home_pos_next: Vector3 = sim_world.terrain.tile_to_world(home.x, home.y)
			target = home_pos_next + _wander_offset()
			u["target"] = target
			u["pause"] = _rng.randf_range(PAUSE_MIN_SEC, PAUSE_MAX_SEC)
		else:
			var dir: Vector3 = target - pos
			dir.y = 0.0
			if dir.length_squared() > 0.01:
				move_dir = dir.normalized()
				speed = WANDER_SPEED_MPS
				pos = pos + move_dir * speed * delta
				u["pos"] = pos

	node.position.x = pos.x
	node.position.z = pos.z
	motion["base_y"] = pos.y
	LivingMotion.update_node(node, motion, speed, delta, move_dir)

	var home_pos: Vector3 = sim_world.terrain.tile_to_world(home.x, home.y)
	# None far away: keep animals close to their farm or park.
	if pos.distance_to(home_pos) > WANDER_RADIUS_TILES * sim_world.terrain.tile_size * 2.0:
		return false
	if float(u["life"]) > ANIMAL_LIFE_SEC:
		return false
	return true


func _home_tiles() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for s_v: Variant in sim_world.services.service_buildings.values():
		var site: Dictionary = s_v as Dictionary
		if str(site.get("category", "")) == "park":
			out.append(site["origin"] as Vector2i)
	for u_v: Variant in sim_world.utilities.utility_buildings.values():
		var site: Dictionary = u_v as Dictionary
		if str(site.get("def_id", "")) == "farm_estate":
			out.append(site["origin"] as Vector2i)
	return out


func _wander_offset() -> Vector3:
	return Vector3(
		_rng.randf_range(-WANDER_RADIUS_TILES, WANDER_RADIUS_TILES) * sim_world.terrain.tile_size,
		0.0,
		_rng.randf_range(-WANDER_RADIUS_TILES, WANDER_RADIUS_TILES) * sim_world.terrain.tile_size,
	)


func _ensure_meshes() -> void:
	if _meshes.size() > 0:
		return
	if _paint_mat == null:
		_paint_mat = StandardMaterial3D.new()
		_paint_mat.vertex_color_use_as_albedo = true
		_paint_mat.vertex_color_is_srgb = true
		_paint_mat.roughness = 0.6
		_paint_mat.shading_mode = StandardMaterial3D.SHADING_MODE_UNSHADED
	_meshes.resize(KIND_COUNT)
	_meshes[KIND_COW] = _animal_mesh(Color(0.22, 0.17, 0.14), 1.0)
	_meshes[KIND_SHEEP] = _animal_mesh(Color(0.84, 0.82, 0.79), 0.72)
	_meshes[KIND_PIG] = _animal_mesh(Color(0.78, 0.50, 0.47), 0.70)


func _animal_mesh(col: Color, scale: float) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var s: float = scale
	var body: Vector3 = Vector3(1.6, 0.75, 0.95) * s
	_box(st, Vector3(0.0, 0.78, 0.0) * s, body, col)
	var leg: Vector3 = Vector3(0.16, 0.6, 0.16) * s
	var leg_col: Color = col.darkened(0.12)
	_box(st, Vector3(-0.66, 0.34, -0.44) * s, leg, leg_col)
	_box(st, Vector3(0.66, 0.34, -0.44) * s, leg, leg_col)
	_box(st, Vector3(-0.66, 0.34, 0.44) * s, leg, leg_col)
	_box(st, Vector3(0.66, 0.34, 0.44) * s, leg, leg_col)
	var head: Vector3 = Vector3(0.55, 0.45, 0.55) * s
	_box(st, Vector3(1.0, 1.0, 0.0) * s, head, col.lightened(0.10))
	return _finish(st)


func _box(st: SurfaceTool, center: Vector3, size: Vector3, col: Color) -> void:
	var h: Vector3 = size * 0.5
	var v: Array[Vector3] = [
		center + Vector3(-h.x, -h.y, -h.z), center + Vector3(h.x, -h.y, -h.z), center + Vector3(h.x, h.y, -h.z), center + Vector3(-h.x, h.y, -h.z),
		center + Vector3(-h.x, -h.y, h.z), center + Vector3(h.x, -h.y, h.z), center + Vector3(h.x, h.y, h.z), center + Vector3(-h.x, h.y, h.z),
	]
	var faces: Array = [
		[0, 1, 2, 0, 2, 3], [4, 5, 6, 4, 6, 7],
		[0, 4, 7, 0, 7, 3], [1, 5, 6, 1, 6, 2],
		[0, 1, 5, 0, 5, 4], [3, 2, 6, 3, 6, 7],
	]
	for f in faces:
		for i: int in f:
			st.set_color(col)
			st.add_vertex(v[i])


func _finish(st: SurfaceTool) -> ArrayMesh:
	st.generate_normals()
	return st.commit()
