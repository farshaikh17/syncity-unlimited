extends RefCounted
## Buildings that the import script connected (data/imported/*.json) are real definitions of the game, appear on a build
## menu, and point at model files that exist.


static func run(assert_fn: Callable) -> void:
	ModelDefs.forget()
	var ids: Array[String] = ModelDefs.ids()
	var services: ServicesSystem = ServicesSystem.new(16, 16)
	var utilities: UtilitiesSystem = UtilitiesSystem.new(16, 16)
	var on_menu: int = 0
	var bad: Array[String] = []
	for id: String in ids:
		var def: Dictionary = services.get_def(id) if services.has_def(id) else utilities.get_def(id)
		var model: String = ModelDefs.model_of(id)
		if def.is_empty():
			bad.append("%s is not a definition" % id)
			continue
		var folder: String = str(def.get("folder", ""))
		if not (def.has("size") and def.has("cost") and def.has("upkeep") and def.has("name")):
			bad.append("%s lacks size, cost, upkeep or name" % id)
		var base: String = "res://assets/models/owner/%s/%s" % [folder, model]
		if folder.is_empty() or not ResourceLoader.exists(base + "_near.glb") or not ResourceLoader.exists(base + "_far.glb"):
			bad.append("%s: model files for %s are missing" % [id, model])
		if not str(def.get("menu", "")).is_empty():
			on_menu += 1
			var found: bool = false
			for item: Dictionary in BottomToolbar.ITEMS.get(str(def["menu"]), []) as Array:
				found = found or str(item.get("service", "")) == id
			if not found:
				bad.append("%s is not on the %s menu" % [id, def["menu"]])
	assert_fn.call(bad.is_empty(), "every imported building is a definition with its files and a menu card" + ("" if bad.is_empty() else ": " + "; ".join(bad.slice(0, 5))))
	# A model that no landmark or service is registered for must never be a home or a shop: no zone description names a service.
	var zone_clash: Array[String] = []
	var rows: Array = OwnerBuildingTable.catalogue()["rows"] as Array
	for row: Dictionary in rows:
		if ids.has(str(row["id"])):
			zone_clash.append(str(row["id"]))
	assert_fn.call(zone_clash.is_empty(), "no service, park or power model is also a home, shop or factory" + ("" if zone_clash.is_empty() else ": " + ", ".join(zone_clash)))
	# The hand-written cards stay; the imported ones are added after them, without repeating one.
	var seen: Dictionary = {}
	var repeated: int = 0
	for tab_v: Variant in BottomToolbar.ITEMS.keys():
		for item: Dictionary in BottomToolbar.ITEMS[tab_v] as Array:
			var key: String = str(tab_v) + "|" + str(item.get("service", item.get("tool", item.get("label", ""))))
			repeated += 1 if seen.has(key) else 0
			seen[key] = true
	assert_fn.call(repeated == 0, "no card is on a menu twice")
