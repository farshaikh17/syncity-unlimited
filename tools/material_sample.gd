class_name MaterialSample
extends RefCounted
## A deterministic five-building street for material comparisons, never a
## player save. The same lot layout and real renderer are used for both shots.

const DEFINITIONS: Array[String] = [
	"res_l_t1_2x2", "res_m_t2_2x2", "com_l_t1_2x2",
	"com_h_t2_2x2", "ind_m_t2_2x2",
]
const ZONES: Array[int] = [
	Zones.Type.RESIDENTIAL_LOW, Zones.Type.RESIDENTIAL_MEDIUM,
	Zones.Type.COMMERCIAL_LOW, Zones.Type.COMMERCIAL_HIGH,
	Zones.Type.INDUSTRIAL_MEDIUM,
]


static func build() -> SimWorld:
	var world: SimWorld = SimWorld.new(134, 64, 64)
	world.terrain.heights.fill(2.4)
	world.milestones.unlock_all()
	world.wide.weather.enabled = false
	world.road_graph.place_road_line(Vector2i(20, 32), Vector2i(45, 32), "road", world.terrain)
	for i: int in range(DEFINITIONS.size()):
		var origin := Vector2i(25 + i * 3, 30)
		var size := Vector2i(2, 2)
		for y: int in range(origin.y, origin.y + size.y):
			for x: int in range(origin.x, origin.x + size.x):
				world.zone_layer.set_value(x, y, float(ZONES[i]))
		world.lot_subdivider.lots[i + 1] = {
			"id": i + 1, "origin": origin, "size": size, "zone_type": ZONES[i],
			"road_tile": origin + Vector2i(0, 2), "facing": Vector2i(0, 1),
			"building_id": -1,
		}
		world.spawn_building(i + 1, world.building_registry.get_def(DEFINITIONS[i]), false)
	world.demand_model.recompute(world.buildings, world.tuning)
	return world
