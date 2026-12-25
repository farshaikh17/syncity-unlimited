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
const ANIMAL_LIFE_SEC: float = 90.0

const KIND_COW: int = 0
const KIND_SHEEP: int = 1
const KIND_PIG: int = 2
const KIND_HORSE: int = 3
const KIND_LLAMA: int = 4
const KIND_PUG: int = 5
const KIND_ZEBRA: int = 6
const KIND_COUNT: int = 7

const ANIMAL_MODEL_DIR: String = "res://assets/models/quaternius/farm_animals/"
const ANIMAL_MODEL_PATHS: Array[String] = [
	ANIMAL_MODEL_DIR + "Cow.obj",
	ANIMAL_MODEL_DIR + "Sheep.obj",
	ANIMAL_MODEL_DIR + "Pig.obj",
	ANIMAL_MODEL_DIR + "Horse.obj",
	ANIMAL_MODEL_DIR + "Llama.obj",
	ANIMAL_MODEL_DIR + "Pug.obj",
	ANIMAL_MODEL_DIR + "Zebra.obj",
]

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
	_ensure_meshes(p_settings)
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
			var node: Node3D = u["node"] as Node3D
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
	_animals.append({
		"id": _next_id,
		"node": node,
		"home": home,
		"kind": kind,
		"pos": pos,
		"target": target,
		"timer": 0.0,
		"life": 0.0,
	})
	_next_id += 1


func _update_animal(u: Dictionary, delta: float) -> bool:
	var node: MeshInstance3D = u["node"] as MeshInstance3D
	var home: Vector2i = u["home"] as Vector2i
	var pos: Vector3 = u["pos"] as Vector3
	var target: Vector3 = u["target"] as Vector3
	u["timer"] = float(u["timer"]) + delta
	u["life"] = float(u["life"]) + delta
	if float(u["timer"]) >= WANDER_CHANGE_SEC or pos.distance_to(target) < 0.7:
		u["timer"] = 0.0
		var home_pos: Vector3 = sim_world.terrain.tile_to_world(home.x, home.y)
		target = home_pos + _wander_offset()
		u["target"] = target
	var dir: Vector3 = (target - pos)
	if dir.length_squared() > 0.01:
		dir = dir.normalized()
	pos = pos + dir * WANDER_SPEED_MPS * delta
	u["pos"] = pos
	node.position = pos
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


func _ensure_meshes(p_settings: GameSettings = null) -> void:
	if _meshes.size() > 0:
		return
	if _paint_mat == null:
		_paint_mat = StandardMaterial3D.new()
		_paint_mat.vertex_color_use_as_albedo = true
		_paint_mat.vertex_color_is_srgb = true
		_paint_mat.roughness = 0.6
		_paint_mat.shading_mode = StandardMaterial3D.SHADING_MODE_UNSHADED
	_meshes.resize(KIND_COUNT)
	var settings: GameSettings
	if p_settings != null:
		settings = p_settings
	else:
		settings = GameSettings.new()
		settings.load_from_file()
	# Animals cost frames, so they stay off on Low quality.
	_enabled = settings.quality_preset != GameSettings.QualityPreset.LOW
	# On Low or when Quaternius models fail to load, fall back to cheap procedural boxes.
	var use_quaternius: bool = _enabled and settings.quality_preset >= GameSettings.QualityPreset.MEDIUM
	for i: int in range(KIND_COUNT):
		if use_quaternius:
			var m: ArrayMesh = _load_quaternius_mesh(ANIMAL_MODEL_PATHS[i])
			_meshes[i] = m if m != null else _animal_mesh(Color(0.8, 0.8, 0.8), 1.0)
		else:
			_meshes[i] = _procedural_animal(i)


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


## Loads a Quaternius .obj/.gltf model and returns its first ArrayMesh, or null on failure.
func _load_quaternius_mesh(path: String) -> ArrayMesh:
	if not ResourceLoader.exists(path, "PackedScene") and not FileAccess.file_exists(path):
		return null
	var scene: PackedScene = load(path) as PackedScene
	if scene == null:
		return null
	var root: Node = scene.instantiate()
	var instance: MeshInstance3D = root as MeshInstance3D
	if instance == null:
		var children: Array[Node] = root.find_children("*", "MeshInstance3D", true, false)
		if not children.is_empty():
			instance = children[0] as MeshInstance3D
	var mesh: ArrayMesh = instance.mesh as ArrayMesh if instance != null else null
	root.free()
	return mesh


## Cheap procedural box animal, used as fallback on Low quality or when Quaternius models fail to load.
func _procedural_animal(kind: int) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var s: float = 1.0
	var col: Color
	match kind:
		KIND_COW:
			col = Color(0.22, 0.17, 0.14)
			s = 1.0
		KIND_SHEEP:
			col = Color(0.84, 0.82, 0.79)
			s = 0.72
		KIND_PIG:
			col = Color(0.78, 0.50, 0.47)
			s = 0.70
		KIND_HORSE:
			col = Color(0.50, 0.40, 0.35)
			s = 1.1
		KIND_LLAMA:
			col = Color(0.60, 0.55, 0.50)
			s = 0.9
		KIND_PUG:
			col = Color(0.45, 0.35, 0.30)
			s = 0.45
		KIND_ZEBRA:
			col = Color(0.25, 0.25, 0.30)
			s = 0.95
		_:
			col = Color(0.8, 0.8, 0.8)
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
