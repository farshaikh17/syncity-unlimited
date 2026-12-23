class_name TestMegaTowers
extends RefCounted
## Mega towers (V3-406): several per city, levels in any order, one crown, sky bridges.


static func run(check: Callable) -> void:
	var w: SimWorld = SimWorld.new(5, 128, 128)
	w.terrain.heights.fill(2.0)
	w.cheats.set_flag(w, "unlimited_money", true)
	w.milestones.enforce_unlocks = false
	var bus: CommandBus = w.command_bus
	bus.place_road(Vector2i(0, 40), Vector2i(127, 40), "road")
	var a: Vector2i = Vector2i(20, 37)
	var b: Vector2i = Vector2i(40, 37)
	check.call(bus.place_service(a, "skyspire") and bus.place_service(b, "skyspire"), "Towers: two can stand in one city")
	var homes: float = w.services.sum_bonus("limit_homes")
	var industry: float = w.services.sum_bonus("limit_industry")
	for id: String in ["sky_industry", "sky_homes", "sky_tourism", "sky_services"]:
		check.call(bus.extend(a, id), "Towers: %s is added" % id)
	check.call(w.services.sum_bonus("limit_homes") > homes and w.services.sum_bonus("limit_industry") > industry, "Towers: levels make room")
	check.call(bus.extend(a, "sky_needle") and not bus.extend(a, "sky_dome"), "Towers: one crown")
	var tower: Dictionary = Extensions.building_at(w, a)
	var v: int = Extensions.stack_variant(tower)
	check.call(FutureLandmarks.unpack_levels(v) == ([4, 0, 5, 6] as Array[int]) and FutureLandmarks.crown_of(v) == 2, "Towers: the order and crown are kept")
	check.call(bus.extend(a, "sky_transport") and w.transit.lines.is_empty(), "Towers: one transport level alone has no bridge")
	check.call(bus.extend(b, "sky_transport") and w.transit.lines.size() == 1, "Towers: a second one builds the sky bridge")
	var view: TransitView = TransitView.new()
	view.routes_wanted = func() -> bool: return false
	view.setup(w)
	view._process(0.1)
	var solid: MeshInstance3D = view.get_node("Stops") as MeshInstance3D
	check.call(solid.visible and solid.mesh != null and solid.mesh.get_aabb().position.y > 8.0 and solid.mesh.get_aabb().size.x > 100.0, "Towers: the bridge shows high up with route lines off")
	view.free()
	var path: String = "user://test_towers.city"
	SaveLoad.save_to_file(w, path)
	var back: SimWorld = SaveLoad.load_from_file(path)
	DirAccess.remove_absolute(path)
	check.call(back.transit.lines.size() == 1 and Extensions.stack_variant(Extensions.building_at(back, a)) == Extensions.stack_variant(Extensions.building_at(w, a)), "Towers: levels and bridge come back after loading")
	for i: int in range(12):
		bus.extend(a, ["sky_homes", "sky_market", "sky_offices", "sky_industry", "sky_garden"][i % 5])
	check.call(Extensions.levels(Extensions.building_at(w, a)) <= Extensions.MAX_LEVELS, "Towers: no more than twelve levels")
	for variant: int in [0, Extensions.stack_variant(Extensions.building_at(w, a)), FutureLandmarks.pack_levels([4, 5, 6, 7] as Array[int], 3)]:
		check.call(LandmarkBuilder.get_mesh("skyspire", Vector2i(3, 3), 8.0, variant).get_surface_count() > 0, "Towers: the picture builds")
	bus.bulldoze(Rect2i(b, Vector2i.ONE))
	check.call(w.transit.lines.is_empty(), "Towers: pulling a tower down takes its bridge")
