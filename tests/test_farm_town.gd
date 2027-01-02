class_name TestFarmTown
extends RefCounted
## A town of low-density homes, shops, farms and small factories only, no towers: it must grow, employ people on farms and stay in the black.


static func _build() -> SimWorld:
	var w: SimWorld = SimWorld.new(5, 128, 128)
	w.terrain.heights.fill(2.0)
	w.milestones.enforce_unlocks = false
	w.command_bus.place_road(Vector2i(0, 60), Vector2i(127, 60), "road")
	w.command_bus.place_road(Vector2i(60, 0), Vector2i(60, 127), "road")
	for y: int in [40, 50, 70, 80]:
		w.command_bus.place_road(Vector2i(10, y), Vector2i(110, y), "road")
	for x: int in [30, 90]:
		w.command_bus.place_road(Vector2i(x, 40), Vector2i(x, 80), "road")
	for y: int in [41, 46, 51, 56, 61, 66, 71, 76]:
		w.command_bus.zone_area(Rect2i(10, y, 18, 4), Zones.Type.RESIDENTIAL_LOW, false, false)
		w.command_bus.zone_area(Rect2i(64, y, 24, 4), Zones.Type.INDUSTRIAL_LOW, false, false)
	for y: int in [46, 51, 66, 71]:
		w.command_bus.zone_area(Rect2i(34, y, 24, 4), Zones.Type.COMMERCIAL_LOW, false, false)
	w.utilities.place_utility(Vector2i(40, 52), "wind_turbine", w)
	for flag: String in ["unlimited_power", "unlimited_water"]:
		w.cheats.set_flag(w, flag, true)
	return w


static func run(check: Callable) -> void:
	var w: SimWorld = _build()
	var start_funds: int = w.funds
	for i: int in range(720):
		w.tick()
	var d: DemandModel = w.demand_model
	var r: Dictionary = FarmReport.describe(w)
	check.call(d.pop_total >= 250, "Farm town: grows to a real town without towers (%d people)" % d.pop_total)
	check.call(int(r["farms"]) >= 12 and int(r["jobs"]) >= 80, "Farm town: farms carry real work (%d farms, %d farm jobs)" % [r["farms"], r["jobs"]])
	check.call(not w.budget.bankruptcy_triggered and w.budget.months_in_bankruptcy == 0 and w.funds >= start_funds, "Farm town: stays out of debt (funds %d, started %d)" % [w.funds, start_funds])
	check.call(d.blocked_kinds.has("heavy") and float(d.demand_by_kind.get("heavy", 0.0)) <= 0.0, "Farm town: no share of jobs is held for heavy industry that low-density land cannot hold")
	# With a zone for heavy industry the share comes back.
	w.command_bus.zone_area(Rect2i(95, 61, 12, 4), Zones.Type.INDUSTRIAL_MEDIUM, false, false)
	for i: int in range(60):
		w.tick()
	check.call(not d.blocked_kinds.has("heavy"), "Farm town: medium industrial land opens heavy industry again")
