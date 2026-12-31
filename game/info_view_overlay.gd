class_name InfoViewOverlay
extends Node3D
## Renders terrain-conforming heatmap overlays for power, water, land value, pollution, traffic, crime, and services.

enum ViewMode { NONE, POWER, WATER, LAND_VALUE, POLLUTION, NOISE, TRAFFIC, CRIME, POLICE, FIRE, HEALTH, EDUCATION, ZONES, HOMES, FOOT, PARKING, RUBBISH, SEWAGE, WATER_POLLUTION }

const ROWS_PER_FRAME: int = 24
const STATIONS_PER_FRAME: int = 4
## While a land brush is being dragged the map waits for a short rest instead of following every stroke.
const RESHAPE_WAIT: float = 0.3
## Red is kept for places that need power or water and have none; empty land stays plain.
const MISSING: Color = Color(0.92, 0.18, 0.16, 0.70)
const EMPTY_LAND: Color = Color(0.1, 0.1, 0.1, 0.15)
const HOMELESS: Color = Color(0.92, 0.18, 0.16, 0.80)
const CRAMPED: Color = Color(0.95, 0.62, 0.15, 0.75)
const ROOMY: Color = Color(0.25, 0.55, 0.95, 0.75)
const VALUE_LOW: Color = Color(0.13, 0.17, 0.34, 0.60)
const VALUE_HIGH: Color = Color(1.0, 0.86, 0.30, 0.80)
const PARKING_OFF: Color = Color(0.50, 0.50, 0.50, 0.70)
const PARKING_SHORT: Color = Color(0.95, 0.60, 0.15, 0.75)
const PARKING_OK: Color = Color(0.25, 0.55, 0.95, 0.75)
## In the police, fire, health and school views each building also shows whether help reaches it, and why not.
const REASON_COLORS: Dictionary = {
	ServiceGaps.Reason.COVERED: Color(0.22, 0.74, 0.32, 0.85),
	ServiceGaps.Reason.TOO_FAR: Color(0.90, 0.16, 0.14, 0.90),
	ServiceGaps.Reason.JAM: Color(0.08, 0.80, 0.85, 0.90),
	ServiceGaps.Reason.FULL: Color(0.56, 0.22, 0.82, 0.90),
	ServiceGaps.Reason.SHORT_STAFF: Color(0.98, 0.50, 0.78, 0.90),
	ServiceGaps.Reason.NO_ROAD: Color(0.24, 0.13, 0.07, 0.95),
}
const SERVICE_KINDS: Dictionary = {ViewMode.POLICE: "police", ViewMode.FIRE: "fire", ViewMode.HEALTH: "health", ViewMode.EDUCATION: "education"}

signal mode_changed(mode: ViewMode)

var sim_world: SimWorld
var current_mode: ViewMode = ViewMode.NONE
var _mesh_inst: MeshInstance3D
var _material: StandardMaterial3D
var _image: Image
var _texture: ImageTexture
var _next_row: int = -1
var _gaps: ServiceGaps = ServiceGaps.new()
var _looking: bool = false # the monthly sweep is still going through the stations
var _reshape_in: float = -1.0 # seconds until the map is laid over reshaped land again; below zero when it already fits


func setup(p_world: SimWorld) -> void:
	sim_world = p_world
	_build_overlay_mesh()
	_reshape_in = -1.0
	sim_world.wide.terrain_changed.connect(func(_rect: Rect2i) -> void: _reshape_in = RESHAPE_WAIT)
	sim_world.month_passed.connect(func(_m: int, _t: int) -> void:
		if current_mode != ViewMode.NONE and current_mode != ViewMode.ZONES:
			_next_row = 0
	)
	sim_world.utilities_changed.connect(func() -> void:
		if current_mode == ViewMode.POWER or current_mode == ViewMode.WATER:
			_next_row = 0
		if current_mode == ViewMode.SEWAGE or current_mode == ViewMode.WATER_POLLUTION:
			_next_row = 0
	)
	sim_world.services_changed.connect(func() -> void:
		if current_mode >= ViewMode.POLICE and current_mode <= ViewMode.EDUCATION or current_mode == ViewMode.PARKING or current_mode == ViewMode.RUBBISH or current_mode == ViewMode.SEWAGE:
			_next_row = 0
	)
	set_mode(ViewMode.NONE)


func set_mode(mode: ViewMode) -> void:
	current_mode = mode
	if _mesh_inst != null:
		_mesh_inst.visible = (current_mode != ViewMode.NONE and current_mode != ViewMode.ZONES)
	if _mesh_inst != null and _mesh_inst.visible:
		if _reshape_in >= 0.0:
			_fit_to_land()
		refresh()
	mode_changed.emit(current_mode)


## Monthly updates sweep down the map over several frames; only switching the view redraws everything at once.
func _process(delta: float) -> void:
	if _reshape_in >= 0.0 and _mesh_inst != null and _mesh_inst.visible:
		_reshape_in -= delta
		if _reshape_in < 0.0:
			_fit_to_land()
	if _next_row < 0 or sim_world == null or _image == null:
		return
	if _next_row == 0 and SERVICE_KINDS.has(current_mode):
		if not _looking:
			_looking = true
			_gaps.begin(sim_world, str(SERVICE_KINDS[current_mode]))
		if not _gaps.step(sim_world, STATIONS_PER_FRAME):
			return
	_looking = false
	var end_row: int = mini(sim_world.height, _next_row + ROWS_PER_FRAME)
	_paint_rows(_next_row, end_row)
	_next_row = end_row if end_row < sim_world.height else -1
	_texture.update(_image)


func refresh() -> void:
	if sim_world == null or _image == null:
		return
	_next_row = -1
	_looking = false
	if SERVICE_KINDS.has(current_mode):
		_gaps.prepare(sim_world, str(SERVICE_KINDS[current_mode]))
	_paint_rows(0, sim_world.height)
	_texture.update(_image)


func _paint_rows(y_start: int, y_end: int) -> void:
	for y: int in range(y_start, y_end):
		for x: int in range(sim_world.width):
			_image.set_pixel(x, y, _pixel(x, y))


## The ground keeps the view's own colours; a building in a service view takes the colour of its reason.
func _pixel(x: int, y: int) -> Color:
	if SERVICE_KINDS.has(current_mode):
		var id: int = sim_world.tile_to_building[y * sim_world.width + x]
		if id >= 0 and not bool((sim_world.buildings.get(id, {}) as Dictionary).get("abandoned", false)):
			return REASON_COLORS[_gaps.reason_at(sim_world, x, y)] as Color
	return color_for_mode(current_mode, sim_world, x, y)


func get_pixel_color(tx: int, ty: int) -> Color:
	return _image.get_pixel(tx, ty)


static func color_for_mode(mode: ViewMode, world: SimWorld, tx: int, ty: int) -> Color:
	match mode:
		ViewMode.POWER:
			var has_p: bool = int(world.utilities.power_layer.get_value(tx, ty)) == 1
			return Color(0.20, 0.90, 0.30, 0.65) if has_p else _missing_color(world, tx, ty)
		ViewMode.WATER:
			var has_w: bool = int(world.utilities.water_layer.get_value(tx, ty)) == 1
			return Color(0.20, 0.70, 0.95, 0.65) if has_w else _missing_color(world, tx, ty)
		ViewMode.LAND_VALUE:
			var t: float = clampf(world.land_value_layer.get_value(tx, ty) / 255.0, 0.0, 1.0)
			return VALUE_LOW.lerp(VALUE_HIGH, t)
		ViewMode.POLLUTION:
			var p: float = clampf(world.pollution_air_layer.get_value(tx, ty) / 160.0, 0.0, 1.0)
			return Color(0.2, 0.8, 0.3, 0.15).lerp(Color(0.65, 0.20, 0.10, 0.78), p)
		ViewMode.NOISE:
			var n: float = clampf(world.noise_layer.get_value(tx, ty) / 160.0, 0.0, 1.0)
			return Color(0.2, 0.6, 0.95, 0.25).lerp(Color(0.95, 0.2, 0.2, 0.8), n)
		ViewMode.TRAFFIC:
			if not world.road_graph.has_road(Vector2i(tx, ty)):
				return Color(0.1, 0.1, 0.1, 0.15)
			var tr: float = clampf(world.traffic_layer.get_value(tx, ty) / 255.0, 0.0, 1.0)
			return Color(0.2, 0.85, 0.3, 0.7).lerp(Color(0.95, 0.15, 0.15, 0.85), tr)
		ViewMode.CRIME:
			var cr: float = clampf(world.crime_layer.get_value(tx, ty) / 160.0, 0.0, 1.0)
			return Color(0.2, 0.5, 0.85, 0.25).lerp(Color(0.95, 0.15, 0.15, 0.78), cr)
		ViewMode.POLICE:
			var cp: float = clampf(world.coverage_police_layer.get_value(tx, ty) / 255.0, 0.0, 1.0)
			return Color(0.2, 0.2, 0.2, 0.2).lerp(Color(0.15, 0.45, 0.98, 0.75), cp)
		ViewMode.FIRE:
			var cf: float = clampf(world.coverage_fire_layer.get_value(tx, ty) / 255.0, 0.0, 1.0)
			return Color(0.2, 0.2, 0.2, 0.2).lerp(Color(0.98, 0.35, 0.15, 0.75), cf)
		ViewMode.HEALTH:
			var ch: float = clampf(world.coverage_health_layer.get_value(tx, ty) / 255.0, 0.0, 1.0)
			return Color(0.2, 0.2, 0.2, 0.2).lerp(Color(0.95, 0.95, 0.95, 0.75), ch)
		ViewMode.EDUCATION:
			var ce: float = clampf(world.coverage_education_layer.get_value(tx, ty) / 255.0, 0.0, 1.0)
			return Color(0.2, 0.2, 0.2, 0.2).lerp(Color(0.98, 0.72, 0.15, 0.75), ce)
		ViewMode.HOMES:
			return _home_color(world, tx, ty)
		ViewMode.FOOT:
			if not world.road_graph.has_road(Vector2i(tx, ty)):
				return Color(0.1, 0.1, 0.1, 0.15)
			var walkers: float = float(FootTraffic.of(world).get(Vector2i(tx, ty), 0.0))
			return Color(0.75, 0.75, 0.75, 0.45).lerp(Color(0.62, 0.16, 0.85, 0.9), clampf(sqrt(walkers / 150.0), 0.0, 1.0))
		ViewMode.PARKING:
			return _parking_color(world, tx, ty)
		ViewMode.RUBBISH:
			return _rubbish_color(world, tx, ty)
		ViewMode.SEWAGE:
			return _sewage_color(world, tx, ty)
		ViewMode.WATER_POLLUTION:
			return _water_pollution_color(world, tx, ty)
		_:
			return Color(0, 0, 0, 0)


## Homes by the room each person has; red where people have lost their home.
static func _home_color(world: SimWorld, tx: int, ty: int) -> Color:
	if world.slums.homes.has(Vector2i(tx, ty)):
		return HOMELESS
	var id: int = world.tile_to_building[ty * world.width + tx]
	var b: Dictionary = world.buildings.get(id, {}) as Dictionary
	if b.is_empty() or int(b.get("zone_cat", Zones.Category.NONE)) != Zones.Category.RESIDENTIAL:
		return EMPTY_LAND
	if float(b.get("homeless", 0.0)) >= 1.0:
		return HOMELESS
	var t: float = clampf((HousingSystem.space_of(world, b) - 10.0) / 40.0, 0.0, 1.0)
	return CRAMPED.lerp(ROOMY, t)


## Parking colours only shop and industry plots: grey with the switch off,
## orange where parking is short, blue where it is covered.
static func _parking_color(world: SimWorld, tx: int, ty: int) -> Color:
	var id: int = world.tile_to_building[ty * world.width + tx]
	var b: Dictionary = world.buildings.get(id, {}) as Dictionary
	if b.is_empty() or (int(b.get("zone_cat", Zones.Category.NONE)) != Zones.Category.COMMERCIAL and int(b.get("zone_cat", Zones.Category.NONE)) != Zones.Category.INDUSTRIAL):
		return EMPTY_LAND
	if not bool(world.options.parking):
		return PARKING_OFF
	if world.parking.short_at(Vector2i(tx, ty)):
		return PARKING_SHORT
	return PARKING_OK


## Rubbish colours tiles covered by a landfill, green to red as the
## pile grows; everything else is empty land.
static func _rubbish_color(world: SimWorld, tx: int, ty: int) -> Color:
	for s_v: Variant in world.services.service_buildings.values():
		var s: Dictionary = s_v as Dictionary
		if str(s.get("category", "")) != "garbage":
			continue
		var origin: Vector2i = s["origin"] as Vector2i
		var sz: Vector2i = s["size"] as Vector2i
		if tx >= origin.x and tx < origin.x + sz.x and ty >= origin.y and ty < origin.y + sz.y:
			var stress: float = clampf(world.civics.garbage_stress, 0.0, 1.0)
			return Color(0.2, 0.8, 0.3, 0.65).lerp(Color(0.95, 0.15, 0.15, 0.85), stress)
	return EMPTY_LAND

## Sewage colours buildings that produce sewage (have water use).
## Green when the city treats all its sewage; red when the treatment
## capacity is exceeded.
static func _sewage_color(world: SimWorld, tx: int, ty: int) -> Color:
	var id: int = world.tile_to_building[ty * world.width + tx]
	var b: Dictionary = world.buildings.get(id, {}) as Dictionary
	if b.is_empty() or bool(b.get("abandoned", false)):
		return EMPTY_LAND
	if int(b.get("water_use", 0)) <= 0:
		return EMPTY_LAND
	var civics: CivicsSystem = world.civics
	var made: float = civics.sewage_made
	var cap: float = civics.sewage_capacity
	var stress: float = clampf(made / maxf(1.0, cap), 0.0, 1.0)
	return Color(0.2, 0.8, 0.3, 0.65).lerp(Color(0.95, 0.15, 0.15, 0.85), stress)

## Water pollution colours each tile by how polluted the local water is,
## from green (clean) to red (polluted). The data comes from the pollution
## layer, which is a coarse 4x4 grid.
static func _water_pollution_color(world: SimWorld, tx: int, ty: int) -> Color:
	var p: float = clampf(world.civics.water_pollution_at(tx, ty), 0.0, 1.0)
	return Color(0.2, 0.8, 0.3, 0.65).lerp(Color(0.95, 0.15, 0.15, 0.85), p)


static func _missing_color(world: SimWorld, tx: int, ty: int) -> Color:
	return MISSING if int(world.zone_layer.get_value(tx, ty)) != Zones.Type.NONE else EMPTY_LAND


func _fit_to_land() -> void:
	_reshape_in = -1.0
	_mesh_inst.mesh = _land_mesh()


func _build_overlay_mesh() -> void:
	if _mesh_inst != null:
		_mesh_inst.queue_free()
		_mesh_inst = null
	_image = Image.create(sim_world.width, sim_world.height, false, Image.FORMAT_RGBA8)
	_texture = ImageTexture.create_from_image(_image)

	_material = StandardMaterial3D.new()
	_material.albedo_texture = _texture
	_material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	_mesh_inst = MeshInstance3D.new()
	_mesh_inst.name = "HeatmapMesh"
	_mesh_inst.mesh = _land_mesh()
	_mesh_inst.material_override = _material
	_mesh_inst.visible = false
	add_child(_mesh_inst)


## A sheet just above the ground, following its height.
func _land_mesh() -> ArrayMesh:
	var w: int = sim_world.width
	var h: int = sim_world.height
	var ts: float = sim_world.terrain.tile_size
	var vx_count: int = w + 1
	var vy_count: int = h + 1
	var verts: PackedVector3Array = PackedVector3Array()
	var uvs: PackedVector2Array = PackedVector2Array()
	var indices: PackedInt32Array = PackedInt32Array()
	verts.resize(vx_count * vy_count)
	uvs.resize(vx_count * vy_count)
	indices.resize(w * h * 6)

	for vy: int in range(vy_count):
		for vx: int in range(vx_count):
			var idx: int = vy * vx_count + vx
			var elev: float = maxf(sim_world.terrain.get_corner_height(vx, vy), sim_world.terrain.sea_level) + 0.28
			verts[idx] = Vector3(float(vx) * ts, elev, float(vy) * ts)
			uvs[idx] = Vector2(float(vx) / float(w), float(vy) / float(h))

	var p: int = 0
	for ty: int in range(h):
		for tx: int in range(w):
			var v00: int = ty * vx_count + tx
			var v10: int = v00 + 1
			var v01: int = v00 + vx_count
			var v11: int = v01 + 1
			indices[p] = v00
			indices[p + 1] = v10
			indices[p + 2] = v11
			indices[p + 3] = v00
			indices[p + 4] = v11
			indices[p + 5] = v01
			p += 6

	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
