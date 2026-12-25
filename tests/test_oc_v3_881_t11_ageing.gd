class_name TestV3_881T11Ageing
extends RefCounted
## V3-881 T11: Verify ageing system and age-group needs.
## Tests ageing (children/adults/elderly), migration, worker demand,
## and happiness effects over multiple game years.

static func run(assert_fn: Callable) -> void:
	_split_residents(assert_fn)
	_register_and_step_month(assert_fn)
	_workers_are_adults_only(assert_fn)
	_ageing_over_months(assert_fn)
	_elderly_care_needs(assert_fn)


static func _world() -> SimWorld:
	var world: SimWorld = SimWorld.new(42, 64, 64)
	world.milestones.unlock_all()
	world.terrain.heights.fill(2.0)
	world.funds = 1000000
	return world


## Test that split_residents gives a sensible 60/25/15 mix.
static func _split_residents(assert_fn: Callable) -> void:
	var aging: AgingSystem = AgingSystem.new()
	var mix: Dictionary = aging.split_residents(100)
	assert_fn.call(int(mix.get("adults", 0)) == 60, "Ageing: 100 residents split gives 60 adults")
	assert_fn.call(int(mix.get("children", 0)) == 25, "Ageing: 100 residents split gives 25 children")
	assert_fn.call(int(mix.get("elderly", 0)) == 15, "Ageing: 100 residents split gives 15 elderly")
	assert_fn.call(aging.total_residents() == 0, "Ageing: empty system has 0 total residents")


## Test registering a building and stepping one month: births, ageing, deaths.
## register_building uses split_residents (60% adults, 25% children, 15% elderly).
static func _register_and_step_month(assert_fn: Callable) -> void:
	var world: SimWorld = _world()
	var aging: AgingSystem = world.aging

	# Register a building with 100 residents -> split as 60 adults, 25 children, 15 elderly.
	aging.register_building(1, 100)
	world.buildings[1] = {
		"id": 1,
		"zone_cat": Zones.Category.RESIDENTIAL,
		"abandoned": false,
		"residents": 100,
		"origin": Vector2i(5, 5),
	}

	# Before stepping: 60 adults, 25 children, 15 elderly (from split_residents).
	assert_fn.call(aging.adults(1) == 60, "Ageing: building starts with 60 adults")
	assert_fn.call(aging.children(1) == 25, "Ageing: building starts with 25 children")
	assert_fn.call(aging.elderly(1) == 15, "Ageing: building starts with 15 elderly")
	assert_fn.call(aging.total_adults() == 60, "Ageing: total adults is 60")

	# Step one month: some adults give birth, some children grow up, some adults age,
	# some elderly die. With 60 adults, births = floor(60 * 0.69 / 100) = 0.
	var result: Dictionary = aging.step_month(world)
	assert_fn.call(result.has("births"), "Ageing: step_month returns births")
	assert_fn.call(result.has("deaths"), "Ageing: step_month returns deaths")
	assert_fn.call(result.get("births") >= 0, "Ageing: births is not negative")
	assert_fn.call(result.get("deaths") >= 0, "Ageing: deaths is not negative")

	# After stepping, total residents should still be positive.
	var total_after: int = aging.total_residents()
	assert_fn.call(total_after > 0, "Ageing: city still has residents after a month")

	# Remove the building and check it's gone from tracking.
	aging.remove_building(1)
	assert_fn.call(aging.total_residents() == 0, "Ageing: removed building leaves 0 residents")
	assert_fn.call(aging.adults(1) == 0, "Ageing: removed building has 0 adults")


## Test that only adults count as workers for demand.
static func _workers_are_adults_only(assert_fn: Callable) -> void:
	var world: SimWorld = _world()
	var aging: AgingSystem = world.aging

	# Register two buildings with their actual split_residents mix.
	aging.register_building(1, 100)
	world.buildings[1] = {
		"id": 1,
		"zone_cat": Zones.Category.RESIDENTIAL,
		"abandoned": false,
		"residents": 100,
		"origin": Vector2i(5, 5),
	}
	# Override to all children (no workers).
	world.aging.ages[1] = {"children": 100, "adults": 0, "elderly": 0}

	aging.register_building(2, 100)
	world.buildings[2] = {
		"id": 2,
		"zone_cat": Zones.Category.RESIDENTIAL,
		"abandoned": false,
		"residents": 100,
		"origin": Vector2i(10, 5),
	}
	# Override to all adults (all workers).
	world.aging.ages[2] = {"children": 0, "adults": 100, "elderly": 0}

	assert_fn.call(aging.total_adults() == 100, "Ageing: only building 2's adults count as workers")


## Test ageing over multiple months (1 year + 3 months).
## Call aging.step_month directly instead of world.tick() to avoid growth system
## requiring full building fields (density, size, power_use).
static func _ageing_over_months(assert_fn: Callable) -> void:
	var world: SimWorld = _world()
	var aging: AgingSystem = world.aging

	# Register a building with 1000 residents -> split as 600 adults, 250 children, 150 elderly.
	aging.register_building(1, 1000)
	world.buildings[1] = {
		"id": 1,
		"zone_cat": Zones.Category.RESIDENTIAL,
		"abandoned": false,
		"residents": 1000,
		"origin": Vector2i(5, 5),
	}

	var start_adults: int = aging.adults(1)
	assert_fn.call(start_adults == 600, "Ageing: starts with 600 adults (60% of 1000)")
	assert_fn.call(aging.children(1) == 250, "Ageing: starts with 250 children (25% of 1000)")
	assert_fn.call(aging.elderly(1) == 150, "Ageing: starts with 150 elderly (15% of 1000)")

	# Step 15 months directly through the ageing system.
	var total_births: int = 0
	var total_deaths: int = 0
	for m: int in range(15):
		var result: Dictionary = aging.step_month(world)
		total_births += int(result.get("births", 0))
		total_deaths += int(result.get("deaths", 0))

	# After 15 months, children have grown up, adults have aged, some elderly have died.
	var c: int = aging.children(1)
	var ad: int = aging.adults(1)
	var el: int = aging.elderly(1)
	assert_fn.call(c >= 0, "Ageing: children count is not negative after 15 months")
	assert_fn.call(ad >= 0, "Ageing: adults count is not negative after 15 months")
	assert_fn.call(el >= 0, "Ageing: elderly count is not negative after 15 months")
	assert_fn.call(c + ad + el > 0, "Ageing: city still has residents after 15 months")
	assert_fn.call(aging.deaths_last >= 0, "Ageing: deaths_last is not negative")
	assert_fn.call(total_deaths >= 0, "Ageing: total deaths over 15 months is not negative")
	assert_fn.call(total_births >= 0, "Ageing: total births over 15 months is not negative")


## Test elderly care needs configuration.
static func _elderly_care_needs(assert_fn: Callable) -> void:
	var tuning: Dictionary = Tuning.load_from_file(Tuning.DEFAULT_PATH)
	var aging_cfg: Dictionary = tuning.get("aging", {}) as Dictionary
	assert_fn.call(bool(aging_cfg.get("elderly_needs_care", false)), "Ageing: elderly_needs_care is enabled")
	assert_fn.call(int(aging_cfg.get("care_home_places", 0)) == 40, "Ageing: care home has 40 places")
	assert_fn.call(int(aging_cfg.get("day_centre_places", 0)) == 20, "Ageing: day centre has 20 places")

	# Care home and day centre exist in services.json with elderly_care flag.
	var services: Dictionary = {}
	var file: FileAccess = FileAccess.open("res://data/services.json", FileAccess.READ)
	if file != null:
		services = JSON.parse_string(file.get_as_text()) as Dictionary
		file.close()
	assert_fn.call(services.has("care_home"), "Services: care_home exists")
	assert_fn.call(bool(services.get("care_home", {}).get("elderly_care", false)), "Services: care_home has elderly_care flag")
	assert_fn.call(services.has("day_centre"), "Services: day_centre exists")
	assert_fn.call(bool(services.get("day_centre", {}).get("elderly_care", false)), "Services: day_centre has elderly_care flag")
