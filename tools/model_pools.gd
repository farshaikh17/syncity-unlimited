extends SceneTree
## How many different models each kind of building can really choose from (zone, density, wealth, kind).
## godot --headless --path . --script res://tools/model_pools.gd
func _init() -> void:
	call_deferred("_go")


func _go() -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/buildings.json"))
	var seen: Dictionary = {}
	var zones: Dictionary = {"residential": 1, "commercial": 2, "industrial": 3}
	print("zone density wealth kind : models (any plot / corner plot / smallest height)")
	for def: Dictionary in parsed as Array:
		var key: String = "%s %d %d %s" % [def["zone"], int(def["density"]), int(def["tier"]), def.get("kind", "")]
		if seen.has(key):
			continue
		seen[key] = true
		var z: int = int(zones[def["zone"]])
		var n: int = OwnerBuildingTable.choice_count(z, int(def["density"]), int(def["tier"]), str(def.get("kind", "")), false)
		var nc: int = OwnerBuildingTable.choice_count(z, int(def["density"]), int(def["tier"]), str(def.get("kind", "")), true)
		var nh: int = OwnerBuildingTable.choice_count(z, int(def["density"]), int(def["tier"]), str(def.get("kind", "")), false, float(def.get("height_m", -1.0)), mini(int((def["size"] as Array)[0]), int((def["size"] as Array)[1])))
		print("%-46s : %3d / %3d / %3d" % [key, n, nc, nh])
	quit(0)
