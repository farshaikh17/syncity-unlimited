extends RefCounted
## Tests for left-out approved transit and aviation infrastructure (Batch 5).

const TRANSIT_SERVICE_IDS: Array[String] = [
	"l5_14_bus_depot_ev_charging",
	"l5_14_bus_depot_heritage_garage",
	"l5_14_bus_depot_vaulted_hub",
	"l5_15_tram_depot_heritage_shed",
	"l5_15_tram_depot_modern_glass",
	"l5_15_tram_depot_vaulted_barn",
	"r15_station_step1_halt_redo",
	"r15_station_step2_commuter_redo",
	"r15_station_step3_central_redo",
	"r15_station_step4_grand_redo",
	"sc33_elevated_metro_station",
	"x25_l5_18_station_v2_curved",
	"sc60_gondola_terminal",
	"sc70_cable_car_gondola_terminal",
	"sc8_regional_airport_terminal",
	"l5_28_airport_terminal_wing",
	"l5_29_runway_arch_hangar",
	"l5_30_helipad_curved_pad",
]


static func run(assert_fn: Callable) -> void:
	ModelDefs.forget()
	var prev_instant: bool = MegaProjects.instant_build
	MegaProjects.instant_build = true

	var world: SimWorld = SimWorld.new(42, 64, 64)
	world.funds = 10000000
	var services: ServicesSystem = world.services

	# 1. Verify service definitions, always open, and model files
	for id: String in TRANSIT_SERVICE_IDS:
		assert_fn.call(services.has_def(id), "%s is a registered service definition" % id)
		assert_fn.call(ModelDefs.is_always_open(id), "%s has no unlock requirement" % id)
		var def: Dictionary = services.get_def(id)
		var base: String = "res://assets/models/owner/%s/%s" % [str(def.get("folder", "")), str(def.get("model", ""))]
		assert_fn.call(ResourceLoader.exists(base + "_near.glb"), "%s has _near.glb" % id)
		assert_fn.call(ResourceLoader.exists(base + "_mid.glb"), "%s has _mid.glb" % id)
		assert_fn.call(ResourceLoader.exists(base + "_far.glb"), "%s has _far.glb" % id)
		assert_fn.call(str(def.get("category", "")) == "transit", "%s has transit category" % id)
		assert_fn.call(str(def.get("menu", "")) == "services", "%s is in services menu" % id)

	# 2. Check capacities
	for id: String in [
		"l5_14_bus_depot_ev_charging", "l5_14_bus_depot_heritage_garage", "l5_14_bus_depot_vaulted_hub"
	]:
		var def: Dictionary = services.get_def(id)
		assert_fn.call(int(def.get("capacity", 0)) == 600, "%s has 600 capacity" % id)

	for id: String in [
		"l5_15_tram_depot_heritage_shed", "l5_15_tram_depot_modern_glass", "l5_15_tram_depot_vaulted_barn"
	]:
		var def: Dictionary = services.get_def(id)
		assert_fn.call(int(def.get("capacity", 0)) == 800, "%s has 800 capacity" % id)

	var halt_def: Dictionary = services.get_def("r15_station_step1_halt_redo")
	assert_fn.call(int(halt_def.get("capacity", 0)) == 400, "rural halt has 400 capacity")

	var commuter_def: Dictionary = services.get_def("r15_station_step2_commuter_redo")
	assert_fn.call(int(commuter_def.get("capacity", 0)) == 900, "commuter station has 900 capacity")

	var central_def: Dictionary = services.get_def("r15_station_step3_central_redo")
	assert_fn.call(int(central_def.get("capacity", 0)) == 1800, "central station has 1800 capacity")

	var grand_def: Dictionary = services.get_def("r15_station_step4_grand_redo")
	assert_fn.call(int(grand_def.get("capacity", 0)) == 3200, "grand terminal has 3200 capacity")

	var airport_def: Dictionary = services.get_def("sc8_regional_airport_terminal")
	assert_fn.call(int(airport_def.get("capacity", 0)) == 2500, "regional airport has 2500 capacity")
	assert_fn.call(int(airport_def.get("attraction", 0)) == 15, "regional airport has attraction 15")

	# 3. Placement test along roads
	world.terrain.heights.fill(2.0)
	world.command_bus.place_road(Vector2i(2, 5), Vector2i(60, 5), "street")
	world.command_bus.place_road(Vector2i(2, 12), Vector2i(60, 12), "street")
	world.command_bus.place_road(Vector2i(2, 20), Vector2i(60, 20), "street")
	world.command_bus.place_road(Vector2i(2, 30), Vector2i(60, 30), "street")
	world.command_bus.place_road(Vector2i(2, 40), Vector2i(60, 40), "street")

	# Row 1 (y = 6)
	var b1_cost: int = services.place_service(Vector2i(4, 6), "l5_14_bus_depot_ev_charging", world)
	assert_fn.call(b1_cost > 0, "EV Bus depot places on road")
	var b2_cost: int = services.place_service(Vector2i(8, 6), "l5_14_bus_depot_heritage_garage", world)
	assert_fn.call(b2_cost > 0, "Heritage Bus garage places on road")
	var b3_cost: int = services.place_service(Vector2i(12, 6), "l5_14_bus_depot_vaulted_hub", world)
	assert_fn.call(b3_cost > 0, "Vaulted Bus hub places on road")
	var t1_cost: int = services.place_service(Vector2i(16, 6), "l5_15_tram_depot_heritage_shed", world)
	assert_fn.call(t1_cost > 0, "Heritage Tram shed places on road")

	# Row 2 (y = 13)
	var t2_cost: int = services.place_service(Vector2i(4, 13), "l5_15_tram_depot_modern_glass", world)
	assert_fn.call(t2_cost > 0, "Modern Glass Tram depot places on road")
	var t3_cost: int = services.place_service(Vector2i(8, 13), "l5_15_tram_depot_vaulted_barn", world)
	assert_fn.call(t3_cost > 0, "Vaulted Tram barn places on road")
	var r1_cost: int = services.place_service(Vector2i(12, 13), "r15_station_step1_halt_redo", world)
	assert_fn.call(r1_cost > 0, "Rural Halt places on road")
	var r2_cost: int = services.place_service(Vector2i(16, 13), "r15_station_step2_commuter_redo", world)
	assert_fn.call(r2_cost > 0, "Commuter station places on road")

	# Row 3 (y = 21)
	var r3_cost: int = services.place_service(Vector2i(4, 21), "r15_station_step3_central_redo", world)
	assert_fn.call(r3_cost > 0, "Central station places on road")
	var r4_cost: int = services.place_service(Vector2i(10, 21), "r15_station_step4_grand_redo", world)
	assert_fn.call(r4_cost > 0, "Grand terminal places on road")
	var m1_cost: int = services.place_service(Vector2i(16, 21), "sc33_elevated_metro_station", world)
	assert_fn.call(m1_cost > 0, "Elevated metro station places on road")
	var m2_cost: int = services.place_service(Vector2i(20, 21), "x25_l5_18_station_v2_curved", world)
	assert_fn.call(m2_cost > 0, "Curved station places on road")

	# Row 4 (y = 31)
	var g1_cost: int = services.place_service(Vector2i(4, 31), "sc60_gondola_terminal", world)
	assert_fn.call(g1_cost > 0, "Scenic Gondola terminal places on road")
	var g2_cost: int = services.place_service(Vector2i(10, 31), "sc70_cable_car_gondola_terminal", world)
	assert_fn.call(g2_cost > 0, "Cable car base places on road")
	var a1_cost: int = services.place_service(Vector2i(16, 31), "sc8_regional_airport_terminal", world)
	assert_fn.call(a1_cost > 0, "Regional airport places on road")

	# Row 5 (y = 41)
	var a2_cost: int = services.place_service(Vector2i(4, 41), "l5_28_airport_terminal_wing", world)
	assert_fn.call(a2_cost > 0, "Airport concourse wing places on road")
	var a3_cost: int = services.place_service(Vector2i(10, 41), "l5_29_runway_arch_hangar", world)
	assert_fn.call(a3_cost > 0, "Runway hangar places on road")
	var h1_cost: int = services.place_service(Vector2i(16, 41), "l5_30_helipad_curved_pad", world)
	assert_fn.call(h1_cost > 0, "Helipad places on road")

	MegaProjects.instant_build = prev_instant
