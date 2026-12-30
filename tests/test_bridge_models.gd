extends RefCounted
## Every bridge type has approved model parts that exist, and every road class has a default look (data/bridge_models.json).


static func run(assert_fn: Callable) -> void:
	var missing: Array[String] = []
	for id: String in BridgeTypes.TYPES.keys():
		var info: Dictionary = BridgeModels.parts_for(id)
		if info.is_empty():
			missing.append("%s has no model" % id)
			continue
		for part: String in ["end", "span", "pier"]:
			var path: String = "%s%s/%s_%s_near.glb" % [BridgeModels.ROOT, info["folder"], info["prefix"], part]
			if not ResourceLoader.exists(path):
				missing.append(path.get_file())
	assert_fn.call(missing.is_empty(), "every bridge type has its end, span and pier models" + ("" if missing.is_empty() else ": " + ", ".join(missing)))
	for road: String in ["street", "road", "avenue", "boulevard", "grand_boulevard", "highway", "expressway"]:
		assert_fn.call(BridgeTypes.valid(BridgeModels.look_of("beam", road, false)), "%s has a default bridge look" % road)
	assert_fn.call(BridgeModels.look_of("cable", "road", false) == "cable", "a chosen type is kept")
	assert_fn.call(BridgeTypes.valid(BridgeModels.look_of("beam", "road", true)), "a railway bridge has its own default look")
	var parts: Dictionary = BridgeModels.bridge_parts("beam", "near")
	assert_fn.call(parts.has("span") and (parts["span"] as ArrayMesh).get_surface_count() > 0, "the default bridge's span model loads")
