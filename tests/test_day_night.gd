class_name TestDayNight
extends RefCounted
## Unit tests for DayNightController sun cycle, ACES tone mapping, SSAO toggle, and night street lights.


static func run(assert_fn: Callable) -> void:
	_fog_from_above(assert_fn)
	var world: SimWorld = SimWorld.new(42, 32, 32)
	world.terrain.heights.fill(2.0)
	world.command_bus.place_road(Vector2i(2, 5), Vector2i(10, 5), "street")

	var env_node: WorldEnvironment = WorldEnvironment.new()
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	var dn: DayNightController = DayNightController.new()
	dn.setup(world, env_node, sun)

	assert_fn.call(env_node.environment.tonemap_mode == Environment.TONE_MAPPER_ACES, "WorldEnvironment uses ACES tone mapping")
	dn.apply_time(0.5)
	assert_fn.call(not dn.is_night() and sun.light_energy > 1.0, "Midday has strong sun energy and is daytime")
	dn.apply_time(0.05)
	assert_fn.call(dn.is_night() and sun.light_energy < 0.3, "Midnight switches to night lighting")
	dn.set_ssao_enabled(false)
	assert_fn.call(not env_node.environment.ssao_enabled, "SSAO toggle updates environment")
	dn.set_cycle_enabled(false)
	assert_fn.call(not dn.is_night(), "Disabling day/night cycle locks daytime")

	dn.free()
	sun.free()
	env_node.free()


## Fog covers the streets up close, but the whole city must stay readable from high up.
static func _fog_from_above(assert_fn: Callable) -> void:
	var seen: Array[float] = []
	for zoom: float in CameraRig.CITY_ZOOMS:
		seen.append(exp(-DayNightController.fog_density_at(0.00045, 6.5, zoom) * zoom))
	assert_fn.call(seen[2] < 0.85, "Thick fog is easy to see near the streets (%.2f of the picture comes through)" % seen[2])
	assert_fn.call(seen[4] > 0.7 and seen[5] > 0.7, "Thick fog leaves the city visible from high up (%.2f and %.2f)" % [seen[4], seen[5]])
	var haze: Array[float] = []
	for zoom: float in CameraRig.CITY_ZOOMS:
		haze.append(1.0 - exp(-DayNightController.fog_density_at(0.00028, 1.0, zoom) * zoom))
	assert_fn.call(haze.max() < 0.08, "Clear weather lays no veil over the city at any zoom step (at most %.3f)" % haze.max())
