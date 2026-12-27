class_name WeatherView
extends Node3D
## Shows P6-3: rain and snow around the camera, fog, grey skies, lightning, wet and snowy ground and autumn leaves.
## The simulation (WeatherSystem) decides; this only reads it.

const RAIN_AMOUNT: int = 4500
const SNOW_AMOUNT: int = 3000
## Rain and snow are drawn out to this zoom; further out the grey haze says it.
const PRECIP_MAX_ZOOM: float = 900.0
const PRECIP_MAX_HALF: float = 1170.0
const ROOF_HEIGHT: float = 40.0

var world: SimWorld
var camera_rig: CameraRig
var day_night: DayNightController
var enabled: bool = true
## True while a map view colours the city; drops and flakes would hide the colours.
var map_view_open: bool = false
## 0 off, 1 light, 2 full. Set from the quality setting, so a slow laptop draws fewer drops.
var particle_quality: int = 2

var _rain: GPUParticles3D
var _last_mpp: float = 0.6
var _last_half: float = 70.0
var _snow: GPUParticles3D
var _rain_until: float = 0.0
var _snow_until: float = 0.0
var _weather_time: float = 0.0
var _animation_speed: float = 1.0
var _flash: ColorRect
var _wet: float = 0.0
var _snow_cover: float = 0.0
var _autumn: float = 0.0
var _bare: float = 0.0
var _dry: float = 0.0
var _overcast: float = 0.0
var _fog: float = 1.0
var _next_flash: float = 4.0


func setup(p_world: SimWorld, p_camera_rig: CameraRig, p_day_night: DayNightController) -> void:
	world = p_world
	camera_rig = p_camera_rig
	day_night = p_day_night
	if _rain == null:
		_rain = _make_rain()
		add_child(_rain)
		_snow = _make_snow()
		add_child(_snow)
		var layer: CanvasLayer = CanvasLayer.new()
		# Under the bars and windows: lightning lights up the city, not the words on the screen.
		layer.layer = -1
		_flash = ColorRect.new()
		_flash.color = Color(1.0, 1.0, 1.0, 0.0)
		_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
		layer.add_child(_flash)
		add_child(layer)
	_rain_until = 0.0
	_snow_until = 0.0
	_weather_time = 0.0
	_rain.speed_scale = _animation_speed
	_snow.speed_scale = _animation_speed
	_wet = world.wide.weather.wetness
	_snow_cover = world.wide.weather.snow_cover
	_push_globals()


func _make_rain() -> GPUParticles3D:
	var p: GPUParticles3D = GPUParticles3D.new()
	p.name = "Rain"
	p.amount = RAIN_AMOUNT
	p.lifetime = 1.1
	p.visibility_aabb = AABB(Vector3(-120, -60, -120), Vector3(240, 120, 240))
	var m: ParticleProcessMaterial = ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = Vector3(70.0, 1.0, 70.0)
	m.direction = Vector3(0.12, -1.0, 0.0)
	m.spread = 2.0
	m.initial_velocity_min = 50.0
	m.initial_velocity_max = 60.0
	m.gravity = Vector3(0.0, -10.0, 0.0)
	p.process_material = m
	var mesh: QuadMesh = QuadMesh.new()
	mesh.size = Vector2(0.1, 3.6)
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.82, 0.88, 1.0, 0.55)
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	# The camera stands far away behind a narrow lens; the scene's fog would swallow every drop that is not right in front of it.
	mat.disable_fog = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mesh.material = mat
	p.draw_pass_1 = mesh
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.emitting = false
	return p


func _make_snow() -> GPUParticles3D:
	var p: GPUParticles3D = GPUParticles3D.new()
	p.name = "Snow"
	p.amount = SNOW_AMOUNT
	p.lifetime = 7.0
	p.visibility_aabb = AABB(Vector3(-120, -60, -120), Vector3(240, 120, 240))
	var m: ParticleProcessMaterial = ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = Vector3(70.0, 1.0, 70.0)
	m.direction = Vector3(0.2, -1.0, 0.1)
	m.spread = 25.0
	m.initial_velocity_min = 4.0
	m.initial_velocity_max = 7.0
	m.gravity = Vector3(0.0, -0.6, 0.0)
	m.turbulence_enabled = true
	m.turbulence_noise_strength = 0.6
	p.process_material = m
	var mesh: QuadMesh = QuadMesh.new()
	mesh.size = Vector2(0.22, 0.22)
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.albedo_color = Color(1.0, 1.0, 1.0, 0.85)
	mat.disable_fog = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mesh.material = mat
	p.draw_pass_1 = mesh
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.emitting = false
	return p


func _process(delta: float) -> void:
	if world == null:
		return
	delta *= _animation_speed
	_weather_time += delta
	var w: WeatherSystem = world.wide.weather
	var k: float = clampf(delta * 0.8, 0.0, 1.0)
	_wet = lerpf(_wet, w.wetness if enabled else 0.0, k)
	_snow_cover = lerpf(_snow_cover, w.snow_cover if enabled else 0.0, k)
	var day: int = (world.tick_count - 1) % world.ticks_per_month + 1
	_autumn = lerpf(_autumn, WeatherSystem.autumn_amount(world.month_count, day) if enabled else 0.0, k)
	_bare = lerpf(_bare, WeatherSystem.bare_amount(world.month_count, day) if enabled else 0.0, k)
	_dry = lerpf(_dry, dry_amount(world.month_count, day, w.wetness) if enabled else 0.0, k)
	_push_globals()
	var want_over: float = clampf(maxf(w.fog_amount() * 0.8, 0.35 if w.state == WeatherSystem.State.CLOUDY else 0.0), 0.0, 1.0) if enabled else 0.0
	var want_fog: float = 1.0 + (w.fog_amount() * 5.5 if enabled else 0.0)
	_overcast = lerpf(_overcast, want_over, k * 0.5)
	_fog = lerpf(_fog, want_fog, k * 0.5)
	if day_night != null:
		day_night.weather_fog_mult = _fog
		if absf(day_night.overcast - _overcast) > 0.03:
			day_night.set_overcast(_overcast)
	_update_particles(w)
	if delta > 0.0:
		_update_lightning(w, delta)


func set_animation_speed(speed: float) -> void:
	if _animation_speed == speed:
		return
	_animation_speed = speed
	if _rain != null:
		_rain.speed_scale = speed
		_snow.speed_scale = speed


## How parched the grass is: builds up through summer, is strongest at its end and washes away with rain.
static func dry_amount(month: int, day_in_month: int, wetness: float) -> float:
	var m: float = float(posmod(month, 12)) + float(day_in_month) / 30.0
	var summer: float = 0.0
	if m >= 5.0 and m < 8.0:
		summer = clampf((m - 5.0) / 1.5, 0.0, 1.0)
	elif m >= 8.0 and m < 9.0:
		summer = 9.0 - m
	return summer * (1.0 - clampf(wetness, 0.0, 1.0))


func _push_globals() -> void:
	RenderingServer.global_shader_parameter_set("weather_wet", _wet)
	RenderingServer.global_shader_parameter_set("weather_snow", _snow_cover)
	RenderingServer.global_shader_parameter_set("season_autumn", _autumn)
	RenderingServer.global_shader_parameter_set("season_bare", _bare)
	RenderingServer.global_shader_parameter_set("season_dry", _dry)


func _update_particles(w: WeatherSystem) -> void:
	var cam: Camera3D = camera_rig.camera if camera_rig != null else null
	if cam == null:
		return
	var precip: float = w.precipitation() if enabled else 0.0
	# From high above, single drops are useless; the grey haze says "rain" there.
	var near: bool = camera_rig._zoom_distance < PRECIP_MAX_ZOOM and particle_quality > 0 and not map_view_open
	var rain_on: bool = precip > 0.0 and w.state != WeatherSystem.State.SNOW and near
	var snow_on: bool = precip > 0.0 and w.state == WeatherSystem.State.SNOW and near
	_rain.emitting = rain_on
	_snow.emitting = snow_on
	# Particles cost as much to draw in dry weather as in rain, so they are taken away once the last ones have landed.
	if rain_on:
		_rain_until = _weather_time + _rain.lifetime
	if snow_on:
		_snow_until = _weather_time + _snow.lifetime
	_rain.visible = _weather_time < _rain_until and not map_view_open
	_snow.visible = _weather_time < _snow_until and not map_view_open
	# The box follows what the camera sees (the narrow lens shows a wide piece of ground); the box is about twice what is on screen at every zoom,
	# so the same number of drops looks equally thick at every zoom.
	var half: float = clampf(camera_rig._zoom_distance * 1.3, 70.0, PRECIP_MAX_HALF)
	var quality: float = 1.0 if particle_quality >= 2 else 0.5
	_rain.amount_ratio = clampf(clampf(precip, 0.1, 1.0) * 0.8 * quality, 0.05, 1.0)
	_snow.amount_ratio = clampf(clampf(precip, 0.1, 1.0) * 0.8 * quality, 0.05, 1.0)
	if absf(half - _last_half) > 0.04 * _last_half:
		_last_half = half
		for part: GPUParticles3D in [_rain, _snow]:
			(part.process_material as ParticleProcessMaterial).emission_box_extents = Vector3(half, 1.0, half)
			part.visibility_aabb = AABB(Vector3(-half - 50.0, -60, -half - 50.0), Vector3(half * 2.0 + 100.0, 120, half * 2.0 + 100.0))
	# A drop that is a fraction of a pixel wide vanishes; keep drops and flakes about a pixel and a half wide however far out we are.
	if near and precip > 0.0:
		var mpp: float = camera_rig._zoom_distance * 2.0 * tan(deg_to_rad(CameraRig.WIDE_FOV * 0.5)) / maxf(1.0, get_viewport().get_visible_rect().size.y)
		if absf(mpp - _last_mpp) > 0.05 * _last_mpp:
			_last_mpp = mpp
			(_rain.draw_pass_1 as QuadMesh).size = Vector2(clampf(mpp * 1.1, 0.1, 0.9), 3.6 + mpp * 9.0)
			(_snow.draw_pass_1 as QuadMesh).size = Vector2.ONE * clampf(mpp * 2.0, 0.22, 1.4)
	var centre: Vector3 = camera_rig.global_position
	var spot: Vector3 = Vector3(centre.x, centre.y + ROOF_HEIGHT, centre.z)
	_rain.global_position = spot
	_snow.global_position = spot


func _update_lightning(w: WeatherSystem, delta: float) -> void:
	if not enabled or w.state != WeatherSystem.State.STORM:
		return
	_next_flash -= delta
	if _next_flash <= 0.0:
		_next_flash = 3.5 + randf() * 7.0
		var t: Tween = create_tween()
		t.tween_property(_flash, "color:a", 0.55, 0.04)
		t.tween_property(_flash, "color:a", 0.0, 0.09)
		t.tween_property(_flash, "color:a", 0.35, 0.05)
		t.tween_property(_flash, "color:a", 0.0, 0.35)
