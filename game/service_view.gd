class_name ServiceView
extends Node3D
## Renders police, fire, clinic, school and park landmark models, each turned to face its road.

var sim_world: SimWorld
var facade_material: Material
var _instance_count: int = 0


func setup(p_world: SimWorld, p_facade_material: Material = null) -> void:
	sim_world = p_world
	facade_material = p_facade_material
	if facade_material == null:
		var fallback: ShaderMaterial = ShaderNoise.make_material("res://game/shaders/building_facade.gdshader")
		facade_material = fallback
	sim_world.services_changed.connect(rebuild)
	sim_world.road_tiles_changed.connect(func(_tiles: Array[Vector2i]) -> void: rebuild())
	rebuild()


func get_landmark_count() -> int:
	return _instance_count


func rebuild() -> void:
	if sim_world == null:
		return
	UtilityView.clear_children(self)
	_instance_count = 0
	var ts: float = sim_world.terrain.tile_size
	var batches: Dictionary = {} # "def|variant" -> {"def", "variant", "size", "xforms"}
	for s_v: Variant in sim_world.services.service_buildings.values():
		var s: Dictionary = s_v as Dictionary
		var origin: Vector2i = s["origin"] as Vector2i
		var sz: Vector2i = s["size"] as Vector2i
		var def_id: String = str(s["def_id"])
		var variant: int = 0
		if def_id == "park":
			variant = posmod(origin.x * 7 + origin.y * 13 + origin.x / 3, LandmarkBuilder.PARK_VARIANTS)
		elif s.has("stage"):
			variant = int(s["stage"])
		elif def_id == "skyspire":
			variant = Extensions.stack_variant(s)
		var key: String = "%s|%d" % [def_id, variant]
		if not batches.has(key):
			var fresh: Array[Transform3D] = []
			batches[key] = {"def": def_id, "variant": variant, "size": sz, "xforms": fresh}
		var pos: Vector3 = Vector3((float(origin.x) + float(sz.x) * 0.5) * ts, UtilityView.footprint_ground(sim_world, origin, sz), (float(origin.y) + float(sz.y) * 0.5) * ts)
		var yaw: float = UtilityView.yaw_toward_road(sim_world, origin, sz)
		((batches[key] as Dictionary)["xforms"] as Array[Transform3D]).append(Transform3D(Basis(Vector3.UP, yaw), pos))
		_instance_count += 1
	_add_park_trees()
	var entries: Array[Dictionary] = []
	entries.assign(batches.values())
	UtilityView.add_landmarks(self, "Service", entries, ts, facade_material)


## Parks are planted: three or four crowns on every park tile, so a park reads as green canopy from the usual height and not as a lawn.
## One group for all parks, the light crown model, so it costs one draw call and few triangles.
func _add_park_trees() -> void:
	var ts: float = sim_world.terrain.tile_size
	var xforms: Array[Transform3D] = []
	for s_v: Variant in sim_world.services.service_buildings.values():
		var s: Dictionary = s_v as Dictionary
		if str(s["def_id"]) != "park":
			continue
		var origin: Vector2i = s["origin"] as Vector2i
		var sz: Vector2i = s["size"] as Vector2i
		for ty: int in range(sz.y):
			for tx: int in range(sz.x):
				var tile: Vector2i = origin + Vector2i(tx, ty)
				for k: int in range(4):
					var h: int = absi(hash(Vector3i(tile.x, tile.y, k + 977)))
					var fx: float = 0.12 + float(h % 77) / 77.0 * 0.76
					var fz: float = 0.12 + float((h / 97) % 77) / 77.0 * 0.76
					var x: float = (float(tile.x) + fx) * ts
					var z: float = (float(tile.y) + fz) * ts
					var y: float = maxf(sim_world.terrain.get_tile_height(tile.x, tile.y), sim_world.terrain.sea_level)
					var sc: float = 1.1 + float((h / 7) % 50) / 50.0 * 0.7
					xforms.append(Transform3D(Basis(Vector3.UP, float(h % 628) / 100.0).scaled(Vector3.ONE * sc), Vector3(x, y, z)))
	if xforms.is_empty():
		return
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = TreeModels.simple_street_tree()
	mm.instance_count = xforms.size()
	for i: int in range(xforms.size()):
		mm.set_instance_transform(i, xforms[i])
	var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mmi.name = "ParkTrees"
	mmi.multimesh = mm
	mmi.material_override = ShaderNoise.make_material("res://game/shaders/foliage.gdshader")
	mmi.visibility_range_end = 520.0
	add_child(mmi)
