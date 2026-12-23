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


## Eight fixed camera views: a middle-distance pair, street details and a pair at each end
## of the street, with the roof and walls readable on opposite sides.
static func review_views() -> Array[Dictionary]:
	return [
		{"name": "playing-front", "focus": Vector2(32.5, 31.5), "distance": 190.0, "yaw": 35.0, "pitch": 35.0},
		{"name": "playing-rear", "focus": Vector2(32.5, 31.5), "distance": 190.0, "yaw": 215.0, "pitch": 35.0},
		{"name": "homes-front", "focus": Vector2(28.5, 31.0), "distance": 60.0, "yaw": 25.0, "pitch": 25.0},
		{"name": "homes-rear", "focus": Vector2(28.5, 31.0), "distance": 60.0, "yaw": 205.0, "pitch": 38.0},
		{"name": "business-front", "focus": Vector2(36.0, 31.0), "distance": 60.0, "yaw": 25.0, "pitch": 25.0},
		{"name": "business-rear", "focus": Vector2(36.0, 31.0), "distance": 60.0, "yaw": 205.0, "pitch": 38.0},
		{"name": "house-street-detail", "focus": Vector2(26.0, 31.0), "distance": 23.0, "yaw": 20.0, "pitch": 12.0, "height": 4.0},
		{"name": "brick-street-detail", "focus": Vector2(29.0, 31.0), "distance": 23.0, "yaw": 20.0, "pitch": 12.0, "height": 5.0},
	]
