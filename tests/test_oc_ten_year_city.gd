class_name TestOcTenYearCity
extends RefCounted
## A 10-year city on each map type keeps people and money numbers sane.

static func run(assert_fn: Callable) -> void:
	print("--- TestOcTenYearCity ---")

	var scenarios: Variant = _load_json("res://data/scenarios.json")
	assert_fn.call(typeof(scenarios) == TYPE_ARRAY, "scenarios.json is an array")
	var scenario_list: Array = scenarios
	assert_fn.call(scenario_list.size() > 0, "has scenarios")

	var economies_cfg: Variant = _load_json("res://data/tuning.json")
	assert_fn.call(typeof(economies_cfg) == TYPE_DICTIONARY, "tuning.json is a dictionary")
	var econ: Dictionary = economies_cfg.get("economy", {}) as Dictionary
	var bankruptcy_limit: int = int(econ.get("bankruptcy_limit", -100000))

	var tested: int = 0
	var passed: int = 0

	for s_v: Variant in scenario_list:
		var s: Dictionary = s_v as Dictionary
		var seed: int = int(s.get("seed", 42))
		var size: int = int(s.get("map_size", 192))
		var funds: int = int(s.get("start_funds", 50000))

		var world: SimWorld = SimWorld.new(seed, size, size)
		world.milestones.enforce_unlocks = false
		world.terrain.heights.fill(2.0)
		world.funds = funds
		world.milestones.unlock_all()

		# Build a basic road so services can connect.
		var mid: int = size / 2
		world.command_bus.place_road(Vector2i(mid - 20, mid), Vector2i(mid + 20, mid), "road")
		world.command_bus.place_service(Vector2i(mid, mid + 2), "coal_plant")
		world.command_bus.place_service(Vector2i(mid, mid + 4), "water_tower")
		# Zone mixed strips along the road so population can grow and have jobs.
		# Residential on the left, commercial and industrial on the right provide jobs.
		world.command_bus.zone_area(Rect2i(mid - 20, mid - 2, 10, 2), Zones.Type.RESIDENTIAL_LOW)
		world.command_bus.zone_area(Rect2i(mid - 20, mid + 1, 10, 2), Zones.Type.RESIDENTIAL_LOW)
		world.command_bus.zone_area(Rect2i(mid - 10, mid - 2, 20, 2), Zones.Type.RESIDENTIAL_LOW)
		world.command_bus.zone_area(Rect2i(mid - 10, mid + 1, 20, 2), Zones.Type.RESIDENTIAL_LOW)
		world.command_bus.zone_area(Rect2i(mid + 10, mid - 2, 10, 2), Zones.Type.COMMERCIAL_LOW)
		world.command_bus.zone_area(Rect2i(mid + 10, mid + 1, 10, 2), Zones.Type.INDUSTRIAL_LOW)

		# Run 10 years (120 months).
		var months: int = 120
		var min_funds: int = world.funds
		var min_pop: int = 0
		var max_pop: int = 0
		var m: int = 0
		while m < months:
			world.tick(30)
			m += 1
			if world.funds < min_funds:
				min_funds = world.funds
			var pop: int = world.demand_model.pop_total
			if m == 1:
				min_pop = pop
				max_pop = pop
			else:
				if pop < min_pop:
					min_pop = pop
				if pop > max_pop:
					max_pop = pop

		tested += 1
		var ok: bool = true
		if world.funds < bankruptcy_limit:
			ok = false
			print("%s: funds %d below bankruptcy limit %d" % [str(s.get("id", "")), world.funds, bankruptcy_limit])
		if max_pop == 0:
			ok = false
			print("%s: population collapsed to zero" % str(s.get("id", "")))
		if ok:
			passed += 1

	assert_fn.call(tested > 0, "tested %d map types" % tested)
	assert_fn.call(passed == tested, "all %d map types kept people and money sane (%d passed)" % [tested, passed])

	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_oc_ten_year.city"))


## Load a JSON file.
static func _load_json(path: String) -> Variant:
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return null
	var text: String = file.get_as_text()
	file.close()
	return JSON.parse_string(text)
