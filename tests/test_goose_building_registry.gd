class_name TestGooseBuildingRegistry
extends RefCounted
## Tests for sim/building_registry.gd: get_def, find_best_match, _parse_zone_cat.

static func run(assert_fn: Callable) -> void:
	var registry: BuildingRegistry = BuildingRegistry.new()

	# get_def returns a non-empty dictionary for a known building id.
	var def: Dictionary = registry.get_def("res_l_t1_1x1")
	assert_fn.call(not def.is_empty() and str(def.get("id")) == "res_l_t1_1x1", "BuildingRegistry: get_def('res_l_t1_1x1') returns its definition")

	# get_def returns an empty dictionary for an unknown id.
	var missing: Dictionary = registry.get_def("does_not_exist")
	assert_fn.call(missing.is_empty(), "BuildingRegistry: get_def('does_not_exist') returns empty")

	# find_best_match finds a residential building: zone_cat=1, density=1, tier=1, max_size (2,2).
	var match: Dictionary = registry.find_best_match(Zones.Category.RESIDENTIAL, 1, 1, Vector2i(2, 2))
	assert_fn.call(not match.is_empty() and str(match.get("id")) == "res_l_t1_2x2", "BuildingRegistry: find_best_match residential density1 tier1 max (2,2) returns Family House")

	# find_best_match with max_size too small for the best match falls back to a smaller one.
	var small: Dictionary = registry.find_best_match(Zones.Category.RESIDENTIAL, 1, 1, Vector2i(1, 1))
	assert_fn.call(not small.is_empty() and str(small.get("id")) == "res_l_t1_1x1", "BuildingRegistry: find_best_match residential max (1,1) returns Cottage")

	# find_best_match with no match at all returns an empty dictionary (refused).
	var none: Dictionary = registry.find_best_match(Zones.Category.RESIDENTIAL, 1, 1, Vector2i(0, 0))
	assert_fn.call(none.is_empty(), "BuildingRegistry: find_best_match residential max (0,0) returns empty")

	# _parse_zone_cat maps zone strings to Zones.Category values.
	assert_fn.call(BuildingRegistry._parse_zone_cat("residential") == Zones.Category.RESIDENTIAL, "BuildingRegistry: _parse_zone_cat('residential') is RESIDENTIAL (1)")
	assert_fn.call(BuildingRegistry._parse_zone_cat("commercial") == Zones.Category.COMMERCIAL, "BuildingRegistry: _parse_zone_cat('commercial') is COMMERCIAL (2)")
	assert_fn.call(BuildingRegistry._parse_zone_cat("industrial") == Zones.Category.INDUSTRIAL, "BuildingRegistry: _parse_zone_cat('industrial') is INDUSTRIAL (3)")
	assert_fn.call(BuildingRegistry._parse_zone_cat("") == Zones.Category.NONE, "BuildingRegistry: _parse_zone_cat('') is NONE (0)")
	assert_fn.call(BuildingRegistry._parse_zone_cat("garbage") == Zones.Category.NONE, "BuildingRegistry: _parse_zone_cat('garbage') is NONE (0)")

	# find_best_match respects max_stage: tier 8 building is excluded when max_stage is lower.
	var stage_limited: Dictionary = registry.find_best_match(Zones.Category.RESIDENTIAL, 3, 3, Vector2i(4, 4), null, "", 7)
	assert_fn.call(stage_limited.is_empty() or int(stage_limited.get("stage", 99)) <= 7, "BuildingRegistry: find_best_match respects max_stage=7")

