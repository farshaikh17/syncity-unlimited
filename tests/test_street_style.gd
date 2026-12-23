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
