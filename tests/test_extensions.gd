class_name TestExtensions
extends RefCounted
## Extensions added to public buildings: price, effect, limits, taking one down, and saving.

const SCHOOL: Vector2i = Vector2i(10, 7)


static func run(assert_fn: Callable) -> void:
	_test_build_and_effect(assert_fn)
	_test_player_choice_and_preview(assert_fn)
	_test_bulldoze(assert_fn)
	_test_plant(assert_fn)
	_test_save(assert_fn)
	_test_farms_and_mines(assert_fn)
	_test_every_extension_fits_something(assert_fn)


static func _city() -> SimWorld:
	var world: SimWorld = SimWorld.new(42, 48, 48)
	world.milestones.unlock_all()
	world.terrain.heights.fill(2.0)
	world.funds = 500000
	world.command_bus.place_road(Vector2i(2, 9), Vector2i(35, 9), "street")
	world.command_bus.place_service(SCHOOL, "elementary_school")
	return world


static func _test_build_and_effect(assert_fn: Callable) -> void:
	var world: SimWorld = _city()
	var school: Dictionary = Extensions.building_at(world, SCHOOL)
	assert_fn.call(not school.is_empty(), "The school can be found by its tile")
	var places: int = int(school["capacity"])
	var upkeep: int = world.get_service_upkeep()
	var funds: int = world.funds
	assert_fn.call(world.command_bus.extend(SCHOOL, "class_wing"), "A classroom wing can be added")
	assert_fn.call(world.funds == funds - 900, "The wing is paid for once")
	assert_fn.call(int(school["capacity"]) == places + roundi(float(places) * 0.3), "The wing makes room for 30%% more pupils (%d to %d)" % [places, int(school["capacity"])])
	assert_fn.call(world.get_service_upkeep() == upkeep + 45, "The wing costs money every month")
	assert_fn.call(world.command_bus.extend(SCHOOL, "school_bus"), "A bus stop can be added too")
	assert_fn.call(not world.command_bus.extend(SCHOOL, "school_bus"), "Only one bus stop fits")
	assert_fn.call(not world.command_bus.extend(SCHOOL, "helipad"), "A school can't have a helipad")
	world.funds = 10
	assert_fn.call(not world.command_bus.extend(SCHOOL, "class_wing") and world.funds == 10, "Nothing is built without money")
	for e_v: Variant in (school["extensions"] as Array):
		var t: Vector2i = (e_v as Dictionary)["tile"] as Vector2i
		assert_fn.call(not world.command_bus.place_service(t, "police_station"), "Nothing else can stand on an extension")


static func _test_bulldoze(assert_fn: Callable) -> void:
	var world: SimWorld = _city()
	var school: Dictionary = Extensions.building_at(world, SCHOOL)
	var places: int = int(school["capacity"])
	world.command_bus.extend(SCHOOL, "class_wing")
	world.command_bus.extend(SCHOOL, "class_wing")
	var wing: Vector2i = ((school["extensions"] as Array)[0] as Dictionary)["tile"] as Vector2i
	var other: Vector2i = ((school["extensions"] as Array)[1] as Dictionary)["tile"] as Vector2i
	world.command_bus.bulldoze(Rect2i(wing, Vector2i.ONE))
	assert_fn.call(not Extensions.building_at(world, SCHOOL).is_empty(), "Taking a wing down leaves the school standing")
	assert_fn.call((school["extensions"] as Array).size() == 1 and int(school["capacity"]) == places + roundi(float(places) * 0.3), "Only that wing's places are lost")
	world.command_bus.bulldoze(Rect2i(SCHOOL, Vector2i.ONE))
	assert_fn.call(Extensions.building_at(world, SCHOOL).is_empty() and Extensions.building_at(world, other).is_empty(), "Taking the school down takes its wings with it")


static func _test_plant(assert_fn: Callable) -> void:
	var world: SimWorld = _city()
	var at: Vector2i = Vector2i(20, 11)
	assert_fn.call(world.command_bus.place_service(at, "coal_plant"), "A coal plant stands beside the road")
	var plant: Dictionary = Extensions.building_at(world, at)
	var before: int = int(world.utilities.get_balance(world, "power_plant")["supply"])
	var smoke: float = float(plant["pollution"])
	assert_fn.call(world.command_bus.extend(at, "turbine_hall"), "A turbine hall can be added")
	assert_fn.call(int(world.utilities.get_balance(world, "power_plant")["supply"]) > before, "It makes more power for the city")
	assert_fn.call(world.command_bus.extend(at, "smoke_filter") and float(plant["pollution"]) < smoke, "The filter leaves less smoke than before")


static func _test_save(assert_fn: Callable) -> void:
	var world: SimWorld = _city()
	world.command_bus.extend(SCHOOL, "class_wing")
	world.command_bus.extend(SCHOOL, "science_lab")
	world.command_bus.extend(SCHOOL, "school_bus")
	var path: String = "user://test_extensions.city"
	assert_fn.call(SaveLoad.save_to_file(world, path), "A city with extensions can be saved")
	var loaded: SimWorld = SaveLoad.load_from_file(path)
	DirAccess.remove_absolute(path)
	var a: Dictionary = Extensions.building_at(world, SCHOOL)
	var b: Dictionary = Extensions.building_at(loaded, SCHOOL)
	assert_fn.call((b.get("extensions", []) as Array).size() == 2 and int(a["capacity"]) == int(b["capacity"]) and int(a["radius_tiles"]) == int(b["radius_tiles"]), "Extensions come back with the saved city")
	var tile: Vector2i = ((b["extensions"] as Array)[0] as Dictionary)["tile"] as Vector2i
	assert_fn.call(int(Extensions.building_at(loaded, tile).get("id", -1)) == int(b["id"]), "The extension still belongs to its school after loading")


static func _test_every_extension_fits_something(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(1, 16, 16)
	for d_v: Variant in Extensions.defs().values():
		var d: Dictionary = d_v as Dictionary
		for id_v: Variant in (d["for"] as Array):
			var known: bool = world.services.has_def(str(id_v)) or not world.utilities.get_def(str(id_v)).is_empty()
			assert_fn.call(known, "%s fits a building that exists (%s)" % [str(d["name"]), str(id_v)])


static func _test_farms_and_mines(assert_fn: Callable) -> void:
	for id: String in ["farm_estate", "coal_mine", "ore_mine", "oil_well"]:
		assert_fn.call(Extensions.options_for(id).size() >= 2, "%s can be upgraded in at least two ways" % id)
	# The same mine twice: one as it is, one with everything.
	var dug: Array[int] = []
	var taken: Array[int] = []
	for upgraded: bool in [false, true] as Array[bool]:
		var world: SimWorld = _city()
		for kind: String in ResourceSystem.KINDS:
			world.deposits.paint(kind, Vector2i(24, 24), 40, -255.0)
		world.deposits.paint("coal", Vector2i(22, 12), 6, 150.0)
		var spot: Vector2i = Vector2i(21, 10)
		assert_fn.call(world.command_bus.place_service(spot, "coal_mine"), "A coal mine stands")
		var mine: Dictionary = Extensions.building_at(world, spot)
		if upgraded:
			for ext: String in ["mine_shaft", "mine_shaft", "deep_drill"]:
				assert_fn.call(world.command_bus.extend(spot, ext), "The mine gets a %s" % ext)
			assert_fn.call(not world.command_bus.extend(spot, "greenhouse"), "A mine can't have a greenhouse")
			assert_fn.call(int(mine["capacity"]) == 108, "Two shafts make 60 into 108 (%d)" % int(mine["capacity"]))
			var dirt: float = float(mine["pollution"])
			assert_fn.call(world.command_bus.extend(spot, "dust_screen") and float(mine["pollution"]) < dirt, "Dust screens make it cleaner")
		var before: int = world.deposits.total("coal")
		world.deposits._extract(world, mine, world.utilities.get_def("coal_mine"))
		dug.append(int(world.deposits.stock["coal"]))
		taken.append(before - world.deposits.total("coal"))
	assert_fn.call(dug[1] == 108 and dug[0] == 60, "It really digs up more (%s)" % str(dug))
	assert_fn.call(taken[0] == 60 and taken[1] == 76, "And the deep drill takes 30%% less out of the ground for it (%s)" % str(taken))
	var land: SimWorld = _city()
	var plain: int = land.deposits.catchment(Vector2i(20, 20), Vector2i(3, 3)).get_area()
	assert_fn.call(land.deposits.catchment(Vector2i(20, 20), Vector2i(3, 3), 2).get_area() > plain, "A barn lets a farm use more land")


static func _test_player_choice_and_preview(check: Callable) -> void:
	var world: SimWorld = _city()
	var school: Dictionary = Extensions.building_at(world, SCHOOL)
	var sides: Dictionary = Extensions.side_spots(world, school)
	check.call(sides.has("Left") and sides.has("Right") and sides.has("Behind"), "Upgrades: free sides are named relative to the road")
	var chosen: Vector2i = sides.get("Right", Extensions.AUTO_SPOT)
	var funds: int = world.funds
	world.wide.set_tree_kind(chosen, WideWorld.TREE_SINGLE)
	var nature: NatureView = NatureView.new()
	nature.setup(world)
	check.call(nature._tree_records.has(chosen), "Upgrades: test starts with a real tree on the selected free tile")
	var view: ExtensionView = ExtensionView.new()
	view.setup(world, null)
	var list: ExtensionList = ExtensionList.new()
	list.preview_requested.connect(view.show_preview)
	list.preview_cleared.connect(view.clear_preview)
	list.show_for(world, SCHOOL)
	var pick: OptionButton = list.find_children("*", "OptionButton", true, false)[0] as OptionButton
	var buy: Button = list.find_children("*", "Button", true, false).filter(func(n: Node) -> bool: return n is Button and (n as Button).text.begins_with("Buy"))[0] as Button
	check.call(pick.get_item_text(pick.selected) == "Choose side" and buy.disabled, "Upgrades: player must choose the side before paying")
	for i: int in range(pick.item_count):
		if pick.get_item_text(i) == "Right":
			pick.select(i)
			pick.item_selected.emit(i)
	var ghost: Node3D = view.get_node_or_null("UpgradePreview") as Node3D
	check.call(ghost != null and view.get_count() == 0 and world.funds == funds, "Upgrades: choosing a side previews without buying")
	if ghost != null:
		var part: MeshInstance3D = ghost.get_child(0) as MeshInstance3D
		var price: Label = view._preview_badge.get_child(0) as Label
		var ts: float = world.terrain.tile_size
		check.call(part.mesh == LandmarkBuilder.get_mesh("class_wing", Vector2i.ONE, ts) and is_equal_approx(part.position.x, (chosen.x + 0.5) * ts) and is_equal_approx(part.position.z, (chosen.y + 0.5) * ts), "Upgrades: preview uses the exact mesh and destination")
		check.call(price.text.contains("$900") and (part.material_override as StandardMaterial3D).albedo_color.a < 1.0, "Upgrades: the translucent part displays its price")
		check.call(price.get_theme_font_size("font_size") == 14 and view._preview_leader.width == 2.0, "Upgrades: compact UI-sized price with a leader to the exact part")
		for viewport_size: Vector2 in [Vector2(1280, 720), Vector2(1366, 768), Vector2(1920, 1080), Vector2(2560, 1440)]:
			var viewport: Rect2 = Rect2(Vector2.ZERO, viewport_size)
			for on_right: bool in [true, false]:
				var panel: Rect2 = Rect2(Vector2(viewport_size.x - 370.0 if on_right else 10.0, 90.0), Vector2(360, 500))
				var badge: Rect2 = ExtensionView.preview_badge_rect(viewport, panel, panel.get_center(), view._preview_badge.get_combined_minimum_size())
				check.call(badge.has_area() and viewport.encloses(badge) and not panel.intersects(badge), "Upgrades: full price stays outside the side panel at %s (%s)" % [viewport_size, "right" if on_right else "left"])
	check.call(world.wide.tree_kind(chosen) == WideWorld.TREE_SINGLE and nature._tree_records.has(chosen), "Upgrades: preview does not clear the land")
	buy.mouse_exited.emit()
	check.call(view.get_node_or_null("UpgradePreview") == null, "Upgrades: leaving the row removes the preview")
	buy.mouse_entered.emit()
	buy.pressed.emit()
	check.call(view.get_count() == 1 and view.get_node_or_null("UpgradePreview") == null and world.funds == funds - 900, "Upgrades: purchase replaces the ghost with a permanent paid part")
	check.call((school["extensions"][0] as Dictionary)["tile"] == chosen, "Upgrades: the part stays at the chosen side")
	check.call(world.wide.tree_kind(chosen) == WideWorld.TREE_NONE and not nature._tree_records.has(chosen), "Upgrades: buying clears only its occupied tile so the permanent part is not hidden by a tree")
	var remaining: int = world.funds
	check.call(not world.command_bus.extend(SCHOOL, "class_wing", chosen) and world.funds == remaining, "Upgrades: a stale or occupied choice cannot charge or relocate")
	check.call(not world.command_bus.extend(SCHOOL, "class_wing", Vector2i(30, 30)), "Upgrades: a remote tile cannot be chosen")
	var path: String = "user://test_player_upgrade.city"
	check.call(SaveLoad.save_to_file(world, path), "Upgrades: selected side saves")
	var loaded: SimWorld = SaveLoad.load_from_file(path)
	DirAccess.remove_absolute(path)
	check.call(Extensions.building_at(loaded, chosen).get("def_id") == "elementary_school", "Upgrades: selected side is restored from save")
	list.show_for(world, Vector2i(30, 30))
	check.call(not list.visible, "Upgrades: non-public tiles have no upgrade controls")
	list.free()
	view.free()
	nature.free()
	for id: String in FutureLandmarks.SECTIONS + FutureLandmarks.CROWNS:
		var mesh: ArrayMesh = FutureLandmarks.upgrade_mesh(id, Vector2i(6, 6), 8.0, 2)
		check.call(mesh.get_surface_count() > 0 and mesh.get_aabb().position.y >= FutureLandmarks.PODIUM_H + 2 * FutureLandmarks.SECTION_H - 1.0, "Upgrades: %s preview draws only the new tower part at its level" % id)
