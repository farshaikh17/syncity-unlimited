class_name TestUpgrades
extends RefCounted
## Upgrades for the buildings that had none.


static func run(check: Callable) -> void:
	for id: String in ["airport", "seaport", "trade_depot", "food_plant", "chip_factory", "steel_mill", "plastics_plant", "electronics_factory", "research_institute",
			"stadium", "museum", "park", "plaza", "sports_field", "large_park", "city_hall", "council_homes", "fusion_plant", "water_treatment"]:
		check.call(not Extensions.options_for(id).is_empty(), "Upgrades: %s has one" % id)
	var w: SimWorld = SimWorld.new(5, 128, 128)
	w.terrain.heights.fill(2.0)
	w.cheats.set_flag(w, "unlimited_money", true)
	w.milestones.enforce_unlocks = false
	w.command_bus.place_road(Vector2i(0, 40), Vector2i(127, 40), "road")
	var at: Vector2i = Vector2i(20, 37)
	check.call(w.command_bus.place_service(at, "stadium") or w.command_bus.place_service(Vector2i(20, 36), "stadium"), "Upgrades: a stadium")
	var here: Vector2i = at
	var attraction: float = w.services.sum_bonus("attraction")
	check.call(w.command_bus.extend(here, "stand") and w.command_bus.extend(here, "stadium_roof"), "Upgrades: stand and roof are built")
	check.call(w.services.sum_bonus("attraction") > attraction, "Upgrades: more visitors")
	var park: Vector2i = Vector2i(60, 39)
	w.command_bus.place_service(park, "park")
	w.services.recompute(w)
	var before: float = w.park_layer.get_value(park.x, park.y)
	w.command_bus.extend(park, "fountain")
	w.services.recompute(w)
	check.call(w.park_layer.get_value(park.x, park.y) > before, "Upgrades: a fountain raises the land around (%.0f to %.0f)" % [before, w.park_layer.get_value(park.x, park.y)])
	for def: Dictionary in Extensions.defs().values():
		if not bool(def.get("stack", false)):
			var st: ArrayMesh = LandmarkBuilder.get_mesh(str(def["id"]), Vector2i.ONE, 8.0)
			check.call(st.get_surface_count() > 0, "Upgrades: %s has a shape" % str(def["id"]))
