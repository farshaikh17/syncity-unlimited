class_name TestEmergencyView
extends RefCounted
## Fire engines, police cars and ambulances drive out from their stations.


static func run(check: Callable) -> void:
	var w: SimWorld = SimWorld.new(5, 128, 128)
	w.terrain.heights.fill(2.0)
	w.cheats.set_flag(w, "unlimited_money", true)
	w.milestones.enforce_unlocks = false
	var bus: CommandBus = w.command_bus
	bus.place_road(Vector2i(10, 40), Vector2i(60, 40), "road")
	check.call(bus.place_service(Vector2i(12, 38), "fire_station") and bus.place_service(Vector2i(20, 38), "police_station"), "Emergency: stations beside a road")
	w.buildings[9001] = {"id": 9001, "origin": Vector2i(40, 38), "size": Vector2i(2, 2), "zone_cat": Zones.Category.RESIDENTIAL, "height_m": 6.0}
	w.fires.burning[9001] = {"days": 0, "arrive": 5, "origin": Vector2i(40, 38), "size": Vector2i(2, 2), "height": 6.0}
	var view: EmergencyView = EmergencyView.new()
	view.setup(w)
	for s_v: Variant in w.services.service_buildings.values():
		var site: Dictionary = s_v as Dictionary
		if str(site["category"]) == "fire":
			site["unfinished"] = true
			check.call(view._nearest_station("fire", Vector2i(40, 40)).x < 0, "Emergency: unfinished station cannot dispatch a fire engine")
			site.erase("unfinished")
			check.call(view._nearest_station("fire", Vector2i(40, 40)).x >= 0, "Emergency: completed station can dispatch")
	view._process(0.1)
	check.call(view.units.has("fire:9001"), "Emergency: an engine leaves for the fire (%s)" % str(view.units.keys()))
	if view.units.has("fire:9001"):
		var node: Node3D = (view.units["fire:9001"] as Dictionary)["node"] as Node3D
		var before: Vector3 = node.position
		view._process(0.5)
		check.call(node.position.x > before.x + 4.0, "Emergency: and drives toward it")
		(w.fires.burning[9001] as Dictionary)["days"] = 5
		view._process(0.1)
		check.call(not view.units.has("fire:9001"), "Emergency: it is parked there once the rules say so")
	for i: int in range(60):
		view._process(1.1)
		if view.units.keys().any(func(k: Variant) -> bool: return str(k).begins_with("police:")):
			break
	check.call(view.units.keys().any(func(k: Variant) -> bool: return str(k).begins_with("police:")), "Emergency: a police car goes on a call")
	w.road_wear.accidents[Vector2i(50, 40)] = 7
	for i: int in range(6):
		view._process(1.1)
	var police: String = "crash:police:(50, 40)"
	var ambulance: String = "crash:health:(50, 40)"
	check.call(view.units.has(police) and not view.units.has(ambulance), "Emergency: police drive to an accident; no hospital, no ambulance")
	for i: int in range(40):
		view._process(1.1)
	check.call(view.units.has(police) and not bool((view.units[police] as Dictionary)["home"]), "Emergency: they stay until the road is clear")
	w.road_wear.accidents.clear()
	view._process(1.1)
	check.call(not view.units.has(police) or bool((view.units[police] as Dictionary)["home"]), "Emergency: then they drive home")
	view.free()
	(w.fires.burning[9001] as Dictionary)["days"] = 5
	var fires: FireView = FireView.new()
	fires.setup(w)
	check.call(fires.get_crew_count() == FireView.CREW, "Emergency: firefighters work at the fire once the engine is there")
	fires.free()
