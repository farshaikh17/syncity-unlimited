extends SceneTree
## Offline thumbnails from the *actual* RoadMeshBuilder mesh and vertex colours.
## Unlike a hand-drawn road glyph, the lane markings, median, ramps and decks
## are the same triangles used by the game. Uses a simple CPU orthographic
## projection so it also works with Godot's headless display driver.
## godot --headless --path . --script res://tools/make_road_card_pictures.gd


const IMAGE_SIZE: Vector2i = Vector2i(512, 304)
const OUTPUT_SIZE: Vector2i = Vector2i(256, 152)
const IDS: Array[String] = ["street", "road", "avenue", "boulevard", "highway", "one_way", "bridge", "tunnel", "roundabout", "footbridge", "flyover", "ramp", "interchange", "cloverleaf", "trumpet", "grand_boulevard", "expressway"]
const RIGHT: Vector3 = Vector3(0.9659258, 0.0, -0.2588190)
const UP: Vector3 = Vector3(-0.2241439, 0.5, -0.8365163)
const CAMERA: Vector3 = Vector3(0.1294095, 0.8660254, 0.4829629)


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var out: String = args[0] if not args.is_empty() else "res://assets/cards"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	for id: String in IDS:
		var world: SimWorld = SimWorld.new(42, 48, 48)
		world.terrain.heights.fill(2.0)
		world.milestones.unlock_all()
		world.funds = 1000000
		var placed: bool = _place(world, id)
		if not placed:
			printerr("Road card could not build ", id, ": ", world.last_action_error)
			quit(1)
			return
		var builder: RoadMeshBuilder = RoadMeshBuilder.new()
		root.add_child(builder)
		builder.setup(world)
		builder.rebuild_all()
		var vertices: PackedVector3Array = PackedVector3Array()
		var colors: PackedColorArray = PackedColorArray()
		for mesh_node: MeshInstance3D in builder._chunk_nodes.values():
			var mesh: Mesh = mesh_node.mesh
			for surface: int in range(mesh.get_surface_count()):
				var arrays: Array = mesh.surface_get_arrays(surface)
				var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
				var paints: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
				var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
				for i: int in range(indices.size() if not indices.is_empty() else points.size()):
					var index: int = indices[i] if not indices.is_empty() else i
					vertices.append(mesh_node.transform * points[index])
					colors.append(paints[index])
		if vertices.is_empty() or vertices.size() % 3 != 0:
			printerr("Road card did not receive triangles: ", id)
			quit(1)
			return
		var img: Image = _render(vertices, colors)
		if img.save_png(out.path_join(id + ".png")) != OK:
			printerr("Road card could not save ", id)
			quit(1)
			return
		print("Road card ", id, " — ", vertices.size() / 3, " mesh triangles")
		builder.free()
		await process_frame
	quit()


func _place(world: SimWorld, id: String) -> bool:
	var a: Vector2i = Vector2i(14, 16)
	var b: Vector2i = Vector2i(17, 16)
	if id == "ramp":
		return world.command_bus.place_road(Vector2i(11, 16), Vector2i(21, 16), "highway") and world.command_bus.place_road(Vector2i(16, 17), Vector2i(16, 21), "road") and world.command_bus.place_ramp(Vector2i(16, 16))
	if id == "trumpet":
		return world.command_bus.place_road(Vector2i(24, 10), Vector2i(24, 20), "highway") and world.command_bus.place_interchange(Vector2i(24, 20), 0, "trumpet")
	if id in ["interchange", "cloverleaf"]:
		return world.command_bus.place_road(Vector2i(24, 14), Vector2i(24, 34), "road") and world.command_bus.place_interchange(Vector2i(24, 24), 0, "diamond" if id == "interchange" else "cloverleaf")
	if id == "roundabout":
		return world.command_bus.place_roundabout(Vector2i(16, 16), 2, "road")
	if id in ["footbridge", "flyover"]:
		if not world.command_bus.place_road(Vector2i(11, 16), Vector2i(21, 16), "avenue"):
			return false
		if not world.command_bus.place_road(Vector2i(16, 13), Vector2i(16, 19), "avenue"):
			return false
		return world.command_bus.toggle_footbridge(Vector2i(16, 16)) if id == "footbridge" else world.command_bus.build_flyover(Vector2i(12, 16), Vector2i(20, 16))
	if id == "bridge":
		for x: int in range(15, 17):
			for y: int in range(49):
				world.terrain.set_corner_height(x, y, -8.0)
		return world.command_bus.place_shaped_road(Vector2i(12, 16), Vector2i(20, 16), "road", "straight", false, "bridge")
	if id == "tunnel":
		return world.command_bus.place_shaped_road(a, b, "road", "straight", false, "tunnel")
	if id == "one_way":
		return world.command_bus.place_shaped_road(a, b, "road", "straight", true)
	return world.command_bus.place_road(a, b, id)


func _render(vertices: PackedVector3Array, colors: PackedColorArray) -> Image:
	var projected: PackedVector3Array = PackedVector3Array()
	var low: Vector2 = Vector2(INF, INF)
	var high: Vector2 = Vector2(-INF, -INF)
	for v: Vector3 in vertices:
		var p: Vector3 = Vector3(v.dot(RIGHT), -v.dot(UP), v.dot(CAMERA))
		projected.append(p)
		low = low.min(Vector2(p.x, p.y))
		high = high.max(Vector2(p.x, p.y))
	var span: Vector2 = high - low
	var scale: float = minf((IMAGE_SIZE.x - 30.0) / maxf(1.0, span.x), (IMAGE_SIZE.y - 30.0) / maxf(1.0, span.y))
	var centre: Vector2 = (high + low) * 0.5
	for i: int in range(projected.size()):
		var p: Vector3 = projected[i]
		var pixel: Vector2 = (Vector2(p.x, p.y) - centre) * scale + Vector2(IMAGE_SIZE) * 0.5
		projected[i] = Vector3(pixel.x, pixel.y, p.z)
	var img: Image = Image.create_empty(IMAGE_SIZE.x, IMAGE_SIZE.y, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var depth: PackedFloat32Array = PackedFloat32Array()
	depth.resize(IMAGE_SIZE.x * IMAGE_SIZE.y)
	depth.fill(-INF)
	for i: int in range(0, projected.size(), 3):
		var a: Vector3 = projected[i]
		var b: Vector3 = projected[i + 1]
		var c: Vector3 = projected[i + 2]
		var pa: Vector2 = Vector2(a.x, a.y)
		var pb: Vector2 = Vector2(b.x, b.y)
		var pc: Vector2 = Vector2(c.x, c.y)
		var area: float = (pb - pa).cross(pc - pa)
		if absf(area) < 0.001:
			continue
		var min_p: Vector2 = pa.min(pb).min(pc).floor().max(Vector2.ZERO)
		var max_p: Vector2 = pa.max(pb).max(pc).ceil().min(Vector2(IMAGE_SIZE - Vector2i.ONE))
		# Alpha in the road mesh is a shader material class, not transparency.
		var rgb: Color = colors[i]
		rgb.a = 1.0
		var normal: Vector3 = (vertices[i + 1] - vertices[i]).cross(vertices[i + 2] - vertices[i]).normalized()
		var shade: float = 0.78 + 0.22 * absf(normal.dot(Vector3(0.35, 0.87, 0.35).normalized()))
		rgb = Color(rgb.r * shade, rgb.g * shade, rgb.b * shade, 1.0)
		for y: int in range(int(min_p.y), int(max_p.y) + 1):
			for x: int in range(int(min_p.x), int(max_p.x) + 1):
				var p: Vector2 = Vector2(x + 0.5, y + 0.5)
				var u: float = (p - pa).cross(pc - pa) / area
				var v: float = (pb - pa).cross(p - pa) / area
				if u < -0.0001 or v < -0.0001 or u + v > 1.0001:
					continue
				var z: float = a.z + (b.z - a.z) * u + (c.z - a.z) * v
				var index: int = y * IMAGE_SIZE.x + x
				if z > depth[index]:
					depth[index] = z
					img.set_pixel(x, y, rgb)
	img.resize(OUTPUT_SIZE.x, OUTPUT_SIZE.y, Image.INTERPOLATE_LANCZOS)
	return img
