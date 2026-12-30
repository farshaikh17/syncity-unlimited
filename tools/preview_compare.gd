extends SceneTree
## Raw model file (its own preview look) beside the game's baked model, in the same light and from the game's angle.
## Run: VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a godot --path . --script res://tools/preview_compare.gd -- <out dir> <id> [<id> ...]
## Left: the file as it comes. Right: OwnerModels.street_building()["near"], what the game draws up close.

const SIZE: Vector2i = Vector2i(640, 400)

var _vp: SubViewport
var _cam: Camera3D
var _holder: Node3D


func _init() -> void:
	call_deferred("_go")


func _go() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(args[0])
	_build_studio()
	for i: int in range(1, args.size()):
		var id: String = args[i]
		var raw: Node3D = _raw(id)
		var pack: Dictionary = OwnerModels.street_building(id)
		if raw == null or pack.is_empty():
			push_error("no model " + id)
			continue
		var out: Image = Image.create(SIZE.x * 2, SIZE.y, false, Image.FORMAT_RGB8)
		out.blit_rect(await _shoot(raw, null), Rect2i(Vector2i.ZERO, SIZE), Vector2i.ZERO)
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.mesh = pack["near"] as Mesh
		out.blit_rect(await _shoot(null, mi), Rect2i(Vector2i.ZERO, SIZE), Vector2i(SIZE.x, 0))
		out.save_png("%s/%s_raw_vs_game.png" % [args[0], id])
		print("done ", id)
	quit(0)


func _raw(id: String) -> Node3D:
	var path: String = "%s%s/%s_near.glb" % [OwnerModels.ROOT, OwnerModels.model_folder(id), id]
	var scene: PackedScene = load(path) as PackedScene
	return scene.instantiate() as Node3D if scene != null else null


func _build_studio() -> void:
	_vp = SubViewport.new()
	_vp.size = SIZE
	_vp.own_world_3d = true
	_vp.msaa_3d = Viewport.MSAA_4X
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_vp)
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.62, 0.74, 0.86)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.70, 0.76, 0.86)
	env.ambient_light_energy = 0.75
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.15
	var we: WorldEnvironment = WorldEnvironment.new()
	we.environment = env
	_vp.add_child(we)
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-46, -38, 0)
	sun.light_energy = 1.5
	sun.shadow_enabled = true
	_vp.add_child(sun)
	_holder = Node3D.new()
	_vp.add_child(_holder)
	_cam = Camera3D.new()
	_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	_cam.far = 4000.0
	_vp.add_child(_cam)


func _shoot(node: Node3D, mesh_node: MeshInstance3D) -> Image:
	for c: Node in _holder.get_children():
		c.queue_free()
	var shown: Node3D = node if node != null else mesh_node
	_holder.add_child(shown)
	var box: AABB = _bounds(shown)
	var turn: Basis = Basis.from_euler(Vector3(deg_to_rad(-32.0), deg_to_rad(35.0), 0.0))
	var low: Vector2 = Vector2(INF, INF)
	var high: Vector2 = Vector2(-INF, -INF)
	for i: int in range(8):
		var p: Vector3 = turn.inverse() * box.get_endpoint(i)
		low = low.min(Vector2(p.x, p.y))
		high = high.max(Vector2(p.x, p.y))
	var span: Vector2 = high - low
	_cam.size = maxf(span.y, span.x * float(SIZE.y) / float(SIZE.x)) * 1.08
	_cam.transform = Transform3D(turn, turn * Vector3((low.x + high.x) * 0.5, (low.y + high.y) * 0.5, 900.0))
	for i: int in range(4):
		await process_frame
	return _vp.get_texture().get_image()


func _bounds(n: Node3D) -> AABB:
	var box: AABB = AABB()
	var first: bool = true
	var stack: Array[Node] = [n]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		stack.append_array(cur.get_children())
		if cur is MeshInstance3D:
			var m: MeshInstance3D = cur as MeshInstance3D
			var b: AABB = m.global_transform * m.get_aabb() if m.is_inside_tree() else m.transform * m.get_aabb()
			box = b if first else box.merge(b)
			first = false
	return box
