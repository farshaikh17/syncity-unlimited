class_name ExtensionView
extends Node3D
## Draws the wings, bays and halls that were added to public buildings, one tile each, turned toward the nearest road.

var sim_world: SimWorld
var facade_material: Material
var _instance_count: int = 0
var _level_count: int = 0
var _last_key: int = 0
var _preview: Node3D


func setup(p_world: SimWorld, p_facade_material: Material) -> void:
	clear_preview()
	sim_world = p_world
	facade_material = p_facade_material
	_last_key = 0
	sim_world.services_changed.connect(rebuild)
	sim_world.utilities_changed.connect(rebuild)
	sim_world.road_tiles_changed.connect(func(_tiles: Array[Vector2i]) -> void:
		_last_key = 0
		rebuild()
	)
	rebuild()


func get_count() -> int:
	return _instance_count


## How many buildings show the part that grows with their level.
func get_level_count() -> int:
	return _level_count


## The change signals also fire for zoning and growth, so nothing is rebuilt until an extension really changed.
func rebuild() -> void:
	if sim_world == null:
		return
	var found: Array[Dictionary] = []
	for group: Dictionary in [sim_world.services.service_buildings, sim_world.utilities.utility_buildings] as Array[Dictionary]:
		for b_v: Variant in group.values():
			var b: Dictionary = b_v as Dictionary
			for e_v: Variant in (b.get("extensions", []) as Array):
				var e: Dictionary = e_v as Dictionary
				if (e["tile"] as Vector2i).x < 0:
					continue # stacked sections are part of the tower's own picture
				found.append({"id": str(e["id"]), "tile": e["tile"], "origin": b["origin"], "size": b["size"]})
	var levelled: Array[Dictionary] = []
	for b_v: Variant in sim_world.services.service_buildings.values():
		var b: Dictionary = b_v as Dictionary
		var level: int = Extensions.level_of(b)
		if level > 0:
			levelled.append({"category": str(b["category"]), "level": mini(level, LevelParts.STOPS_AT), "origin": b["origin"], "size": b["size"]})
	var key: int = hash([found, levelled]) + 1
	if key == _last_key:
		return
	_last_key = key
	clear_preview()
	UtilityView.clear_children(self)
	_instance_count = found.size()
	var ts: float = sim_world.terrain.tile_size
	var by_id: Dictionary = {}
	for f: Dictionary in found:
		var id: String = str(f["id"])
		if not by_id.has(id):
			var fresh: Array[Transform3D] = []
			by_id[id] = fresh
		var tile: Vector2i = f["tile"] as Vector2i
		var origin: Vector2i = f["origin"] as Vector2i
		var size: Vector2i = f["size"] as Vector2i
		(by_id[id] as Array[Transform3D]).append(_extension_transform(tile, origin, size))

	for id_v: Variant in by_id.keys():
		var mesh: ArrayMesh = LandmarkBuilder.get_mesh(str(id_v), Vector2i.ONE, ts)
		UtilityView.fill_multimesh(self, "Extension_" + str(id_v), mesh, facade_material, by_id[id_v] as Array[Transform3D])
	_add_level_parts(levelled, ts)


func _add_level_parts(levelled: Array[Dictionary], ts: float) -> void:
	_level_count = levelled.size()
	var by_kind: Dictionary = {} # [category, level] -> Array[Transform3D]
	for f: Dictionary in levelled:
		var kind: Array = [f["category"], f["level"]]
		if not by_kind.has(kind):
			var fresh: Array[Transform3D] = []
			by_kind[kind] = fresh
		var origin: Vector2i = f["origin"] as Vector2i
		var size: Vector2i = f["size"] as Vector2i
		var yaw: float = UtilityView.yaw_toward_road(sim_world, origin, size)
		var centre: Vector3 = Vector3((float(origin.x) + float(size.x) * 0.5) * ts, UtilityView.footprint_ground(sim_world, origin, size), (float(origin.y) + float(size.y) * 0.5) * ts)
		# A back corner of the plot, so the doors and the yard stay clear.
		var corner: Vector3 = Basis(Vector3.UP, yaw) * Vector3(float(size.x) * ts * 0.5 - LevelParts.WIDTH * 0.6, 0.0, -float(size.y) * ts * 0.5 + LevelParts.WIDTH * 0.6)
		(by_kind[kind] as Array[Transform3D]).append(Transform3D(Basis(Vector3.UP, yaw), centre + corner))
	for kind_v: Variant in by_kind.keys():
		var kind: Array = kind_v as Array
		var node: String = "Level_%s_%d" % [str(kind[0]), int(kind[1])]
		UtilityView.fill_multimesh(self, node, LevelParts.mesh(str(kind[0]), int(kind[1])), facade_material, by_kind[kind_v] as Array[Transform3D])


func _touches_road(tile: Vector2i) -> bool:
	for d: Vector2i in RoadGraph.DIRS:
		if sim_world.road_graph.has_road(tile + d):
			return true
	return false

func _extension_transform(tile: Vector2i, origin: Vector2i, size: Vector2i) -> Transform3D:
	var ts: float = sim_world.terrain.tile_size
	var yaw: float = UtilityView.yaw_toward_road(sim_world, tile, Vector2i.ONE)
	if not _touches_road(tile):
		yaw = UtilityView.yaw_toward_road(sim_world, origin, size)
	var pos: Vector3 = Vector3((float(tile.x) + 0.5) * ts, UtilityView.footprint_ground(sim_world, tile, Vector2i.ONE), (float(tile.y) + 0.5) * ts)
	return Transform3D(Basis(Vector3.UP, yaw), pos)


## The actual upgrade geometry, at exactly the selected position. Never changes the simulation.
func show_preview(tile: Vector2i, id: String, spot: Vector2i) -> void:
	clear_preview()
	if sim_world == null or not Extensions.defs().has(id):
		return
	var b: Dictionary = Extensions.building_at(sim_world, tile)
	var def: Dictionary = Extensions.defs()[id]
	if b.is_empty() or not (def["for"] as Array).has(str(b["def_id"])):
		return
	var origin: Vector2i = b["origin"]
	var size: Vector2i = b["size"]
	var ts: float = sim_world.terrain.tile_size
	if not bool(def.get("stack", false)) and not Extensions.side_spots(sim_world, b).values().has(spot):
		return
	var part: MeshInstance3D = MeshInstance3D.new()
	if bool(def.get("stack", false)):
		part.mesh = FutureLandmarks.upgrade_mesh(id, size, ts, Extensions.levels(b))
		var pos: Vector3 = Vector3((origin.x + size.x * 0.5) * ts, UtilityView.footprint_ground(sim_world, origin, size), (origin.y + size.y * 0.5) * ts)
		part.transform = Transform3D(Basis(Vector3.UP, UtilityView.yaw_toward_road(sim_world, origin, size)), pos)
	else:
		part.mesh = LandmarkBuilder.get_mesh(id, Vector2i.ONE, ts)
		part.transform = _extension_transform(spot, origin, size)
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(1.0, 0.72, 0.28, 0.48)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	part.material_override = mat
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_preview = Node3D.new()
	_preview.name = "UpgradePreview"
	add_child(_preview)
	_preview.add_child(part)
	var price: Label3D = Label3D.new()
	price.text = "%s • $%d" % [str(def["name"]), int(def["cost"]) + sim_world.deposits.materials_bill(sim_world, def)]
	price.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	price.no_depth_test = true
	price.fixed_size = true
	price.pixel_size = 0.005
	price.font_size = 32
	price.modulate = Color(1.0, 0.84, 0.53)
	price.position = part.position + Vector3.UP * (part.mesh.get_aabb().end.y + 2.0)
	_preview.add_child(price)


func clear_preview() -> void:
	if is_instance_valid(_preview):
		remove_child(_preview)
		_preview.queue_free()
	_preview = null
