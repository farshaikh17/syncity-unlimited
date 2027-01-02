extends RefCounted
## Bug Hunt 19/20/23: one operating bill, and no utility output before completion or after damage.

static func run(check: Callable) -> void:
	var processor_only := SimWorld.new(42, 32, 32)
	var mill: Dictionary = _add(processor_only, "steel_mill", 1, Vector2i(8, 8), "finished")
	var bill: int = int(mill["upkeep"])
	check.call(processor_only.utilities.upkeep_for("water") == 0, "Processor is not charged to water")
	var before: int = processor_only.funds
	processor_only.budget.step_month(processor_only)
	check.call(processor_only.budget.last_resource_net == -bill and processor_only.budget.last_utility_upkeep == 0, "Processor bills its listed cost once in resource books")
	check.call(processor_only.funds == before - bill, "Processor-only city loses exactly one upkeep bill")

	for state: String in ["unfinished", "broken", "finished"]:
		var w := SimWorld.new(42, 32, 32)
		w.terrain.heights.fill(2.0)
		var ready: bool = state == "finished"
		var coal: Dictionary = _add(w, "coal_plant", 1, Vector2i(4, 4), state)
		var water: Dictionary = _add(w, "water_tower", 2, Vector2i(8, 4), state)
		_add(w, "water_treatment", 3, Vector2i(12, 4), state)
		_add(w, "sewage_plant", 4, Vector2i(16, 4), state)
		_add(w, "waste_plant", 5, Vector2i(20, 4), state)
		_add(w, "coal_mine", 6, Vector2i(8, 16), state)
		_add(w, "steel_mill", 7, Vector2i(20, 16), state)
		check.call((w.utilities.plant_output(coal, w) > 0) == ready, state + ": coal power only when operational")
		check.call((w.utilities.plant_output(water, w) > 0) == ready, state + ": water supply only when operational")
		check.call((w.utilities.upkeep_for("power") > 0) == ready and (w.utilities.upkeep_for("water") > 0) == ready and (w.utilities.total_upkeep() > 0) == ready, state + ": only operating utilities charge upkeep")
		check.call(w.utilities.sum_flag("cleans") == (1.0 if ready else 0.0), state + ": water treatment only when operational")
		check.call(w.utilities.staffed_flag("cleans_sewage") == (1.0 if ready else 0.0), state + ": sewage treatment only when operational")
		check.call(w.utilities.sum_field("garbage") == (450.0 if ready else 0.0), state + ": waste plant capacity only when operational")
		w.civics.step_environment(w)
		check.call((w.civics.garbage_capacity > 0.0) == ready and (w.civics.sewage_capacity > 0.0) == ready, state + ": civic ledgers reflect real utility capacity")
		w.deposits.paint("coal", Vector2i(8, 16), 3, 150.0)
		w.deposits.stock["coal"] = 100
		w.deposits.stock["ore"] = 100
		w.deposits.settle_month(w)
		check.call((w.deposits.upkeep_last > 0) == ready, state + ": no resource upkeep before operations")
		check.call((int(w.deposits.made_last["coal"]) > 0) == ready and (int(w.deposits.made_last["steel"]) > 0) == ready, state + ": no mining or production before operations")
		check.call((w.deposits.fuel_saved_last > 0 or w.deposits.fuel_bought_last > 0) == ready, state + ": no fuel burned before operations")
		check.call(w.utilities.count_worn_out(w.month_count) == 0, state + ": new construction does not count as age-related wear")


static func _add(w: SimWorld, id: String, uid: int, tile: Vector2i, state: String) -> Dictionary:
	var d: Dictionary = w.utilities.get_def(id)
	var u: Dictionary = {"def_id": id, "id": uid, "kind": d["kind"], "origin": tile, "size": Vector2i(int(d["size"][0]), int(d["size"][1])), "capacity": d["capacity"], "upkeep": d["upkeep"], "built_month": 0}
	if state != "finished":
		u[state] = true
	w.utilities.utility_buildings[uid] = u
	return u
