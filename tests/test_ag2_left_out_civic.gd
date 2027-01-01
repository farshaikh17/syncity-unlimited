extends RefCounted
## Tests for left-out approved civic services: emergency, health, education, community, justice, and administration.

const CIVIC_IDS: Array[String] = [
	"l4_16_civic_disaster_shelter",
	"l4_16b_civic_disaster_shelter_v2",
	"l4_17_civic_ambulance_depot",
	"l4_17b_civic_ambulance_depot_v2",
	"l4_21_civic_medical_college",
	"l4_22_civic_science_centre",
	"m1_1_civic_night_shelter",
	"m1_2_civic_mayor_house",
	"m1_3_civic_crematorium",
	"sc36_mayors_residence",
	"sc39_university_campus_hall",
	"sc45_secure_research_facility",
	"sc46_defence_airbase_radar",
	"science_lab",
]


static func run(assert_fn: Callable) -> void:
	ModelDefs.forget()
	var prev_instant: bool = MegaProjects.instant_build
	MegaProjects.instant_build = true

	var world: SimWorld = SimWorld.new(42, 64, 64)
	world.funds = 5000000
	var services: ServicesSystem = world.services

	for id: String in CIVIC_IDS:
		assert_fn.call(services.has_def(id), "%s is a registered service definition" % id)
		assert_fn.call(ModelDefs.is_always_open(id), "%s has no unlock requirement" % id)
		var def: Dictionary = services.get_def(id)
		var base: String = "res://assets/models/owner/%s/%s" % [str(def.get("folder", "")), str(def.get("model", ""))]
		assert_fn.call(ResourceLoader.exists(base + "_near.glb"), "%s has _near.glb" % id)
		assert_fn.call(ResourceLoader.exists(base + "_mid.glb"), "%s has _mid.glb" % id)
		assert_fn.call(ResourceLoader.exists(base + "_far.glb"), "%s has _far.glb" % id)

	# Verify functional categories and key attributes
	assert_fn.call(str(services.get_def("l4_16_civic_disaster_shelter").get("category", "")) == "fire", "disaster shelter is categorized as emergency fire service")
	assert_fn.call(int(services.get_def("l4_16_civic_disaster_shelter").get("capacity", 0)) == 600, "disaster shelter capacity is 600")
	assert_fn.call(str(services.get_def("l4_17_civic_ambulance_depot").get("category", "")) == "health", "ambulance depot is categorized as health service")
	assert_fn.call(str(services.get_def("l4_21_civic_medical_college").get("category", "")) == "education", "medical college is categorized as education")
	assert_fn.call(str(services.get_def("l4_21_civic_medical_college").get("menu", "")) == "schools", "medical college is in schools menu")
	assert_fn.call(bool(services.get_def("m1_1_civic_night_shelter").get("elderly_care", false)), "night shelter provides welfare care")
	assert_fn.call(int(services.get_def("m1_3_civic_crematorium").get("burial_capacity", 0)) == 500, "civic crematorium has burial/memorial capacity")
	assert_fn.call(str(services.get_def("sc36_mayors_residence").get("category", "")) == "landmark", "mayors residence is a civic landmark")
	assert_fn.call(str(services.get_def("sc45_secure_research_facility").get("menu", "")) == "special", "secure research facility is in special menu")

	# Test placement of civic services along a connected road network
	world.terrain.heights.fill(2.0)
	world.command_bus.place_road(Vector2i(2, 8), Vector2i(60, 8), "street")
	world.command_bus.place_road(Vector2i(2, 20), Vector2i(60, 20), "street")

	var shelter_cost: int = services.place_service(Vector2i(6, 9), "l4_16_civic_disaster_shelter", world)
	assert_fn.call(shelter_cost > 0, "Disaster shelter places on road")
	var ambulance_cost: int = services.place_service(Vector2i(14, 9), "l4_17_civic_ambulance_depot", world)
	assert_fn.call(ambulance_cost > 0, "Ambulance depot places on road")
	var college_cost: int = services.place_service(Vector2i(22, 9), "l4_21_civic_medical_college", world)
	assert_fn.call(college_cost > 0, "Medical college places on road")
	var night_shelter_cost: int = services.place_service(Vector2i(30, 9), "m1_1_civic_night_shelter", world)
	assert_fn.call(night_shelter_cost > 0, "Night shelter places on road")
	var crematorium_cost: int = services.place_service(Vector2i(38, 9), "m1_3_civic_crematorium", world)
	assert_fn.call(crematorium_cost > 0, "Crematorium places on road")
	var mayor_residence_cost: int = services.place_service(Vector2i(6, 21), "sc36_mayors_residence", world)
	assert_fn.call(mayor_residence_cost > 0, "Mayor residence places on road")
	var campus_hall_cost: int = services.place_service(Vector2i(14, 21), "sc39_university_campus_hall", world)
	assert_fn.call(campus_hall_cost > 0, "University campus hall places on road")
	var research_cost: int = services.place_service(Vector2i(22, 21), "sc45_secure_research_facility", world)
	assert_fn.call(research_cost > 0, "Secure research facility places on road")
	var radar_cost: int = services.place_service(Vector2i(30, 21), "sc46_defence_airbase_radar", world)
	assert_fn.call(radar_cost > 0, "Defence airbase radar places on road")
	var lab_cost: int = services.place_service(Vector2i(38, 21), "science_lab", world)
	assert_fn.call(lab_cost > 0, "Science lab places on road")

	MegaProjects.instant_build = prev_instant
