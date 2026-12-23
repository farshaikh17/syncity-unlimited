class_name FrameShare
extends RefCounted
## Keeps heavy redraws from landing in the same picture. At the end of a month many views want to refresh at once; each asks
## `claim()` first and tries again in the next frame when another one was quicker. Long jobs also stop after `SLICE_MS` and go on later.

## How long one view may work in a single frame.
const SLICE_MS: float = 3.0

static var _taken_frame: int = -1


## True for the first caller in this frame, false for everyone after it.
static func claim() -> bool:
	var now: int = Engine.get_process_frames()
	if _taken_frame == now:
		return false
	_taken_frame = now
	return true


## Called by work that has just used up this frame and could not wait.
static func use_up() -> void:
	_taken_frame = Engine.get_process_frames()


## The moment (in microseconds) at which work that starts now should stop.
static func deadline() -> int:
	return Time.get_ticks_usec() + int(SLICE_MS * 1000.0)
