class_name TestFarmReport
extends RefCounted
## The farming town report: crops, packing, selling, rot and income.


static func run(check: Callable) -> void:
	var w: SimWorld = TestMapGrowth._town()
	w.milestones.enforce_unlocks = false
	w.demand_model.jobs_by_kind["farming"] = 60
	w.demand_model.pop_total = 600
	w.specialisations.step_month(w)
	var bare: Dictionary = FarmReport.describe(w)
	check.call(int(bare["jobs"]) == 60 and float(bare["crops"]) > 0.0, "Farms: crops follow farm jobs (%.1f)" % float(bare["crops"]))
	check.call(float(bare["rotting"]) > 0.0 and str(bare["problem"]).contains("rot") and str(bare["problem"]).contains("no food factory"), "Farms: with no factory or market the crops rot, and the report says so")
	check.call(float(bare["packed"]) == 0.0 and float(bare["fed_share"]) == 0.0, "Farms: nothing is packed and nobody is fed")
	check.call(check_place(w, Vector2i(62, 55), "food_plant") and check_place(w, Vector2i(58, 56), "farmers_market"), "Farms: a food factory and a market can be built")
	w.specialisations.step_month(w)
	var fed: Dictionary = FarmReport.describe(w)
	check.call(float(fed["packed"]) > 0.0 and float(fed["rotting"]) < float(bare["rotting"]), "Farms: the factory packs the harvest (%.1f packed)" % float(fed["packed"]))
	check.call(float(fed["income"]["food_sales"]) > 0.0 and float(fed["income"]["total"]) >= float(fed["income"]["food_sales"]), "Farms: selling the food earns money (%.0f)" % float(fed["income"]["food_sales"]))
	check.call(float(fed["fed_share"]) > 0.0 and float(fed["fed_share"]) <= 1.0, "Farms: the town is partly fed by its own farms")
	check.call(not str(fed["next_step"]).is_empty(), "Farms: there is always a next step")
	check.call(float(fed["income_share"]) >= 0.0 and float(fed["income_share"]) <= 1.0, "Farms: the income share is a share")


static func check_place(w: SimWorld, at: Vector2i, id: String) -> bool:
	return w.command_bus.place_service(at, id)
