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
	for key_v: Variant in batches.keys():
		var b: Dictionary = batches[key_v] as Dictionary
		var mesh: ArrayMesh = LandmarkBuilder.get_mesh(str(b["def"]), b["size"] as Vector2i, ts, int(b["variant"]))
		UtilityView.fill_multimesh(self, "Service_" + str(key_v).replace("|", "_"), mesh, facade_material, b["xforms"] as Array[Transform3D])
