class_name TestResponseReport
extends RefCounted
## How fast help arrives by road, and what a late or missing fire engine costs.


static func _a_home(w: SimWorld) -> int:
	for id_v: Variant in w.buildings.keys():
		if int((w.buildings[id_v] as Dictionary)["zone_cat"]) == Zones.Category.RESIDENTIAL:
			return int(id_v)
	return -1


static func run(check: Callable) -> void:
	var w: SimWorld = TestMapGrowth._town()
	w.options.fires = true
	var home: int = _a_home(w)
	check.call(home >= 0, "Response: the test town has homes")
	var rows: Array = ResponseReport.describe(w)["rows"]
	var fire: Dictionary = rows[1] as Dictionary
	check.call(str(fire["kind"]) == "fire" and int(fire["stations"]) == 0 and str((fire["reasons"] as Array)[0]).contains("no fire station"), "Response: no station is reported as such")
	# A fire with no station at all burns the building down and says why.
	w.fires.ignite(w, home)
	for d: int in range(16):
		w.fires.step_day(w)
	check.call(w.fires.incidents.size() >= 1 and str(w.fires.incidents.back()["outcome"]) == "lost", "Response: without a station the building is lost")
	check.call(bool(w.fires.incidents.back()["late"]) and not str(w.fires.incidents.back()["why"]).is_empty(), "Response: the record says help was late and why")
	# With a station beside the road, help is found and timed.
	var w2: SimWorld = TestMapGrowth._town()
	w2.options.fires = true
	# The town helper enables unlimited money for placement; disable it so this billing assertion tests real cash.
	w2.cheats.set_flag(w2, "unlimited_money", false)
	w2.milestones.enforce_unlocks = false
	check.call(w2.command_bus.place_service(Vector2i(70, 58), "fire_station"), "Response: the station can be placed")
	var home2: int = _a_home(w2)
	var origin: Vector2i = (w2.buildings[home2] as Dictionary)["origin"] as Vector2i
	var near: Dictionary = ResponseReport.nearest(w2, "fire", origin)
	check.call(int(near["station"]) >= 0 and float(near["minutes"]) > 0.0 and float(near["minutes"]) < 1000.0, "Response: the station reaches the home (%.2f minutes)" % float(near["minutes"]))
	check.call(float(near["free_minutes"]) <= float(near["minutes"]) + 0.01, "Response: empty roads are never slower")
	var r2: Dictionary = (ResponseReport.describe(w2)["rows"] as Array)[1] as Dictionary
	check.call(int(r2["stations"]) == 1 and float(r2["average_minutes"]) > 0.0, "Response: the report gives the average wait")
	# Stations at the same road door are not active until construction finishes.
	var station: Dictionary = w2.services.service_buildings[int(near["station"])] as Dictionary
	var original_category: String = str(station["category"])
	for category: String in ["fire", "police", "health"]:
		station["category"] = category
		station["unfinished"] = true
		check.call(ResponseReport.stations_of(w2, category).all(func(row: Dictionary) -> bool: return int(row["id"]) != int(near["station"])), "Unfinished %s station is not counted as a responder" % category)
		station.erase("unfinished")
		check.call(ResponseReport.stations_of(w2, category).any(func(row: Dictionary) -> bool: return int(row["id"]) == int(near["station"])), "Operational %s station is counted as a responder" % category)
	station["category"] = original_category
	# A late engine still saves the building, but the city pays. The test town starts with unlimited money on, and unlimited
	# money pays no fire bill (tests/test_budget.gd), so turn it off to see the real bill.
	w2.cheats.unlimited_money = false
	w2.fires.ignite(w2, home2)
	var size: Vector2i = (w2.buildings[home2] as Dictionary)["size"] as Vector2i
	(w2.fires.burning[home2] as Dictionary)["arrive"] = 5
	var funds: int = w2.funds
	for d: int in range(10):
		w2.fires.step_day(w2)
	var inc: Dictionary = w2.fires.incidents.back()
	check.call(str(inc["outcome"]) == "saved" and bool(inc["late"]) and int(inc["bill"]) == size.x * size.y * 5 * FireSystem.LATE_BILL_PER_TILE_DAY, "Response: a late rescue costs repairs (%d)" % int(inc["bill"]))
	check.call(w2.funds <= funds - int(inc["bill"]) + 1_000_000, "Response: the bill is charged")
	run_accidents(check)
	# Saved and reloaded.
	var again: SimWorld = SaveLoad.load_from_dict(SaveLoad.save_to_dict(w2))
	check.call(again.fires.incidents.size() == w2.fires.incidents.size() and str(again.fires.incidents.back()["outcome"]) == "saved", "Response: the fire record is saved")


## Road accidents: police and ambulances that cannot come have a price.
static func run_accidents(check: Callable) -> void:
	var w: SimWorld = TestMapGrowth._town()
	var tile: Vector2i = Vector2i(60, 30)
	check.call(w.road_graph.has_road(tile), "Accidents: the test tile is on a road")
	w.road_wear.accidents[tile] = 7
	var funds: int = w.funds
	w.road_wear._respond(w, tile)
	var inc: Dictionary = w.road_wear.incidents.back()
	check.call(int(inc["extra_days"]) == 3 and int(w.road_wear.accidents[tile]) == 10, "Accidents: no police means the road stays blocked 3 days longer")
	check.call(int(inc["injuries"]) == 3 and int(inc["bill"]) == 3 * RoadWear.INJURY_COST and w.funds == funds - int(inc["bill"]), "Accidents: no ambulance means people are hurt and the city pays")
	check.call(str(inc["why"]).contains("No police") and str(inc["why"]).contains("No ambulance"), "Accidents: the record says why")
	var w2: SimWorld = TestMapGrowth._town()
	w2.milestones.enforce_unlocks = false
	w2.command_bus.place_service(Vector2i(62, 58), "police_station")
	w2.command_bus.place_service(Vector2i(58, 57), "health_clinic")
	w2.road_wear.accidents[tile] = 7
	w2.road_wear._respond(w2, tile)
	var ok: Dictionary = w2.road_wear.incidents.back()
	check.call(int(ok["extra_days"]) < 3 and int(ok["injuries"]) == 0, "Accidents: with stations close by there is little delay and nobody is hurt (%s)" % str(ok))
	var again: SimWorld = SaveLoad.load_from_dict(SaveLoad.save_to_dict(w))
	check.call(again.road_wear.incidents.size() == 1, "Accidents: the record is saved")
