class_name GraphicsApplier
extends Node
## Change only renderer parts whose requested values differ, one group per frame.
## Initial city binding remains synchronous; a live settings click is incremental.

const WARMUP_SECONDS: float = 4.0

var governor: QualityGovernor = QualityGovernor.new()
var settings: GameSettings
var day_night: DayNightController
var nature_view: NatureView
var building_view: BuildingView
var cars: CarSampler
var pedestrians: PedestrianView
var map_view: MapView

var _warmup: float = WARMUP_SECONDS
var _elapsed: float = 0.0
var _frames: int = 0
var _requested: Dictionary = {}
var _applied: Dictionary = {}
var _pending: Array[String] = []
var _applied_auto: bool = false
var _wait_frame: bool = false
var _level: Dictionary = {}


func setup(p_day_night: DayNightController, p_nature: NatureView, p_buildings: BuildingView) -> void:
	day_night = p_day_night
	nature_view = p_nature
	building_view = p_buildings


func _parts(s: GameSettings) -> Dictionary:
	var high: bool = s.quality_preset >= GameSettings.QualityPreset.HIGH
	var ultra: bool = s.quality_preset >= GameSettings.QualityPreset.ULTRA
	return {
		"ssao": [s.ssao_enabled, s.ssao_half_res],
		"atlas": s.shadow_map_size,
		"shadow_filter": s.shadow_filter,
		"sun": [s.shadows_enabled, s.shadow_splits, s.shadow_distance_scale, high, ultra],
		"environment": [s.glow_enabled, s.reflections_enabled],
		"bounce": [high, ultra],
		"trees": s.tree_lod_scale,
		"apartments": s.quality_preset != GameSettings.QualityPreset.LOW,
		"buildings": [s.building_lod_full, s.building_lod_cull],
		"msaa": s.msaa_mode,
		"detail": [high, s.render_scale, s.shadows_enabled, s.texture_level],
		"crowd": s.crowd_level,
	}


func apply(s: GameSettings, force: bool = false) -> void:
	settings = s
	var requested: Dictionary = _parts(s)
	if not force and requested == _requested and s.auto_performance == _applied_auto:
		return
	_requested = requested
	_applied_auto = s.auto_performance
	governor.reset()
	_warmup = WARMUP_SECONDS
	_pending.clear()
	if force:
		_level.clear()
	for key: String in requested:
		if force or _applied.get(key) != requested[key]:
			_pending.append(key)
	# Even when only auto performance changed, the governor may need to restore detail.
	if not _pending.has("detail"):
		_pending.append("detail")
	if force or not is_inside_tree():
		while not _pending.is_empty():
			_apply_next()
	else:
		# Give the settings panel time to display its Applying label before renderer work.
		_wait_frame = true


func is_applying() -> bool:
	return not _pending.is_empty()


func _apply_next() -> void:
	if _pending.is_empty():
		return
	var key: String = _pending.pop_front()
	match key:
		"ssao", "atlas", "shadow_filter", "sun", "environment", "bounce":
			day_night.apply_quality(settings, key)
		"trees":
			nature_view.set_lod_scale(settings.tree_lod_scale)
		"apartments":
			building_view.set_apartment_maps(settings.quality_preset != GameSettings.QualityPreset.LOW)
		"buildings":
			building_view.set_lod_distances(settings.building_lod_full, settings.building_lod_cull)
		"msaa":
			var vp: Viewport = get_viewport()
			if vp != null:
				vp.msaa_3d = ([Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X] as Array)[settings.msaa_mode]
				vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if settings.msaa_mode == 0 else Viewport.SCREEN_SPACE_AA_DISABLED
		"detail":
			_apply_level()
		"crowd":
			if cars != null:
				cars.set_max_cars(roundi(CarSampler.DEFAULT_MAX_CARS * GraphicsItems.crowd_scale(settings.crowd_level)))
			if pedestrians != null:
				pedestrians.max_people = roundi(PedestrianView.MAX_PEOPLE * GraphicsItems.crowd_scale(settings.crowd_level))
	_applied[key] = _requested[key]


## Below full size the picture is drawn small and stretched. Plain stretching smears signs and window rows,
## so the edge-aware FSR 1 stretch is used instead; at full size nothing is stretched.
static func upscale_mode(scale: float) -> Viewport.Scaling3DMode:
	return Viewport.SCALING_3D_MODE_FSR if scale < 0.99 else Viewport.SCALING_3D_MODE_BILINEAR


## Textures are read for the small picture; a negative bias reads them as if drawn at full size (log2 of the scale).
static func mipmap_bias(scale: float) -> float:
	return log(clampf(scale, 0.25, 1.0)) / log(2.0) if scale < 0.99 else 0.0


func _process(delta: float) -> void:
	if is_applying():
		if _wait_frame:
			_wait_frame = false
		else:
			_apply_next()
		return
	if settings == null or not settings.auto_performance or not get_window().has_focus():
		return
	if _warmup > 0.0:
		_warmup -= minf(delta, 0.25)
		_elapsed = 0.0
		_frames = 0
		return
	_elapsed += delta
	_frames += 1
	if _elapsed < 1.0:
		return
	if governor.add_second(float(_frames) / _elapsed):
		_apply_level()
	_elapsed = 0.0
	_frames = 0


func _apply_level() -> void:
	MovingParts.allowed = settings.quality_preset != GameSettings.QualityPreset.LOW
	var high: bool = settings.quality_preset >= GameSettings.QualityPreset.HIGH
	var fine: bool = high and governor.allows_fine_detail()
	if _level.get("fine") != fine:
		RenderingServer.global_shader_parameter_set("detail_level", 1.0 if fine else 0.0)
		_level["fine"] = fine
	if _level.get("world_shadows") != high:
		if cars != null:
			cars.set_shadows(high)
		if map_view != null:
			map_view.set_shadows(high)
		_level["world_shadows"] = high
	var vp: Viewport = get_viewport()
	var scale: float = governor.get_render_scale(settings.render_scale)
	if vp != null and (not is_equal_approx(vp.scaling_3d_scale, scale) or vp.scaling_3d_mode != upscale_mode(scale) or not is_equal_approx(vp.texture_mipmap_bias, mipmap_bias(scale) + GraphicsItems.texture_bias(settings.texture_level))):
		vp.scaling_3d_scale = scale
		vp.scaling_3d_mode = upscale_mode(scale)
		vp.texture_mipmap_bias = mipmap_bias(scale) + GraphicsItems.texture_bias(settings.texture_level)
	var shadow: bool = settings.shadows_enabled and governor.allows_shadows()
	if day_night.sun_light != null and day_night.sun_light.shadow_enabled != shadow:
		day_night.sun_light.shadow_enabled = shadow


## Frame limit and vsync, applied at once. Not in a headless run, which has no window.
static func apply_pace(s: GameSettings) -> void:
	Engine.max_fps = s.frame_limit
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if s.vsync else DisplayServer.VSYNC_DISABLED)
