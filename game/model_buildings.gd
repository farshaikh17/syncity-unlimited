class_name ModelBuildings
extends RefCounted
## Draws buildings from owner models: the full model close up, a lighter one in the middle distance, the simple box far away.
## Each building is fitted into its footprint and turned to face its road. Used by ServiceView and UtilityView for every
## definition that has a "model" (see ModelDefs).

static var _far_cache: Dictionary = {}


## Scale that fits a model into a footprint of tiles x tiles (never bigger than the footprint).
static func fit_scale(base: Vector3, size_tiles: Vector2i, tile_size: float) -> float:
	return minf(float(size_tiles.x) * tile_size * 0.96 / maxf(0.1, base.x), float(size_tiles.y) * tile_size * 0.96 / maxf(0.1, base.z))


## Footprint in tiles that suits a model (its far box in metres), so a new model needs no hand-picked size.
static func footprint_tiles(base: Vector3, tile_size: float) -> Vector2i:
	return Vector2i(clampi(ceili(base.x / tile_size - 0.15), 1, 12), clampi(ceili(base.z / tile_size - 0.15), 1, 12))


## batches: model id -> Array[Transform3D] (position and turn; the fit scale is put in here from sizes: model id -> Vector2i tiles).
## Returns the number of buildings drawn. A model that does not load is left to the built-in shape (false in "failed").
static func add(parent: Node3D, node_prefix: String, batches: Dictionary, sizes: Dictionary, tile_size: float) -> Dictionary:
	var drawn: int = 0
	var failed: Array[String] = []
	var lod: Dictionary = OwnerBuildingTable.lod()
	var near_m: float = float(lod.get("near_m", 48.0))
	var mid_m: float = float(lod.get("mid_m", 120.0))
	for id_v: Variant in batches.keys():
		var id: String = str(id_v)
		var model_id: String = id.split("|")[0]
		var pack: Dictionary = OwnerModels.street_building(model_id)
		var xforms: Array[Transform3D] = batches[id_v] as Array[Transform3D]
		if pack.is_empty() or xforms.is_empty():
			if pack.is_empty():
				failed.append(model_id)
			continue
		var s: float = fit_scale(pack["base_size"] as Vector3, sizes.get(id, Vector2i(2, 2)) as Vector2i, tile_size)
		var fitted: Array[Transform3D] = []
		for xf: Transform3D in xforms:
			fitted.append(Transform3D(xf.basis.scaled(Vector3.ONE * s), xf.origin))
		if not _far_cache.has(model_id):
			_far_cache[model_id] = OwnerBuildingBake.bake(pack["far"] as ArrayMesh)
		var near_mesh: Variant = pack["near"]
		if pack.has("motion"):
			var motion: Dictionary = pack["motion"] as Dictionary
			near_mesh = motion["still"]
			var moving: MovingParts = MovingParts.new()
			moving.setup(motion, "%s_%s_moving" % [node_prefix, id.replace("|", "_")], false)
			moving.reach_m = near_m
			parent.add_child(moving)
			moving.set_buildings(fitted)
			for piece: MultiMeshInstance3D in moving.meshes():
				ViewScale.set_range(piece, 0.0, near_m)
		var levels: Array = [["near", 0.0, near_m, near_mesh], ["mid", near_m, mid_m, pack["mid"]], ["far", mid_m, 0.0, _far_cache[model_id]]]
		for lv: Array in levels:
			var node_name: String = "%s_%s_%s" % [node_prefix, id.replace("|", "_"), str(lv[0])]
			var mmi: MultiMeshInstance3D = UtilityView.fill_multimesh(parent, node_name, lv[3] as Mesh, null, fitted)
			mmi.material_override = null
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			ViewScale.set_range(mmi, float(lv[1]), float(lv[2]))
		drawn += xforms.size()
	return {"drawn": drawn, "failed": failed}
