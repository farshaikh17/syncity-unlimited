class_name TestMegaProjects
extends RefCounted
## Mega projects (V3-215): a site, then stages paid for and built over years; nothing works until the last one is done.


static func _place(w: SimWorld, id: String) -> bool:
	for y: int in range(2, w.height - 8):
		for x: int in range(2, w.width - 8):
			if w.get_placement_problem(id, Vector2i(x, y)).is_empty():
				return w.command_bus.place_service(Vector2i(x, y), id)
	return false


static func run(check: Callable) -> void:
	_models(check)
	var w: SimWorld = TestMapGrowth._town()
	w.funds = 100000000
	w.milestones.enforce_unlocks = true
	check.call(MegaProjects.site_problem(w, "sky_tether").contains("50000"), "Mega projects: the Sky Tether needs a big city")
	w.milestones.enforce_unlocks = false
	check.call(MegaProjects.ids(w).size() == 4, "Mega projects: four of them (the Skyspire Mega Tower joined the other three)")
	check.call(not w.command_bus.start_stage("sky_tether"), "Mega projects: no stage without a site")
	check.call(_place(w, "sky_tether"), "Mega projects: the site can be placed")
	var site: Dictionary = MegaProjects.site(w, "sky_tether")
	check.call(site.has("unfinished") and w.services.sum_bonus("attraction") == 0.0 and int(site["upkeep"]) == 0, "Mega projects: a site does nothing and costs nothing to keep")
	var before: int = w.funds
	check.call(w.command_bus.start_stage("sky_tether") and w.funds == before - 1500000, "Mega projects: the first stage is paid for")
	check.call(not w.command_bus.start_stage("sky_tether"), "Mega projects: one stage at a time")
	for i: int in range(12):
		MegaProjects.step_month(w)
	check.call(int(site["stage"]) == 1 and int(site["months_left"]) == 0, "Mega projects: the stage is built in a year")
	var again: SimWorld = SaveLoad.load_from_dict(SaveLoad.save_to_dict(w))
	check.call(int(MegaProjects.site(again, "sky_tether").get("stage", 0)) == 1, "Mega projects: progress is saved")
	var months: int = 0
	while site.has("unfinished") and months < 100:
		if int(site["months_left"]) == 0:
			w.command_bus.start_stage("sky_tether")
		MegaProjects.step_month(w)
		months += 1
	check.call(MegaProjects.finished(w, "sky_tether") and months == 54, "Mega projects: finished after the other stages (%d months)" % months)
	check.call(MegaProjects.step_month(w) == 60000 and w.services.sum_bonus("attraction") == 300.0 and int(site["upkeep"]) == 9000, "Mega projects: finished, it earns, draws visitors and costs upkeep")

	# A shared project is built once in a region, and the other cities profit.
	var region: RegionMap = RegionMap.new()
	region.generate(7)
	w.wide.plot_id = 0
	region.record_world(w, "user://none.city")
	check.call(int(region.mega.get("sky_tether", -1)) == 0, "Mega projects: the region knows who built it")
	var other: SimWorld = TestMapGrowth._town()
	other.wide.plot_id = 1
	region.apply_to_world(other)
	check.call(MegaProjects.elsewhere(other, "sky_tether") and MegaProjects.shared_attraction(other) == 150.0, "Mega projects: another city profits")
	check.call(MegaProjects.site_problem(other, "sky_tether").contains("already"), "Mega projects: and can't build it twice")
	var back: RegionMap = RegionMap.new()
	back.from_dict(region.to_dict())
	check.call(back.mega == region.mega, "Mega projects: the region saves it")
	check.call(region.plots.any(func(q: Dictionary) -> bool: return str(q["status"]) == "town") and other.wide.region_towns > 0, "Mega projects: there are towns to help pay")
	_place(other, "glass_gardens")
	other.funds = 10000000
	check.call(MegaProjects.price(other, "glass_gardens") == 600000, "Mega projects: the towns pay nothing for a city's own project")
	other.wide.region_projects = []
	_place(other, "sky_tether")
	check.call(MegaProjects.price(other, "sky_tether") == 1125000, "Mega projects: the towns pay a quarter of a shared one")
	w.command_bus.bulldoze(Rect2i(site["origin"] as Vector2i, Vector2i.ONE))
	region.record_world(w, "user://none.city")
	check.call(not region.mega.has("sky_tether"), "Mega projects: bulldozed, the region forgets it")


## Every finished stage adds to the model, so the player sees the project go up.
static func _models(check: Callable) -> void:
	for row: Array in [["sky_tether", 6, 4], ["mind_campus", 5, 3], ["glass_gardens", 5, 3]]:
		var tops: Array[float] = []
		for stage: int in range(int(row[2]) + 1):
			var mesh: ArrayMesh = LandmarkBuilder.get_mesh(str(row[0]), Vector2i(int(row[1]), int(row[1])), 8.0, stage)
			tops.append(mesh.get_aabb().end.y)
		check.call(tops[-1] > 12.0, "Mega projects: the finished %s is modelled (%.0f m high)" % [row[0], tops[-1]])

