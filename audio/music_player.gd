class_name MusicPlayer
extends Node
## Plays the tracks the player allows in a mixed order, with a quiet pause between them.

signal track_started(title: String)

const PAUSE_MIN: float = 8.0
const PAUSE_MAX: float = 25.0
const FIRST_PAUSE: float = 3.0

var enabled: bool = true
var current_id: String = ""
var current_title: String = ""
var own_dir: String = MusicLibrary.OWN_DIR

var _choice: String = MusicLibrary.ALL
var _skipped: Array[String] = []
var _player: AudioStreamPlayer
var _pause_left: float = FIRST_PAUSE
var _last: String = ""
## Own files that could not be played, so they are not tried again and again.
var _broken: Array[String] = []


func _ready() -> void:
	_player = AudioStreamPlayer.new()
	_player.bus = AudioMixer.MUSIC
	add_child(_player)
	_player.finished.connect(func() -> void: _rest(randf_range(PAUSE_MIN, PAUSE_MAX)))


## What may play. A track that is no longer allowed stops, and another one follows.
func choose(choice: String, skipped: Array[String]) -> void:
	if choice == _choice and skipped == _skipped:
		return
	_choice = choice
	_skipped = skipped.duplicate()
	_pause_left = minf(_pause_left, 1.0)
	if not current_id.is_empty() and not _ids(playlist()).has(current_id):
		_player.stop()
		_rest(1.0)


func playlist() -> Array[Dictionary]:
	return MusicLibrary.allowed(MusicLibrary.tracks(own_dir), _choice, _skipped + _broken)


func _process(delta: float) -> void:
	if not enabled:
		if not current_id.is_empty():
			_player.stop()
			_rest(1.0)
		return
	if not current_id.is_empty():
		return
	_pause_left -= delta
	if _pause_left > 0.0:
		return
	var next: Dictionary = pick_next(playlist(), _last)
	if next.is_empty() or not play(next):
		_pause_left = 2.0


## Plays this track now. False when its file can't be played.
func play(track: Dictionary) -> bool:
	var stream: AudioStream = MusicLibrary.open(track)
	if stream == null or stream.get_length() <= 0.0:
		_broken.append(str(track["id"]))
		return false
	current_id = str(track["id"])
	_last = current_id
	current_title = str(track["name"])
	_player.stream = stream
	_player.play()
	track_started.emit(current_title)
	return true


func skip() -> void:
	_player.stop()
	_rest(0.3)


func _rest(seconds: float) -> void:
	current_id = ""
	current_title = ""
	_pause_left = seconds


static func _ids(list: Array[Dictionary]) -> Array[String]:
	var out: Array[String] = []
	for t: Dictionary in list:
		out.append(str(t["id"]))
	return out


## Any track other than the one just played. Empty when nothing may play.
static func pick_next(list: Array[Dictionary], last: String) -> Dictionary:
	if list.is_empty():
		return {}
	var others: Array[Dictionary] = list.filter(func(t: Dictionary) -> bool: return str(t["id"]) != last)
	return others.pick_random() if not others.is_empty() else list[0]
