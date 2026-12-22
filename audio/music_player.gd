class_name MusicPlayer
extends Node
## Plays the six tracks one after another in a shuffled order, with a quiet pause between them.

signal track_started(title: String)

const PAUSE_MIN: float = 8.0
const PAUSE_MAX: float = 25.0

var bank: SoundBank
var enabled: bool = true
var current_title: String = ""

var _player: AudioStreamPlayer
var _order: Array[int] = []
var _played: int = 0
var _pause_left: float = 3.0
var _last: int = -1


func setup(p_bank: SoundBank) -> void:
	bank = p_bank
	_player = AudioStreamPlayer.new()
	_player.bus = AudioMixer.MUSIC
	add_child(_player)
	_player.finished.connect(func() -> void:
		current_title = ""
		_pause_left = randf_range(PAUSE_MIN, PAUSE_MAX))


func _process(delta: float) -> void:
	if bank == null:
		return
	if not enabled:
		if _player.playing:
			_player.stop()
			current_title = ""
		return
	if _player.playing:
		return
	_pause_left -= delta
	if _pause_left > 0.0:
		return
	var ready: Array[int] = bank.ready_track_indices()
	if ready.is_empty():
		_pause_left = 2.0
		return
	var next: int = pick_next(ready, _last)
	_last = next
	_player.stream = bank.get_track(next)
	_player.play()
	current_title = MusicMaker.track_name(next)
	track_started.emit(current_title)


## Prefers any ready track other than the one just played.
static func pick_next(ready: Array[int], last: int) -> int:
	var options: Array[int] = []
	for i: int in ready:
		if i != last:
			options.append(i)
	if options.is_empty():
		return ready[0]
	return options[randi() % options.size()]


func skip() -> void:
	if _player != null:
		_player.stop()
		current_title = ""
		_pause_left = 0.5
