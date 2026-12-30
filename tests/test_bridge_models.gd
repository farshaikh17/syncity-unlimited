extends RefCounted
## Every bridge type has approved model parts that exist, and every road class has a default look (data/bridge_models.json).


static func run(assert_fn: Callable) -> void:
	var missing: Array[String] = []
	var unloadable: Array[String] = []
	for id: String in BridgeTypes.TYPES.keys():
		var info: Dictionary = BridgeModels.parts_for(id)
		if info.is_empty():
			missing.append("%s has no model" % id)
			continue
		var required: Array[String] = ["end", "span", "pier"]
		if bool(info["has_tower"]):
			required.append("tower")
		for lod: String in ["near", "mid", "far"]:
			var meshes: Dictionary = BridgeModels.bridge_parts(id, lod)
			for part: String in required:
				var path: String = "%s%s/%s_%s_%s.glb" % [BridgeModels.ROOT, info["folder"], info["prefix"], part, lod]
				if not ResourceLoader.exists(path):
					missing.append(path.get_file())
				if not meshes.has(part) or (meshes[part] as Mesh).get_surface_count() == 0:
					unloadable.append("%s/%s/%s" % [id, lod, part])
	assert_fn.call(missing.is_empty(), "every bridge type has its end, span and pier models, plus towers where needed, at all three LODs" + ("" if missing.is_empty() else ": " + ", ".join(missing)))
	assert_fn.call(unloadable.is_empty(), "every required bridge mesh loads with at least one surface" + ("" if unloadable.is_empty() else ": " + ", ".join(unloadable)))
	for road: String in ["street", "road", "avenue", "boulevard", "grand_boulevard", "highway", "expressway"]:
		assert_fn.call(BridgeTypes.valid(BridgeModels.look_of("beam", road, false)), "%s has a default bridge look" % road)
	assert_fn.call(BridgeModels.look_of("cable", "road", false) == "cable", "a chosen type is kept")
	assert_fn.call(BridgeTypes.valid(BridgeModels.look_of("beam", "road", true)), "a railway bridge has its own default look")
	assert_fn.call(BridgeModels.look_of("beam", "avenue", false) == "stone", "avenues default to the approved stone arch")
	assert_fn.call(BridgeModels.look_of("beam", "highway", false) == "viaduct", "highways default to the approved viaduct")
	assert_fn.call(BridgeModels.look_of("beam", "road", true) == "truss", "rail defaults to the approved truss")
	assert_fn.call(BridgeModels.look_of("stone", "highway", false) == "stone", "explicit selection is not replaced by the road-class default")
	assert_fn.call(BridgeModels.look_of("beam", "highway", false, true) == "beam", "an explicitly selected beam stays a beam on a highway")
	assert_fn.call(BridgeModels.look_of("auto", "highway", false, true) == "viaduct", "automatic highway style is still a viaduct")
	var parts: Dictionary = BridgeModels.bridge_parts("beam", "near")
	assert_fn.call(parts.has("span") and (parts["span"] as ArrayMesh).get_surface_count() > 0, "the default bridge's span model loads")
