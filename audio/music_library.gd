class_name MusicLibrary
extends RefCounted
## The game's own tracks, made by tools/music/compose.py, and any music files the player puts in their music folder.

const DIR: String = "res://assets/music"
const OWN_DIR: String = "user://music"
const OWN: String = "own"
const ALL: String = "all"
const OWN_ENDINGS: Array[String] = ["mp3", "ogg", "wav"]

const MOODS: Array[Dictionary] = [
	{"id": "piano", "name": "Soft piano"},
	{"id": "beat", "name": "Soft beat"},
	{"id": "drift", "name": "Wide and slow"},
	{"id": OWN, "name": "My own music"},
]

const TRACKS: Array[Dictionary] = [
	{"id": "morning_window", "name": "Morning Window", "mood": "piano"},
	{"id": "paper_boats", "name": "Paper Boats", "mood": "piano"},
	{"id": "snow_on_the_line", "name": "Snow on the Line", "mood": "piano"},
	{"id": "after_the_rain", "name": "After the Rain", "mood": "piano"},
	{"id": "corner_cafe", "name": "Corner Cafe", "mood": "beat"},
	{"id": "last_tram", "name": "Last Tram", "mood": "beat"},
	{"id": "blueprints", "name": "Blueprints", "mood": "beat"},
	{"id": "above_the_clouds", "name": "Above the Clouds", "mood": "drift"},
	{"id": "river_at_night", "name": "River at Night", "mood": "drift"},
	{"id": "far_lights", "name": "Far Lights", "mood": "drift"},
]


## Every track there is: id, name, mood and path.
static func tracks(own_dir: String = OWN_DIR) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for t: Dictionary in TRACKS:
		var full: Dictionary = t.duplicate()
		full["path"] = "%s/%s.ogg" % [DIR, t["id"]]
		out.append(full)
	if DirAccess.dir_exists_absolute(own_dir):
		for file_name: String in DirAccess.get_files_at(own_dir):
			if OWN_ENDINGS.has(file_name.get_extension().to_lower()):
				out.append({"id": OWN + ":" + file_name, "name": file_name.get_basename(), "mood": OWN, "path": own_dir.path_join(file_name)})
	return out


## The tracks that may play: of the chosen mood, without the ones the player switched off.
static func allowed(all_tracks: Array[Dictionary], choice: String, skipped: Array[String]) -> Array[Dictionary]:
	return all_tracks.filter(func(t: Dictionary) -> bool:
		return (choice == ALL or str(t["mood"]) == choice) and not skipped.has(str(t["id"])))


## Null when the file can't be played.
static func open(track: Dictionary) -> AudioStream:
	var path: String = str(track["path"])
	if str(track["mood"]) != OWN:
		return load(path) as AudioStream
	match path.get_extension().to_lower():
		"mp3": return AudioStreamMP3.load_from_file(path)
		"ogg": return AudioStreamOggVorbis.load_from_file(path)
		"wav": return AudioStreamWAV.load_from_file(path)
	return null
