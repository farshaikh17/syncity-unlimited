class_name UiMode
extends Node
## Automatic Light / Dark menu switching controller (brief 50).
## Follows day_night.time_of_day (0..1):
## - Becomes dark when time_of_day passes 0.76 (dusk).
## - Becomes light when time_of_day passes 0.27 (dawn).
## - Never switches twice within 60 seconds during live play.
## - Waits while a window or build tray is open, or while the mouse is over a panel.
## - Fixed time-of-day modes (only "night" is dark) and city loads switch immediately.
## - Cross-fades all theme colours over 2.0 s (instant if reduce_motion is enabled).

const DUSK_THRESHOLD: float = 0.76
const DAWN_THRESHOLD: float = 0.27
const FADE_SECONDS: float = 2.0
const MIN_SWITCH_GAP_SECONDS: float = 60.0

var day_night: DayNightController
var settings: GameSettings
var is_blocked: Callable = Callable() # returns true when a window/tray is open or mouse is over a panel

var _target_dark: bool = false
var _seconds_since_switch: float = MIN_SWITCH_GAP_SECONDS
var _fade_from: float = 0.0
var _fade_to: float = 0.0
var _fade_elapsed: float = FADE_SECONDS
var _has_started: bool = false


func setup(p_day_night: DayNightController, p_settings: GameSettings, p_is_blocked: Callable = Callable()) -> void:
	day_night = p_day_night
	settings = p_settings
	is_blocked = p_is_blocked
	apply_immediate()


## Returns true if the given time_of_day (0..1) is in the dark range.
## Pure helper used both by the controller and unit tests.
static func desired_dark_for_time(time_of_day: float, currently_dark: bool) -> bool:
	var t: float = fposmod(time_of_day, 1.0)
	if t >= DUSK_THRESHOLD or t < DAWN_THRESHOLD:
		return true
	if t >= DAWN_THRESHOLD and t < DUSK_THRESHOLD:
		return false
	return currently_dark


## Evaluates whether automatic mode wants light or dark right now, respecting hysteresis.
func evaluate_target() -> bool:
	if settings != null:
		if settings.menu_colours == "dark":
			return true
		if settings.menu_colours == "light":
			return false
	if day_night == null:
		return false
	if day_night.time_of_day_mode != "cycle":
		return day_night.time_of_day_mode == "night"
	return desired_dark_for_time(day_night.time_of_day, _target_dark)


## Applies the right mode instantly with no fade (city load, fixed time-of-day change, settings change).
func apply_immediate() -> void:
	var want_dark: bool = evaluate_target()
	_target_dark = want_dark
	_fade_from = 1.0 if want_dark else 0.0
	_fade_to = _fade_from
	_fade_elapsed = FADE_SECONDS
	_seconds_since_switch = MIN_SWITCH_GAP_SECONDS
	_has_started = true
	if settings != null:
		UiTheme.set_frosted_panels(settings.frosted_panels and settings.quality_preset > GameSettings.QualityPreset.LOW)
		UiTheme.set_reduce_motion(settings.reduce_motion)
		UiTheme.set_colour_blind(settings.colour_blind)
	UiTheme.set_dark_blend(_fade_to)


## Advances the automatic mode controller by `delta` seconds.
func step(delta: float) -> void:
	_seconds_since_switch += delta
	# Active cross-fade
	if _fade_elapsed < FADE_SECONDS:
		_fade_elapsed = minf(FADE_SECONDS, _fade_elapsed + delta)
		var u: float = _fade_elapsed / FADE_SECONDS
		UiTheme.set_dark_blend(lerpf(_fade_from, _fade_to, u))
	if settings == null or settings.menu_colours != "auto":
		return
	if day_night == null or day_night.time_of_day_mode != "cycle":
		var fixed_dark: bool = evaluate_target()
		if fixed_dark != _target_dark:
			apply_immediate()
		return
	if not _has_started:
		apply_immediate()
		return
	var want_dark: bool = desired_dark_for_time(day_night.time_of_day, _target_dark)
	if want_dark == _target_dark:
		return
	if _seconds_since_switch < MIN_SWITCH_GAP_SECONDS:
		return
	if is_blocked.is_valid() and bool(is_blocked.call()):
		return
	_start_fade(want_dark)


func _start_fade(want_dark: bool) -> void:
	_target_dark = want_dark
	_seconds_since_switch = 0.0
	_fade_from = UiTheme.dark_blend
	_fade_to = 1.0 if want_dark else 0.0
	if UiTheme.reduce_motion:
		_fade_elapsed = FADE_SECONDS
		UiTheme.set_dark_blend(_fade_to)
	else:
		_fade_elapsed = 0.0


func _process(delta: float) -> void:
	step(delta)
