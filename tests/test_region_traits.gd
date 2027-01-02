extends RefCounted
## Each landscape has one trait that changes planning, and the words on the chooser are true of the land (measured on the map).
## The hand-made regions are offered on the chooser and open as cities.


static func _share(seed_value: int) -> Dictionary:
	var n: RegionNatural = RegionNatural.of(seed_value)
	var water: int = 0
	var land: int = 0
	var flat: int = 0
	var trees: int = 0
	for y: int in range(0, 1792, 32):
		for x: int in range(0, 1792, 32):
			var h: float = n.height(x, y)
			if h <= 0.0:
				water += 1
				continue
			land += 1
			var slope: float = maxf(absf(n.height(x + 16, y) - h), absf(n.height(x, y + 16) - h)) / 16.0
			if slope < 0.08:
				flat += 1
			if n.forest_at(x, y):
				trees += 1
	var total: float = float(water + land)
	var l: float = maxf(float(land), 1.0)
	return {"water": water / total, "flat": flat / l, "trees": trees / l}


static func run(assert_fn: Callable) -> void:
	var want: Dictionary = {
		"mountain_valley": func(s: Dictionary) -> bool: return s["flat"] < 0.25,
		"island_chain": func(s: Dictionary) -> bool: return s["water"] > 0.4,
		"desert_river": func(s: Dictionary) -> bool: return s["water"] < 0.08 and s["trees"] < 0.12,
		"northern_lakes": func(s: Dictionary) -> bool: return s["trees"] > 0.4 and s["water"] > 0.1,
		"tropical_delta": func(s: Dictionary) -> bool: return s["flat"] > 0.6,
		"high_plateau": func(s: Dictionary) -> bool: return s["water"] < 0.05,
		"mumbai": func(s: Dictionary) -> bool: return s["water"] > 0.3,
	}
	for id: String in want:
		var e: Dictionary = RegionCatalog.entry(id)
		assert_fn.call(str(e.get("planning", "")) != "", id + ": has a planning trait sentence")
		var stats: Dictionary = _share(int(e["seed"]))
		assert_fn.call((want[id] as Callable).call(stats), "%s: the land really is like its sentence %s" % [id, stats])
	assert_fn.call(not RegionCatalog.WARM.has("mountain_valley") and RegionCatalog.WARM.has("mumbai"), "Mumbai's hills hold no snow, the mountains do")
	# Hand-made regions: on the chooser and they open.
	var found: int = 0
	for pack_id: String in RegionPacks.IDS:
		var pack: Dictionary = RegionPacks.load_pack(pack_id)
		var first: String = str(((pack["cities"] as Array)[0] as Dictionary)["id"])
		var world: SimWorld = RegionPacks.new_world(pack, first)
		assert_fn.call(world.funds < 100000000 and not world.cheats.unlimited_money, pack_id + ": the city opens with normal money")
		assert_fn.call(not world.zones.zones.is_empty() if "zones" in world else true, pack_id + ": zones laid")
		found += 1
	assert_fn.call(found == 3, "three hand-made regions open as cities")
