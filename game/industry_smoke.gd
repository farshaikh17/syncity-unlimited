class_name IndustrySmoke
extends MultiMeshInstance3D
## Smoke from the chimneys of working factories, one draw call for the whole city. Where a model has its chimneys is read from the
## model itself: the narrow parts at its very top. A model with a flat or ridged top and no chimney does not smoke.
## Off with the "Smoke" switch of the city options.

const PUFFS: int = 10
const MAX_CHIMNEYS: int = 250
const MAX_PER_MODEL: int = 3
const MIN_MOUTH_M: float = 0.4
## Clean kinds of work send up no smoke even from a chimney.
const CLEAN_KINDS: Array[String] = ["farming", "high_tech"]
## At most one redraw in this many seconds: a factory that is new may stand a moment without smoke.
const REDRAW_S: float = 3.0

## Game speed for everything that moves: 0 while paused. Set by main.gd.
static var speed: float = 1.0

var sim_world: SimWorld
var _smoke_time: float = 0.0
var building_view: BuildingView
var _due: bool = true
var _wait: float = 0.0
var chimney_count: int = 0
## building id -> where its chimneys are in the world. Kept until that building changes, so a big city is not asked twice.
var _spots: Dictionary = {}

static var _tops: Dictionary = {} # model id -> Array[Vector3] in model space


func setup(p_world: SimWorld, p_building_view: BuildingView) -> void:
	sim_world = p_world
	building_view = p_building_view
	_spots.clear()
	if multimesh == null:
		var quad: QuadMesh = QuadMesh.new()
		quad.size = Vector2.ONE
		multimesh = MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.use_custom_data = true
		multimesh.mesh = quad
		var mat: ShaderMaterial = ShaderMaterial.new()
		mat.shader = load("res://game/shaders/smoke_puff.gdshader") as Shader
		material_override = mat
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		extra_cull_margin = 60.0
	if not sim_world.building_added.is_connected(_on_changed):
		sim_world.building_added.connect(_on_changed)
		sim_world.building_removed.connect(_on_changed)
		sim_world.building_state_changed.connect(_on_changed)
		sim_world.rules_changed.connect(redraw)
	redraw()


func _on_changed(id: int) -> void:
	_spots.erase(id)
	_due = true


func _process(delta: float) -> void:
	_wait -= delta
	_smoke_time += delta * minf(speed, 2.0)
	if material_override != null:
		(material_override as ShaderMaterial).set_shader_parameter("smoke_time", _smoke_time)
	if _due and _wait <= 0.0 and sim_world != null and FrameShare.claim():
		redraw()


func redraw() -> void:
	_due = false
	_wait = REDRAW_S
	visible = sim_world.options.smoke
	chimney_count = 0
	var xforms: Array[Transform3D] = []
	var looks: PackedColorArray = PackedColorArray()
	if visible and building_view != null:
		var ids: Array = sim_world.buildings.keys()
		ids.sort()
		for id_v: Variant in ids:
			if chimney_count >= MAX_CHIMNEYS:
				break
			var b: Dictionary = sim_world.buildings[id_v] as Dictionary
			if int(b.get("zone_cat", 0)) != Zones.Category.INDUSTRIAL or bool(b.get("abandoned", false)) or CLEAN_KINDS.has(str(b.get("kind", ""))):
				continue
			for at: Vector3 in _chimneys_of(int(id_v), b):
				for k: int in range(PUFFS):
					xforms.append(Transform3D(Basis.IDENTITY, at))
					looks.append(Color(float(k) / float(PUFFS) + fposmod(float(int(id_v)) * 0.618, 1.0) * 0.1, 0.35, 0.7, 22.0))
				chimney_count += 1
	multimesh.instance_count = xforms.size()
	for i: int in range(xforms.size()):
		multimesh.set_instance_transform(i, xforms[i])
		multimesh.set_instance_custom_data(i, looks[i])


func _chimneys_of(id: int, b: Dictionary) -> Array:
	if not _spots.has(id):
		var out: Array[Vector3] = []
		var model: String = building_view._owner_model_for(b)
		if not model.is_empty():
			for part: Dictionary in building_view.owner_parts_for(b, model):
				for top: Vector3 in chimney_tops(str(part["id"])):
					out.append((part["xf"] as Transform3D) * top)
		_spots[id] = out
	return _spots[id] as Array


## The chimneys of one model, at most MAX_PER_MODEL.
static func chimney_tops(model_id: String) -> Array[Vector3]:
	if _tops.has(model_id):
		return _tops[model_id] as Array[Vector3]
	var out: Array[Vector3] = []
	var detail: Dictionary = OwnerModels.building_detail(model_id)
	if not detail.is_empty():
		out = find_tops(detail["near"] as ArrayMesh, OwnerModels.building_info(model_id)["base_size"] as Vector3)
	_tops[model_id] = out
	return out


## Narrow parts at the very top of a mesh: the points in the highest twentieth, gathered into groups. A group is a chimney when it is
## round or square seen from above (at least MIN_MOUTH_M each way, so the end of a roof ridge is not one) and no wider than a sixth
## of the building (so a flat roof is not one).
static func find_tops(mesh: ArrayMesh, size: Vector3) -> Array[Vector3]:
	var high: float = -INF
	var points: PackedVector3Array = PackedVector3Array()
	for s: int in range(mesh.get_surface_count()):
		var verts: PackedVector3Array = mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
		points.append_array(verts)
		for v: Vector3 in verts:
			high = maxf(high, v.y)
	var reach: float = maxf(size.x, size.z) / 6.0
	var groups: Array[AABB] = []
	for v: Vector3 in points:
		if v.y < high - size.y * 0.05:
			continue
		var joined: bool = false
		for i: int in range(groups.size()):
			if groups[i].grow(reach * 0.5).has_point(v):
				groups[i] = groups[i].expand(v)
				joined = true
				break
		if not joined:
			groups.append(AABB(v, Vector3.ZERO))
	var out: Array[Vector3] = []
	for box: AABB in groups:
		if maxf(box.size.x, box.size.z) <= reach and minf(box.size.x, box.size.z) >= MIN_MOUTH_M and out.size() < MAX_PER_MODEL:
			out.append(Vector3(box.get_center().x, box.end.y, box.get_center().z))
	# Many narrow points at the top are railings or roof clutter, not chimneys.
	if groups.size() > 4:
		out.clear()
	return out
