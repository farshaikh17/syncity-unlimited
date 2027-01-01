extends RefCounted
## Tests for left-out approved cemeteries, memorial grounds, coach transit, and zoned models (Batch 4).

const CEMETERY_SERVICE_IDS: Array[String] = [
	"cem_01_classic_lawn",
	"cem_02_victorian_garden",
	"cem_03_memorial_park",
	"cem_04_columbarium_wall",
	"cem_05_forest_burial",
	"cem_06_modern_chapel",
	"v15_cemetery_coastal_chapel",
	"v15_cemetery_garden_meadow",
	"v15_cemetery_memorial_columbarium",
	"sc48_intercity_coach_terminal",
]

const ZONED_MODEL_INFOS: Array[Dictionary] = [
	{"id": "sc10_precision_parts_factory", "folder": "industry", "type": "industry", "density": 2, "wealth": 3},
	{"id": "sc9_ironworks_foundry_plant", "folder": "industry", "type": "industry", "density": 3, "wealth": 1},
	{"id": "sc47_skyview_residential_tower", "folder": "homes", "type": "homes", "density": 3, "wealth": 2},
]


static func run(assert_fn: Callable) -> void:
	ModelDefs.forget()
	var prev_instant: bool = MegaProjects.instant_build
	MegaProjects.instant_build = true

	var world: SimWorld = SimWorld.new(42, 64, 64)
	world.funds = 10000000
	var services: ServicesSystem = world.services

	# 1. Verify service definitions, open status, and GLB files
	for id: String in CEMETERY_SERVICE_IDS:
		assert_fn.call(services.has_def(id), "%s is a registered service definition" % id)
		assert_fn.call(ModelDefs.is_always_open(id), "%s has no unlock requirement" % id)
		var def: Dictionary = services.get_def(id)
		var base: String = "res://assets/models/owner/%s/%s" % [str(def.get("folder", "")), str(def.get("model", ""))]
		assert_fn.call(ResourceLoader.exists(base + "_near.glb"), "%s has _near.glb" % id)
		assert_fn.call(ResourceLoader.exists(base + "_mid.glb"), "%s has _mid.glb" % id)
		assert_fn.call(ResourceLoader.exists(base + "_far.glb"), "%s has _far.glb" % id)

	# 2. Check categories, menus, and burial/passenger capacities
	for id: String in [
		"cem_01_classic_lawn", "cem_02_victorian_garden", "cem_03_memorial_park",
		"cem_04_columbarium_wall", "cem_05_forest_burial", "cem_06_modern_chapel",
		"v15_cemetery_coastal_chapel", "v15_cemetery_garden_meadow", "v15_cemetery_memorial_columbarium"
	]:
		var def: Dictionary = services.get_def(id)
		assert_fn.call(str(def.get("category", "")) == "health", "%s has health category (deathcare)" % id)
		assert_fn.call(str(def.get("menu", "")) == "services", "%s is in services menu" % id)
		assert_fn.call(int(def.get("burial_capacity", 0)) >= 700, "%s has burial capacity >= 700" % id)

	var coach_def: Dictionary = services.get_def("sc48_intercity_coach_terminal")
	assert_fn.call(str(coach_def.get("category", "")) == "transit", "coach terminal has transit category")
	assert_fn.call(int(coach_def.get("capacity", 0)) == 800, "coach terminal has 800 transit capacity")

	# 3. Check zoned models in ModelCatalogue
	for info: Dictionary in ZONED_MODEL_INFOS:
		var mid: String = str(info["id"])
		var folder: String = str(info["folder"])
		var base: String = "res://assets/models/owner/%s/%s" % [folder, mid]
		assert_fn.call(ResourceLoader.exists(base + "_near.glb"), "%s has _near.glb" % mid)
		assert_fn.call(ResourceLoader.exists(base + "_mid.glb"), "%s has _mid.glb" % mid)
		assert_fn.call(ResourceLoader.exists(base + "_far.glb"), "%s has _far.glb" % mid)
		assert_fn.call(FileAccess.file_exists(base + ".model.json"), "%s has .model.json" % mid)

	# 4. Placement test along road
	world.terrain.heights.fill(2.0)
	world.command_bus.place_road(Vector2i(2, 6), Vector2i(60, 6), "street")
	world.command_bus.place_road(Vector2i(2, 16), Vector2i(60, 16), "street")
	world.command_bus.place_road(Vector2i(2, 26), Vector2i(60, 26), "street")

	var c1_cost: int = services.place_service(Vector2i(4, 7), "cem_01_classic_lawn", world)
	assert_fn.call(c1_cost > 0, "Classic lawn places on road")
	var c2_cost: int = services.place_service(Vector2i(10, 7), "cem_02_victorian_garden", world)
	assert_fn.call(c2_cost > 0, "Victorian garden places on road")
	var c3_cost: int = services.place_service(Vector2i(16, 7), "cem_03_memorial_park", world)
	assert_fn.call(c3_cost > 0, "Memorial park places on road")
	var c4_cost: int = services.place_service(Vector2i(22, 7), "cem_04_columbarium_wall", world)
	assert_fn.call(c4_cost > 0, "Columbarium wall places on road")

	var c5_cost: int = services.place_service(Vector2i(4, 17), "cem_05_forest_burial", world)
	assert_fn.call(c5_cost > 0, "Forest burial places on road")
	var c6_cost: int = services.place_service(Vector2i(10, 17), "cem_06_modern_chapel", world)
	assert_fn.call(c6_cost > 0, "Modern chapel places on road")
	var v1_cost: int = services.place_service(Vector2i(16, 17), "v15_cemetery_coastal_chapel", world)
	assert_fn.call(v1_cost > 0, "Coastal chapel places on road")
	var v2_cost: int = services.place_service(Vector2i(22, 17), "v15_cemetery_garden_meadow", world)
	assert_fn.call(v2_cost > 0, "Garden meadow places on road")

	var v3_cost: int = services.place_service(Vector2i(4, 27), "v15_cemetery_memorial_columbarium", world)
	assert_fn.call(v3_cost > 0, "Memorial columbarium places on road")
	var coach_cost: int = services.place_service(Vector2i(12, 27), "sc48_intercity_coach_terminal", world)
	assert_fn.call(coach_cost > 0, "Intercity coach terminal places on road")

	MegaProjects.instant_build = prev_instant
