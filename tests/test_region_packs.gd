extends RefCounted
## Every hand-made city can be laid down on flat land.


static func run(assert_fn: Callable) -> void:
	for id: String in RegionPacks.IDS:
		var pack: Dictionary = RegionPacks.load_pack(id)
		var cities: Array = pack.get("cities", []) as Array
		assert_fn.call(cities.size() == 6, id + " has six cities")
		var names: Dictionary = {}
		for c_v: Variant in cities:
			names[str((c_v as Dictionary)["id"])] = true
		var bad_deals: int = 0
		for d_v: Variant in pack.get("trade_deals", []) as Array:
			var d: Dictionary = d_v as Dictionary
			bad_deals += int(not names.has(d["from"]) or not names.has(d["to"]) or int(d["amount"]) <= 0)
		assert_fn.call(bad_deals == 0 and not (pack.get("trade_deals", []) as Array).is_empty(), id + " trade deals name real cities")
		for c_v: Variant in cities:
			var city_id: String = str((c_v as Dictionary)["id"])
			var world: SimWorld = SimWorld.new(1, 256, 256)
			world.terrain.heights.fill(12.0)
			world.funds = 100000000
			world.cheats.unlimited_money = true
			world.milestones.unlock_all()
			var built: Dictionary = RegionPacks.build_city(world, pack, city_id)
			assert_fn.call(int(built["roads"]) > 0 and int(built["roads_refused"]) == 0 and int(built["zones_refused"]) == 0,
				"%s / %s builds: %s" % [id, city_id, built])
