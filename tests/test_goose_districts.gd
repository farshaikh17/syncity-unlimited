class_name TestGooseDistricts
extends RefCounted
## Tests for sim/districts.gd: create, rename, remove, paint, district_at, to_dict, from_dict.

static func run(assert_fn: Callable) -> void:
	var districts: DistrictsSystem = DistrictsSystem.new(32, 32)

	# create: first district gets id 1
	var id1: int = districts.create("Downtown")
	assert_fn.call(id1 == 1, "Districts: create returns id 1 for first district")

	# create: second district gets id 2
	var id2: int = districts.create("Industry")
	assert_fn.call(id2 == 2, "Districts: create returns id 2 for second district")

	# paint: 5x5 rectangle changes 25 tiles
	var rect: Rect2i = Rect2i(0, 0, 5, 5)
	var changed: int = districts.paint(rect, id1)
	assert_fn.call(changed == 25, "Districts: paint changes 25 tiles for 5x5 rect")

	# district_at: painted tile returns its district id
	assert_fn.call(districts.district_at(Vector2i(2, 2)) == id1, "Districts: district_at returns id1 for painted tile")

	# district_at: unpainted tile returns 0
	assert_fn.call(districts.district_at(Vector2i(10, 10)) == 0, "Districts: district_at returns 0 for unpainted tile")

	# district_at: out of bounds returns 0
	assert_fn.call(districts.district_at(Vector2i(-1, 0)) == 0, "Districts: district_at returns 0 out of bounds")

	# rename: valid id returns true
	var renamed: bool = districts.rename(id1, "City Center")
	assert_fn.call(renamed == true, "Districts: rename returns true for valid id")

	# rename: invalid id returns false
	var rename_fail: bool = districts.rename(999, "Nowhere")
	assert_fn.call(rename_fail == false, "Districts: rename returns false for invalid id")

	# rename: empty name returns false
	var rename_empty: bool = districts.rename(id1, "")
	assert_fn.call(rename_empty == false, "Districts: rename returns false for empty name")

	# remove: removes district entry
	districts.remove(id2)

	# paint with id 0 clears painted tiles
	var cleared: int = districts.paint(rect, 0)
	assert_fn.call(cleared == 25, "Districts: paint with id 0 clears 25 tiles")
	assert_fn.call(districts.district_at(Vector2i(2, 2)) == 0, "Districts: district_at returns 0 after clear")

	# to_dict / from_dict roundtrip
	var id3: int = districts.create("Suburbs")
	districts.paint(Rect2i(10, 10, 3, 3), id3)
	var saved: Dictionary = districts.to_dict()
	var fresh: DistrictsSystem = DistrictsSystem.new(32, 32)
	fresh.from_dict(saved)
	assert_fn.call(fresh.district_at(Vector2i(11, 11)) == id3, "Districts: from_dict restores painted tiles")
	assert_fn.call(fresh.district_at(Vector2i(1, 1)) == 0, "Districts: from_dict restores cleared tiles")


	# Specialised district effects must exist immediately after loading, before a month passes.
	var world: SimWorld = SimWorld.new(42, 32, 32)
	world.terrain.heights.fill(2.0)
	world.funds = 1000000
	var park_id: int = world.wide.districts.create("Park district")
	world.wide.districts.paint(Rect2i(4, 4, 12, 12), park_id)
	world.wide.districts.set_kind(park_id, "park")
	world.command_bus.place_road(Vector2i(4, 5), Vector2i(15, 5), "street")
	var placed: bool = world.command_bus.place_service(Vector2i(6, 6), "park")
	assert_fn.call(placed, "District save regression: park can be placed")
	if placed:
		for service: Dictionary in world.services.service_buildings.values():
			service.erase("unfinished")
		world.wide.districts.update_areas(world)
		var expected: float = world.wide.districts.park_attraction()
		var restored: SimWorld = SaveLoad.load_from_dict(SaveLoad.save_to_dict(world))
		assert_fn.call(expected > 0.0 and restored.wide.districts.park_attraction() == expected and restored.wide.districts.active_kinds.has(park_id), "District save: park bonus available immediately after load")
