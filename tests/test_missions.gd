class_name TestMissions
extends RefCounted
## Optional missions with rewards (V3-404).


static func run(check: Callable) -> void:
	var w: SimWorld = TestMapGrowth._town()
	w.demand_model.pop_total = 1200
	var m: CityMissions = w.missions
	var known: bool = true
	for d: Dictionary in CityMissions.all():
		for g_v: Variant in (d["goals"] as Array):
			var stat: String = str((g_v as Dictionary)["stat"])
			known = known and (not stat.begins_with("service:") or w.services.has_def(stat.trim_prefix("service:")))
	check.call(CityMissions.all().size() >= 8 and known, "Missions: every building asked for exists")
	check.call(m.offered(w).size() == CityMissions.SHOWN, "Missions: three are offered")
	check.call(w.command_bus.mission("green_streets") and not w.command_bus.mission("school_days"), "Missions: one at a time")
	var funds: int = w.funds
	m.step_month(w)
	check.call(m.active == "green_streets" and w.funds == funds, "Missions: nothing is paid before it is done")
	for x: int in [10, 14, 18]:
		w.command_bus.place_service(Vector2i(x, 59), "park")
	m.step_month(w)
	check.call(m.active == "" and m.done == (["green_streets"] as Array[String]) and w.funds > funds, "Missions: done pays the prize (%d)" % m.last_prize)
	check.call(w.command_bus.mission("school_days"), "Missions: the next can be taken")
	var path: String = "user://test_missions.city"
	SaveLoad.save_to_file(w, path)
	var back: SimWorld = SaveLoad.load_from_file(path)
	DirAccess.remove_absolute(path)
	check.call(back.missions.active == "school_days" and back.missions.done == m.done, "Missions: kept when saved")
	m.started = w.month_count - 36
	m.step_month(w)
	check.call(m.active == "" and m.last_prize == 0 and m.done.size() == 1, "Missions: running out of time costs nothing")
