class_name ServiceView
extends Node3D
## Renders police, fire, clinic, school and park landmark models, each turned to face its road.

var sim_world: SimWorld
var facade_material: Material
var _instance_count: int = 0
## The new park models (owner art): five little parks, one picked for each park by where it stands.
const PARK_MODELS: Array[String] = ["park_small_green", "park_flower_garden", "park_fountain_plaza", "park_playground", "park_pond"]
static var _park_far: Dictionary = {}
## Buildings that have their own model in assets/models/owner/landmarks, as <file>_near, _mid and _far.
const LANDMARK_MODELS: Dictionary = {"tv_studio": "tv_film_studio"}
## The camera distances where each level takes over from the one before (metres).
const LANDMARK_NEAR_M: float = 90.0
const LANDMARK_MID_M: float = 260.0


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
	var park_batches: Dictionary = {} # park model id -> Array[Transform3D]
	var model_batches: Dictionary = {} # landmark model name -> Array[Transform3D]
	for s_v: Variant in sim_world.services.service_buildings.values():
		var s: Dictionary = s_v as Dictionary
		var origin: Vector2i = s["origin"] as Vector2i
		var sz: Vector2i = s["size"] as Vector2i
		var def_id: String = str(s["def_id"])
		var variant: int = 0
		if def_id == "park":
			variant = posmod(origin.x * 7 + origin.y * 13 + origin.x / 3, 5)
		elif s.has("stage"):
			variant = int(s["stage"])
		elif def_id == "skyspire":
			variant = Extensions.stack_variant(s)
		var key: String = "%s|%d" % [def_id, variant]
		if def_id == "park" and _park_model(variant).size() > 0:
			var pk: String = PARK_MODELS[posmod(variant, PARK_MODELS.size())]
			if not park_batches.has(pk):
				var list: Array[Transform3D] = []
				park_batches[pk] = list
			var pos_p: Vector3 = Vector3((float(origin.x) + float(sz.x) * 0.5) * ts, UtilityView.footprint_ground(sim_world, origin, sz), (float(origin.y) + float(sz.y) * 0.5) * ts)
			var base_p: Vector3 = _park_model(variant)["base_size"] as Vector3
			var fit_p: float = minf(float(sz.x) * ts * 0.96 / base_p.x, float(sz.y) * ts * 0.96 / base_p.z)
			(park_batches[pk] as Array[Transform3D]).append(Transform3D(Basis(Vector3.UP, UtilityView.yaw_toward_road(sim_world, origin, sz)).scaled(Vector3.ONE * fit_p), pos_p))
			_instance_count += 1
			continue
		if LANDMARK_MODELS.has(def_id):
			var file: String = str(LANDMARK_MODELS[def_id])
			if not model_batches.has(file):
				var placed: Array[Transform3D] = []
				model_batches[file] = placed
			var at: Vector3 = Vector3((float(origin.x) + float(sz.x) * 0.5) * ts, UtilityView.footprint_ground(sim_world, origin, sz), (float(origin.y) + float(sz.y) * 0.5) * ts)
			(model_batches[file] as Array[Transform3D]).append(Transform3D(Basis(Vector3.UP, UtilityView.yaw_toward_road(sim_world, origin, sz)), at))
			_instance_count += 1
			continue
		if not batches.has(key):
			var fresh: Array[Transform3D] = []
			batches[key] = {"def": def_id, "variant": variant, "size": sz, "xforms": fresh}
		var pos: Vector3 = Vector3((float(origin.x) + float(sz.x) * 0.5) * ts, UtilityView.footprint_ground(sim_world, origin, sz), (float(origin.y) + float(sz.y) * 0.5) * ts)
		var yaw: float = UtilityView.yaw_toward_road(sim_world, origin, sz)
		((batches[key] as Dictionary)["xforms"] as Array[Transform3D]).append(Transform3D(Basis(Vector3.UP, yaw), pos))
		_instance_count += 1
	_add_park_models(park_batches)
	_add_landmark_models(model_batches)
	_add_park_trees()
	var entries: Array[Dictionary] = []
	entries.assign(batches.values())
	UtilityView.add_landmarks(self, "Service", entries, ts, facade_material)


## A landmark is built once or a few times, so its model keeps every material (the signs stay readable).
func _add_landmark_models(batches: Dictionary) -> void:
	for file_v: Variant in batches.keys():
		var file: String = str(file_v)
		var levels: Array = [["near", 0.0, LANDMARK_NEAR_M], ["mid", LANDMARK_NEAR_M, LANDMARK_MID_M], ["far", LANDMARK_MID_M, 0.0]]
		for lv: Array in levels:
			var mesh: ArrayMesh = OwnerModels.landmark_mesh("landmarks/%s_%s.glb" % [file, str(lv[0])])
			if mesh == null:
				continue
			var mmi: MultiMeshInstance3D = UtilityView.fill_multimesh(self, "Landmark_%s_%s" % [file, str(lv[0])], mesh, null, batches[file] as Array[Transform3D])
			mmi.material_override = null
			ViewScale.set_range(mmi, float(lv[1]), float(lv[2]))


func _park_model(variant: int) -> Dictionary:
	return OwnerModels.street_building(PARK_MODELS[posmod(variant, PARK_MODELS.size())])


## The park models: full model close up, a lighter one from the middle distance, the simple box from far away. They throw no shadows.
func _add_park_models(batches: Dictionary) -> void:
	for pk_v: Variant in batches.keys():
		var pk: String = str(pk_v)
		var pack: Dictionary = OwnerModels.street_building(pk)
		var xforms: Array[Transform3D] = batches[pk] as Array[Transform3D]
		if pack.is_empty() or xforms.is_empty():
			continue
		# The far box of a park has 20 to 60 little surfaces; joined into two it costs two draw calls, not sixty.
		if not _park_far.has(pk):
			_park_far[pk] = OwnerBuildingBake.bake(pack["far"] as ArrayMesh)
		# The model's own near level has up to 14,000 triangles, too many for thirty parks at once: its middle level (4,000) serves close up.
		var levels: Array = [["near", 0.0, 30.0, pack["mid"]], ["far", 30.0, 0.0, _park_far[pk]]]
		for lv: Array in levels:
			var mmi: MultiMeshInstance3D = UtilityView.fill_multimesh(self, "Park_%s_%s" % [pk, str(lv[0])], lv[3] as Mesh, null, xforms)
			mmi.material_override = null
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			ViewScale.set_range(mmi, float(lv[1]), float(lv[2]))


## Parks are planted: three or four crowns on every park tile, so a park reads as green canopy from the usual height and not as a lawn.
## One group for all parks, the light crown model, so it costs one draw call and few triangles.
func _add_park_trees() -> void:
	var ts: float = sim_world.terrain.tile_size
	var xforms: Array[Transform3D] = []
	for s_v: Variant in sim_world.services.service_buildings.values():
		var s: Dictionary = s_v as Dictionary
		if str(s["def_id"]) != "park" or _park_model(0).size() > 0:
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
