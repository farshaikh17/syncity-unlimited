class_name TestWealthStreets
extends RefCounted
## Rich and poor areas look different: gardens behind homes and what stands on the pavement.


static func run(assert_fn: Callable) -> void:
	print("--- TestWealthStreets ---")
	var counts: Dictionary = {}
	for tier: int in [1, 2, 3]:
		counts[tier] = _street(tier, assert_fn)
	assert_fn.call(counts[3]["planters"] + counts[3]["cafes"] > counts[2]["planters"] + counts[2]["cafes"], "Rich streets have more planters and cafe tables than middle ones (%d, %d)" % [counts[3]["planters"] + counts[3]["cafes"], counts[2]["planters"] + counts[2]["cafes"]])
	assert_fn.call(counts[1]["planters"] == 0 and counts[1]["cafes"] == 0 and counts[1]["stalls"] > counts[2]["stalls"], "Poor streets have stalls and no planters or cafes")
	assert_fn.call(counts[1]["trees"] < counts[2]["trees"], "Poor streets have fewer trees (%d, %d)" % [counts[1]["trees"], counts[2]["trees"]])
	assert_fn.call(counts[3]["garden_trees"] > counts[2]["garden_trees"] and counts[2]["garden_trees"] > counts[1]["garden_trees"], "Gardens: the richer, the more trees (%d, %d, %d)" % [counts[1]["garden_trees"], counts[2]["garden_trees"], counts[3]["garden_trees"]])


## A long road with homes of one wealth on both sides, and what gets drawn there.
static func _street(tier: int, assert_fn: Callable) -> Dictionary:
	var world: SimWorld = SimWorld.new(42, 96, 64)
	world.terrain.heights.fill(2.0)
	for x: int in range(4, 90):
		world.road_graph.road_tiles[Vector2i(x, 20)] = "road"
	world.road_graph.rebuild_graph()
	var def: Dictionary = world.building_registry.get_def("res_l_t1_2x2").duplicate()
	def["tier"] = tier
	var lot_id: int = 1
	for x: int in range(6, 86, 3):
		for side: int in [18, 21]:
			world.lot_subdivider.lots[lot_id] = {"id": lot_id, "origin": Vector2i(x, side), "size": Vector2i(2, 2), "zone_type": Zones.Type.RESIDENTIAL_LOW, "road_tile": Vector2i(x, 20), "facing": Vector2i(0, 1), "building_id": -1}
			world.spawn_building(lot_id, def, false)
			lot_id += 1
	var road: RoadFurniture = RoadFurniture.new()
	road.sim_world = world
	assert_fn.call(road.wealth_near(Vector2i(30, 20)) == tier and road.wealth_near(Vector2i(30, 40)) == 0, "The street knows its neighbours' wealth (%d)" % tier)
	var buffers: Dictionary = road._new_buffers()
	for x: int in range(6, 84):
		road._collect_tile(Vector2i(x, 20), buffers)
	road.free()
	var yards: YardView = YardView.new()
	yards.sim_world = world
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var garden_trees: int = 0
	for x: int in range(6, 84):
		for y: int in [17, 23]:
			var lot: Dictionary = {"id": 1, "zone_type": Zones.Type.RESIDENTIAL_LOW, "building_id": int(world.tile_to_building[18 * world.width + 6])}
			garden_trees += yards._draw_tile(st, Vector2i(x, y), lot, true)
	yards.free()
	return {"planters": (buffers["planters"] as Array).size(), "cafes": (buffers["cafes"] as Array).size(), "stalls": (buffers["stalls"] as Array).size(), "trees": (buffers["trees"] as Array).size(), "garden_trees": garden_trees}
