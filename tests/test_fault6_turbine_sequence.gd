class_name TestFault6TurbineSequence
extends RefCounted
## Reproduce Playtest 2 Fault 6: No building sequence when the wind turbine was placed.
static func run(assert_fn: Callable) -> void:
	MegaProjects.instant_build = false
	var world: SimWorld = SimWorld.new(42, 48, 48)
	world.terrain.heights.fill(2.0)
	world.funds = 500000
	# Place a wind turbine off the road (road runs along y=10 from x=4).
	var uid: int = world.utilities.place_utility(Vector2i(2, 12), "wind_turbine", world)
	# place_utility returns the cost, not the uid; find the turbine by id.
	var site: Dictionary = {}
	for k_v: Variant in world.utilities.utility_buildings.keys():
		var s: Dictionary = world.utilities.utility_buildings[k_v] as Dictionary
		if str(s.get("def_id", "")) == "wind_turbine":
			site = s
			break
	assert_fn.call(not site.is_empty(), "Fault 6: wind turbine was placed")
	assert_fn.call(site.has("schedule"), "Fault 6: wind turbine has no construction schedule after placement")
	assert_fn.call(site.has("unfinished"), "Fault 6: wind turbine starts unfinished")
	assert_fn.call(int(site.get("construction_months_left", 0)) > 0, "Fault 6: wind turbine has construction months left")
	MegaProjects.instant_build = true
