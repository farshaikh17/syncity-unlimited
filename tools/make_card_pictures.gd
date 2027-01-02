extends SceneTree
## Draws the pictures on the build menu's cards from the game's own models. Run it again when a model changes:
## VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a godot --path . --script res://tools/make_card_pictures.gd [-- <out dir> <only these ids, comma-separated>]

const SIZE: Vector2i = Vector2i(256, 152)
const TILE: float = 8.0
## Zone cards show a typical building: style, tiles, floors, wealth, variant.
const ZONES: Dictionary = {
	"zone_1": ["suburban", Vector2i(2, 2), 2, 2, 2],
	"zone_2": ["walkup", Vector2i(2, 2), 5, 2, 1],
	"zone_3": ["condo_tower", Vector2i(3, 3), 16, 3, 4],
	"zone_4": ["main_street_shop", Vector2i(2, 2), 2, 2, 1],
	"zone_5": ["main_street_shop", Vector2i(3, 2), 4, 3, 2],
	"zone_6": ["office_glass", Vector2i(3, 3), 16, 3, 2],
	"zone_7": ["industrial", Vector2i(2, 2), 1, 1, 0],
	"zone_8": ["industrial", Vector2i(3, 3), 2, 2, 1],
	"zone_9": ["heavy_works", Vector2i(4, 3), 3, 2, 1],
}

var _vp: SubViewport
var _cam: Camera3D
var _model: MeshInstance3D


func _init() -> void:
	call_deferred("_go")


func _go() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "res://assets/cards"
	var only: String = args[1] if args.size() > 1 else ""
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	_build_studio()
	var made: int = 0
	var generator: BuildingGenerator = BuildingGenerator.new()
	for id_v: Variant in ZONES.keys():
		if not only.is_empty() and not only.split(",").has(str(id_v)):
			continue
		var z: Array = ZONES[id_v] as Array
		var pack: Dictionary = generator.get_or_build(str(z[0]), z[1] as Vector2i, TILE, int(z[2]), int(z[3]), int(z[4]), false)
		await _shoot(pack["full"] as Mesh, "%s/%s.png" % [out, str(id_v)])
		made += 1
	for file: String in ["services", "utilities"]:
		var defs: Dictionary = ModelDefs.merge(JSON.parse_string(FileAccess.get_file_as_string("res://data/%s.json" % file)) as Dictionary, file)
		for id_v: Variant in defs.keys():
			var id: String = str(id_v)
			# The power line and the water pipe have a drawing in ui/card_picture.gd.
			if id in ["power_line", "water_pipe"] or not (defs[id_v] is Dictionary) or (not only.is_empty() and not only.split(",").has(id)):
				continue
			var model_id: String = str((defs[id_v] as Dictionary).get("model", ""))
			if not model_id.is_empty():
				# A building drawn from a model: its own middle model, with its own materials.
				var pack: Dictionary = OwnerModels.street_building(model_id)
				if not pack.is_empty():
					await _shoot(pack["mid"] as Mesh, "%s/%s.png" % [out, id], true)
					made += 1
				continue
			var sz: Array = (defs[id_v] as Dictionary).get("size", [1, 1]) as Array
			await _shoot(LandmarkBuilder.get_mesh(id, Vector2i(int(sz[0]), int(sz[1])), TILE, 0), "%s/%s.png" % [out, id])
			made += 1
	print("Made %d pictures" % made)
	quit()


func _build_studio() -> void:
	_vp = SubViewport.new()
	_vp.size = SIZE
	_vp.own_world_3d = true
	_vp.transparent_bg = true
	_vp.msaa_3d = Viewport.MSAA_4X
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_vp)
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0, 0, 0, 0)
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
	sun.light_color = Color(1.0, 0.95, 0.86)
	sun.light_energy = 1.5
	sun.shadow_enabled = true
	_vp.add_child(sun)
	_model = MeshInstance3D.new()
	_model.material_override = ShaderNoise.make_material("res://game/shaders/building_facade.gdshader")
	_vp.add_child(_model)
	_cam = Camera3D.new()
	_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	_cam.far = 2000.0
	_vp.add_child(_cam)


## Looks at the model from the game's own angle, and fills the picture with it.
func _shoot(mesh: Mesh, path: String, own_materials: bool = false) -> void:
	_model.mesh = mesh
	_model.material_override = null if own_materials else ShaderNoise.make_material("res://game/shaders/building_facade.gdshader")
	var box: AABB = mesh.get_aabb()
	var turn: Basis = Basis.from_euler(Vector3(deg_to_rad(-32.0), deg_to_rad(35.0), 0.0))
	var low: Vector2 = Vector2(INF, INF)
	var high: Vector2 = Vector2(-INF, -INF)
	for i: int in range(8):
		var p: Vector3 = turn.inverse() * box.get_endpoint(i)
		low = low.min(Vector2(p.x, p.y))
		high = high.max(Vector2(p.x, p.y))
	var span: Vector2 = high - low
	_cam.size = maxf(span.y, span.x * float(SIZE.y) / float(SIZE.x)) * 1.06
	_cam.transform = Transform3D(turn, turn * Vector3((low.x + high.x) * 0.5, (low.y + high.y) * 0.5, 900.0))
	for i: int in range(3):
		await process_frame
	_vp.get_texture().get_image().save_png(ProjectSettings.globalize_path(path))
