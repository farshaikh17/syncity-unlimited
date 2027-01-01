extends SceneTree
func _t(label: String, f: Callable) -> void:
	var t0: int = Time.get_ticks_usec()
	f.call()
	var ms: float = float(Time.get_ticks_usec() - t0) / 1000.0
	if ms > 0.0:
		print("%s %.1f ms" % [label, ms])
func _init() -> void:
	var w: SimWorld = SaveLoad.load_from_file(OS.get_cmdline_user_args()[0])
	w.tick(45)
	var b: BudgetSystem = w.budget
	_t("full1", func() -> void: b.step_month(w, true))
	_t("full2", func() -> void: b.step_month(w, true))
	_t("dept", func() -> void:
		for d: String in BudgetSystem.DEPARTMENTS: b.department_cost(w, d))
	_t("policies", func() -> void: w.policies.monthly_cost(w.demand_model.pop_total))
	_t("districts", func() -> void: w.wide.districts.monthly_policy_cost())
	_t("neighbours.settle", func() -> void: w.neighbours.settle_month(w))
	_t("housing.next_door", func() -> void: w.housing.next_door_bill(w))
	_t("resources", func() -> void: w.wide.resources.settle_month(w))
	_t("transit", func() -> void: w.transit.step_month(w))
	_t("tolls", func() -> void: Tolls.month_income(w))
	_t("road_wear", func() -> void: w.road_wear.step_month(w))
	_t("special", func() -> void: w.specialisations.step_month(w))
	_t("farms", func() -> void: LivingFarms.monthly_income(w))
	_t("freight", func() -> void: Freight.monthly_income(w))
	_t("mega", func() -> void: MegaProjects.step_month(w))
	_t("lending", func() -> void: w.lending.step_month(w))
	_t("heritage", func() -> void: w.heritage.step_month(w))
	_t("heritage totals", func() -> void: w.heritage.get_city_totals())
	_t("stamp", func() -> void: w.policies.settle_stamp_duty())
	_t("trouble", func() -> void: b._step_trouble(w, -100000, 12))
	quit()
