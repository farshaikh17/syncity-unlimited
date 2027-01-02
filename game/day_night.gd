class_name DayNightController
extends Node3D
## Drives physical sky, drifting clouds, 4-split sun shadows, aerial fog, ACES exposure, and night lighting.

## From this distance on, zooming out makes fog and rain haze thinner.
const WEATHER_FOG_REACH: float = 170.0

@export var cycle_duration_seconds: float = 720.0 # 12 real minutes at 1x

const TIME_PRESETS: Dictionary = {
	"morning": 0.34,
	"noon": 0.50,
	"sunset": 0.72,
	"night": 0.04,
}

var sim_world: SimWorld
var world_env: WorldEnvironment
var sun_light: DirectionalLight3D
var camera_rig: CameraRig
var cycle_enabled: bool = true
var ssao_enabled: bool = true
var shadow_distance_scale: float = 1.0
var time_of_day_mode: String = "cycle"
var time_of_day: float = 0.42 # 0.0=midnight, 0.25=sunrise, 0.5=noon, 0.75=sunset (warm late-morning default)
var overcast: float = 0.0
## Set by the weather: 1 is normal air, more is fog and rain haze.
var weather_fog_mult: float = 1.0
var _sun_yaw_for: float = INF
var cloud_time: float = 0.0

## Reflections are re-baked only after the sun has moved this much, not every frame.
const SKY_BAKE_STEP: float = 0.03

var _sky_mat: ShaderMaterial
var _baked_elevation: float = INF
var _baked_overcast: float = INF
var _sky_bakes: int = 0
var _fog_density: float = 0.00028
var _street_lights_mm: MultiMeshInstance3D
var _lamp_mat: StandardMaterial3D
var _road_furniture: RoadFurniture
var _terrain_mats: Array[ShaderMaterial] = []
var _water_mats: Array[ShaderMaterial] = []
var _facade_mats: Array[ShaderMaterial] = []


func set_road_furniture(rf: RoadFurniture) -> void:
	_road_furniture = rf
	if _road_furniture != null:
		var cam_p: Vector3 = camera_rig.position if camera_rig != null else Vector3.ZERO
		_road_furniture.set_night(is_night(), cam_p)


func setup(p_world: SimWorld, p_env: WorldEnvironment, p_sun: DirectionalLight3D, p_cam: CameraRig = null) -> void:
	sim_world = p_world
	world_env = p_env
	sun_light = p_sun
	camera_rig = p_cam
	_configure_environment()
	_configure_sun_shadows()
	_ensure_street_lights()
	if sim_world != null and not sim_world.road_tiles_changed.is_connected(_on_roads_changed):
		sim_world.road_tiles_changed.connect(_on_roads_changed)
	rebuild_street_lights()
	apply_time_mode(time_of_day_mode)
	apply_time(time_of_day)


func register_terrain_material(mat: ShaderMaterial) -> void:
	if mat != null and not _terrain_mats.has(mat):
		_terrain_mats.append(mat)


func register_water_material(mat: ShaderMaterial) -> void:
	if mat != null and not _water_mats.has(mat):
		_water_mats.append(mat)
		mat.set_shader_parameter("time_sec", cloud_time)
		mat.set_shader_parameter("night_factor", 1.0 if is_night() else 0.0)


func register_facade_material(mat: ShaderMaterial) -> void:
	if mat != null and not _facade_mats.has(mat):
		_facade_mats.append(mat)
		mat.set_shader_parameter("night_factor", 1.0 if is_night() else 0.0)


func set_cycle_enabled(enabled: bool) -> void:
	cycle_enabled = enabled
	if not cycle_enabled:
		if time_of_day_mode == "cycle":
			apply_time(0.5)
	elif time_of_day_mode != "cycle":
		time_of_day_mode = "cycle"


func apply_time_mode(mode: String) -> void:
	time_of_day_mode = mode
	if TIME_PRESETS.has(mode):
		cycle_enabled = false
		apply_time(float(TIME_PRESETS[mode]))
	else:
		time_of_day_mode = "cycle"
		cycle_enabled = true


func set_overcast(val: float) -> void:
	overcast = clampf(val, 0.0, 1.0)
	apply_time(time_of_day)


func set_ssao_enabled(enabled: bool) -> void:
	ssao_enabled = enabled
	if world_env != null and world_env.environment != null:
		world_env.environment.ssao_enabled = ssao_enabled


## Applies the lighting half of a quality preset.
func apply_quality(s: GameSettings, part: String = "all") -> void:
	if part in ["all", "ssao"]:
		set_ssao_enabled(s.ssao_enabled)
		RenderingServer.environment_set_ssao_quality(RenderingServer.ENV_SSAO_QUALITY_LOW if s.ssao_half_res else RenderingServer.ENV_SSAO_QUALITY_MEDIUM, s.ssao_half_res, 0.5, 2, 50.0, 300.0)
	if part in ["all", "atlas"]:
		RenderingServer.directional_shadow_atlas_set_size(s.shadow_map_size, true)
	if part in ["all", "shadow_filter"]:
		RenderingServer.directional_soft_shadow_filter_set_quality(s.shadow_filter as RenderingServer.ShadowQuality)
	if part in ["all", "sun"]:
		shadow_distance_scale = s.shadow_distance_scale
		if sun_light != null:
			sun_light.shadow_enabled = s.shadows_enabled
			sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if s.shadow_splits >= 4 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
			sun_light.directional_shadow_blend_splits = s.shadow_splits >= 4
			sun_light.shadow_blur = 1.8 if s.quality_preset >= GameSettings.QualityPreset.ULTRA else (1.55 if s.quality_preset >= GameSettings.QualityPreset.HIGH else 1.25)
		_update_shadow_distance()
	if world_env != null and world_env.environment != null:
		if part in ["all", "environment"]:
			world_env.environment.glow_enabled = s.glow_enabled
			world_env.environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY if s.reflections_enabled else Environment.REFLECTION_SOURCE_DISABLED
		if part in ["all", "bounce"]:
			_apply_high_light(world_env.environment, s.quality_preset)


## Light the higher settings can afford: colour bounced off nearby surfaces and reflections (High), and light that bounces
## across the whole city (Very high). None of this needs ray tracing hardware.
func _apply_high_light(env: Environment, preset: GameSettings.QualityPreset) -> void:
	env.ssil_enabled = preset >= GameSettings.QualityPreset.HIGH
	env.ssil_radius = 6.0
	env.ssil_intensity = 0.8
	env.ssr_enabled = preset >= GameSettings.QualityPreset.HIGH
	env.ssr_max_steps = 48
	env.sdfgi_enabled = preset >= GameSettings.QualityPreset.ULTRA
	env.sdfgi_use_occlusion = true
	env.sdfgi_min_cell_size = 1.0
	env.sdfgi_energy = 0.8


func get_sky_bake_count() -> int:
	return _sky_bakes


func is_night() -> bool:
	return time_of_day < 0.23 or time_of_day > 0.77


func _process(delta: float) -> void:
	cloud_time += delta
	RenderingServer.global_shader_parameter_set("sky_cloud_time", cloud_time)
	for wm: ShaderMaterial in _water_mats:
		if wm != null:
			wm.set_shader_parameter("time_sec", cloud_time)
	_follow_camera_yaw()
	_update_shadow_distance()
	_update_fog_density()
	if cycle_enabled and cycle_duration_seconds > 0.1:
		apply_time(fmod(time_of_day + delta / cycle_duration_seconds, 1.0))


## In the city view the sun always stands to the side, so every building shows a lit and a shaded wall and throws a shadow you can see.
## The free camera keeps a flattering 3/4 daylight sun angle so noon never flattens stylized buildings.
func _sun_rotation(sun_angle: float, elevation: float) -> Vector3:
	if camera_rig == null or not camera_rig.city_view:
		if elevation >= 0.0:
			var pitch: float = deg_to_rad(lerpf(15.0, 52.0, clampf(elevation, 0.0, 1.0)))
			var azimuth: float = deg_to_rad(38.0 - (time_of_day - 0.5) * 70.0)
			return Vector3(-pitch, azimuth, 0.0)
		return Vector3(-sun_angle, deg_to_rad(38.0), 0.0)
	var swing: float = (time_of_day - 0.5) * 76.0
	return Vector3(-deg_to_rad(lerpf(17.0, 34.0, clampf(elevation, 0.0, 1.0))), camera_rig.view_yaw() + deg_to_rad(-62.0 - swing), 0.0)


## Turning the city moves the sun with it.
func _follow_camera_yaw() -> void:
	if camera_rig != null and camera_rig.city_view and not is_equal_approx(camera_rig.view_yaw(), _sun_yaw_for):
		_sun_yaw_for = camera_rig.view_yaw()
		apply_time(time_of_day)


func apply_time(t: float) -> void:
	time_of_day = fmod(maxf(0.0, t), 1.0)
	var sun_angle: float = (time_of_day - 0.25) * TAU
	var elevation: float = sin(sun_angle)
	var lamps_on: bool = elevation < 0.04
	var lamp_strength: float = smoothstep(0.04, -0.10, elevation)
	var day_w: float = clampf((elevation + 0.08) / 0.34, 0.0, 1.0)
	var sunset_w: float = (1.0 - clampf(absf(elevation) / 0.36, 0.0, 1.0)) * clampf((elevation + 0.12) / 0.18, 0.0, 1.0)

	# One smooth weight for the whole evening: 0 in daylight, 1 in the dead of night. The blue hour is the short bump in between.
	var night_w: float = smoothstep(0.03, -0.16, elevation)
	var blue_w: float = smoothstep(-0.20, -0.07, elevation) * (1.0 - smoothstep(-0.07, 0.02, elevation))

	if sun_light != null:
		var sun_rot: Vector3 = _sun_rotation(sun_angle, maxf(elevation, 0.0))
		var sun_e: float = lerpf(1.3, 2.35, clampf(elevation * 1.5, 0.0, 1.0))
		sun_e *= lerpf(1.0, 0.52, overcast)
		var sun_c: Color = Color(1.0, 0.66, 0.38).lerp(Color(1.0, 0.89, 0.70), clampf(elevation * 2.0, 0.0, 1.0))
		sun_c = sun_c.lerp(Color(0.86, 0.88, 0.92), overcast * 0.68)
		# The sun fades out below the horizon and a dim, nearly neutral moon takes over, so nothing jumps.
		var moon_w: float = smoothstep(0.0, -0.14, elevation)
		var sun_fade: float = 1.0 - smoothstep(0.02, -0.06, elevation)
		sun_light.rotation = Vector3(lerp_angle(sun_rot.x, -deg_to_rad(46.0), moon_w), lerp_angle(sun_rot.y, deg_to_rad(-140.0), moon_w), 0.0)
		sun_light.light_energy = lerpf(sun_e * sun_fade, 0.28, moon_w)
		sun_light.light_color = sun_c.lerp(Color(0.80, 0.84, 0.92), moon_w)

	if _sky_mat != null:
		var sky_sun_dir: Vector3 = Basis.from_euler(_sun_rotation(sun_angle, elevation)).z
		RenderingServer.global_shader_parameter_set("sky_sun_elevation", elevation)
		RenderingServer.global_shader_parameter_set("sky_sun_direction", sky_sun_dir)
		if absf(elevation - _baked_elevation) > SKY_BAKE_STEP or not is_equal_approx(overcast, _baked_overcast):
			_baked_elevation = elevation
			_baked_overcast = overcast
			_sky_bakes += 1
			_sky_mat.set_shader_parameter("overcast", overcast)
			_sky_mat.set_shader_parameter("bake_stamp", float(_sky_bakes % 1000))

	if world_env != null and world_env.environment != null:
		var env: Environment = world_env.environment
		# Night light is a calm, nearly neutral grey with only a hint of blue.
		env.ambient_light_energy = lerpf(lerpf(0.36, 1.4, night_w), 0.36, day_w) * lerpf(1.0, 1.25, overcast * day_w)
		env.ambient_light_sky_contribution = lerpf(0.65, 0.08, night_w)
		var amb_col: Color = Color(0.42, 0.43, 0.47).lerp(Color(0.62, 0.72, 0.86), day_w)
		amb_col = amb_col.lerp(Color(0.40, 0.45, 0.62), blue_w * 0.55)
		amb_col = amb_col.lerp(Color(0.92, 0.70, 0.56), sunset_w * 0.45)
		amb_col = amb_col.lerp(Color(0.68, 0.71, 0.76), overcast * day_w * 0.72)
		env.ambient_light_color = amb_col
		var fog_col: Color = Color(0.075, 0.08, 0.10).lerp(Color(0.74, 0.86, 0.95), day_w)
		fog_col = fog_col.lerp(Color(0.95, 0.62, 0.40), sunset_w * 0.78)
		fog_col = fog_col.lerp(Color(0.66, 0.69, 0.73), overcast * day_w * 0.82)
		env.fog_light_color = fog_col
		env.fog_light_energy = lerpf(0.65, 1.05, day_w)
		_fog_density = lerpf(lerpf(0.00026, 0.00050, overcast), 0.00030, night_w)
		_fog_density = maxf(_fog_density, lerpf(0.0, 0.00034, sunset_w * (1.0 - night_w)))
		_update_fog_density()
		env.fog_aerial_perspective = lerpf(0.25, 0.21, day_w) + 0.18 * overcast
		env.fog_sun_scatter = lerpf(0.0, 0.16, day_w) * (1.0 - overcast * 0.7)
		env.tonemap_exposure = lerpf(1.08, 0.94, day_w) * (1.0 + 0.22 * sunset_w)

	if _lamp_mat != null:
		_lamp_mat.emission_enabled = lamps_on
		_lamp_mat.albedo_color = Color(1.0, 0.88, 0.55) if lamps_on else Color(0.32, 0.34, 0.37)

	if _road_furniture != null:
		var cam_p: Vector3 = camera_rig.position if camera_rig != null else Vector3.ZERO
		_road_furniture.set_night(lamps_on, cam_p, lamp_strength)

	for tm: ShaderMaterial in _terrain_mats:
		if tm != null:
			tm.set_shader_parameter("cloud_shadow_strength", lerpf(0.24, 0.08, overcast) * day_w)
	for wm: ShaderMaterial in _water_mats:
		if wm != null:
			wm.set_shader_parameter("night_factor", night_w)
	var late_w: float = 1.0 if (time_of_day > 0.03 and time_of_day < 0.18) else 0.0
	for fm: ShaderMaterial in _facade_mats:
		if fm != null:
			fm.set_shader_parameter("night_factor", night_w)
			fm.set_shader_parameter("late_night", late_w)
	MegaNightLights.set_night(night_w) # giant projects: their glass glows at night


## From high up the whole city is far away, so street-level haze would wash it out.
func _update_fog_density() -> void:
	if world_env == null or world_env.environment == null:
		return
	world_env.environment.fog_density = fog_density_at(_fog_density, weather_fog_mult, 200.0 if camera_rig == null else camera_rig._zoom_distance) / ViewScale.factor


## Fog lies on the ground: the higher the camera, the less of it is between the camera and the city. `zoom` is the distance with a normal lens.
static func fog_density_at(clear_air: float, weather_mult: float, zoom: float) -> float:
	var far: float = maxf(1.0, zoom)
	var haze: float = clear_air * clampf(pow(220.0 / far, 1.5), 0.04, 1.0)
	return haze + clear_air * maxf(0.0, weather_mult - 1.0) * minf(1.0, pow(WEATHER_FOG_REACH / far, 2.0))


func _update_shadow_distance() -> void:
	if sun_light == null or camera_rig == null:
		return
	var zoom: float = camera_rig._zoom_distance
	if camera_rig.city_view:
		sun_light.directional_shadow_max_distance = camera_rig.camera_distance() + minf(zoom * 1.6, 1200.0) * maxf(0.75, shadow_distance_scale) + 60.0
	else:
		sun_light.directional_shadow_max_distance = clampf(zoom * 2.4 * shadow_distance_scale, 150.0, 1500.0)


func rebuild_street_lights() -> void:
	# Street lamps and night light pools are rendered by RoadFurniture with real posts and arms.
	if _street_lights_mm != null:
		_street_lights_mm.multimesh.instance_count = 0


func _on_roads_changed(_tiles: Array[Vector2i]) -> void:
	rebuild_street_lights()


func _configure_sun_shadows() -> void:
	if sun_light == null:
		return
	sun_light.shadow_enabled = true
	sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun_light.directional_shadow_blend_splits = true
	sun_light.directional_shadow_max_distance = 620.0
	sun_light.directional_shadow_fade_start = 0.82
	sun_light.directional_shadow_pancake_size = 24.0
	sun_light.shadow_bias = 0.04
	sun_light.shadow_normal_bias = 1.5
	sun_light.shadow_blur = 1.05


func _configure_environment() -> void:
	if world_env == null:
		return
	if world_env.environment == null:
		world_env.environment = Environment.new()
	var env: Environment = world_env.environment
	if ResourceLoader.exists("res://game/shaders/sky.gdshader"):
		_sky_mat = ShaderNoise.make_material("res://game/shaders/sky.gdshader")
		_baked_elevation = INF
		_sky_mat.set_shader_parameter("overcast", overcast)
		var sky: Sky = Sky.new()
		sky.sky_material = _sky_mat
		sky.radiance_size = Sky.RADIANCE_SIZE_128
		sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
		env.sky = sky
		env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.65
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.02
	env.tonemap_white = 6.0
	env.ssao_enabled = ssao_enabled
	env.ssao_radius = 2.0
	env.ssao_intensity = 1.35
	env.ssao_power = 1.5
	# Subtle contact shade anchors stylized buildings and props to the ground.
	env.ssao_light_affect = 0.12
	env.glow_enabled = false
	env.glow_hdr_threshold = 1.15
	env.glow_intensity = 0.22
	env.glow_bloom = 0.03
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_light_color = Color(0.74, 0.86, 0.95)
	env.fog_light_energy = 1.05
	env.fog_density = 0.00018
	env.fog_aerial_perspective = 0.36
	env.fog_sky_affect = 0.06
	env.fog_sun_scatter = 0.16
	env.adjustment_enabled = true
	env.adjustment_brightness = 1.02
	env.adjustment_contrast = 1.15
	env.adjustment_saturation = 1.15


func _ensure_street_lights() -> void:
	if _street_lights_mm != null:
		return
	_lamp_mat = StandardMaterial3D.new()
	_lamp_mat.albedo_color = Color(0.32, 0.34, 0.37)
	_lamp_mat.emission = Color(1.0, 0.84, 0.45)
	_lamp_mat.emission_energy_multiplier = 2.4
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
