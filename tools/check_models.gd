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
	print("%d models described, %d refused. Most triangles: near %d, mid %d, far %d." % [ids.size(), problems.size(), most["near"], most["mid"], most["far"]])
	for p: String in problems:
		print("REFUSED  " + p)
	quit(0 if problems.is_empty() else 1)
