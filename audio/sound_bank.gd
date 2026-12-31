class_name SoundBank
extends RefCounted
## Makes all ambience loops in a background thread, so the game opens at once and the sounds arrive one by one.

const LAYERS: Array[String] = ["wind", "traffic", "industry", "crowd", "water", "birds", "insects", "construction"]
const LOOP_SECONDS: float = 6.0
const FADE_SECONDS: float = 0.5
const OLD_MUSIC_DIR: String = "user://sound_cache"

var _mutex: Mutex = Mutex.new()
var _ready_layers: Dictionary = {}
var _thread: Thread
var _cancel: bool = false


## Builds everything in this thread of the game. Used by tests; the game calls start().
func build_all() -> void:
	for layer: String in LAYERS:
		_store_layer(layer, make_layer(layer))


func start() -> void:
	_thread = Thread.new()
	_thread.start(_run)


func _run() -> void:
	_remove_old_music()
	for layer: String in LAYERS:
		if _cancel:
			return
		_store_layer(layer, make_layer(layer))


## Earlier versions worked out their music on this computer and kept it here.
func _remove_old_music() -> void:
	if not DirAccess.dir_exists_absolute(OLD_MUSIC_DIR):
		return
	for file_name: String in DirAccess.get_files_at(OLD_MUSIC_DIR):
		if file_name.begins_with("track_"):
			DirAccess.remove_absolute(OLD_MUSIC_DIR.path_join(file_name))
	DirAccess.remove_absolute(OLD_MUSIC_DIR)


## Stops after the sound being made and waits for the thread, so closing the game never leaves it running.
func finish() -> void:
	_cancel = true
	if _thread != null and _thread.is_started():
		_thread.wait_to_finish()


func is_done() -> bool:
	return _thread == null or not _thread.is_alive()


static func make_layer(layer: String) -> AudioStreamWAV:
	var rate: int = Synth.AMBIENCE_RATE
	var count: int = int((LOOP_SECONDS + FADE_SECONDS) * float(rate))
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash(layer)
	var raw: PackedFloat32Array
	match layer:
		"wind": raw = Synth.layer_wind(rng, count, rate)
		"traffic": raw = Synth.layer_traffic(rng, count, rate)
		"industry": raw = Synth.layer_industry(rng, count, rate)
		"crowd": raw = Synth.layer_crowd(rng, count, rate)
		"water": raw = Synth.layer_water(rng, count, rate)
		"birds": raw = Synth.layer_birds(rng, count, rate)
		"construction": raw = Synth.layer_construction(rng, count, rate)
		_: raw = Synth.layer_insects(rng, count, rate)
	return Synth.to_stream(Synth.make_loop(raw, int(FADE_SECONDS * float(rate))), rate, true)


func layer_ready(layer: String) -> bool:
	_mutex.lock()
	var ok: bool = _ready_layers.has(layer)
	_mutex.unlock()
	return ok


func get_layer(layer: String) -> AudioStreamWAV:
	_mutex.lock()
	var s: AudioStreamWAV = _ready_layers.get(layer) as AudioStreamWAV
	_mutex.unlock()
	return s


func _store_layer(layer: String, stream: AudioStreamWAV) -> void:
	_mutex.lock()
	_ready_layers[layer] = stream
	_mutex.unlock()
