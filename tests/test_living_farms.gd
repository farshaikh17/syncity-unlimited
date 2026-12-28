class_name TestLivingFarms
extends RefCounted
## Headless tests for Job 4: Living farms (5 seasonal stages, MultiMesh fields + LOD,
## slow-moving tractor in working months, pause/speed control, modest farm earnings,
## and capped nearby shop bonus).


static func _make_world() -> SimWorld:
	var w: SimWorld = SimWorld.new(42, 32, 32)
	w.terrain.heights.fill(2.0)
	return w


static func _add_farm_estate(w: SimWorld, origin: Vector2i) -> void:
	var id: int = w.utilities.utility_buildings.size() + 1
	w.utilities.utility_buildings[id] = {
		"id": id,
		"def_id": "farm_estate",
		"kind": "resource",
		"upkeep": 50,
		"origin": origin,
		"size": Vector2i(3, 3),
	}


static func run(assert_fn: Callable) -> void:
	# 1. Five seasonal stages and working months.
	assert_fn.call(LivingFarms.stage_for_month(0) == LivingFarms.Stage.BARE, "Jan is bare")
	assert_fn.call(LivingFarms.stage_for_month(1) == LivingFarms.Stage.BARE, "Feb is bare")
	assert_fn.call(LivingFarms.stage_for_month(2) == LivingFarms.Stage.SOWN, "Mar is sown")
	assert_fn.call(LivingFarms.stage_for_month(3) == LivingFarms.Stage.SOWN, "Apr is sown")
	assert_fn.call(LivingFarms.stage_for_month(5) == LivingFarms.Stage.GREEN, "Jun is green")
	assert_fn.call(LivingFarms.stage_for_month(7) == LivingFarms.Stage.RIPE, "Aug is ripe")
	assert_fn.call(LivingFarms.stage_for_month(9) == LivingFarms.Stage.HARVESTED, "Oct is harvested")
	assert_fn.call(LivingFarms.stage_for_month(11) == LivingFarms.Stage.BARE, "Dec is bare")

	assert_fn.call(not LivingFarms.is_working_month(0), "Jan is not a working month")
	assert_fn.call(LivingFarms.is_working_month(3), "Apr is a working month")
	assert_fn.call(LivingFarms.is_working_month(6), "Jul is a working month")
	assert_fn.call(LivingFarms.is_working_month(9), "Oct is a working month")
	assert_fn.call(not LivingFarms.is_working_month(10), "Nov is not a working month")
	assert_fn.call(not LivingFarms.is_working_month(11), "Dec is not a working month")

	# 2. Modest farm earnings and capped nearby shop bonus.
	var w: SimWorld = _make_world()
	assert_fn.call(LivingFarms.monthly_income(w) == 0, "City with no farms earns 0 farm income")

	DesirabilitySystem.step_month(w)
	var base_dc: float = w.desirability_c_layer.get_value(16, 16)

	_add_farm_estate(w, Vector2i(10, 14))
	w.month_count = 7 # Aug (ripe)
	var ripe_income: int = LivingFarms.monthly_income(w)
	assert_fn.call(ripe_income > 0, "Active farm earns a modest positive monthly income (%d)" % ripe_income)

	w.month_count = 0 # Jan (bare)
	var winter_income: int = LivingFarms.monthly_income(w)
	assert_fn.call(winter_income > 0 and winter_income < ripe_income, "Ripe months earn more than bare winter months (%d > %d)" % [ripe_income, winter_income])

	var report: Dictionary = w.budget.step_month(w)
	assert_fn.call(int(report.get("farm_income", 0)) == winter_income, "Budget step_month reports farm_income")
	assert_fn.call(w.budget.last_farm_income == winter_income, "Budget stores last_farm_income")

	DesirabilitySystem.step_month(w)
	var near_dc: float = w.desirability_c_layer.get_value(16, 16)
	var far_bonus: float = LivingFarms.shop_bonus_at(w, 30, 30)
	assert_fn.call(near_dc > base_dc, "Shops near a farm gain a small desirability bonus (%.2f > %.2f)" % [near_dc, base_dc])
	assert_fn.call(far_bonus == 0.0, "Shops far from farms get no bonus")

	_add_farm_estate(w, Vector2i(14, 10))
	_add_farm_estate(w, Vector2i(18, 14))
	_add_farm_estate(w, Vector2i(14, 18))
	var cap: float = float((w.tuning.get("living_farms", {}) as Dictionary).get("shop_bonus_cap", 12.0))
	var stacked_bonus: float = LivingFarms.shop_bonus_at(w, 16, 16)
	assert_fn.call(stacked_bonus <= cap + 0.001, "Nearby shop bonus stays capped when stacking farms (%.2f <= %.2f)" % [stacked_bonus, cap])

	# Empty maps should not schedule a tractor tick or submit an idle MultiMesh update every frame.
	var empty: SimWorld = _make_world()
	empty.month_count = 5
	var idle_view: FarmView = FarmView.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(idle_view)
	idle_view.setup(empty)
	assert_fn.call(not idle_view.is_processing(), "Empty city does not process farm animation")
	_add_farm_estate(empty, Vector2i(10, 10))
	idle_view.rebuild()
	assert_fn.call(idle_view.is_processing(), "Adding a farm in a working month resumes animation")
	empty.month_count = 0
	idle_view.rebuild()
	assert_fn.call(not idle_view.is_processing(), "Winter farm does not process inactive tractor animation")
	empty.month_count = 5
	idle_view.rebuild()
	assert_fn.call(idle_view.is_processing(), "Next working season resumes tractor animation")
	empty.utilities.utility_buildings.clear()
	idle_view.rebuild()
	assert_fn.call(not idle_view.is_processing(), "Removing the last farm stops tractor animation")
	idle_view.free()

	# 3. FarmView grouped MultiMesh fields, far-away LOD simplification, and tractor pause/speed control.
	var vw: SimWorld = _make_world()
	_add_farm_estate(vw, Vector2i(10, 10))
	vw.month_count = 5 # Jun (green, working month)

	var view: FarmView = FarmView.new()
	view.setup(vw)

	assert_fn.call(view.get_current_stage() == LivingFarms.Stage.GREEN, "FarmView reflects June as GREEN")
	assert_fn.call(view.field_base.get_instance_total() == 9, "3x3 farm populates 9 grouped MultiMesh field tiles")
	assert_fn.call(view.crop_rows.get_instance_total() == 9, "3x3 farm populates 9 grouped MultiMesh crop-row tiles")
	assert_fn.call(view.crop_rows.range_end < view.field_base.range_end, "Crop detail LOD drops off closer than base fields")
	assert_fn.call(view.tractor_mm.visibility_range_end < view.field_base.range_end, "Tractor MultiMesh hides far away")

	var pos_start: Array[Vector3] = view.get_tractor_positions()
	assert_fn.call(pos_start.size() == 1, "Working month shows 1 tractor for 1 farm")

	# Pause stops the tractor.
	view.animation_speed = 0.0
	view.advance(2.0)
	var pos_paused: Array[Vector3] = view.get_tractor_positions()
	assert_fn.call(pos_paused.size() == 1 and pos_paused[0].distance_to(pos_start[0]) < 0.0001, "Pause (speed 0) stops the tractor")

	# 1x moves slowly; 4x moves faster.
	view.animation_speed = 1.0
	view.advance(1.0)
	var pos_1x: Array[Vector3] = view.get_tractor_positions()
	var d_1x: float = pos_1x[0].distance_to(pos_start[0])
	assert_fn.call(d_1x > 0.5, "Tractor moves slowly in working months at 1x speed (%.2fm)" % d_1x)

	view.animation_speed = 4.0
	view.advance(1.0)
	var pos_4x: Array[Vector3] = view.get_tractor_positions()
	var d_4x: float = pos_4x[0].distance_to(pos_1x[0])
	assert_fn.call(d_4x > d_1x * 2.5, "4x game speed moves the tractor faster than 1x (%.2fm vs %.2fm)" % [d_4x, d_1x])

	# Non-working month hides tractor and updates field stage.
	vw.month_count = 0 # Jan (bare, non-working)
	view.rebuild()
	assert_fn.call(view.get_current_stage() == LivingFarms.Stage.BARE, "FarmView updates stage to BARE in January")
	assert_fn.call(view.get_tractor_positions().is_empty(), "Tractor is inactive in non-working winter months")

	view.free()
