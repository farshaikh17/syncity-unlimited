class_name TestRouteLines
extends RefCounted
## The coloured route lines face the sky and show only while the player is working on transit. Rails always show.


static func run(assert_fn: Callable) -> void:
	print("--- TestRouteLines ---")
	var view: TransitView = TransitView.new()
	view._ensure_nodes()
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	view._emit_ribbon(st, PackedVector3Array([Vector3.ZERO, Vector3(8.0, 0.0, 0.0), Vector3(8.0, 0.0, 8.0)]), "bus", Color.RED, false)
	var points: PackedVector3Array = st.commit().surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array
	var up: int = 0
	for i: int in range(0, points.size(), 3):
		if (points[i + 1] - points[i]).cross(points[i + 2] - points[i]).y < 0.0:
			up += 1
	assert_fn.call(up > 0 and up == points.size() / 3, "A route line can be seen from above")

	var world: SimWorld = SimWorld.new(7, 64, 64)
	world.terrain.heights.fill(3.0)
	world.funds = 10000000
	world.milestones.enforce_unlocks = false
	world.command_bus.place_road(Vector2i(8, 20), Vector2i(40, 20), "road")
	assert_fn.call(world.command_bus.build_transit_line("tram", [Vector2i(10, 20), Vector2i(38, 20)]), "A tram line for the route test")
	view.setup(world)
	view._process(0.1)
	assert_fn.call(not view._route_mi.visible, "Route lines stay hidden in normal play")
	assert_fn.call(view._track_mi.visible and view._track_mi.mesh != null, "Tram rails show in normal play")
	view.routes_wanted = func() -> bool: return true
	view._process(0.1)
	assert_fn.call(view._route_mi.visible and view._route_mi.mesh != null, "Route lines show while working on transit")
	view.free()
