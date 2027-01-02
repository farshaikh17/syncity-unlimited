class_name RegionWorld
extends CanvasLayer
## The region map and the start screen in one: a large 3D landscape seen from above at an angle, that can be panned, zoomed
## and turned (like the region view of SimCity 4). The main menu sits on top of it. The land is drawn from the very heights
## the cities are cut from (RegionLand), so a square of the map is the land the game opens.
## Controls: left click picks a square, right drag or W A S D / arrows pan, wheel zooms, middle drag or Q E turns.

signal travel_requested(plot_id: int)
signal found_requested(plot_id: int, plot_name: String)
## A plot that holds one of the ready-made sample cities: open a copy of it on that plot.
signal sample_requested(plot_id: int)
signal towns_toggled(on: bool)
signal fund_requested(amount: int)
signal exit_requested(plot_id: int, kind: String)
signal closed()

const TunnelPortal := preload("res://game/tunnel_portal.gd")
const VS: float = 1.2
const MARGIN: int = 128
const SEA_LEVEL: float = 0.0
const PANEL_WIDTH: float = 330.0
const TITLE_LEFT: float = 304.0

static var _terrain_cache: Dictionary = {}
static var _route_cache: Dictionary = {}

var _region: RegionMap
var _world: SimWorld
var _title_mode: bool = false
var _land: RegionLand
var _routes: RegionRoutes
var _built_key: String = ""

# Terrain samples (heights in tiles-meters), one per GRID tiles, starting at -MARGIN.
var GRID: int = 2
var _tiles_x: int = 1024
var _tiles_z: int = 768
var _forest_noise: FastNoiseLite
## Set on the random region (RegionNatural), which has its own routes, lands, towns and look.
var _scenery: RegionScenery
var _hg: PackedFloat32Array = PackedFloat32Array()
var _nx: int = 0
var _nz: int = 0

var _container: SubViewportContainer
var _viewport: SubViewport
var _camera: Camera3D
var _scene: Node3D
var _overlay_root: Node3D
var _fixed_root: Node3D
var _hover_mesh: MeshInstance3D
var _select_mesh: MeshInstance3D
var _pending_mesh: MeshInstance3D

var _target: Vector3 = Vector3(512.0, 0.0, 384.0)
var _yaw: float = 0.0
var _pitch: float = deg_to_rad(52.0)
var _dist: float = 1050.0
var _drag_pan: bool = false
var _drag_turn: bool = false
var _hover: int = -1
var _selected: int = -1
var _mode: String = "select"
var _pending: int = -1
var _eligible: Dictionary = {}
var _profiles: Dictionary = {}
var _legacy_plans: Array[int] = []
var _plan_bytes: Dictionary = {}
var _previous_disable_3d: bool = false
var _title_viewport: Viewport

var _root: Control
var _panel: PanelContainer
var _title: Label
var _stats: Label
var _info: Label
var _message: Label
var _hint: Label
var _tools: Array[Button] = []
var _primary: Button
var _fund: Button
var _towns: CheckBox
var _back: Button
var _loading: Label
## Tests switch this off so that they do not write the real region file.
var persist: bool = true


func _ready() -> void:
	visibility_changed.connect(_sync_title_rendering)


func _exit_tree() -> void:
	_release_title_rendering()


## The painted menu hides the city behind it, so the city is not drawn while this screen is the start page.
func _sync_title_rendering() -> void:
	if not _title_mode or not visible or not is_inside_tree():
		_release_title_rendering()
		return
	if _title_viewport == null:
		_title_viewport = get_viewport()
		_previous_disable_3d = _title_viewport.disable_3d
		_title_viewport.disable_3d = true


func _release_title_rendering() -> void:
	if is_instance_valid(_title_viewport):
		_title_viewport.disable_3d = _previous_disable_3d
	_title_viewport = null


# ---------------------------------------------------------------------------------------------------------------- open

func open(p_region: RegionMap, p_world: SimWorld, title_mode: bool = false) -> void:
	_region = p_region
	_world = p_world
	_title_mode = title_mode
	layer = 19 if title_mode else 20
	if _root == null:
		_build_ui()
	# The card is built once; it follows the dark/light choice each time the map opens.
	_panel.add_theme_stylebox_override("panel", UiTheme.window_box(12))
	var catalogued: Dictionary = RegionCatalog.entry_for_seed(p_region.seed_value)
	_title.text = "Mumbai region" if p_region.land_version == RegionLand.MUMBAI_VERSION else (("%s region" % str(catalogued["name"])) if not catalogued.is_empty() else "Region map")
	_title.offset_left = TITLE_LEFT if title_mode else 24.0
	_back.visible = not title_mode
	_towns.visible = not title_mode
	_hint.offset_left = TITLE_LEFT if title_mode else 24.0
	_message.text = ""
	_mode = "select"
	_pending = -1
	for b: Button in _tools:
		var m: String = str(b.get_meta("mode"))
		b.text = "Look" if m == "select" else (("Buy road exit" if m == "road" else "Buy rail exit") if p_region.has_corridors() else ("Road link" if m == "road" else "Rail link"))
		b.custom_minimum_size.x = 104.0 if p_region.has_corridors() else 96.0
		b.button_pressed = m == "select"
	var key: String = "%d_%d" % [p_region.seed_value, p_region.land_version]
	if key != _built_key:
		_built_key = key
		_land = RegionLand.new(p_region.seed_value, p_region.land_version)
		_build_terrain(key)
	_build_dynamic()
	_selected = p_region.current_plot if p_world != null else -1
	_hover = -1
	if p_world != null and _selected >= 0:
		var c: Vector2i = RegionRoutes.centre(p_region, _selected)
		_target = Vector3(c.x, 0.0, c.y)
		_dist = 800.0
	else:
		_target = Vector3(float(_tiles_x) * 0.5, 0.0, float(_tiles_z) * 0.5)
		_dist = float(maxi(_tiles_x, _tiles_z)) * 1.45
	if _scenery != null and (p_world == null or _title_mode):
		# Room for the menu on the left.
		_target = Vector3(float(_tiles_x) * 0.5 - (150.0 if title_mode else 0.0), 0.0, float(_tiles_z) * 0.56)
		_dist = 2750.0
		_pitch = deg_to_rad(56.0)
	_apply_camera()
	_refresh_panel()
	_set_overlays()
	visible = true
	_sync_title_rendering()


func hide_title() -> void:
	if _title_mode:
		visible = false
		_title_mode = false


func close() -> void:
	visible = false
	closed.emit()


func refresh() -> void:
	if _region != null and visible:
		_build_dynamic()
		_refresh_panel()
		_set_overlays()


# ------------------------------------------------------------------------------------------------------------- terrain

func _ground(x: float, z: float) -> float:
	## World height of the ground in the triangle layout of the mesh, so things laid on it do not sink in or float.
	var fx: float = (x + float(MARGIN)) / float(GRID)
	var fz: float = (z + float(MARGIN)) / float(GRID)
	var i: int = clampi(int(floor(fx)), 0, _nx - 2)
	var j: int = clampi(int(floor(fz)), 0, _nz - 2)
	var u: float = clampf(fx - float(i), 0.0, 1.0)
	var v: float = clampf(fz - float(j), 0.0, 1.0)
	var a: float = _hg[j * _nx + i]
	var b: float = _hg[j * _nx + i + 1]
	var c: float = _hg[(j + 1) * _nx + i]
	var d: float = _hg[(j + 1) * _nx + i + 1]
	var h: float
	if u + v <= 1.0:
		h = a + (b - a) * u + (c - a) * v
	else:
		h = d + (c - d) * (1.0 - u) + (b - d) * (1.0 - v)
	return h * VS


func _surface(x: float, z: float) -> float:
	return maxf(_ground(x, z), SEA_LEVEL)


func _build_terrain(key: String) -> void:
	if _scene != null:
		_scene.queue_free()
	_scene = Node3D.new()
	_viewport.add_child(_scene)
	_overlay_root = null
	_tiles_x = _region.cols * RegionLand.CELL_TILES
	_tiles_z = _region.rows * RegionLand.CELL_TILES
	GRID = 2 if _region.cols * _region.rows <= 64 else 4
	_forest_noise = FastNoiseLite.new()
	_forest_noise.seed = _region.seed_value + 5
	_forest_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	_forest_noise.frequency = 0.0065
	_forest_noise.fractal_octaves = 3
	_scenery = null
	if _region.land_version == RegionLand.NATURAL_VERSION:
		_scenery = RegionScenery.new(RegionNatural.of(_region.seed_value), _surface)
	var width: int = _tiles_x + MARGIN * 2
	var depth: int = _tiles_z + MARGIN * 2
	_nx = width / GRID + 1
	_nz = depth / GRID + 1
	var cached: Dictionary = _terrain_cache.get(key, {})
	var started: int = Time.get_ticks_msec()
	if cached.is_empty():
		_hg = _sample_heights()
		cached = {"hg": _hg}
		_terrain_cache[key] = cached
	_hg = cached["hg"]
	var heights_ms: int = Time.get_ticks_msec() - started
	if not cached.has("mesh"):
		cached["mesh"] = _terrain_mesh()
		cached["trees"] = _tree_transforms()
	print("REGION TERRAIN heights %d ms, total %d ms, %d x %d points" % [heights_ms, Time.get_ticks_msec() - started, _nx, _nz])
	var terrain := MeshInstance3D.new()
	terrain.mesh = cached["mesh"]
	terrain.material_override = _ground_material() if _scenery != null else _terrain_material()
	_scene.add_child(terrain)
	# Water over the seas and rivers.
	var water := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(float(width), float(depth))
	plane.subdivide_width = 1
	plane.subdivide_depth = 1
	water.mesh = plane
	water.position = Vector3(float(width) * 0.5 - float(MARGIN), 0.0, float(depth) * 0.5 - float(MARGIN))
	var wm := StandardMaterial3D.new()
	wm.albedo_color = Color(0.10, 0.40, 0.58, 0.66)
	wm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wm.roughness = 0.1
	wm.metallic = 0.3
	wm.metallic_specular = 0.9
	if _scenery != null:
		wm.albedo_color = Color(0.05, 0.27, 0.46, 0.82)
		wm.roughness = 0.22
		wm.metallic = 0.1
		wm.metallic_specular = 0.6
	water.material_override = wm
	_scene.add_child(water)
	if _scenery != null:
		# Land and sea carry on past the edge of the map, out to the haze, so there is no blank space round it.
		plane.size = Vector2.ONE * float(maxi(width, depth) + OUTSKIRTS * 2)
		if not cached.has("outskirts"):
			cached["outskirts"] = _outskirts_mesh()
		var outskirts := MeshInstance3D.new()
		outskirts.mesh = cached["outskirts"]
		outskirts.material_override = terrain.material_override
		outskirts.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_scene.add_child(outskirts)
	# Forest: one MultiMesh per tree species drawn on RegionLand.forests land.
	var trees: Dictionary = cached["trees"]
	if not trees.is_empty():
		var rng := RandomNumberGenerator.new()
		rng.seed = 12
		for s: int in trees.keys():
			var stems: Array = trees[s]
			if stems.is_empty():
				continue
			var mesh: Mesh = TreeModels.species(s)
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = mesh
			mm.instance_count = stems.size()
			for n: int in range(stems.size()):
				mm.set_instance_transform(n, stems[n])
			var tm := MultiMeshInstance3D.new()
			tm.multimesh = mm
			var tmat := StandardMaterial3D.new()
			tmat.vertex_color_use_as_albedo = true
			tmat.roughness = 1.0
			tmat.vertex_color_is_srgb = _scenery != null
			tm.material_override = tmat
			_scene.add_child(tm)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48.0, -38.0, 0.0)
	sun.light_energy = 1.05
	sun.shadow_enabled = false
	if _scenery != null:
		# The same warm sun, film response and colour strength as inside a city (day_night.gd).
		sun.light_color = Color(1.0, 0.95, 0.84)
		sun.light_energy = 2.0
		sun.shadow_enabled = true
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		sun.directional_shadow_max_distance = 3600.0
		sun.shadow_bias = 0.4
	_scene.add_child(sun)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.55, 0.70, 0.86)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.62, 0.68, 0.78)
	env.ambient_light_energy = 0.5
	env.fog_enabled = false
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	if _scenery != null:
		env.ambient_light_energy = 0.6
		env.tonemap_mode = Environment.TONE_MAPPER_ACES
		env.tonemap_exposure = 0.96
		env.tonemap_white = 6.0
		env.adjustment_enabled = true
		env.adjustment_brightness = 1.02
		env.adjustment_contrast = 1.15
		env.adjustment_saturation = 1.15
		env.background_color = HAZE
		env.fog_enabled = true
		env.fog_mode = Environment.FOG_MODE_DEPTH
		env.fog_light_color = HAZE
		env.fog_density = 0.92
		env.fog_sky_affect = 0.0
		_env = env
	var we := WorldEnvironment.new()
	we.environment = env
	_scene.add_child(we)


## Heights of the whole map, a few rows at a time on all processor cores.
func _sample_heights() -> PackedFloat32Array:
	if _region.land_version == RegionLand.MUMBAI_VERSION:
		MumbaiLand.shared()
	var rows_out: Array = []
	rows_out.resize(_nz)
	var land: RegionLand = _land
	var nx: int = _nx
	var grid: int = GRID
	var task: int = WorkerThreadPool.add_group_task(func(j: int) -> void:
		var row: PackedFloat32Array = PackedFloat32Array()
		row.resize(nx)
		for i: int in range(nx):
			row[i] = land.height(i * grid - MARGIN, j * grid - MARGIN)
		rows_out[j] = row, _nz, -1, true)
	WorkerThreadPool.wait_for_group_task_completion(task)
	var out: PackedFloat32Array = PackedFloat32Array()
	for j: int in range(_nz):
		out.append_array(rows_out[j])
	return out


const OUTSKIRTS: int = 3200 # tiles of country drawn past the edge of the map
const OUTSKIRTS_GRID: int = 32
const HAZE: Color = Color(0.68, 0.76, 0.84)
var _env: Environment = null


## The country round the map, much coarser. Where it runs under the map it is sunk out of sight.
func _outskirts_mesh() -> ArrayMesh:
	var lo: int = -MARGIN - OUTSKIRTS
	var nx: int = (_tiles_x + (MARGIN + OUTSKIRTS) * 2) / OUTSKIRTS_GRID + 1
	var nz: int = (_tiles_z + (MARGIN + OUTSKIRTS) * 2) / OUTSKIRTS_GRID + 1
	var inside: Rect2 = Rect2(-MARGIN, -MARGIN, _tiles_x + MARGIN * 2, _tiles_z + MARGIN * 2)
	var under: Rect2 = inside.grow(-float(OUTSKIRTS_GRID))
	var verts: PackedVector3Array = PackedVector3Array()
	var cols: PackedColorArray = PackedColorArray()
	for j: int in range(nz):
		for i: int in range(nx):
			var x: int = lo + i * OUTSKIRTS_GRID
			var z: int = lo + j * OUTSKIRTS_GRID
			var h: float = maxf(_land.height(x, z), -9.0) * VS
			if under.has_point(Vector2(x, z)):
				h -= 14.0
			verts.append(Vector3(x, h, z))
			cols.append(Color(0, 0, 0, 0.75 if h >= VS and h < 50.0 * VS and _scenery.natural.forest_at(x, z) else 0.0))
	var indices: PackedInt32Array = PackedInt32Array()
	var norms: PackedVector3Array = PackedVector3Array()
	for j: int in range(nz):
		for i: int in range(nx):
			var l: float = verts[j * nx + maxi(i - 1, 0)].y
			var r: float = verts[j * nx + mini(i + 1, nx - 1)].y
			var u: float = verts[maxi(j - 1, 0) * nx + i].y
			var d: float = verts[mini(j + 1, nz - 1) * nx + i].y
			norms.append(Vector3(l - r, 2.0 * OUTSKIRTS_GRID, u - d).normalized())
			if i == nx - 1 or j == nz - 1:
				continue
			var a: int = j * nx + i
			if under.encloses(Rect2(verts[a].x, verts[a].z, OUTSKIRTS_GRID, OUTSKIRTS_GRID)):
				continue
			indices.append_array(PackedInt32Array([a, a + 1, a + nx, a + 1, a + nx + 1, a + nx]))
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## Metres of real ground in one tile, which is one unit of this map.
const METRES_PER_TILE: float = 8.0

static var _terrain_shader: Shader


## The city's own ground shader and photo textures, drawn at the region map's scale.
func _ground_material() -> ShaderMaterial:
	var m: ShaderMaterial = ShaderNoise.make_material("res://game/shaders/terrain_ground.gdshader")
	m.set_shader_parameter("col_grass_lush", MapView.GRASS_LUSH)
	m.set_shader_parameter("col_grass_fresh", MapView.GRASS_FRESH)
	if _region != null:
		RegionCatalog.apply_ground(m, _region.seed_value)
	for pair: Array in [["grass_lush_tex", "grass_01"], ["sand_tex", "sand_01"], ["soil_tex", "soil_01"], ["rock_tex", "rock_02"], ["snow_tex", "snow_01"]]:
		m.set_shader_parameter(str(pair[0]), load("res://assets/textures/%s/color.jpg" % str(pair[1])))
	m.set_shader_parameter("map_metres", METRES_PER_TILE)
	m.set_shader_parameter("map_height", VS)
	m.set_shader_parameter("map_mode", 1.0)
	return m


func _terrain_material() -> ShaderMaterial:
	if _terrain_shader == null:
		_terrain_shader = Shader.new()
		_terrain_shader.code = TERRAIN_SHADER
	var m := ShaderMaterial.new()
	m.shader = _terrain_shader
	m.set_shader_parameter("vs", VS)
	if _region != null:
		RegionCatalog.apply_ground(m, _region.seed_value)
	return m


const TERRAIN_SHADER: String = """
shader_type spatial;
render_mode specular_disabled;
uniform float vs = 0.9;
uniform float snow_on_peaks = 1.0;
varying vec3 wp;
varying vec3 wn;
varying float forest;
void vertex() {
	wp = VERTEX;
	wn = NORMAL;
	forest = COLOR.a;
}
float h21(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1.0, 0.0)), f.x), mix(h21(i + vec2(0.0, 1.0)), h21(i + vec2(1.0, 1.0)), f.x), f.y);
}
void fragment() {
	float h = wp.y / vs;
	vec3 n = normalize(wn);
	float slope = 1.0 - n.y;
	float g1 = vnoise(wp.xz * 0.06);
	float g2 = vnoise(wp.xz * 0.35);
	float g3 = vnoise(wp.xz * 1.9);
	float g4 = vnoise(wp.xz * vec2(6.5, 2.2) + g2 * 4.0);
	float grain = g1 * 0.30 + g2 * 0.30 + g3 * 0.20 + g4 * 0.20;
	vec3 sand = vec3(0.80, 0.73, 0.52);
	vec3 grass_a = vec3(0.20, 0.40, 0.11);
	vec3 grass_b = vec3(0.38, 0.52, 0.16);
	vec3 meadow = vec3(0.58, 0.60, 0.28);
	vec3 floor_c = vec3(0.10, 0.27, 0.10);
	vec3 rock_a = vec3(0.50, 0.46, 0.42);
	vec3 rock_b = vec3(0.30, 0.28, 0.27);
	vec3 col = mix(grass_a, grass_b, smoothstep(0.30, 0.70, g1));
	col = mix(col, meadow, smoothstep(0.60, 0.90, g2) * 0.30);
	col = mix(col, vec3(0.42, 0.45, 0.28), smoothstep(16.0, 46.0, h));
	float shore = 1.0 - smoothstep(0.2, 1.6, h);
	col = mix(col, sand, shore);
	float is_forest = smoothstep(0.46, 0.54, forest + (g2 - 0.5) * 0.18) * (1.0 - shore);
	col = mix(col, floor_c * (0.8 + 0.5 * g3), is_forest);
	float strata = 0.5 + 0.5 * sin(h * 1.7 + g2 * 5.0);
	vec3 rock = mix(rock_b, rock_a, mix(strata, g2, 0.5));
	float rock_m = max(smoothstep(0.20, 0.32, slope + (g2 - 0.5) * 0.06), smoothstep(48.0, 66.0, h) * 0.7);
	col = mix(col, rock, rock_m);
	float snow = smoothstep(72.0, 80.0, h + (g2 - 0.5) * 5.0) * (1.0 - smoothstep(0.30, 0.50, slope)) * snow_on_peaks;
	col = mix(col, vec3(0.95, 0.96, 0.98), snow);
	float depth_m = clamp(-h / 7.0, 0.0, 1.0);
	vec3 under = mix(vec3(0.58, 0.54, 0.38), vec3(0.04, 0.17, 0.31), min(1.0, depth_m * 1.5));
	col = mix(col, under, step(h, 0.0));
	float tuft = smoothstep(0.78, 0.92, g4) * 0.35;
	ALBEDO = col * (0.52 + 0.85 * grain - tuft);
	NORMAL = normalize(NORMAL + vec3(g3 - 0.5, 0.0, g4 - 0.5) * 0.55);
	ROUGHNESS = 1.0;
}
"""


func _forest_value(gx: float, gz: float) -> float:
	if _scenery != null:
		return 0.5 if _scenery.natural.forest_at(gx, gz) else 0.0
	return _forest_noise.get_noise_2d(gx, gz)


func _terrain_mesh() -> ArrayMesh:
	var verts: PackedVector3Array = PackedVector3Array()
	var norms: PackedVector3Array = PackedVector3Array()
	var cols: PackedColorArray = PackedColorArray()
	verts.resize(_nx * _nz)
	norms.resize(_nx * _nz)
	cols.resize(_nx * _nz)
	for j: int in range(_nz):
		for i: int in range(_nx):
			var h: float = _hg[j * _nx + i]
			var hl: float = _hg[j * _nx + maxi(i - 1, 0)]
			var hr: float = _hg[j * _nx + mini(i + 1, _nx - 1)]
			var hu: float = _hg[maxi(j - 1, 0) * _nx + i]
			var hd: float = _hg[mini(j + 1, _nz - 1) * _nx + i]
			var dx: float = (hr - hl) * VS / (2.0 * float(GRID))
			var dz: float = (hd - hu) * VS / (2.0 * float(GRID))
			var n: Vector3 = Vector3(-dx, 1.0, -dz).normalized()
			var idx: int = j * _nx + i
			verts[idx] = Vector3(float(i * GRID - MARGIN), maxf(h, -9.0) * VS, float(j * GRID - MARGIN))
			norms[idx] = n
			var slope: float = sqrt(dx * dx + dz * dz)
			var gx: float = float(i * GRID - MARGIN)
			var gz: float = float(j * GRID - MARGIN)
			var f: float = clampf(_forest_value(gx, gz) * 2.4 - 0.1, 0.0, 1.0)
			if h < 1.6 or h > 50.0 or slope > 0.2:
				f = 0.0
			if _scenery != null:
				var natural: RegionNatural = _scenery.natural
				var wooded: float = 0.0
				for near: Vector2 in [Vector2.ZERO, Vector2(9, 3), Vector2(-9, -3), Vector2(-3, 9), Vector2(3, -9)]:
					wooded += 0.2 if natural.forest_at(gx + near.x, gz + near.y) else 0.0
				f = wooded * 0.75 if h >= 1.0 and h < 50.0 and slope < 0.3 else 0.0
			cols[idx] = Color(0, 0, 0, f)
	var indices: PackedInt32Array = PackedInt32Array()
	indices.resize((_nx - 1) * (_nz - 1) * 6)
	var k: int = 0
	for j: int in range(_nz - 1):
		for i: int in range(_nx - 1):
			var a: int = j * _nx + i
			var b: int = a + 1
			var c: int = a + _nx
			var d: int = c + 1
			indices[k] = a
			indices[k + 1] = b
			indices[k + 2] = c
			indices[k + 3] = b
			indices[k + 4] = d
			indices[k + 5] = c
			k += 6
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## Trees drawn on RegionLand.forests land, out of plots and the highway/railway
## corridors, keyed by tree species index so each species gets its own real mesh
## from TreeModels.
func _tree_transforms() -> Dictionary:
	var trees: Dictionary = {}
	for s: int in range(TreeModels.SPECIES_COLOR.size()):
		trees[s] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var step: int = 6 if _scenery == null else 4 # close to as thick as the woods inside a city
	var w: int = _tiles_x
	var d: int = _tiles_z
	for gz: int in range(-MARGIN + 2, d + MARGIN - 2, step):
		for gx: int in range(-MARGIN + 2, w + MARGIN - 2, step):
			var x: float = float(gx) + rng.randf_range(0.0, float(step))
			var z: float = float(gz) + rng.randf_range(0.0, float(step))
			if not _forested(x, z):
				continue
			var h: float = _ground(x, z) / VS
			if h < 1.8 or h > 46.0:
				continue
			var hx: float = _ground(x + 3.0, z) - _ground(x - 3.0, z)
			var hz: float = _ground(x, z + 3.0) - _ground(x, z - 3.0)
			if absf(hx) + absf(hz) > 4.5:
				continue
			var species: int = rng.randi_range(0, TreeModels.SPECIES_COLOR.size() - 1)
			if _scenery == null:
				trees[species].append(Transform3D(Basis.IDENTITY, Vector3(x, h * VS + 4.0, z)))
			else:
				var size: float = rng.randf_range(0.9, 1.5)
				var turned: Basis = Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(size, size * rng.randf_range(0.85, 1.2), size))
				trees[species].append(Transform3D(turned, Vector3(x, h * VS, z)))
	return trees


## True when RegionLand.forests holds forest at this region tile.
func _forested(x: float, z: float) -> bool:
	if _scenery != null:
		return _scenery.natural.forest_at(x, z)
	var gx: int = clampi(int(round(x)) + MARGIN, 0, _land.forests.width - 1)
	var gy: int = clampi(int(round(z)) + MARGIN, 0, _land.forests.height - 1)
	return _land.forests.get_value(gx, gy) > 0.5


# -------------------------------------------------------------------------------------------- dynamic map objects

func _build_dynamic() -> void:
	if _overlay_root != null:
		_overlay_root.queue_free()
	_overlay_root = Node3D.new()
	_scene.add_child(_overlay_root)
	_eligible.clear()
	_profiles.clear()
	var rkey: String = _built_key
	if not _route_cache.has(rkey):
		_route_cache[rkey] = {}
	if _routes == null or _routes.land != _land:
		_routes = RegionRoutes.new(_land, Vector2i(_tiles_x, _tiles_z))
	for p: Dictionary in _region.plots:
		var id: int = int(p["id"])
		if (p["rect"] as Rect2i).has_area():
			_eligible[id] = _routes.eligible(_region, id)
			_profiles[id] = _profile(id)
	# The roads and railways of the region, then the links the player drew.
	var sig: String = _plot_signature()
	var cache: Dictionary = _route_cache[rkey]
	if cache.get("sig", "") != sig:
		cache["sig"] = sig
		cache["net"] = _routes.network(_region)
		cache["links"] = {}
	var drawn: Array = (cache["net"] as Array).duplicate()
	for l: Dictionary in ([] if _region.has_corridors() else _region.links):
		var lk: String = "%d_%d_%s" % [int(l["a"]), int(l["b"]), str(l["kind"])]
		var made: Dictionary = cache["links"]
		if not made.has(lk):
			if not _eligible.get(int(l["a"]), false) or not _eligible.get(int(l["b"]), false):
				continue
			made[lk] = {"a": int(l["a"]), "b": int(l["b"]), "kind": str(l["kind"]), "pts": _routes.path(RegionRoutes.centre(_region, int(l["a"])), RegionRoutes.centre(_region, int(l["b"])))}
		drawn.append(made[lk])
	for r: Dictionary in drawn:
		_add_route(r)
	if _scenery != null:
		_overlay_root.add_child(_scenery.bridges())
	# Plot outlines.
	var lines := MeshInstance3D.new()
	lines.mesh = _outlines()
	lines.material_override = _flat_material()
	_overlay_root.add_child(lines)
	_hover_mesh = MeshInstance3D.new()
	_hover_mesh.material_override = _flat_material()
	_overlay_root.add_child(_hover_mesh)
	_select_mesh = MeshInstance3D.new()
	_select_mesh.material_override = _flat_material()
	_overlay_root.add_child(_select_mesh)
	_pending_mesh = MeshInstance3D.new()
	_pending_mesh.material_override = _flat_material()
	_overlay_root.add_child(_pending_mesh)
	_add_cities()


func _plot_signature() -> String:
	var parts: PackedStringArray = PackedStringArray()
	for p: Dictionary in _region.plots:
		var r: Rect2i = p["rect"] as Rect2i
		parts.append("%d:%d,%d,%d,%d:%s:%s" % [int(p["id"]), r.position.x, r.position.y, r.size.x, r.size.y, str(_region.exits_of(int(p["id"]))), "p" if str(p["status"]) == "player" else ("f" if str(p["status"]) == "free" else "t")])
	return ";".join(parts)


func _flat_material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _profile(id: int) -> Dictionary:
	var o: Vector2i = _region.plot_origin(id)
	var dims: Vector2i = _region.plot_dims(id)
	var total: int = 0
	var water: int = 0
	var forest: int = 0
	var sum: float = 0.0
	var peak: float = -99.0
	for y: int in range(0, dims.y, 8):
		for x: int in range(0, dims.x, 8):
			var h: float = _ground(float(o.x + x), float(o.y + y)) / VS
			total += 1
			sum += h
			peak = maxf(peak, h)
			if h <= 0.0:
				water += 1
			elif _forest_value(float(o.x + x), float(o.y + y)) > 0.2 and h > 1.5 and h < 46.0:
				forest += 1
	var n: float = float(maxi(total, 1))
	return {"water": float(water) / n, "mean": sum / n, "peak": peak, "forest": float(forest) / n,
		"buildable": _land.buildable_share(o, dims, RegionRoutes.STEP)}


func _terrain_words(id: int) -> String:
	var pr: Dictionary = _profiles.get(id, {})
	if pr.is_empty():
		return ""
	var water: float = float(pr["water"])
	var mean: float = float(pr["mean"])
	var peak: float = float(pr["peak"])
	var words: PackedStringArray = PackedStringArray()
	if water > 0.85:
		return "Open sea"
	if peak > 62.0:
		words.append("mountains")
	elif mean > 22.0 or peak > 38.0:
		words.append("high hills")
	elif mean > 7.0:
		words.append("rolling hills")
	else:
		words.append("flat plain")
	if water > 0.5:
		words.insert(0, "mostly sea,")
	elif water > 0.22:
		words.append("with a coast")
	elif water > 0.03:
		words.append("with a river")
	if float(pr["forest"]) > 0.3:
		words.append("and forest")
	var text: String = " ".join(words)
	return text.substr(0, 1).to_upper() + text.substr(1)


func _draped_path(pts: PackedVector2Array, width: float, lift: float, colour: Color, closed_loop: bool = false, spacing: float = 5.0, bridge: bool = true) -> Dictionary:
	## Returns {"v", "c", "uv", "i"} arrays for a ribbon laid on the ground.
	var line: PackedVector2Array = PackedVector2Array()
	for i: int in range(pts.size() - 1):
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var n: int = maxi(1, int(ceil(a.distance_to(b) / spacing)))
		for s: int in range(n):
			line.append(a.lerp(b, float(s) / float(n)))
	line.append(pts[pts.size() - 1])
	var v: PackedVector3Array = PackedVector3Array()
	var c: PackedColorArray = PackedColorArray()
	var uv: PackedVector2Array = PackedVector2Array()
	var idx: PackedInt32Array = PackedInt32Array()
	var run: float = 0.0
	for k: int in range(line.size()):
		var prev: Vector2 = line[maxi(k - 1, 0)]
		var next: Vector2 = line[mini(k + 1, line.size() - 1)]
		var dir: Vector2 = (next - prev)
		if dir.length() < 0.001:
			dir = Vector2.RIGHT
		dir = dir.normalized()
		var side: Vector2 = Vector2(-dir.y, dir.x) * width * 0.5
		if k > 0:
			run += line[k].distance_to(line[k - 1])
		for sgn: int in [-1, 1]:
			var p: Vector2 = line[k] + side * float(sgn)
			var y: float = (_surface(p.x, p.y) if bridge else _ground(p.x, p.y)) + lift
			v.append(Vector3(p.x, y, p.y))
			c.append(colour)
			uv.append(Vector2(0.0 if sgn < 0 else 1.0, run / 8.0))
		if k > 0:
			var q: int = (k - 1) * 2
			idx.append_array(PackedInt32Array([q, q + 1, q + 2, q + 1, q + 3, q + 2]))
	return {"v": v, "c": c, "uv": uv, "i": idx}


func _mesh_from(parts: Array) -> ArrayMesh:
	var v: PackedVector3Array = PackedVector3Array()
	var c: PackedColorArray = PackedColorArray()
	var uv: PackedVector2Array = PackedVector2Array()
	var idx: PackedInt32Array = PackedInt32Array()
	for part: Dictionary in parts:
		var base: int = v.size()
		v.append_array(part["v"])
		c.append_array(part["c"])
		uv.append_array(part["uv"])
		for i: int in (part["i"] as PackedInt32Array):
			idx.append(i + base)
	var mesh := ArrayMesh.new()
	if v.is_empty():
		return mesh
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_COLOR] = c
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_INDEX] = idx
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _add_route(r: Dictionary) -> void:
	var pts: PackedVector2Array = r["pts"]
	if pts.size() < 2:
		return
	var rail: bool = str(r["kind"]) == "rail"
	if _scenery != null:
		# Drawn in the open only: each tunnel has a stone mouth at either end and the mountain over it.
		var from: int = 0
		for t: Vector2i in r.get("tunnels", [] as Array[Vector2i]):
			if t.x > 1:
				_add_natural_route(r, pts.slice(from, t.x + 1), rail)
				_add_portal(pts[t.x], (pts[mini(t.x + 3, pts.size() - 1)] - pts[t.x]).normalized(), rail)
			if t.y < pts.size() - 2:
				_add_portal(pts[t.y], (pts[maxi(t.y - 3, 0)] - pts[t.y]).normalized(), rail)
			from = t.y
		if from < pts.size() - 2:
			_add_natural_route(r, pts.slice(from), rail)
		return
	var is_exit: bool = r.has("plot")
	var jam: float = float(r.get("jam", 0.0))
	var casing_colour: Color = Color(0.95, 0.95, 0.92) if not rail else Color(0.86, 0.84, 0.78)
	if is_exit:
		casing_colour = casing_colour.lerp(Color(1.0, 0.25, 0.15), clampf(jam * 1.6, 0.0, 1.0))
	var scale: float = 0.45 if is_exit else (2.0 if r.has("corridor") else 1.0)
	var casing: Dictionary = _draped_path(pts, (9.0 if not rail else 7.0) * scale, 0.5, casing_colour, false, 5.0)
	var core: Dictionary = _draped_path(pts, (6.4 if not rail else 4.2) * scale, 0.9, Color(0.14, 0.14, 0.17) if not rail else Color(0.42, 0.36, 0.30), false, 5.0)
	var mi := MeshInstance3D.new()
	mi.mesh = _mesh_from([casing, core])
	mi.material_override = _flat_material()
	_overlay_root.add_child(mi)
	if rail:
		var tie := MeshInstance3D.new()
		tie.mesh = _mesh_from([_draped_path(pts, 4.2 * scale, 1.3, Color.WHITE, false, 5.0)])
		var tm := _flat_material()
		tm.albedo_texture = _rail_texture()
		tm.texture_repeat = true
		tie.material_override = tm
		_overlay_root.add_child(tie)
	else:
		var dash := MeshInstance3D.new()
		dash.mesh = _mesh_from([_draped_path(pts, 0.7 * scale, 1.3, Color(1.0, 0.86, 0.25), false, 5.0)])
		dash.material_override = _flat_material()
		_overlay_root.add_child(dash)


func _add_natural_route(r: Dictionary, pts: PackedVector2Array, rail: bool) -> void:
	var wide: float = 0.75 if r.has("plot") else 1.0
	var parts: Array = []
	if rail:
		parts.append(_scenery.ribbon(pts, 7.5 * wide, 0.35, Color(0.36, 0.30, 0.22), 0.0, 5.5)) # earth bank
		parts.append(_scenery.ribbon(pts, 4.8 * wide, 0.6, Color(0.43, 0.40, 0.36), 0.0, 5.5)) # gravel
	else:
		var jam: float = float(r.get("jam", 0.0))
		parts.append(_scenery.ribbon(pts, 10.5 * wide, 0.35, Color(0.40, 0.34, 0.22), 0.0, 5.5)) # earth shoulder
		parts.append(_scenery.ribbon(pts, 7.0 * wide, 0.6, Color(0.52, 0.50, 0.45), 0.0, 5.5)) # kerb
		parts.append(_scenery.ribbon(pts, 5.8 * wide, 0.75, Color(0.20, 0.20, 0.21).lerp(Color(0.9, 0.25, 0.15), clampf(jam * 1.6, 0.0, 1.0)), 0.0, 5.5))
		parts.append(_scenery.ribbon(pts, 0.35 * wide, 0.9, Color(0.80, 0.76, 0.62), 0.0, 5.5))
	var mi := MeshInstance3D.new()
	mi.mesh = RegionScenery.mesh(parts)
	mi.material_override = _ground_paint()
	_overlay_root.add_child(mi)
	if rail:
		var tie := MeshInstance3D.new()
		tie.mesh = RegionScenery.mesh([_scenery.ribbon(pts, 3.4 * wide, 0.8, Color.WHITE, 0.0, 5.5)])
		var tm := _ground_paint()
		tm.albedo_texture = _rail_texture()
		tm.texture_repeat = true
		tie.material_override = tm
		_overlay_root.add_child(tie)


func _add_portal(p: Vector2, into: Vector2, rail: bool) -> void:
	_overlay_root.add_child(TunnelPortal.node(Vector3(p.x, _surface(p.x, p.y) - 0.5, p.y), into, 4.5 if rail else 6.0))


## Paint for things that lie on the land: lit and shadowed like the land, so they do not float over it.
func _ground_paint() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = 0.95
	m.metallic_specular = 0.2
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _land_poly(id: int) -> PackedVector2Array:
	return _scenery.natural.plots[id]["poly"] as PackedVector2Array


static func _rail_texture() -> ImageTexture:
	var img: Image = Image.create(16, 8, false, Image.FORMAT_RGBA8)
	for y: int in range(8):
		for x: int in range(16):
			var col: Color = Color(0.45, 0.40, 0.34)
			if y < 3:
				col = Color(0.30, 0.22, 0.16)
			if x == 3 or x == 4 or x == 11 or x == 12:
				col = Color(0.82, 0.83, 0.86)
			img.set_pixel(x, y, col)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func _outline_points(rect: Rect2) -> PackedVector2Array:
	var pts: PackedVector2Array = PackedVector2Array()
	pts.append(rect.position)
	pts.append(Vector2(rect.end.x, rect.position.y))
	pts.append(rect.end)
	pts.append(Vector2(rect.position.x, rect.end.y))
	pts.append(rect.position)
	return pts


func _plot_rect_tiles(id: int) -> Rect2:
	return Rect2(Vector2(_region.plot_origin(id)), Vector2(_region.plot_dims(id))).grow(-1.5)


func _outlines() -> ArrayMesh:
	var parts: Array = []
	for id: int in _eligible:
		if not _eligible[id]:
			continue
		var status: String = str(_region.plots[id]["status"])
		var col: Color = Color(1.0, 0.82, 0.30, 0.95) if status == "player" else (Color(0.95, 0.96, 1.0, 0.9) if status == "town" else Color(0.75, 1.0, 0.70, 0.9))
		if _scenery != null:
			continue # the natural map shows a land's limits only when it is pointed at or picked
		parts.append(_fill_surface(id, Color(col.r, col.g, col.b, 0.13)))
		parts.append(_draped_path(_outline_points(_plot_rect_tiles(id)), 2.6, 1.6, col, true, 6.0, false))
	return _mesh_from(parts)


func _fill_mesh(id: int, colour: Color) -> ArrayMesh:
	var r: Rect2 = _plot_rect_tiles(id)
	var nxc: int = maxi(1, int(r.size.x / 8.0))
	var nzc: int = maxi(1, int(r.size.y / 8.0))
	var v: PackedVector3Array = PackedVector3Array()
	var c: PackedColorArray = PackedColorArray()
	var uv: PackedVector2Array = PackedVector2Array()
	var idx: PackedInt32Array = PackedInt32Array()
	for j: int in range(nzc + 1):
		for i: int in range(nxc + 1):
			var x: float = r.position.x + r.size.x * float(i) / float(nxc)
			var z: float = r.position.y + r.size.y * float(j) / float(nzc)
			v.append(Vector3(x, _ground(x, z) + 1.0, z))
			c.append(colour)
			uv.append(Vector2(float(i) / float(nxc), float(j) / float(nzc)))
	for j: int in range(nzc):
		for i: int in range(nxc):
			var a: int = j * (nxc + 1) + i
			idx.append_array(PackedInt32Array([a, a + 1, a + nxc + 1, a + 1, a + nxc + 2, a + nxc + 1]))
	return _mesh_from([{"v": v, "c": c, "uv": uv, "i": idx}])


func _add_cities() -> void:
	_legacy_plans.clear()
	var boxes: Array[Transform3D] = []
	var box_cols: Array[Color] = []
	for p: Dictionary in _region.plots:
		var id: int = int(p["id"])
		if not (p["rect"] as Rect2i).has_area():
			continue
		var status: String = str(p["status"])
		if (status != "player" and status != "town") or not _eligible.get(id, false):
			continue
		if _scenery != null:
			if status != "player":
				_add_town(p, id, boxes, box_cols)
				continue
			# The player's own city is drawn from its real plan, never as a made-up town.
			var own: PackedByteArray = p.get("plan", PackedByteArray())
			if own.size() == RegionMap.PLAN_SIZE * RegionMap.PLAN_SIZE:
				_cache_plan(id, own)
				_add_plan(id, own, _plot_rect_tiles(id))
			if not str(p.get("save", "")).is_empty() and (_world == null or id != _region.current_plot):
				_legacy_plans.append(id)
			var mid: Vector2 = _plot_rect_tiles(id).get_center()
			_add_town_label("%s  ·  %s" % [str(p["name"]), UiTheme.number(_display_population(p))], mid, 26.0, Color(1.0, 0.90, 0.62))
			continue
		var r: Rect2 = _plot_rect_tiles(id)
		var centre: Vector2 = r.get_center()
		var top: float = 0.0
		if status == "player":
			var plan: PackedByteArray = p.get("plan", PackedByteArray())
			if plan.size() == RegionMap.PLAN_SIZE * RegionMap.PLAN_SIZE:
				_cache_plan(id, plan)
				_add_plan(id, plan, r)
			if not str(p.get("save", "")).is_empty() and (_world == null or id != _region.current_plot):
				_legacy_plans.append(id)
		# Buildings: the saved skyline of the place stands on its square.
		var sky: PackedFloat32Array = p["skyline"] as PackedFloat32Array
		if not sky.is_empty():
			var cols_n: int = 6
			var rows_n: int = maxi(1, int(ceil(float(sky.size()) / float(cols_n))))
			var span: Vector2 = r.size * 0.5
			for i: int in range(sky.size()):
				var cx: int = i % cols_n
				var cy: int = i / cols_n
				var x: float = centre.x - span.x * 0.5 + span.x * (float(cx) + 0.5) / float(cols_n)
				var z: float = centre.y - span.y * 0.5 + span.y * (float(cy) + 0.5) / float(rows_n)
				if _ground(x, z) <= 1.0 or absf(_ground(x + 5.0, z) - _ground(x - 5.0, z)) + absf(_ground(x, z + 5.0) - _ground(x, z - 5.0)) > 7.0:
					continue
				var hgt: float = 5.0 + sky[i] * 55.0
				var foot: float = minf(span.x / float(cols_n), span.y / float(rows_n)) * 0.62
				var b: Basis = Basis.from_scale(Vector3(foot, hgt, foot))
				boxes.append(Transform3D(b, Vector3(x, _surface(x, z) + hgt * 0.5, z)))
				box_cols.append(Color(0.96, 0.80, 0.52) if status == "player" else Color(0.74, 0.77, 0.84))
				top = maxf(top, hgt)
		var label := Label3D.new()
		label.text = str(p["name"])
		label.font_size = 44
		label.outline_size = 12
		label.pixel_size = 0.00042
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.fixed_size = true
		label.no_depth_test = true
		label.modulate = Color(1.0, 0.95, 0.80) if status == "player" else Color(0.95, 0.97, 1.0)
		label.outline_modulate = Color(0.05, 0.07, 0.12, 0.95)
		label.position = Vector3(centre.x, _surface(centre.x, centre.y) + top + 14.0, centre.y)
		_overlay_root.add_child(label)
	if not boxes.is_empty():
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = BoxMesh.new()
		mm.instance_count = boxes.size()
		for n: int in range(boxes.size()):
			mm.set_instance_transform(n, boxes[n])
			mm.set_instance_color(n, box_cols[n])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		if _scenery != null:
			mi.material_override = RegionScenery.wall_material()
		else:
			var bm := StandardMaterial3D.new()
			bm.vertex_color_use_as_albedo = true
			bm.roughness = 0.8
			mi.material_override = bm
		_overlay_root.add_child(mi)


func _add_town(p: Dictionary, id: int, boxes: Array[Transform3D], box_cols: Array[Color]) -> void:
	var made: Dictionary = _scenery.town(_land_poly(id), _display_population(p), int(p["seed"]))
	var streets := MeshInstance3D.new()
	streets.mesh = RegionScenery.mesh(made["streets"] as Array)
	streets.material_override = _flat_material()
	_overlay_root.add_child(streets)
	boxes.append_array(made["boxes"] as Array[Transform3D])
	box_cols.append_array(made["colours"] as Array[Color])
	var centre: Vector2 = made["centre"]
	var colour: Color = Color(1.0, 0.90, 0.62) if str(p["status"]) == "player" else Color.WHITE
	_add_town_label("%s  ·  %s" % [str(p["name"]), UiTheme.number(_display_population(p))], centre, float(made["top"]) + 18.0, colour)


func _add_town_label(text: String, at: Vector2, lift: float, colour: Color) -> void:
	var label := Label3D.new()
	label.text = text
	label.font_size = 40
	label.outline_size = 14
	label.pixel_size = 0.00042
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.fixed_size = true
	label.no_depth_test = true
	label.modulate = colour
	label.outline_modulate = Color(0.05, 0.07, 0.09, 0.95)
	label.position = Vector3(at.x, _surface(at.x, at.y) + lift, at.y)
	_overlay_root.add_child(label)


func _add_plan(id: int, plan: PackedByteArray, r: Rect2) -> void:
	var tex: ImageTexture = RegionScreen._plan_texture(plan)
	var m := _fill_mesh_rect(r, Color(1, 1, 1, 0.80))
	var mi := MeshInstance3D.new()
	mi.mesh = m
	var mat := _flat_material()
	mat.albedo_texture = tex
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mi.material_override = mat
	mi.name = "Plan%d" % id
	_overlay_root.add_child(mi)


func _fill_mesh_rect(r: Rect2, colour: Color) -> ArrayMesh:
	var nxc: int = maxi(1, int(r.size.x / 8.0))
	var nzc: int = maxi(1, int(r.size.y / 8.0))
	var v: PackedVector3Array = PackedVector3Array()
	var c: PackedColorArray = PackedColorArray()
	var uv: PackedVector2Array = PackedVector2Array()
	var idx: PackedInt32Array = PackedInt32Array()
	for j: int in range(nzc + 1):
		for i: int in range(nxc + 1):
			var x: float = r.position.x + r.size.x * float(i) / float(nxc)
			var z: float = r.position.y + r.size.y * float(j) / float(nzc)
			v.append(Vector3(x, _surface(x, z) + 1.1, z))
			c.append(colour)
			uv.append(Vector2(float(i) / float(nxc), float(j) / float(nzc)))
	for j: int in range(nzc):
		for i: int in range(nxc):
			var a: int = j * (nxc + 1) + i
			idx.append_array(PackedInt32Array([a, a + 1, a + nxc + 1, a + 1, a + nxc + 2, a + nxc + 1]))
	return _mesh_from([{"v": v, "c": c, "uv": uv, "i": idx}])


func _cache_plan(id: int, plan: PackedByteArray) -> void:
	_plan_bytes[id] = plan.duplicate()


## One read-only preview per frame for cities whose saved picture is missing.
func _process(delta: float) -> void:
	if not visible or _region == null:
		return
	if not _legacy_plans.is_empty():
		var id: int = _legacy_plans.pop_front()
		if _region.backfill_plot_plan(id):
			_build_dynamic()
			_set_overlays()
	_keys(delta)


# ------------------------------------------------------------------------------------------------------------- camera

func _apply_camera() -> void:
	_target.x = clampf(_target.x, 0.0, float(_tiles_x))
	_target.z = clampf(_target.z, 0.0, float(_tiles_z))
	_target.y = _surface(_target.x, _target.z)
	_dist = clampf(_dist, 90.0, float(maxi(_tiles_x, _tiles_z)) * 1.7)
	_pitch = clampf(_pitch, deg_to_rad(18.0), deg_to_rad(80.0))
	var basis: Basis = Basis(Vector3.UP, _yaw) * Basis(Vector3.RIGHT, -_pitch)
	_camera.look_at_from_position(_target + basis * Vector3(0.0, 0.0, _dist), _target, Vector3.UP)
	if _env != null:
		_env.fog_depth_begin = _dist * 1.15
		_env.fog_depth_end = _dist * 1.15 + 2800.0


func _pan(screen_delta: Vector2) -> void:
	var scale: float = _dist * 0.0018
	var right: Vector3 = Basis(Vector3.UP, _yaw) * Vector3.RIGHT
	var fwd: Vector3 = Basis(Vector3.UP, _yaw) * Vector3(0, 0, -1)
	_target -= right * screen_delta.x * scale
	_target += fwd * screen_delta.y * scale * (1.0 / maxf(sin(_pitch), 0.35)) * -1.0
	_apply_camera()


func _keys(delta: float) -> void:
	if get_viewport() == null or get_viewport().gui_get_focus_owner() is LineEdit or not _container.is_visible_in_tree():
		return
	var dir: Vector2 = Vector2.ZERO
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		dir.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		dir.x += 1.0
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		dir.y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		dir.y += 1.0
	var turn: float = 0.0
	if Input.is_key_pressed(KEY_Q):
		turn -= 1.0
	if Input.is_key_pressed(KEY_E):
		turn += 1.0
	if dir == Vector2.ZERO and turn == 0.0:
		return
	var right: Vector3 = Basis(Vector3.UP, _yaw) * Vector3.RIGHT
	var fwd: Vector3 = Basis(Vector3.UP, _yaw) * Vector3(0, 0, -1)
	_target += (right * dir.x - fwd * dir.y) * _dist * 0.9 * delta
	_yaw += turn * delta * 1.4
	_apply_camera()


func _on_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		if _drag_turn:
			_yaw -= mm.relative.x * 0.006
			_pitch += mm.relative.y * 0.004
			_apply_camera()
		elif _drag_pan:
			_pan(mm.relative)
		else:
			_set_hover(_plot_under(mm.position))
	elif event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		match mb.button_index:
			MOUSE_BUTTON_RIGHT:
				_drag_pan = mb.pressed
			MOUSE_BUTTON_MIDDLE:
				_drag_turn = mb.pressed
			MOUSE_BUTTON_WHEEL_UP:
				if mb.pressed:
					_dist *= 0.88
					_apply_camera()
			MOUSE_BUTTON_WHEEL_DOWN:
				if mb.pressed:
					_dist *= 1.14
					_apply_camera()
			MOUSE_BUTTON_LEFT:
				if mb.pressed:
					_click(_plot_under(mb.position))


func _unhandled_key_input(event: InputEvent) -> void:
	if visible and not _title_mode and event is InputEventKey and (event as InputEventKey).pressed and (event as InputEventKey).keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		close()


## The ground point under a screen position, found by following the ray down to the land.
func _ground_hit(pos: Vector2) -> Variant:
	var origin: Vector3 = _camera.project_ray_origin(pos)
	var dir: Vector3 = _camera.project_ray_normal(pos)
	var t: float = 0.0
	var prev: float = 0.0
	for _i: int in range(900):
		t += 4.0
		var p: Vector3 = origin + dir * t
		if p.y < -20.0:
			return null
		if p.x < -float(MARGIN) or p.z < -float(MARGIN) or p.x > float(_tiles_x + MARGIN) or p.z > float(_tiles_z + MARGIN):
			prev = t
			continue
		if p.y <= _surface(p.x, p.z):
			# One refinement step between the last two samples.
			var lo: float = prev
			var hi: float = t
			for _k: int in range(6):
				var mid: float = (lo + hi) * 0.5
				var q: Vector3 = origin + dir * mid
				if q.y <= _surface(q.x, q.z):
					hi = mid
				else:
					lo = mid
			return origin + dir * hi
		prev = t
	return null


func _plot_under(pos: Vector2) -> int:
	var hit: Variant = _ground_hit(pos)
	if hit == null:
		return -1
	var p: Vector3 = hit as Vector3
	if _scenery != null:
		for i: int in range(_scenery.natural.plots.size()):
			if Geometry2D.is_point_in_polygon(Vector2(p.x, p.z), _land_poly(i)):
				return i
		return -1
	var id: int = _region.plot_at_cell(Vector2i(floori(p.x / float(RegionLand.CELL_TILES)), floori(p.z / float(RegionLand.CELL_TILES))))
	return id


func _set_hover(id: int) -> void:
	if id != _hover:
		_hover = id
		_set_overlays()
		_refresh_panel()


func _click(id: int) -> void:
	if id < 0 or not _eligible.get(id, false):
		if _mode == "select":
			_selected = -1
			_set_overlays()
			_refresh_panel()
		return
	if _mode == "select":
		_selected = id
		_set_overlays()
		_refresh_panel()
		return
	if _region.has_corridors():
		exit_requested.emit(id, _mode)
		return
	# Drawing a road or railway link between two squares.
	if _pending < 0:
		_pending = id
		_message.text = "Now click the square it should reach."
	elif id == _pending:
		_pending = -1
		_message.text = "Link cancelled."
	else:
		var kind: String = "road" if _mode == "road" else "rail"
		var added: bool = _region.toggle_link(_pending, id, kind)
		if persist:
			_region.save()
		_message.text = "%s link %s: %s and %s." % [kind.capitalize(), "drawn" if added else "removed", str(_region.plots[_pending]["name"]) if _is_named(_pending) else "this square", str(_region.plots[id]["name"]) if _is_named(id) else "that square"]
		_pending = -1
		_build_dynamic()
	_set_overlays()
	_refresh_panel()


func _is_named(id: int) -> bool:
	return str(_region.plots[id]["status"]) != "free"


func _set_overlays() -> void:
	if _hover_mesh == null or not is_instance_valid(_hover_mesh):
		return
	_hover_mesh.mesh = null
	_select_mesh.mesh = null
	_pending_mesh.mesh = null
	if _scenery != null:
		if _hover >= 0 and _eligible.get(_hover, false) and _hover != _selected:
			_hover_mesh.mesh = RegionScenery.mesh(_scenery.land(_land_poly(_hover), Color(1, 1, 1, 0.95), 0.2, 3.6))
		if _selected >= 0 and _eligible.get(_selected, false):
			_select_mesh.mesh = RegionScenery.mesh(_scenery.land(_land_poly(_selected), Color(1.0, 0.80, 0.22, 1.0), 0.18, 4.6))
		return
	if _hover >= 0 and _eligible.get(_hover, false) and _hover != _selected:
		_hover_mesh.mesh = _mesh_from([_fill_surface(_hover, Color(1, 1, 1, 0.28)), _draped_path(_outline_points(_plot_rect_tiles(_hover)), 3.0, 2.2, Color(1, 1, 1, 0.95), true, 6.0, false)])
	if _selected >= 0 and _eligible.get(_selected, false):
		_select_mesh.mesh = _mesh_from([_fill_surface(_selected, Color(1.0, 0.85, 0.30, 0.22)), _draped_path(_outline_points(_plot_rect_tiles(_selected)), 3.6, 2.4, Color(1.0, 0.82, 0.20, 1.0), true, 6.0, false)])
	if _pending >= 0:
		_pending_mesh.mesh = _mesh_from([_fill_surface(_pending, Color(0.3, 0.8, 1.0, 0.30)), _draped_path(_outline_points(_plot_rect_tiles(_pending)), 3.6, 2.4, Color(0.3, 0.85, 1.0, 1.0), true, 6.0, false)])


func _fill_surface(id: int, colour: Color) -> Dictionary:
	var m: ArrayMesh = _fill_mesh(id, colour)
	var arr: Array = m.surface_get_arrays(0)
	return {"v": arr[Mesh.ARRAY_VERTEX], "c": arr[Mesh.ARRAY_COLOR], "uv": arr[Mesh.ARRAY_TEX_UV], "i": arr[Mesh.ARRAY_INDEX]}


# ------------------------------------------------------------------------------------------------------------------ UI

func _build_ui() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = UiTheme.get_theme()
	add_child(_root)
	_container = SubViewportContainer.new()
	_container.set_anchors_preset(Control.PRESET_FULL_RECT)
	_container.stretch = true
	_container.mouse_filter = Control.MOUSE_FILTER_STOP
	_container.gui_input.connect(_on_gui_input)
	_container.mouse_exited.connect(func() -> void: _set_hover(-1))
	_root.add_child(_container)
	_viewport = SubViewport.new()
	_viewport.own_world_3d = true
	_viewport.msaa_3d = Viewport.MSAA_4X
	_viewport.handle_input_locally = false
	_viewport.physics_object_picking = false
	_viewport.size = Vector2i(1280, 720)
	_container.add_child(_viewport)
	_camera = Camera3D.new()
	_camera.fov = 38.0
	_camera.near = 5.0
	_camera.far = 11000.0
	_viewport.add_child(_camera)
	_title = UiTheme.label("Region map", 24)
	_title.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_title.offset_left = TITLE_LEFT
	_title.offset_top = 16.0
	_title.add_theme_color_override("font_color", Color(1, 1, 1))
	_title.add_theme_color_override("outline_color", Color(0.04, 0.06, 0.10, 0.9))
	_title.add_theme_constant_override("outline_size", 4)
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_title)
	_panel = PanelContainer.new()
	_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_panel.offset_left = -PANEL_WIDTH - 16.0
	_panel.offset_right = -16.0
	_panel.offset_top = 16.0
	_panel.add_theme_stylebox_override("panel", UiTheme.window_box(12))
	_root.add_child(_panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	_panel.add_child(box)
	_stats = UiTheme.label("", 13, UiTheme.MUTED)
	box.add_child(_stats)
	_info = UiTheme.label("", 14)
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info.custom_minimum_size.x = PANEL_WIDTH - 24.0
	box.add_child(_info)
	_primary = UiTheme.button("Found a city here", _on_primary)
	_primary.custom_minimum_size.y = 44.0
	box.add_child(_primary)
	var tool_label: Label = UiTheme.label("On the map", 13, UiTheme.MUTED)
	box.add_child(tool_label)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	box.add_child(row)
	var group := ButtonGroup.new()
	for entry: Array in [["select", "Look"], ["road", "Road link"], ["rail", "Rail link"]]:
		var b := Button.new()
		b.text = str(entry[1])
		b.toggle_mode = true
		b.button_group = group
		b.button_pressed = entry[0] == "select"
		b.custom_minimum_size = Vector2(96, 38)
		b.set_meta("mode", entry[0])
		b.pressed.connect(func() -> void: _set_mode(str(b.get_meta("mode"))))
		UiTheme.enable_keyboard(b)
		row.add_child(b)
		_tools.append(b)
	_message = UiTheme.label("", 13, UiTheme.MUTED)
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_message)
	_fund = UiTheme.button("Pay $10,000 into the airport", func() -> void: fund_requested.emit(10000))
	box.add_child(_fund)
	_towns = CheckBox.new()
	_towns.text = "Computer towns"
	_towns.tooltip_text = "Off: only your own cities are your neighbours. The towns come back when you switch it on again."
	_towns.toggled.connect(func(on: bool) -> void: towns_toggled.emit(on))
	box.add_child(_towns)
	_back = UiTheme.button("Back to my city", func() -> void: close())
	_back.custom_minimum_size.y = 44.0
	box.add_child(_back)
	_hint = UiTheme.label("Left click: pick a land · Right drag or W A S D: move · Wheel: zoom · Middle drag or Q E: turn", 13)
	_hint.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_hint.offset_left = TITLE_LEFT
	_hint.offset_top = -34.0
	_hint.add_theme_color_override("font_color", Color(1, 1, 1))
	_hint.add_theme_color_override("outline_color", Color(0.04, 0.06, 0.10, 0.9))
	_hint.add_theme_constant_override("outline_size", 3)
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_hint)


func _set_mode(mode: String) -> void:
	_mode = mode
	_pending = -1
	if mode == "select":
		_message.text = ""
	elif _region.has_corridors():
		_message.text = "Click a city to add a %s exit to the highway%s. You pay from the city you are in." % [mode, "" if mode == "road" else "/railway"]
	else:
		_message.text = "Click the first square, then the square it should reach. Click the same pair again to take the link away."
	_set_overlays()
	_refresh_panel()


func _on_primary() -> void:
	if _selected < 0:
		return
	if str(_region.plots[_selected]["status"]) != "player" and not RegionSamples.kind_of(_region.plots[_selected]).is_empty():
		sample_requested.emit(_selected)
	elif _title_mode and str(_region.plots[_selected]["status"]) != "player":
		found_requested.emit(_selected, str(_region.plots[_selected]["name"]))
	elif _selected != _region.current_plot or _title_mode:
		travel_requested.emit(_selected)
	else:
		close()


func _refresh_panel() -> void:
	if _info == null or _region == null:
		return
	var cities: int = 0
	var population: int = 0
	for p: Dictionary in _region.plots:
		if str(p["status"]) == "player" and (p["rect"] as Rect2i).has_area():
			cities += 1
			population += _display_population(p)
	_stats.text = "%d saved cit%s · %s people · %d road and %d rail links drawn" % [cities, "y" if cities == 1 else "ies", UiTheme.number(population), _count_links("road"), _count_links("rail")]
	_towns.set_pressed_no_signal(_region.computer_towns)
	_fund.visible = not _title_mode and not _region.project_done()
	var id: int = _hover if _hover >= 0 else _selected
	if id < 0 or not _region.plots[id].has("rect"):
		_info.text = "Point at a city land to see it. Click one to choose it."
		_primary.visible = false
		return
	var offered: bool = _eligible.get(id, false)
	var p: Dictionary = _region.plots[id]
	var lines: PackedStringArray = PackedStringArray()
	var status: String = str(p["status"])
	if status == "player" or status == "town":
		lines.append(str(p["name"]))
	lines.append("Terrain: " + _terrain_words(id))
	if _scenery != null:
		var cells: int = (p["rect"] as Rect2i).get_area()
		lines.append("Large land, lots of room to grow" if cells >= 6 else ("Medium land" if cells >= 4 else "Small land, a compact town"))
	if not offered:
		lines.append("Nobody can build here.")
	else:
		match status:
			"player":
				lines.append("Your city · %s people" % UiTheme.number(_display_population(p)))
			"town":
				var sample: Dictionary = RegionSamples.kind_of(p)
				if sample.is_empty():
					lines.append("A town of %s people. You can found your own city on this land." % UiTheme.number(int(p["pop"])))
				else:
					lines.append("Sample %s · %s people. %s Opening it gives you your own copy, paused." % [str(sample["label"]).to_lower(), UiTheme.number(int(p["pop"])), str(sample["blurb"])])
			_:
				lines.append("Empty. Free for a new city.")
		var pr: Dictionary = _profiles.get(id, {})
		if not pr.is_empty():
			lines.append("%d%% of it can be built on" % roundi(float(pr["buildable"]) * 100.0))
		if status == "player" or _region.has_corridors():
			var e: Dictionary = _region.exits_of(id)
			var jam: float = _region.jam_of(id)
			var line: String = "Exits to the highway: %d road, %d rail" % [int(e["road"]), int(e["rail"])]
			if status == "player":
				line += " · " + ("jammed %d%%. Buy more exits." % roundi(jam * 100.0) if jam > 0.02 else "traffic flows")
			lines.append(line)
			lines.append("Next exit: road %s, rail %s" % [UiTheme.money(_region.exit_price(id, "road")), UiTheme.money(_region.exit_price(id, "rail"))])
	if _world != null and id == _region.current_plot:
		lines.append("You are here.")
	_info.text = "\n".join(lines)
	# The button belongs to the chosen square, not to the one pointed at.
	var s: int = _selected
	_primary.visible = _mode == "select" and s >= 0 and _eligible.get(s, false)
	if _primary.visible:
		var sp: String = str(_region.plots[s]["status"])
		var here: bool = _world != null and s == _region.current_plot
		_primary.text = "Back to this city" if here and not _title_mode else ("Open " + str(_region.plots[s]["name"]) if sp == "player" else ("Open this sample city" if not RegionSamples.kind_of(_region.plots[s]).is_empty() else "Found a city here"))
		_primary.disabled = here and _title_mode and false


func _count_links(kind: String) -> int:
	var n: int = 0
	for l: Dictionary in _region.links:
		if str(l["kind"]) == kind:
			n += 1
	return n


static func _display_population(p: Dictionary) -> int:
	return int(p.get("pop", 0))


# Used by tools/shot_region.gd and the tests.
func debug_hover_plot(id: int) -> void:
	_set_hover(id)


func debug_select_plot(id: int) -> void:
	_click(id)


func debug_mode(mode: String) -> void:
	_set_mode(mode)


func debug_camera(target: Vector3, dist: float, yaw_deg: float, pitch_deg: float) -> void:
	_target = target
	_dist = dist
	_yaw = deg_to_rad(yaw_deg)
	_pitch = deg_to_rad(pitch_deg)
	_apply_camera()


func plot_is_offered(id: int) -> bool:
	return _eligible.get(id, false)
