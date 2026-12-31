class_name TestStreetStyle
extends RefCounted
## Benches, bins, signs, shelters and railings that fit the look of the city.


static func run(assert_fn: Callable) -> void:
	assert_fn.call(StreetStyle.look_for("mono#aabbcc") == "mono" and StreetStyle.look_for("mixed") == "default", "Street: a city look picks its street furniture")
	var different: Dictionary = {}
	var light: bool = true
	for look: String in StreetStyle.LOOKS:
		for mesh: ArrayMesh in [StreetStyle.bench_and_bin(look), StreetStyle.stop_sign(look), StreetStyle.bus_shelter(look), StreetStyle.railing(look)]:
			light = light and mesh.get_surface_count() == 1 and mesh.get_faces().size() / 3 <= 260
		different[StreetStyle.bench_and_bin(look).surface_get_arrays(0)[Mesh.ARRAY_COLOR]] = true
	assert_fn.call(light, "Street: every piece is one light mesh")
	assert_fn.call(different.size() == StreetStyle.LOOKS.size(), "Street: every look has its own bench and bin")
	assert_fn.call(_faces_outwards(), "Street: every side of a box can be seen from outside")
	var world: SimWorld = SimWorld.new(9, 96, 96)
	world.terrain.heights.fill(2.0)
	world.funds = 1.0e9
	world.milestones.unlock_all()
	world.command_bus.place_road(Vector2i(4, 40), Vector2i(90, 40), "avenue")
	var f: RoadFurniture = RoadFurniture.new()
	f.setup(world)
	var before: Array[int] = [f._mmi_props.get_instance_total(), f._mmi_rails.get_instance_total()]
	var old: Mesh = f._mmi_props.mesh
	f.set_look("european")
	var cell: MultiMeshInstance3D = f._mmi_props._cells.values()[0] as MultiMeshInstance3D
	assert_fn.call(before[0] > 0 and before[1] > 0, "Street: an avenue has benches and railings")
	assert_fn.call(f._mmi_props.mesh != old and cell.multimesh.mesh == f._mmi_props.mesh, "Street: changing the look changes what already stands there")
	assert_fn.call([f._mmi_props.get_instance_total(), f._mmi_rails.get_instance_total()] == before, "Street: changing the look moves nothing")
	f.set_night(true)
	assert_fn.call(float(f._sign_mat.get_shader_parameter("glow")) > 0.0, "Street: signs shine a little at night")
	f.set_night(false)
	assert_fn.call(float(f._sign_mat.get_shader_parameter("glow")) == 0.0, "Street: and not by day")
	f.free()
	_parked(assert_fn)


## Parked cars stand along the road, face the way the traffic on their side goes, and leave the lane free.
static func _parked(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(9, 96, 96)
	world.terrain.heights.fill(2.0)
	world.funds = 1.0e9
	world.command_bus.place_road(Vector2i(4, 40), Vector2i(90, 40), "street")
	world.command_bus.place_road(Vector2i(50, 50), Vector2i(50, 90), "street")
	var f: RoadFurniture = RoadFurniture.new()
	f.setup(world)
	var b: Dictionary = f._new_buffers()
	for t_v: Variant in world.road_graph.road_tiles.keys():
		f._collect_tile(t_v as Vector2i, b)
	var ok: bool = true
	for p: Dictionary in (b["parked"] as Array[Dictionary]):
		var xf: Transform3D = p["xform"] as Transform3D
		var ahead: Vector3 = -xf.basis.z
		var middle: Vector3 = world.terrain.tile_to_world(world.terrain.world_to_tile(xf.origin).x, world.terrain.world_to_tile(xf.origin).y)
		var left: float = (xf.origin - middle).dot(Vector3(ahead.z, 0.0, -ahead.x))
		ok = ok and left > 0.165 * world.terrain.tile_size + 1.6
	assert_fn.call((b["parked"] as Array).size() > 5 and ok, "Street: parked cars face the right way and stand clear of the lane (%d cars)" % (b["parked"] as Array).size())
	f.free()


## Godot draws a triangle from the side where its corners run clockwise.
static func _faces_outwards() -> bool:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	RoadFurniture._box(st, Vector3.ZERO, Vector3.ONE, Color.WHITE)
	var faces: PackedVector3Array = st.commit().get_faces()
	for i: int in range(0, faces.size(), 3):
		var out: Vector3 = (faces[i + 2] - faces[i]).cross(faces[i + 1] - faces[i])
		if out.dot(faces[i] + faces[i + 1] + faces[i + 2]) <= 0.0:
			return false
	return faces.size() == 30
