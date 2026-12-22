class_name DayNightController
extends Node3D
## Drives sun cycle, WorldEnvironment tone mapping/SSAO, and emissive street lights at night.

@export var cycle_duration_seconds: float = 120.0

var sim_world: SimWorld
var world_env: WorldEnvironment
var sun_light: DirectionalLight3D
var cycle_enabled: bool = true
var ssao_enabled: bool = true
var time_of_day: float = 0.42 # 0.0=midnight, 0.25=sunrise, 0.5=noon, 0.75=sunset

var _street_lights_mm: MultiMeshInstance3D
var _lamp_mat: StandardMaterial3D


func setup(p_world: SimWorld, p_env: WorldEnvironment, p_sun: DirectionalLight3D) -> void:
	sim_world = p_world
	world_env = p_env
	sun_light = p_sun
	_configure_environment()
	_ensure_street_lights()
	if sim_world != null and not sim_world.road_tiles_changed.is_connected(_on_roads_changed):
		sim_world.road_tiles_changed.connect(_on_roads_changed)
	rebuild_street_lights()
	apply_time(time_of_day)


func set_cycle_enabled(enabled: bool) -> void:
	cycle_enabled = enabled
	if not cycle_enabled:
		apply_time(0.5)


func set_ssao_enabled(enabled: bool) -> void:
	ssao_enabled = enabled
	if world_env != null and world_env.environment != null:
		world_env.environment.ssao_enabled = ssao_enabled


func is_night() -> bool:
	return time_of_day < 0.23 or time_of_day > 0.77


func _process(delta: float) -> void:
	if not cycle_enabled or cycle_duration_seconds <= 0.1:
		return
	apply_time(fmod(time_of_day + delta / cycle_duration_seconds, 1.0))


func apply_time(t: float) -> void:
	time_of_day = fmod(maxf(0.0, t), 1.0)
	var sun_angle: float = (time_of_day - 0.25) * TAU
	var elevation: float = sin(sun_angle)
	var night: bool = is_night()

	if sun_light != null:
		sun_light.rotation = Vector3(-sun_angle, deg_to_rad(30.0), 0.0)
		if elevation > 0.0:
			sun_light.light_energy = lerpf(0.35, 1.25, clampf(elevation * 1.5, 0.0, 1.0))
			sun_light.light_color = Color(1.0, 0.78, 0.55).lerp(Color(1.0, 0.98, 0.94), clampf(elevation * 2.0, 0.0, 1.0))
		else:
			sun_light.light_energy = 0.22
			sun_light.light_color = Color(0.45, 0.58, 0.85)

	if world_env != null and world_env.environment != null:
		world_env.environment.ambient_light_energy = 0.35 if night else 0.95

	if _lamp_mat != null:
		_lamp_mat.emission_enabled = night
		_lamp_mat.albedo_color = Color(1.0, 0.88, 0.55) if night else Color(0.55, 0.58, 0.62)


func rebuild_street_lights() -> void:
	if sim_world == null or _street_lights_mm == null:
		return
	var positions: Array[Vector3] = []
	var ts: float = sim_world.terrain.tile_size
	for t_v: Variant in sim_world.road_graph.road_tiles.keys():
		var t: Vector2i = t_v as Vector2i
		if (t.x + t.y) % 2 != 0:
			continue
		var pos: Vector3 = sim_world.terrain.tile_to_world(t.x, t.y)
		pos.y = maxf(pos.y, sim_world.terrain.sea_level) + 3.2
		pos.x += ts * 0.36
		positions.append(pos)

	var mm: MultiMesh = _street_lights_mm.multimesh
	mm.instance_count = positions.size()
	for i: int in range(positions.size()):
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, positions[i]))


func _on_roads_changed(_tiles: Array[Vector2i]) -> void:
	rebuild_street_lights()


func _configure_environment() -> void:
	if world_env == null:
		return
	if world_env.environment == null:
		world_env.environment = Environment.new()
	var env: Environment = world_env.environment
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.ssao_enabled = ssao_enabled
	env.glow_enabled = true
	env.glow_intensity = 0.45


func _ensure_street_lights() -> void:
	if _street_lights_mm != null:
		return
	_lamp_mat = StandardMaterial3D.new()
	_lamp_mat.albedo_color = Color(0.55, 0.58, 0.62)
	_lamp_mat.emission = Color(1.0, 0.84, 0.45)
	_lamp_mat.emission_energy_multiplier = 2.6
	_lamp_mat.emission_enabled = false

	var bulb: BoxMesh = BoxMesh.new()
	bulb.size = Vector3(0.45, 0.45, 0.45)
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = bulb

	_street_lights_mm = MultiMeshInstance3D.new()
	_street_lights_mm.name = "StreetLights"
	_street_lights_mm.multimesh = mm
	_street_lights_mm.material_override = _lamp_mat
	add_child(_street_lights_mm)
