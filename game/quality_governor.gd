class_name QualityGovernor
extends RefCounted
## Decides how far to reduce picture detail so the game stays playable on slow graphics chips.
## Fed one average FPS value per second. Level 0 is the player's preset, each level above it is cheaper.

const MAX_LEVEL: int = 5
const LOW_FPS: float = 38.0
const GOOD_FPS: float = 54.0
const SECONDS_TO_DROP: int = 2
const SECONDS_TO_RAISE: int = 12
const MAX_RAISE_WAIT: int = 240
const SCALE_STEP: float = 0.88
const MIN_SCALE: float = 0.45
## From this level on, shadows are off as well.
const NO_SHADOW_LEVEL: int = 4

var level: int = 0
var _slow_seconds: int = 0
var _good_seconds: int = 0
var _raise_wait: int = SECONDS_TO_RAISE
var _just_raised: bool = false


func reset() -> void:
	level = 0
	_slow_seconds = 0
	_good_seconds = 0
	_raise_wait = SECONDS_TO_RAISE
	_just_raised = false


## Returns true when the level changed.
func add_second(fps: float) -> bool:
	_slow_seconds = _slow_seconds + 1 if fps < LOW_FPS else 0
	_good_seconds = _good_seconds + 1 if fps > GOOD_FPS else 0
	if _slow_seconds >= SECONDS_TO_DROP and level < MAX_LEVEL:
		if _just_raised:
			# The better level was too much. Wait longer before trying it again, so the picture does not pump.
			_raise_wait = mini(_raise_wait * 2, MAX_RAISE_WAIT)
		_just_raised = false
		_slow_seconds = 0
		level += 1
		return true
	if _good_seconds >= _raise_wait and level > 0:
		_good_seconds = 0
		_just_raised = true
		level -= 1
		return true
	return false


func get_render_scale(preset_scale: float) -> float:
	return maxf(minf(MIN_SCALE, preset_scale), preset_scale * pow(SCALE_STEP, float(level)))


## From the second step down the ground uses half the surface detail, which hardly shows but saves the most.
func allows_fine_detail() -> bool:
	return level < 2


func allows_shadows() -> bool:
	return level < NO_SHADOW_LEVEL
