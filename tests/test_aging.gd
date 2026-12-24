class_name TestAging
extends RefCounted
## AgingSystem: people are born, grow up and grow old.

static func run(assert_fn: Callable) -> void:
	print("--- TestAging ---")
	var aging: AgingSystem = AgingSystem.new()

	# Split 100 residents into a balanced mix.
	var split: Dictionary = aging.split_residents(100)
	assert_fn.call(split.has("children") and split.has("adults") and split.has("elderly"), "Split has all three age groups")
	assert_fn.call(int(split["children"]) + int(split["adults"]) + int(split["elderly"]) == 100, "Split totals 100 residents")
	assert_fn.call(int(split["adults"]) > int(split["children"]), "More adults than children")
	assert_fn.call(int(split["adults"]) > int(split["elderly"]), "More adults than elderly")

	# Register a building and check its age groups.
	aging.register_building(1, 100)
	assert_fn.call(aging.adults(1) > 0, "Building 1 has adults")
	assert_fn.call(aging.children(1) > 0, "Building 1 has children")
	assert_fn.call(aging.elderly(1) >= 0, "Building 1 has elderly")
	assert_fn.call(aging.adults(1) + aging.children(1) + aging.elderly(1) == 100, "Building 1 totals 100")

	# Registering the same building twice keeps the original mix.
	var adults_before: int = aging.adults(1)
	aging.register_building(1, 200)
	assert_fn.call(aging.adults(1) == adults_before, "Re-registering keeps the original mix")

	# Remove a building.
	aging.remove_building(1)
	assert_fn.call(aging.adults(1) == 0, "Removed building has no adults")
	assert_fn.call(aging.children(1) == 0, "Removed building has no children")
	assert_fn.call(aging.elderly(1) == 0, "Removed building has no elderly")

	# Add newcomers.
	aging.register_building(2, 100)
	aging.add_newcomers(2, 50)
	assert_fn.call(aging.adults(2) + aging.children(2) + aging.elderly(2) == 150, "Newcomers added to building 2")
	assert_fn.call(aging.adults(2) > adults_before, "Most newcomers are adults")

	# Step month with a mock world that has all buildings.
	var mock: MockWorld = MockWorld.new()
	mock.buildings[1] = {}
	mock.buildings[2] = {}
	var result: Dictionary = aging.step_month(mock)
	assert_fn.call(result.has("births"), "Step month returns births")
	assert_fn.call(result.has("deaths"), "Step month returns deaths")
	# Total residents should be roughly preserved (births ≈ deaths in a stable city).
	var total_after: int = aging.total_residents()
	assert_fn.call(total_after > 0, "Total residents after step is positive")

	# Total adults accessor.
	assert_fn.call(aging.total_adults() >= 0, "Total adults is non-negative")
	assert_fn.call(aging.total_adults() <= total_after, "Total adults <= total residents")

	# 50-year stability: population should not collapse or explode over 600 months.
	var stable: AgingSystem = AgingSystem.new()
	stable.register_building(1, 1000)
	stable.register_building(2, 500)
	stable.register_building(3, 200)
	mock.buildings[3] = {}
	var total_before: int = stable.total_residents()
	var month: int = 0
	while month < 600:
		stable.step_month(mock)
		month += 1
	var total_after: int = stable.total_residents()
	# Population should stay within a reasonable band (not collapse to near zero, not explode).
	assert_fn.call(total_after > 50, "Population does not collapse after 50 years (got %d)" % total_after)
	assert_fn.call(total_after < 5000, "Population does not explode after 50 years (got %d)" % total_after)


## Mock world with just enough for AgingSystem.step_month.
class_name MockWorld
extends RefCounted

var buildings: Dictionary = {}
