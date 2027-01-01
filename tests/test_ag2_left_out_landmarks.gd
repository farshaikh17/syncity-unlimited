extends RefCounted
## Tests for left-out approved landmark, culture, future wonder, and transit facilities (Batch 3).

const LANDMARK_IDS: Array[String] = [
	"l4_23_civic_planetarium",
	"sc53_planetarium_observatory",
	"sc54_grand_civic_aquarium",
	"sc55_grand_civic_aquarium",
	"sc56_science_planetarium",
	"m1_4_civic_visitor_centre",
	"sc1_harbor_lighthouse",
	"m1_6_future_sky_tether",
	"m1_7_future_mind_campus",
	"sc40_orbital_spaceport_center",
	"l4_48_wonder_grand_railway_terminus",
	"sc49_emerald_dome_capitol",
	"sc44_correctional_facility",
	"sc7_multi_story_parking_garage",
	"sc5_passenger_ferry_terminal",
]


static func run(assert_fn: Callable) -> void:
	ModelDefs.forget()
	var prev_instant: bool = MegaProjects.instant_build
	MegaProjects.instant_build = true

	var world: SimWorld = SimWorld.new(42, 64, 64)
	world.funds = 10000000
	var services: ServicesSystem = world.services

	for id: String in LANDMARK_IDS:
		assert_fn.call(services.has_def(id), "%s is a registered service definition" % id)
		assert_fn.call(ModelDefs.is_always_open(id), "%s has no unlock requirement" % id)
		var def: Dictionary = services.get_def(id)
		var base: String = "res://assets/models/owner/%s/%s" % [str(def.get("folder", "")), str(def.get("model", ""))]
		assert_fn.call(ResourceLoader.exists(base + "_near.glb"), "%s has _near.glb" % id)
		assert_fn.call(ResourceLoader.exists(base + "_mid.glb"), "%s has _mid.glb" % id)
		assert_fn.call(ResourceLoader.exists(base + "_far.glb"), "%s has _far.glb" % id)

	# Verify functional categories, menus, and key attributes
	assert_fn.call(str(services.get_def("l4_23_civic_planetarium").get("category", "")) == "landmark", "civic planetarium is categorized as landmark")
	assert_fn.call(str(services.get_def("l4_23_civic_planetarium").get("menu", "")) == "parks", "civic planetarium is in parks menu")
	assert_fn.call(int(services.get_def("sc54_grand_civic_aquarium").get("capacity", 0)) == 750, "aquarium has 750 visitor capacity")
	assert_fn.call(str(services.get_def("sc56_science_planetarium").get("menu", "")) == "schools", "science discovery planetarium is in schools menu")
	assert_fn.call(str(services.get_def("m1_4_civic_visitor_centre").get("category", "")) == "landmark", "visitor centre is categorized as landmark")
	assert_fn.call(bool(services.get_def("sc1_harbor_lighthouse").get("requires_water", false)), "lighthouse requires water adjacency")
	assert_fn.call(str(services.get_def("m1_6_future_sky_tether").get("menu", "")) == "future", "sky tether is in future menu")
	assert_fn.call(str(services.get_def("m1_7_future_mind_campus").get("menu", "")) == "future", "future mind campus is in future menu")
	assert_fn.call(str(services.get_def("sc40_orbital_spaceport_center").get("menu", "")) == "future", "orbital spaceport is in future menu")
	assert_fn.call(str(services.get_def("l4_48_wonder_grand_railway_terminus").get("menu", "")) == "rewards", "grand railway terminus is in rewards menu")
	assert_fn.call(str(services.get_def("sc49_emerald_dome_capitol").get("menu", "")) == "rewards", "emerald dome capitol is in rewards menu")
	assert_fn.call(str(services.get_def("sc44_correctional_facility").get("category", "")) == "police", "correctional facility is categorized as police")
	assert_fn.call(str(services.get_def("sc7_multi_story_parking_garage").get("category", "")) == "transit", "parking garage is categorized as transit")
	assert_fn.call(bool(services.get_def("sc5_passenger_ferry_terminal").get("requires_water", false)), "ferry terminal requires water adjacency")

	# Test placement of dry land landmark services along road
	world.terrain.heights.fill(2.0)
	world.command_bus.place_road(Vector2i(2, 6), Vector2i(60, 6), "street")
	world.command_bus.place_road(Vector2i(2, 16), Vector2i(60, 16), "street")
	world.command_bus.place_road(Vector2i(2, 28), Vector2i(60, 28), "street")
	world.command_bus.place_road(Vector2i(2, 40), Vector2i(60, 40), "street")

	var planetarium_cost: int = services.place_service(Vector2i(4, 7), "l4_23_civic_planetarium", world)
	assert_fn.call(planetarium_cost > 0, "Civic planetarium places on road")
	var observatory_cost: int = services.place_service(Vector2i(12, 7), "sc53_planetarium_observatory", world)
	assert_fn.call(observatory_cost > 0, "Planetarium observatory places on road")
	var aquarium_cost: int = services.place_service(Vector2i(20, 7), "sc54_grand_civic_aquarium", world)
	assert_fn.call(aquarium_cost > 0, "Grand civic aquarium places on road")
	var visitor_cost: int = services.place_service(Vector2i(28, 7), "m1_4_civic_visitor_centre", world)
	assert_fn.call(visitor_cost > 0, "Visitor centre places on road")
	var parking_cost: int = services.place_service(Vector2i(36, 7), "sc7_multi_story_parking_garage", world)
	assert_fn.call(parking_cost > 0, "Parking garage places on road")

	var sky_tether_cost: int = services.place_service(Vector2i(4, 17), "m1_6_future_sky_tether", world)
	assert_fn.call(sky_tether_cost > 0, "Future sky tether places on road")
	var mind_campus_cost: int = services.place_service(Vector2i(14, 17), "m1_7_future_mind_campus", world)
	assert_fn.call(mind_campus_cost > 0, "Future mind campus places on road")
	var spaceport_cost: int = services.place_service(Vector2i(24, 17), "sc40_orbital_spaceport_center", world)
	assert_fn.call(spaceport_cost > 0, "Orbital spaceport places on road")

	var terminus_cost: int = services.place_service(Vector2i(4, 29), "l4_48_wonder_grand_railway_terminus", world)
	assert_fn.call(terminus_cost > 0, "Railway terminus wonder places on road")
	var capitol_cost: int = services.place_service(Vector2i(14, 29), "sc49_emerald_dome_capitol", world)
	assert_fn.call(capitol_cost > 0, "Emerald dome capitol places on road")
	var prison_cost: int = services.place_service(Vector2i(24, 29), "sc44_correctional_facility", world)
	assert_fn.call(prison_cost > 0, "Correctional facility places on road")

	# Test shoreline placement for lighthouse and ferry terminal
	# Prepare coastal cells: dry land above y=45, water at y>=50
	for y: int in range(50, 64):
		for x: int in range(0, 64):
			world.terrain.heights[y * 64 + x] = 0.0 # water
	world.command_bus.place_road(Vector2i(2, 45), Vector2i(60, 45), "street")

	var lighthouse_cost: int = services.place_service(Vector2i(6, 46), "sc1_harbor_lighthouse", world)
	assert_fn.call(lighthouse_cost > 0, "Harbor lighthouse places at shoreline")
	var ferry_cost: int = services.place_service(Vector2i(14, 46), "sc5_passenger_ferry_terminal", world)
	assert_fn.call(ferry_cost > 0, "Passenger ferry terminal places at shoreline")

	MegaProjects.instant_build = prev_instant
