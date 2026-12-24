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


func setup(p_world: SimWorld) -> void:
	sim_world = p_world
	for key: Variant in units.keys():
		_drop(str(key))
	_rng.seed = p_world.seed_value
	_look = 0.0


func _process(delta: float) -> void:
	if sim_world == null:
		return
	_look -= delta
	if _look <= 0.0:
		_look = 2.0
		_send_out()
	for key_v: Variant in units.keys():
		var key: String = str(key_v)
		var u: Dictionary = units[key] as Dictionary
		var cum: PackedFloat32Array = u["cum"] as PackedFloat32Array
		var end: float = cum[cum.size() - 1]
		if float(u["wait"]) > 0.0:
			u["wait"] = float(u["wait"]) - delta
		else:
			u["dist"] = float(u["dist"]) + SPEED_MPS * delta * (-1.0 if u["home"] else 1.0)
		if not u["home"] and float(u["dist"]) >= end:
			u["dist"] = end
			u["home"] = true
			u["wait"] = 4.0
		elif u["home"] and float(u["dist"]) <= 0.0:
			_drop(key)
			continue
		_place(u)


## Send one truck out from a landfill to a street and back, limited by funding and congestion.
func _send_out() -> void:
	var funding: float = sim_world.budget.get_funding("garbage")
	var wanted: int = roundi(MAX_TRUCKS * funding)
	if units.size() >= wanted or units.size() >= MAX_TRUCKS:
		return
	for s_v: Variant in sim_world.services.service_buildings.values():
		var s: Dictionary = s_v as Dictionary
		if str(s["def_id"]) != "landfill" or s.has("broken") or s.has("unfinished"):
			continue
		var key: String = "refuse:%d" % int(s["id"])
		if units.has(key) or _rng.randf() > 0.35:
			continue
		var from: Vector2i = sim_world.traffic.road_beside(sim_world, s["origin"] as Vector2i, s["size"] as Vector2i)
		if from.x < 0:
			continue
		var to: Vector2i = _random_street(from, int(s["radius_tiles"]) + 12)
		if to.x < 0:
			continue
		if _start(key, from, to):
			return


func _random_street(from: Vector2i, reach: int) -> Vector2i:
	var best: Vector2i = Vector2i(-1, -1)
	var road: PackedByteArray = sim_world.road_graph.tile_layer.raw_bytes()
	var w: int = sim_world.width
	for _i: int in range(10):
		var x: int = _rng.randi_range(0, w - 1)
		var y: int = _rng.randi_range(0, sim_world.height - 1)
		var at: Vector2i = Vector2i(x, y)
		if road[y * w + x] == 0:
			continue
		if at == from or absi(at.x - from.x) + absi(at.y - from.y) > reach:
			continue
		best = at
		break
	return best


func _start(key: String, from: Vector2i, to: Vector2i) -> bool:
	var way: Dictionary = sim_world.road_graph.find_shortest_path(from, to)
	var tiles: Array = way.get("tiles", []) as Array
	if not bool(way.get("reachable", false)) or tiles.size() < 2:
		return false
	var ts: float = sim_world.terrain.tile_size
	var pts: PackedVector3Array = PackedVector3Array()
	var cum: PackedFloat32Array = PackedFloat32Array()
	for t_v: Variant in tiles:
		var t: Vector2i = t_v as Vector2i
		var y: float = sim_world.road_graph.raised_y(t, sim_world.terrain)
		if is_nan(y):
			y = sim_world.terrain.get_tile_height(t.x, t.y)
		pts.append(Vector3((float(t.x) + 0.5) * ts, y + 0.15, (float(t.y) + 0.5) * ts))
		cum.append(0.0 if pts.is_empty() else cum[cum.size() - 1] + pts[pts.size() - 1].distance_to(pts[pts.size() - 1]))
	var node: MeshInstance3D = MeshInstance3D.new()
	node.mesh = _mesh()
	node.material_override = _paint()
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visibility_range_end = 1200.0
	add_child(node)
	units[key] = {"node": node, "pts": pts, "cum": cum, "dist": 0.0, "home": false, "wait": 0.0}
	_place(units[key] as Dictionary)
	return true


func _place(u: Dictionary) -> void:
	var pts: PackedVector3Array = u["pts"] as PackedVector3Array
	var cum: PackedFloat32Array = u["cum"] as PackedFloat32Array
	var d: float = float(u["dist"])
	var i: int = clampi(cum.bsearch(d), 1, cum.size() - 1)
	var at: Vector3 = pts[i - 1].lerp(pts[i], clampf((d - cum[i - 1]) / maxf(0.001, cum[i] - cum[i - 1]), 0.0, 1.0))
	var ahead: Vector3 = (pts[i] - pts[i - 1]) * (-1.0 if u["home"] else 1.0)
	var flat: Vector3 = Vector3(ahead.x, 0.0, ahead.z).normalized()
	at += Vector3(-flat.z, 0.0, flat.x) * sim_world.terrain.tile_size * 0.2
	var node: Node3D = u["node"] as Node3D
	node.transform = Transform3D(Basis(Vector3.UP, atan2(flat.x, flat.z)), at)


func _drop(key: String) -> void:
	var u: Dictionary = units.get(key, {}) as Dictionary
	if not u.is_empty():
		(u["node"] as Node).queue_free()
		units.erase(key)


func _mesh() -> ArrayMesh:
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
