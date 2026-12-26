class_name GraphicsApplier
extends Node
## Pushes GameSettings into the renderer, and lowers detail automatically while the frame rate is too low.

const WARMUP_SECONDS: float = 4.0

var governor: QualityGovernor = QualityGovernor.new()
var settings: GameSettings
var day_night: DayNightController
var nature_view: NatureView
var building_view: BuildingView
var cars: CarSampler
var map_view: MapView

var _warmup: float = WARMUP_SECONDS
var _elapsed: float = 0.0
var _frames: int = 0
var _applied_quality: Array = []
var _applied_auto: bool = false


func setup(p_day_night: DayNightController, p_nature: NatureView, p_buildings: BuildingView) -> void:
	day_night = p_day_night
	nature_view = p_nature
	building_view = p_buildings


func apply(s: GameSettings, force: bool = false) -> void:
	settings = s
	var quality: Array = [s.quality_preset, s.ssao_enabled, s.ssao_half_res, s.shadows_enabled,
		s.shadow_splits, s.shadow_map_size, s.shadow_filter, s.shadow_distance_scale,
		s.reflections_enabled, s.glow_enabled, s.render_scale, s.msaa_mode, s.tree_lod_scale,
		s.building_lod_full, s.building_lod_cull]
	var quality_changed: bool = force or quality != _applied_quality
	if not quality_changed and s.auto_performance == _applied_auto:
		return
	_applied_quality = quality
	_applied_auto = s.auto_performance
	governor.reset()
	_warmup = WARMUP_SECONDS
	if not quality_changed:
		_apply_level()
		return
	day_night.apply_quality(s)
	nature_view.set_lod_scale(s.tree_lod_scale)
	building_view.set_apartment_maps(s.quality_preset != GameSettings.QualityPreset.LOW)
	building_view.set_lod_distances(s.building_lod_full, s.building_lod_cull)
	var vp: Viewport = get_viewport()
	if vp != null:
		vp.msaa_3d = ([Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X] as Array)[s.msaa_mode]
		vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if s.msaa_mode == 0 else Viewport.SCREEN_SPACE_AA_DISABLED
	_apply_level()


func _process(delta: float) -> void:
	if settings == null or not settings.auto_performance or not get_window().has_focus():
		return
	if _warmup > 0.0:
		# Shader compilation makes the first seconds slow on every computer.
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
	var fine: bool = settings.quality_preset >= GameSettings.QualityPreset.HIGH and governor.allows_fine_detail()
	RenderingServer.global_shader_parameter_set("detail_level", 1.0 if fine else 0.0)
	if cars != null:
		cars.set_shadows(settings.quality_preset >= GameSettings.QualityPreset.HIGH)
	if map_view != null:
		map_view.set_shadows(settings.quality_preset >= GameSettings.QualityPreset.HIGH)
	var vp: Viewport = get_viewport()
	if vp != null:
		vp.scaling_3d_scale = governor.get_render_scale(settings.render_scale)
	if day_night.sun_light != null:
		day_night.sun_light.shadow_enabled = settings.shadows_enabled and governor.allows_shadows()
