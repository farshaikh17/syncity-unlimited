class_name TestYards
extends RefCounted
## Yards behind plots are drawn: a mesh per chunk, never over roads or buildings, redrawn when land changes.


static func _town() -> SimWorld:
	var world: SimWorld = SimWorld.new(42, 64, 64)
	world.milestones.unlock_all()
	world.terrain.heights.fill(2.0)
	world.command_bus.place_road(Vector2i(4, 10), Vector2i(50, 10), "road")
	world.command_bus.place_service(Vector2i(4, 14), "coal_plant")
	world.command_bus.place_service(Vector2i(8, 14), "water_tower")
	world.command_bus.zone_area(Rect2i(4, 11, 40, 6), Zones.Type.RESIDENTIAL_LOW)
	world.command_bus.zone_area(Rect2i(4, 4, 40, 5), Zones.Type.COMMERCIAL_LOW)
	world.funds = 500000
	world.tick(240)
	return world


static func run(assert_fn: Callable) -> void:
	_empty_land(assert_fn)
	_garden_trees(assert_fn)
	_town_looks(assert_fn)
	var world: SimWorld = _town()
	var ls: LotSubdivider = world.lot_subdivider
	var yard_tiles: int = 0
	for v: int in ls.tile_to_yard:
		if v >= 0:
			yard_tiles += 1
	var built: int = 0
	for lot_v: Variant in ls.lots.values():
		if int((lot_v as Dictionary)["building_id"]) >= 0:
			built += 1
	assert_fn.call(built > 0, "Yards: the test town has built plots (%d)" % built)
	var view: YardView = YardView.new()
	var mat: ShaderMaterial = ShaderMaterial.new()
	view.setup(world, mat)
	var meshes: int = view.get_child_count()
	assert_fn.call(meshes > 0 and meshes <= world.terrain.get_chunk_count_x() * world.terrain.get_chunk_count_y(), "Yards: one mesh per chunk with yards (%d meshes, %d yard tiles)" % [meshes, yard_tiles])
	var verts: int = 0
	for c: Node in view.get_children():
		var m: ArrayMesh = (c as MeshInstance3D).mesh as ArrayMesh
		verts += m.surface_get_array_len(0)
		assert_fn.call((c as MeshInstance3D).visibility_range_end > 0.0, "Yards: a chunk mesh fades out with distance") if verts == m.surface_get_array_len(0) else null
	assert_fn.call(verts > 0, "Yards: the meshes hold geometry (%d triangles)" % (verts / 3))
	# Nothing is drawn on a road: bulldoze a tile of the street and the chunk is redrawn without errors.
	world.command_bus.bulldoze(Rect2i(20, 10, 1, 1))
	view.flush()
	assert_fn.call(view.get_child_count() > 0, "Yards: the view is redrawn after a change")
	# Removing one building redraws only the land around it, not the whole city.
	var any_id: int = int(world.buildings.keys()[0])
	world.remove_building(any_id)
	assert_fn.call(view._dirty.size() > 0 and view._dirty.size() <= 4, "Yards: removing a building redraws only the land around it (%d chunks)" % view._dirty.size())
	view.flush()
	# Empty land has no yards.
	var empty: SimWorld = SimWorld.new(3, 32, 32)
	var v2: YardView = YardView.new()
	v2.setup(empty, mat)
	assert_fn.call(v2.get_child_count() == 0, "Yards: an empty map has none")
	view.free()
	v2.free()


static func _empty_land(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(7, 64, 64)
	world.milestones.unlock_all()
	world.terrain.heights.fill(2.0)
	world.funds = 500000
	var view: YardView = YardView.new()
	view.setup(world, StandardMaterial3D.new())
	assert_fn.call(view._chunks.is_empty(), "Open countryside gets no plots or gardens")
	world.command_bus.zone_area(Rect2i(8, 8, 6, 6), Zones.Type.RESIDENTIAL_LOW)
	view.flush()
	assert_fn.call(not view._chunks.is_empty(), "Zoned land that waits for a building shows as a building plot")
	assert_fn.call(view._is_waiting_plot(8, 8) and view._is_waiting_plot(10, 10), "Contiguous zoned waiting plots are recognized for unified turned earth")
	for y: int in [30, 38]:
		world.command_bus.place_road(Vector2i(20, y), Vector2i(30, y), "street")
	for x: int in [20, 30]:
		world.command_bus.place_road(Vector2i(x, 30), Vector2i(x, 38), "street")
	assert_fn.call(view._is_inside_block(25, 34) and not view._is_inside_block(45, 50), "Land ringed by streets counts as the middle of a block")
	view.free()


## A coal mine, an oil well or a shipping trade shows in the industry yards, and the yards are redrawn when that changes.
static func _town_looks(assert_fn: Callable) -> void:
	var world: SimWorld = _town()
	var view: YardView = YardView.new()
	view.setup(world, StandardMaterial3D.new())
	assert_fn.call(view.town == 0, "Yards: a plain town has plain industry yards")
	world.utilities.utility_buildings[9001] = {"def_id": "coal_mine"}
	world.specialisations.levels["trade"] = 1
	view.refresh_town()
	assert_fn.call(view.town == (YardView.TOWN_COAL | YardView.TOWN_TRADE), "Yards: a mine and a trade make a coal and trade town")
	assert_fn.call(not view._dirty.is_empty(), "Yards: they are drawn again when the town changes")
	view.flush()
	view.refresh_town()
	assert_fn.call(view._dirty.is_empty(), "Yards: and left alone while it stays the same")
	view.free()


## Garden trees are the tree models, not shapes built into the yard mesh: every tree has a detailed group near and a simple one far.
static func _garden_trees(assert_fn: Callable) -> void:
	var world: SimWorld = _town()
	var view: YardView = YardView.new()
	view.setup(world, StandardMaterial3D.new())
	var near: int = 0
	var far: int = 0
	var hung: bool = true
	for c_v: Variant in view._chunks.values():
		var yard: MeshInstance3D = c_v as MeshInstance3D
		for g_v: Variant in yard.get_children():
			var g: MultiMeshInstance3D = g_v as MultiMeshInstance3D
			hung = hung and g != null and g.visibility_range_end > 0.0
			if g.name.ends_with("_0"):
				far += g.multimesh.instance_count
			else:
				near += g.multimesh.instance_count
	assert_fn.call(far > 0 and near == far and hung, "Yards: each garden tree stands as a model near and a simple crown far (%d, %d)" % [near, far])
	var turns: Dictionary = {}
	for i: int in range(40):
		turns[snappedf(YardView.tree_turn(Vector3(float(i) * 8.0, 0.0, float(i % 3) * 8.0)), 0.01)] = true
	assert_fn.call(turns.size() > 30 and YardView.tree_turn(Vector3(8.0, 0.0, 8.0)) == YardView.tree_turn(Vector3(8.0, 0.0, 8.0)), "Yards: trees are turned differently, and the same way on every redraw (%d turns in 40)" % turns.size())
	assert_fn.call(BuildingMeshOps.tree_sink == null, "Yards: other models still build their own trees afterwards")
	view.free()
