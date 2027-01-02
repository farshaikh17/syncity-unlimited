class_name FarmReport
extends RefCounted
## A farming town at a glance: farms and what they grow, farm jobs, how much of the harvest is packed, eaten at home or sold,
## what rots for lack of a factory or market, what it earns, and the next thing to build. Everything is read from the systems that
## already run it (LivingFarms, Specialisations with its "food" chain, the budget). A screen shows describe(world):
## {"farms", "farm_tiles", "jobs", "by_crop" {crop name: farms}, "crops" (crates grown a month), "packed", "eaten_here", "sold_out",
##  "rotting", "need" (what the town eats), "fed_share" 0..1, "income" {"farm_land", "food_sales", "total"}, "income_share" 0..1
##  (of the city's monthly income), "problem" String, "next_step" String}.


static func describe(world: SimWorld) -> Dictionary:
	var farms: Array[Dictionary] = LivingFarms.collect_farms(world)
	var by_crop: Dictionary = {}
	var tiles: int = 0
	for f: Dictionary in farms:
		var sz: Vector2i = f["size"] as Vector2i
		tiles += sz.x * sz.y
		var name: String = str(f.get("crop_name", f.get("crop", "crop")))
		by_crop[name] = int(by_crop.get(name, 0)) + 1
	var sp: Specialisations = world.specialisations
	var chain: Dictionary = sp.chain
	var jobs: int = int(world.demand_model.jobs_by_kind.get("farming", 0))
	var c: Dictionary = Specialisations.cfg()
	var need: float = float(world.demand_model.pop_total) * float(c["food_per_person"])
	var crops: float = float(chain.get("crops", 0.0))
	var packed: float = float(chain.get("packed", 0.0))
	var local: float = float(chain.get("food_local", 0.0))
	var stalls_direct: float = float(chain.get("crops_local", 0.0))
	var out: float = float(chain.get("food_out", 0.0))
	var rotting: float = maxf(0.0, crops - packed - stalls_direct)
	var food_sales: float = float(sp.incomes.get("food", 0.0))
	var farm_land: float = float(world.budget.last_farm_income)
	var total: float = farm_land + food_sales
	var all_income: float = float(world.budget.last_tax_income) + farm_land + float(world.budget.last_special_income)
	var problem: String = ""
	if farms.is_empty() and jobs <= 0:
		problem = "There are no farms yet."
	elif rotting > 1.0 and sp.sv_food_capacity(world) <= 0.0:
		problem = "%d crates of crops rot each month: there is no food factory or market." % roundi(rotting)
	elif rotting > 1.0:
		problem = "%d crates a month rot: the factory and market are too small." % roundi(rotting)
	elif packed - local - out > 1.0:
		problem = "%d crates of packed food are left over: a road, depot or rail link to a neighbour would sell them." % roundi(packed - local - out)
	return {"farms": farms.size(), "farm_tiles": tiles, "jobs": jobs, "by_crop": by_crop, "crops": crops, "packed": packed,
		"eaten_here": local + stalls_direct, "sold_out": out, "rotting": rotting, "need": need,
		"fed_share": 1.0 if need <= 0.0 else clampf((local + stalls_direct) / need, 0.0, 1.0),
		"income": {"farm_land": farm_land, "food_sales": food_sales, "total": total},
		"income_share": 0.0 if all_income <= 0.0 else clampf(total / (all_income + food_sales), 0.0, 1.0),
		"problem": problem, "next_step": sp.advice(world, "food")}
