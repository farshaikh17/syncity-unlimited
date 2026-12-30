class_name TestFault6TurbineSequence
extends RefCounted
## Reproduce Playtest 2 Fault 6: No building sequence when the wind turbine was placed.
static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 48, 48)
	world.terrain.heights.fill(2.0)
	world.funds = 500000
	world.command_bus.place_road(Vector2i(4, 10), Vector2i(36, 10), "street")
	world.command_bus.place_service(Vector2i(2, 10), "wind_turbine")
	world.utilities.recompute(world)
	var sid: int = -1
	for k_v: Variant in world.utilities.service_buildings.keys():
		var s: Dictionary = world.utilities.service_buildings[k_v] as Dictionary
		if str(s.get("def_id", "")) == "wind_turbine":
			sid = int(s.get("id", -1))
	assert_fn.call(sid >= 0, "Fault 6: wind turbine was placed")
	var site: Dictionary = world.utilities.service_buildings[sid] as Dictionary
	assert_fn.call(site.has("schedule") or site.has("phases") or site.has("stage"), "Fault 6: wind turbine has no construction schedule/phases after placement")
