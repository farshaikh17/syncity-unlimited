extends RefCounted
## Tests for the left-out approved utility, substation, hydro-power, waste, and indoor-farm buildings.

const UTILITY_IDS: Array[String] = [
	"utility_substation",
	"utility_substation_v2",
	"sc41_grid_battery_storage_yard",
	"x6_hydro_dam",
	"sw_03_sewage_works",
	"sw_05_stormwater_station",
	"sw_06_underground_reservoir",
]

const SERVICE_IDS: Array[String] = [
	"sc51_hazardous_waste_depot",
	"sc52_hydroponic_glasshouse_farm",
]


static func run(assert_fn: Callable) -> void:
	ModelDefs.forget()
	var prev_instant: bool = MegaProjects.instant_build
	MegaProjects.instant_build = true

	var world: SimWorld = SimWorld.new(42, 64, 64)
	world.funds = 2000000
	var utilities: UtilitiesSystem = world.utilities
	var services: ServicesSystem = world.services

	for id: String in UTILITY_IDS:
		assert_fn.call(utilities.has_def(id), "%s is a utility definition" % id)
		assert_fn.call(ModelDefs.is_always_open(id), "%s has no unlock requirement" % id)
		var def: Dictionary = utilities.get_def(id)
		var base: String = "res://assets/models/owner/%s/%s" % [str(def.get("folder", "")), str(def.get("model", ""))]
		assert_fn.call(ResourceLoader.exists(base + "_near.glb"), "%s has _near.glb" % id)
		assert_fn.call(ResourceLoader.exists(base + "_mid.glb"), "%s has _mid.glb" % id)
		assert_fn.call(ResourceLoader.exists(base + "_far.glb"), "%s has _far.glb" % id)

	for id: String in SERVICE_IDS:
		assert_fn.call(services.has_def(id), "%s is a service definition" % id)
		assert_fn.call(ModelDefs.is_always_open(id), "%s has no unlock requirement" % id)
		var def: Dictionary = services.get_def(id)
		var base: String = "res://assets/models/owner/%s/%s" % [str(def.get("folder", "")), str(def.get("model", ""))]
		assert_fn.call(ResourceLoader.exists(base + "_near.glb"), "%s has _near.glb" % id)
		assert_fn.call(ResourceLoader.exists(base + "_mid.glb"), "%s has _mid.glb" % id)
		assert_fn.call(ResourceLoader.exists(base + "_far.glb"), "%s has _far.glb" % id)

	assert_fn.call(str(services.get_def("sc51_hazardous_waste_depot").get("category", "")) == "garbage", "hazardous waste depot is a garbage service")
	assert_fn.call(str(services.get_def("sc52_hydroponic_glasshouse_farm").get("category", "")) == "landmark", "hydroponic glasshouse farm is not hydro-power")
	assert_fn.call(bool(utilities.get_def("x6_hydro_dam").get("requires_water", false)), "hydro dam requires water")
	assert_fn.call(str(utilities.get_def("sw_03_sewage_works").get("kind", "")) == "treatment", "sewage works is a treatment plant")

	# Confirm dry-land placement works for substation, battery yard, and water reserve.
	world.terrain.heights.fill(2.0)
	var sub_cost: int = utilities.place_utility(Vector2i(12, 12), "utility_substation", world)
	assert_fn.call(sub_cost > 0, "utility_substation places on land")
	var bat_cost: int = utilities.place_utility(Vector2i(20, 12), "sc41_grid_battery_storage_yard", world)
	assert_fn.call(bat_cost > 0, "sc41_grid_battery_storage_yard places on land")
	var res_cost: int = utilities.place_utility(Vector2i(12, 20), "sw_06_underground_reservoir", world)
	assert_fn.call(res_cost > 0, "sw_06_underground_reservoir places on land")
	var storm_cost: int = utilities.place_utility(Vector2i(20, 20), "sw_05_stormwater_station", world)
	assert_fn.call(storm_cost > 0, "sw_05_stormwater_station places on land")

	# Hydro dam refuses dry land and accepts a shoreline.
	var dry_dam: int = utilities.place_utility(Vector2i(28, 28), "x6_hydro_dam", world)
	assert_fn.call(dry_dam < 0, "x6_hydro_dam refuses dry land")
	for y: int in range(28, 31):
		for x: int in range(10, 22):
			world.terrain.heights[y * (world.terrain.width + 1) + x] = -2.0
	var wet_dam: int = utilities.place_utility(Vector2i(12, 31), "x6_hydro_dam", world)
	assert_fn.call(wet_dam > 0, "x6_hydro_dam places next to water")

	MegaProjects.instant_build = prev_instant
