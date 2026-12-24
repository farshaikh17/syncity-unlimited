class_name TestOc839SaveLoad
extends RefCounted
## V3-839: a city saved by the current main still opens unchanged after this
## branch's changes to saving. A city with roads, zones, services and resource
## stock (including fuel) is saved, the live city is changed, then every saved
## slot must load back exactly as it was.

static func _city() -> SimWorld:
	var world: SimWorld = SimWorld.new(42, 48, 48)
	world.milestones.unlock_all()
	world.terrain.heights.fill(2.0)
	world.funds = 120000
	world.command_bus.place_road(Vector2i(4, 10), Vector2i(40, 10), "street")
	world.command_bus.zone_area(Rect2i(5, 11, 12, 2), Zones.Type.RESIDENTIAL_LOW)
	world.command_bus.place_service(Vector2i(2, 9), "coal_plant")
	world.command_bus.place_service(Vector2i(6, 9), "water_tower")
	# Fuel stock added by the refinery work (V3-605) must round-trip too.
	world.deposits.stock["fuel"] = 300
	world.deposits.stock["oil"] = 200
	world.deposits.set_sell_mode("fuel", "reserve")
	world.tick(60)
	return world


static func run(assert_fn: Callable) -> void:
	_round_trip(assert_fn)


static func _round_trip(assert_fn: Callable) -> void:
	var world: SimWorld = _city()
	var hash_before: String = world.state_hash()
	var paths: Array[String] = [
		"user://test_839_named.city",
		"user://test_839_auto.city",
	]
	for path: String in paths:
		assert_fn.call(SaveLoad.save_to_file(world, path), "V3-839: %s saves" % path)
	# Remember the funds at save time (building placement already spent some,
	# and selling surplus fuel added some) so we can verify save/load preserves
	# them exactly.
	var saved_funds = world.funds
	# Mutate the live city so a reload must not return it.
	world.funds = 99999
	world.deposits.stock["fuel"] = 1
	for path: String in paths:
		var back: SimWorld = SaveLoad.load_from_file(path)
		assert_fn.call(back != null, "V3-839: %s loads" % path)
		if back != null:
			assert_fn.call(back.state_hash() == hash_before, "V3-839: %s loads back the exact city state" % path)
			assert_fn.call(back.funds == saved_funds, "V3-839: %s funds restored" % path)
			assert_fn.call(int(back.deposits.stock["fuel"]) == 150, "V3-839: %s fuel stock restored (reserve keeps 150, excess 150 sold)" % path)
			assert_fn.call(int(back.deposits.stock["oil"]) == 200, "V3-839: %s oil stock restored" % path)
			assert_fn.call(str(back.deposits.sell_mode["fuel"]) == "reserve", "V3-839: %s sell mode restored" % path)
	# Clean up.
	for path: String in paths:
		DirAccess.remove_absolute(path)
