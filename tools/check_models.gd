extends SceneTree
## Checks every building model in the folders, the way the game reads them, and loads each one.
## Run: godot --headless --path . --script res://tools/check_models.gd     (exit code 1 when something is refused)


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var found: Dictionary = OwnerBuildingTable.catalogue()
	var problems: Array = (found["problems"] as Array).duplicate()
	var ids: Array = (found["folders"] as Dictionary).keys()
	ids.sort()
	var most: Dictionary = {"near": 0, "mid": 0, "far": 0}
	var checked: int = 0
	for id: String in ids:
		var pack: Dictionary = OwnerModels.street_building(id)
		if pack.is_empty():
			problems.append("%s: its GLB files do not load" % id)
			continue
		var tris: Dictionary = {"near": int(pack["near_tris"]), "mid": int(pack["mid_tris"]), "far": OwnerModels.triangle_count(pack["far"] as Mesh)}
		for level: String in most:
			most[level] = maxi(int(most[level]), int(tris[level]))
		var why: String = OwnerBuildingTable.pack_problem(pack)
		if not why.is_empty():
			problems.append("%s: %s" % [id, why])
		checked += 1
		if checked % 24 == 0:
			OwnerModels.clear_caches()
	# Services, parks, power and water buildings that are drawn from a model (ModelDefs): the model has to load and fit the limits.
	var defs_checked: int = 0
	for def_id: String in ModelDefs.ids():
		var models_to_check: Array[String] = ModelDefs.models_of(def_id)
		if models_to_check.is_empty():
			var single_m: String = ModelDefs.model_of(def_id)
			if not single_m.is_empty():
				models_to_check.append(single_m)
		for model_id: String in models_to_check:
			var pack_d: Dictionary = OwnerModels.street_building(model_id)
			defs_checked += 1
			if pack_d.is_empty():
				problems.append("%s: its GLB files do not load (building \"%s\")" % [model_id, def_id])
				continue
			var why_d: String = OwnerBuildingTable.pack_problem(pack_d)
			if not why_d.is_empty():
				problems.append("%s: %s" % [model_id, why_d])
			if defs_checked % 24 == 0:
				OwnerModels.clear_caches()
	OwnerModels.clear_caches()
	print("%d buildings drawn from models (parks, services, power, water) checked." % defs_checked)
	print("%d models described, %d refused. Most triangles: near %d, mid %d, far %d." % [ids.size(), problems.size(), most["near"], most["mid"], most["far"]])
	for p: String in problems:
		print("REFUSED  " + p)
	quit(0 if problems.is_empty() else 1)
