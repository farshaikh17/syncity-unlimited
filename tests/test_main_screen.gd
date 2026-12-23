extends RefCounted
## The main screen: every build card has a picture, every menu has a button on the desk, and the small map shows the city.


static func run(assert_fn: Callable) -> void:
	_test_pictures(assert_fn)
	_test_groups(assert_fn)
	_test_city_map(assert_fn)
	_test_repeated_message(assert_fn)
	_test_place_names(assert_fn)


static func _test_pictures(assert_fn: Callable) -> void:
	var missing: PackedStringArray = PackedStringArray()
	for items_v: Variant in BottomToolbar.ITEMS.values():
		for item: Dictionary in (items_v as Array):
			var picture: CardPicture = CardPicture.create(CardPicture.id_of(item))
			if not picture.has_picture():
				missing.append(str(item["label"]))
			picture.free()
	assert_fn.call(missing.is_empty(), "Every build card has a picture (missing: %s)" % ", ".join(missing))


static func _test_groups(assert_fn: Callable) -> void:
	var seen: Array = []
	for group: Array in BottomToolbar.GROUPS:
		seen.append_array(group)
	var complete: bool = seen.size() == BottomToolbar.CATEGORIES.size()
	for cat: Dictionary in BottomToolbar.CATEGORIES:
		complete = complete and seen.count(cat["id"]) == 1
	assert_fn.call(complete, "Every build menu has exactly one button on the desk")


static func _test_city_map(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 48, 48)
	world.terrain.heights.fill(2.0)
	world.funds = 100000
	world.command_bus.place_road(Vector2i(5, 10), Vector2i(20, 10), "street")
	world.command_bus.zone_area(Rect2i(6, 11, 6, 2), Zones.Type.RESIDENTIAL_LOW)
	assert_fn.call(CityMap.tile_color(world, Vector2i(10, 10)) == CityMap.ROAD, "The small map shows roads")
	assert_fn.call(CityMap.tile_color(world, Vector2i(8, 11)) == UiTheme.RESIDENTIAL, "The small map shows homes in their own colour")
	world.terrain.heights.fill(-5.0)
	assert_fn.call(CityMap.tile_color(world, Vector2i(40, 40)) == CityMap.WATER, "The small map shows water")


static func _test_repeated_message(assert_fn: Callable) -> void:
	var notices: Notices = Notices.new()
	notices.setup(SimWorld.new(42, 48, 48))
	notices.show_notice("Fire!", "One")
	notices.show_notice("Fire!", "Two")
	assert_fn.call(notices._box.get_child_count() == 1, "The same message is shown once, not twice")
	notices.free()


static func _test_place_names(assert_fn: Callable) -> void:
	assert_fn.call(PlaceNames.side_of(Vector2(0, -3)) == "North" and PlaceNames.side_of(Vector2(5, 0)) == "East" and PlaceNames.side_of(Vector2(-4, 4)) == "South-west", "Places are named by the right compass side")
	var world: SimWorld = SimWorld.new(42, 64, 64)
	assert_fn.call(PlaceNames.of(world, Vector2i(5, 32)) == "West side of the map", "Without a public building nearby, the side of the map is named")
