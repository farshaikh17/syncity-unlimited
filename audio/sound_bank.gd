class_name SoundBank
extends RefCounted
## Makes all ambience loops and music tracks in a background thread, so the game opens at once and the sounds arrive one by one.

const LAYERS: Array[String] = ["wind", "traffic", "industry", "crowd", "water", "birds", "insects"]
const LOOP_SECONDS: float = 6.0
const FADE_SECONDS: float = 0.5

var _mutex: Mutex = Mutex.new()
var _ready_layers: Dictionary = {}
var _ready_tracks: Dictionary = {}
var _thread: Thread
var _bars: int = 12
var _cancel: bool = false
## Finished tracks are kept on disk, so the computer only works them out the first time the game runs.
var cache_dir: String = "user://sound_cache"
var use_cache: bool = true


## Builds everything in this thread of the game. Used by tests; the game calls start().
func build_all(bars: int = 12) -> void:
	_bars = bars
	for layer: String in LAYERS:
		_store_layer(layer, make_layer(layer))
	for i: int in range(MusicMaker.track_count()):
		_store_track(i, MusicMaker.compose(i, _bars))


func start(bars: int = 12) -> void:
	_bars = bars
	_thread = Thread.new()
	_thread.start(_run)


func _run() -> void:
	# Ambience first (quick), then music, shortest wait for the first track.
	for layer: String in LAYERS:
		_store_layer(layer, make_layer(layer))
	for i: int in range(MusicMaker.track_count()):
		if _cancel:
			return
		_store_track(i, _load_or_compose(i))


func _cache_path(index: int) -> String:
	return "%s/track_%d_v%d_b%d.res" % [cache_dir, index, MusicMaker.VERSION, _bars]


func _load_or_compose(index: int) -> AudioStreamWAV:
	if use_cache:
		var path: String = _cache_path(index)
		if ResourceLoader.exists(path):
			var cached: AudioStreamWAV = ResourceLoader.load(path) as AudioStreamWAV
			if cached != null and cached.data.size() > 100000:
				return cached
	var stream: AudioStreamWAV = MusicMaker.compose(index, _bars)
	if use_cache:
		DirAccess.make_dir_recursive_absolute(cache_dir)
		ResourceSaver.save(stream, _cache_path(index))
	return stream


## Stops after the track being made and waits for the thread, so closing the game never leaves it running.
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


func ready_track_indices() -> Array[int]:
	_mutex.lock()
	var keys: Array[int] = []
	for k: Variant in _ready_tracks:
		keys.append(int(k))
	_mutex.unlock()
	keys.sort()
	return keys


func get_track(index: int) -> AudioStreamWAV:
	_mutex.lock()
	var s: AudioStreamWAV = _ready_tracks.get(index) as AudioStreamWAV
	_mutex.unlock()
	return s


func _store_layer(layer: String, stream: AudioStreamWAV) -> void:
	_mutex.lock()
	_ready_layers[layer] = stream
	_mutex.unlock()


func _store_track(index: int, stream: AudioStreamWAV) -> void:
	_mutex.lock()
	_ready_tracks[index] = stream
	_mutex.unlock()
