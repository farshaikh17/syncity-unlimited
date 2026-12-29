extends RefCounted
## The 3D region map: only land is offered, routes run over land, links are saved, a click on the ground finds its square.

static func run(assert_fn: Callable) -> void:
	for seed_value: int in [RegionLand.MUMBAI_SEED, 97]:
		var region: RegionMap = RegionMap.new()
		region.generate(seed_value)
		var land: RegionLand = RegionLand.new(region.seed_value, region.land_version)
		var routes: RegionRoutes = RegionRoutes.new(land)
		var offered: Array[int] = []
		var sea_offered: bool = false
		for p: Dictionary in region.plots:
			var id: int = int(p["id"])
			if routes.eligible(region, id):
				offered.append(id)
				if routes.dry_share(region, id) < RegionRoutes.MIN_DRY:
					sea_offered = true
		assert_fn.call(offered.size() >= 2 and not sea_offered, "Region world %d: squares offered are dry land (%d offered)" % [seed_value, offered.size()])
		var net: Array[Dictionary] = routes.network(region)
		var roads: int = 0
		var rails: int = 0
		var ends_ok: bool = true
		for r: Dictionary in net:
			if str(r["kind"]) == "road":
				roads += 1
			else:
				rails += 1
			var pts: PackedVector2Array = r["pts"]
			var a: Vector2 = Vector2(RegionRoutes.centre(region, int(r["a"])))
			ends_ok = ends_ok and pts.size() >= 2 and pts[0].distance_to(a) < 1.0
		assert_fn.call(roads >= offered.size() - 1 and rails >= 1 and ends_ok, "Region world %d: highways reach every offered square, railways run too (%d / %d)" % [seed_value, roads, rails])
		# Links the player draws are saved and old regions without links still load.
		var a: int = offered[0]
		var b: int = offered[1]
		assert_fn.call(region.toggle_link(b, a, "rail") and region.links.size() == 1 and region.link_index(a, b, "rail") == 0, "Region world %d: a rail link is drawn" % seed_value)
		var copy: RegionMap = RegionMap.new()
		copy.from_dict(bytes_to_var(var_to_bytes(region.to_dict())) as Dictionary)
		assert_fn.call(copy.links == region.links, "Region world %d: links survive saving" % seed_value)
		var old: Dictionary = region.to_dict()
		old.erase("links")
		var legacy: RegionMap = RegionMap.new()
		legacy.from_dict(old)
		assert_fn.call(legacy.links.is_empty() and legacy.plots.size() == region.plots.size(), "Region world %d: a region saved before links still loads" % seed_value)
		assert_fn.call(not region.toggle_link(a, b, "rail") and region.links.is_empty() and not region.toggle_link(a, a, "road"), "Region world %d: drawing the same link again takes it away" % seed_value)
	_test_screen(assert_fn)


static func _test_screen(assert_fn: Callable) -> void:
	var region: RegionMap = RegionMap.new()
	region.generate(RegionLand.MUMBAI_SEED)
	var screen: RegionWorld = RegionWorld.new()
	var found: Array[int] = []
	var travelled: Array[int] = []
	screen.found_requested.connect(func(id: int, _n: String) -> void: found.append(id))
	screen.travel_requested.connect(func(id: int) -> void: travelled.append(id))
	screen.persist = false
	var host: SceneTree = Engine.get_main_loop() as SceneTree
	host.root.add_child(screen)
	screen.open(region, null, true)
	var land: RegionLand = RegionLand.new(region.seed_value, region.land_version)
	var routes: RegionRoutes = RegionRoutes.new(land)
	var free_id: int = -1
	var sea_id: int = -1
	for p: Dictionary in region.plots:
		var id: int = int(p["id"])
		if routes.eligible(region, id) and str(p["status"]) == "free" and free_id < 0:
			free_id = id
		if not routes.eligible(region, id) and sea_id < 0:
			sea_id = id
	assert_fn.call(free_id >= 0 and screen.plot_is_offered(free_id) and (sea_id < 0 or not screen.plot_is_offered(sea_id)), "Region world: screen offers land and not sea")
	var c: Vector2i = RegionRoutes.centre(region, free_id)
	screen.debug_camera(Vector3(c.x, 0, c.y), 500.0, 0.0, 60.0)
	var middle: Vector2 = Vector2(screen._viewport.size) * 0.5
	assert_fn.call(screen._plot_under(middle) == free_id, "Region world: a click on the ground finds the square under it")
	screen.debug_select_plot(free_id)
	screen._on_primary()
	assert_fn.call(found == [free_id] and travelled.is_empty(), "Region world: an empty square is chosen for a new city")
	screen.debug_mode("road")
	var other: int = -1
	for p: Dictionary in region.plots:
		if int(p["id"]) != free_id and routes.eligible(region, int(p["id"])):
			other = int(p["id"])
			break
	screen.debug_select_plot(free_id)
	screen.debug_select_plot(other)
	assert_fn.call(region.link_index(free_id, other, "road") >= 0, "Region world: two clicks in road mode draw a link")
	screen.free()
