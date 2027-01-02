class_name EmergencyView
extends Node3D
## Fire engines, police cars and ambulances driving on the city's roads. An engine leaves the nearest fire station for each fire it
## can reach; police and ambulances go out from their stations on call-outs and come back. They are pictures of what the coverage and
## fire rules already decide, and change nothing in the city. Stand-in shapes.

const SPEED_MPS: float = 17.0
const BAD_ACCIDENT_DAYS: int = 6
const MAX_PATROLS: int = 12
const REST_S: float = 6.0

var sim_world: SimWorld
## key -> {"node", "pts", "cum", "dist", "home": bool (on the way back), "wait": float}
var units: Dictionary = {}
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _meshes: Dictionary = {} # category -> ArrayMesh
var _paint: StandardMaterial3D
var _look: float = 0.0


func setup(p_world: SimWorld) -> void:
	sim_world = p_world
	for key: Variant in units.keys():
		_drop(str(key))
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
		_look = 1.0
		_send_out()
	for key_v: Variant in units.keys():
		var key: String = str(key_v)
		var u: Dictionary = units[key] as Dictionary
		if key.begins_with("fire:"):
			var f: Dictionary = sim_world.fires.burning.get(int(key.get_slice(":", 1)), {}) as Dictionary
			# Once the rules say the engine is there, the fire view shows it parked at the fire.
			if f.is_empty() or int(f["days"]) >= int(f["arrive"]):
				_drop(key)
				continue
		var crashed: bool = key.begins_with("crash:") and sim_world.road_wear.accidents.has(str_to_var("Vector2i" + key.get_slice(":", 2)))
		var cum: PackedFloat32Array = u["cum"] as PackedFloat32Array
		var end: float = cum[cum.size() - 1]
		if float(u["wait"]) > 0.0:
			u["wait"] = float(u["wait"]) - delta
		else:
			u["dist"] = float(u["dist"]) + SPEED_MPS * delta * (-1.0 if u["home"] else 1.0)
		if not u["home"] and float(u["dist"]) >= end:
			u["dist"] = end
			# At an accident the car stays until the road is clear.
			if not key.begins_with("fire:") and not crashed:
				u["home"] = true
				u["wait"] = REST_S
		elif u["home"] and float(u["dist"]) <= 0.0:
			_drop(key)
			continue
		_place(u)


## One new vehicle at a time, so finding its way never stalls a frame.
func _send_out() -> void:
	for bid_v: Variant in sim_world.fires.burning.keys():
		var f: Dictionary = sim_world.fires.burning[bid_v] as Dictionary
		var key: String = "fire:%d" % int(bid_v)
		if units.has(key) or int(f["arrive"]) < 0 or int(f["days"]) >= int(f["arrive"]):
			continue
		var to: Vector2i = sim_world.traffic.road_beside(sim_world, f["origin"] as Vector2i, f["size"] as Vector2i)
		var from: Vector2i = _nearest_station("fire", to)
		if to.x >= 0 and from.x >= 0 and _start(key, "fire", from, to):
			return
	for tile_v: Variant in sim_world.road_wear.accidents:
		var tile: Vector2i = tile_v as Vector2i
		# Police to every accident, an ambulance as well to the bad ones.
		var needed: Array[String] = ["police"]
		if int(sim_world.road_wear.accidents[tile]) >= BAD_ACCIDENT_DAYS:
			needed.append("health")
		for cat: String in needed:
			var key: String = "crash:%s:(%d, %d)" % [cat, tile.x, tile.y]
			var from: Vector2i = _nearest_station(cat, tile)
			if not units.has(key) and from.x >= 0 and from != tile and _start(key, cat, from, tile):
				return
	if units.size() >= MAX_PATROLS:
		return
	for s_v: Variant in sim_world.services.service_buildings.values():
		var s: Dictionary = s_v as Dictionary
		var cat: String = str(s["category"])
		if (cat != "police" and cat != "health") or s.has("broken") or s.has("unfinished") or _rng.randf() > 0.3:
			continue
		var max_fleet: int = 1
		if cat == "health" and sim_world != null and sim_world.hospital_growth != null:
			max_fleet = sim_world.hospital_growth.ambulances_capacity_for(s)

		var available_key: String = ""
		for slot: int in range(max_fleet):
			var k: String = ("%s:%d" % [cat, int(s["id"])]) if slot == 0 else ("%s:%d:%d" % [cat, int(s["id"]), slot])
			if not units.has(k):
				available_key = k
				break
		if available_key.is_empty():
			continue

		var from: Vector2i = sim_world.traffic.road_beside(sim_world, s["origin"] as Vector2i, s["size"] as Vector2i)
		var to: Vector2i = _call_out(cat, from, int(s["radius_tiles"]))
		if from.x >= 0 and to.x >= 0 and _start(available_key, cat, from, to):
			if cat == "health" and sim_world != null and sim_world.hospital_growth != null and sim_world.hospital_growth.has_hospital(int(s["id"])):
				sim_world.hospital_growth.get_hospital(int(s["id"])).dispatch_ambulance()
			return


## Police go where crime is worst of a few places within reach; an ambulance to someone's home.
func _call_out(cat: String, from: Vector2i, reach: int) -> Vector2i:
	var ids: Array = sim_world.buildings.keys()
	var best: Vector2i = Vector2i(-1, -1)
	var worst: float = -1.0
	if ids.is_empty() or from.x < 0:
		return best
	for _i: int in range(12):
		var b: Dictionary = sim_world.buildings[ids[_rng.randi_range(0, ids.size() - 1)]] as Dictionary
		var at: Vector2i = sim_world.traffic.road_beside(sim_world, b["origin"] as Vector2i, b["size"] as Vector2i)
		if at.x < 0 or at == from or absi(at.x - from.x) + absi(at.y - from.y) > reach:
			continue
		if cat == "health":
			return at
		var crime: float = sim_world.crime_layer.get_value(at.x, at.y)
		if crime > worst:
			worst = crime
			best = at
	return best


func _nearest_station(cat: String, to: Vector2i) -> Vector2i:
	var best: Vector2i = Vector2i(-1, -1)
	for s_v: Variant in sim_world.services.service_buildings.values():
		var s: Dictionary = s_v as Dictionary
		if str(s["category"]) != cat or s.has("broken") or s.has("unfinished"):
			continue
		var at: Vector2i = sim_world.traffic.road_beside(sim_world, s["origin"] as Vector2i, s["size"] as Vector2i)
		if at.x >= 0 and (best.x < 0 or (at - to).length_squared() < (best - to).length_squared()):
			best = at
	return best


func _start(key: String, cat: String, from: Vector2i, to: Vector2i) -> bool:
	var route: Dictionary = road_path(sim_world, from, to)
	if route.is_empty():
		return false
	var node: MeshInstance3D = MeshInstance3D.new()
	var owner_mesh: ArrayMesh = null
	match cat:
		"health":
			owner_mesh = OwnerModels.vehicle_mesh("vehicles/svc_ambulance_whitered_near.glb", 0.0, 0.0)
		"fire":
			owner_mesh = OwnerModels.vehicle_mesh("vehicles/svc_fire_engine_red_near.glb", 0.0, 0.0)
		"police":
			owner_mesh = OwnerModels.vehicle_mesh("vehicles/svc_police_saloon_whiteblue_near.glb", 0.0, 0.0)
		_:
			owner_mesh = null
	if owner_mesh != null:
		node.mesh = owner_mesh
		node.material_override = null
	else:
		node.mesh = _mesh(cat)
		node.material_override = _paint
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visibility_range_end = 1800.0
	add_child(node)
	units[key] = {"node": node, "pts": route["pts"], "cum": route["cum"], "dist": 0.0, "home": false, "wait": 0.0}
	_place(units[key] as Dictionary)
	return true


## The shared height and distance samples for road service vehicles.
static func road_path(world: SimWorld, from: Vector2i, to: Vector2i) -> Dictionary:
	var way: Dictionary = world.road_graph.find_shortest_path(from, to)
	var tiles: Array = way.get("tiles", []) as Array
	if not bool(way.get("reachable", false)) or tiles.size() < 2:
		return {}
	var ts: float = world.terrain.tile_size
	var pts: PackedVector3Array = PackedVector3Array()
	var cum: PackedFloat32Array = PackedFloat32Array()
	for t_v: Variant in tiles:
		var t: Vector2i = t_v as Vector2i
		var y: float = world.road_graph.raised_y(t, world.terrain)
		if is_nan(y):
			y = world.terrain.get_tile_height(t.x, t.y)
		var p: Vector3 = Vector3((float(t.x) + 0.5) * ts, y + 0.15, (float(t.y) + 0.5) * ts)
		cum.append(0.0 if pts.is_empty() else cum[cum.size() - 1] + pts[pts.size() - 1].distance_to(p))
		pts.append(p)
	return {"pts": pts, "cum": cum}


func _place(u: Dictionary) -> void:
	var pts: PackedVector3Array = u["pts"] as PackedVector3Array
	var cum: PackedFloat32Array = u["cum"] as PackedFloat32Array
	var d: float = float(u["dist"])
	var i: int = clampi(cum.bsearch(d), 1, cum.size() - 1)
	var at: Vector3 = pts[i - 1].lerp(pts[i], clampf((d - cum[i - 1]) / maxf(0.001, cum[i] - cum[i - 1]), 0.0, 1.0))
	var ahead: Vector3 = (pts[i] - pts[i - 1]) * (-1.0 if u["home"] else 1.0)
	var flat: Vector3 = Vector3(ahead.x, 0.0, ahead.z).normalized()
	# In its own lane, to the right of the way it is going.
	at += Vector3(-flat.z, 0.0, flat.x) * sim_world.terrain.tile_size * 0.2
	var node: Node3D = u["node"] as Node3D
	node.transform = Transform3D(Basis(Vector3.UP, atan2(flat.x, flat.z)), at)


func _drop(key: String) -> void:
	var u: Dictionary = units.get(key, {}) as Dictionary
	if not u.is_empty():
		if key.begins_with("health:") and sim_world != null and sim_world.hospital_growth != null:
			var parts: PackedStringArray = key.split(":")
			if parts.size() >= 2:
				var sid: int = int(parts[1])
				if sim_world.hospital_growth.has_hospital(sid):
					sim_world.hospital_growth.get_hospital(sid).return_ambulance()
		(u["node"] as Node).queue_free()
		units.erase(key)


func _mesh(cat: String) -> ArrayMesh:
	if _paint == null:
		_paint = StandardMaterial3D.new()
		_paint.vertex_color_use_as_albedo = true
		_paint.vertex_color_is_srgb = true
		_paint.roughness = 0.5
	if not _meshes.has(cat):
		var st: SurfaceTool = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var blue: Color = Color(0.25, 0.45, 1.0)
		match cat:
			"fire":
				LandmarkBuilder._vehicle(st, Vector3.ZERO, 7.4, 2.4, 2.8, Color(0.70, 0.12, 0.09), LandmarkBuilder.WHITE, blue)
			"police":
				LandmarkBuilder._vehicle(st, Vector3.ZERO, 4.6, 2.0, 1.8, Color(0.12, 0.18, 0.40), LandmarkBuilder.WHITE, blue)
			_:
				LandmarkBuilder._vehicle(st, Vector3.ZERO, 5.6, 2.2, 2.4, LandmarkBuilder.WHITE, Color(0.85, 0.15, 0.12), Color(1.0, 0.3, 0.2))
		_meshes[cat] = st.commit()
	return _meshes[cat] as ArrayMesh
