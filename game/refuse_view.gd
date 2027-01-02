class_name RefuseView
extends Node3D
## Rubbish trucks driving from landfills out to streets and back. Pictures of what the garbage
## rules already decide: they change nothing in the city, only show the collection. Stand-in shapes.
## More trucks with more garbage funding, fewer of them while roads are jammed.

const SPEED_MPS: float = 14.0
const MAX_TRUCKS: int = 8

var sim_world: SimWorld
## key -> {"node", "pts", "cum", "dist", "home": bool, "wait": float}
var units: Dictionary = {}
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _truck_mesh: ArrayMesh = null
var _paint_mat: StandardMaterial3D = null
var _look: float = 0.0
var _heaps: Dictionary[int, MeshInstance3D] = {}
var _heap_mesh: ArrayMesh


func setup(p_world: SimWorld) -> void:
	sim_world = p_world
	for key: Variant in units.keys():
		_drop(str(key))
	for heap: MeshInstance3D in _heaps.values():
		heap.queue_free()
	_heaps.clear()
	_update_heaps()
	_rng.seed = p_world.seed_value
	_look = 0.0


## Game speed for everything that moves: 0 while paused. Set by main.gd.
static var speed: float = 1.0

func _process(delta_real: float) -> void:
	if sim_world == null:
		return
	var delta: float = delta_real * speed
	_look -= delta
	if _look <= 0.0:
		_look = 2.0
		_update_heaps()
		_send_out()
	for key_v: Variant in units.keys():
		var key: String = str(key_v)
		var u: Dictionary = units[key] as Dictionary
		var cum: PackedFloat32Array = u["cum"]
		var end: float = cum[cum.size() - 1]
		if float(u["wait"]) > 0.0:
			u["wait"] = float(u["wait"]) - delta
		else:
			u["dist"] = float(u["dist"]) + SPEED_MPS * delta
		if float(u["dist"]) >= end:
			if bool(u["home"]):
				_drop(key)
				continue
			var back: Dictionary = u["back"]
			u["pts"] = back["pts"]
			u["cum"] = back["cum"]
			u["dist"] = 0.0
			u["home"] = true
			u["wait"] = 4.0
		_place(u)


## Send one truck out from a landfill to a street and back, limited by funding and congestion.
func _send_out() -> void:
	var funding: float = sim_world.budget.get_funding("garbage")
	var congestion: float = clampf(sim_world.traffic.freight_late, 0.0, 1.0)
	var wanted: int = clampi(roundi(MAX_TRUCKS * funding * (1.0 - 0.75 * congestion)), 0, MAX_TRUCKS)
	if units.size() >= wanted:
		return
	var facilities: Array = sim_world.services.service_buildings.values() + sim_world.utilities.utility_buildings.values()
	for site: Dictionary in facilities:
		var id: String = str(site["def_id"])
		var def: Dictionary = sim_world.services.get_def(id) if sim_world.services.has_def(id) else sim_world.utilities.get_def(id)
		if float(def.get("garbage", 0.0)) <= 0.0 or site.has("broken") or site.has("unfinished"):
			continue
		if id == "landfill" and sim_world.options.resources_run_out and sim_world.services.landfill_fraction(site) >= 1.0:
			continue
		var key: String = "%s:%d" % [id, int(site["id"])]
		if units.has(key) or _rng.randf() > 0.35:
			continue
		var from: Vector2i = sim_world.traffic.road_beside(sim_world, site["origin"], site["size"])
		if from.x < 0:
			continue
		var to: Vector2i = _random_street(from)
		if to.x >= 0 and _start(key, from, to):
			return


func _random_street(from: Vector2i) -> Vector2i:
	var roads: RoadGraph = sim_world.road_graph
	var region: Rect2i = Rect2i(from - Vector2i(16, 16), Vector2i(33, 33))
	region = region.intersection(Rect2i(0, 0, sim_world.width, sim_world.height))
	for attempt: int in range(20):
		var at: Vector2i = Vector2i(
			_rng.randi_range(region.position.x, region.end.x - 1),
			_rng.randi_range(region.position.y, region.end.y - 1))
		if at.distance_squared_to(from) >= 16 and roads.has_road(at):
			return at
	return Vector2i(-1, -1)


func _start(key: String, from: Vector2i, to: Vector2i) -> bool:
	var route: Dictionary = EmergencyView.road_path(sim_world, from, to)
	if route.is_empty():
		return false
	var back: Dictionary = EmergencyView.road_path(sim_world, to, from)
	if back.is_empty():
		return false
	var node: MeshInstance3D = MeshInstance3D.new()
	node.mesh = _mesh()
	node.material_override = _paint()
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visibility_range_end = 1200.0
	add_child(node)
	units[key] = {"node": node, "pts": route["pts"], "cum": route["cum"], "back": back, "dist": 0.0, "home": false, "wait": 0.0}
	_place(units[key] as Dictionary)
	return true


func _place(u: Dictionary) -> void:
	var pts: PackedVector3Array = u["pts"] as PackedVector3Array
	var cum: PackedFloat32Array = u["cum"] as PackedFloat32Array
	var d: float = float(u["dist"])
	var i: int = clampi(cum.bsearch(d), 1, cum.size() - 1)
	var at: Vector3 = pts[i - 1].lerp(pts[i], clampf((d - cum[i - 1]) / maxf(0.001, cum[i] - cum[i - 1]), 0.0, 1.0))
	var ahead: Vector3 = pts[i] - pts[i - 1]
	var flat: Vector3 = Vector3(ahead.x, 0.0, ahead.z).normalized()
	at += Vector3(flat.z, 0.0, -flat.x) * sim_world.terrain.tile_size * 0.2
	var node: Node3D = u["node"] as Node3D
	node.transform = Transform3D(Basis(Vector3.UP, atan2(flat.x, flat.z)), at)


func _drop(key: String) -> void:
	var u: Dictionary = units.get(key, {}) as Dictionary
	if not u.is_empty():
		(u["node"] as Node).queue_free()
		units.erase(key)


func _mesh() -> ArrayMesh:
	if _truck_mesh == null:
		_truck_mesh = OwnerModels.vehicle_mesh("vehicles/svc_rubbish_truck_green_near.glb", 0.0, 0.0)
		if _truck_mesh == null:
			var st: SurfaceTool = SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			LandmarkBuilder._vehicle(st, Vector3.ZERO, 4.4, 1.8, 2.2, Color(0.62, 0.20, 0.10), Color(0.85, 0.85, 0.85), Color(0.3, 0.5, 0.9))
			_truck_mesh = st.commit()
	return _truck_mesh


func _paint() -> StandardMaterial3D:
	if _paint_mat == null:
		_paint_mat = StandardMaterial3D.new()
		_paint_mat.vertex_color_use_as_albedo = true
		_paint_mat.vertex_color_is_srgb = true
		_paint_mat.roughness = 0.5
	return _paint_mat


func _update_heaps() -> void:
	var active: Dictionary[int, bool] = {}
	for site: Dictionary in sim_world.services.active_landfills():
		var id: int = int(site["id"])
		var filled: float = sim_world.services.landfill_fraction(site)
		if filled <= 0.0:
			continue
		active[id] = true
		if not _heaps.has(id):
			var heap: MeshInstance3D = MeshInstance3D.new()
			heap.mesh = _fill_mesh()
			heap.material_override = _paint()
			heap.visibility_range_end = 1200.0
			add_child(heap)
			_heaps[id] = heap
		var origin: Vector2i = site["origin"]
		_heaps[id].position = sim_world.terrain.tile_to_world(origin.x + 1, origin.y + 1)
		_heaps[id].scale.y = filled
	for id: int in _heaps.keys():
		if not active.has(id):
			_heaps[id].queue_free()
			_heaps.erase(id)


func _fill_mesh() -> ArrayMesh:
	if _heap_mesh == null:
		var surface: SurfaceTool = SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		var soil: Color = Color(0.36, 0.31, 0.24)
		LandmarkBuilder.add_frustum(surface, Vector3.ZERO, 9.0, 6.0, 5.0, 13, soil, 0.0, false)
		LandmarkBuilder.add_frustum(surface, Vector3.UP * 5.0, 6.0, 1.2, 3.0, 13, soil.lightened(0.06), 0.0)
		_heap_mesh = surface.commit()
	return _heap_mesh
