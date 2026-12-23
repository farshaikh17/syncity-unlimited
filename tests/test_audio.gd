class_name TestAudio
extends RefCounted
## Tests for the generated sounds, the volume channels and the street-sound mix.


static func run(assert_fn: Callable) -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 5
	var raw: PackedFloat32Array = Synth.layer_birds(rng, 8000, Synth.AMBIENCE_RATE)
	assert_fn.call(raw.size() == 8000 and Synth.peak(raw) > 0.3 and Synth.peak(raw) <= 0.71, "Bird layer has the right length and is audible without clipping")
	var loop: PackedFloat32Array = Synth.make_loop(Synth.normalize(Synth.noise(rng, 1500), 0.8), 500)
	assert_fn.call(loop.size() == 1000, "A loop is shorter than its source by the blended part")
	assert_fn.call(absf(loop[0] - loop[loop.size() - 1]) < 1.2, "A loop starts close to where it ends, so it does not click")

	for layer: String in SoundBank.LAYERS:
		var stream: AudioStreamWAV = SoundBank.make_layer(layer)
		var ok: bool = stream.loop_mode == AudioStreamWAV.LOOP_FORWARD and stream.data.size() > 100000
		assert_fn.call(ok, "Ambience layer '%s' is a long looping sound" % layer)

	_test_music(assert_fn)

	AudioMixer.ensure_buses()
	AudioMixer.ensure_buses()
	var s: GameSettings = GameSettings.new()
	s.music_volume = 0.0
	s.ambience_volume = 0.5
	AudioMixer.apply(s)
	var music_bus: int = AudioServer.get_bus_index(AudioMixer.MUSIC)
	assert_fn.call(music_bus >= 0 and AudioServer.is_bus_mute(music_bus), "A music volume of zero mutes the music channel")
	var amb_bus: int = AudioServer.get_bus_index(AudioMixer.AMBIENCE)
	assert_fn.call(not AudioServer.is_bus_mute(amb_bus) and absf(AudioServer.get_bus_volume_db(amb_bus) - linear_to_db(0.5)) < 0.1, "Street-sound volume sets the channel level")
	var buses_before: int = AudioServer.bus_count
	AudioMixer.ensure_buses()
	assert_fn.call(AudioServer.bus_count == buses_before, "Channels are not added twice")

	var path: String = "user://test_audio_settings.json"
	s.master_volume = 0.35
	s.music_on = false
	s.music_choice = "beat"
	s.music_skipped = ["last_tram"]
	s.save_to_file(path)
	var back: GameSettings = GameSettings.new()
	back.load_from_file(path)
	assert_fn.call(absf(back.master_volume - 0.35) < 0.001 and not back.music_on and back.music_volume == 0.0, "Volume choices are saved and loaded")
	assert_fn.call(back.music_choice == "beat" and back.music_skipped == (["last_tram"] as Array[String]), "The choice of music is saved and loaded")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

	var w: SimWorld = SimWorld.new(42)
	var tile: Vector2i = w.terrain.find_start_tile()
	var day_far: Dictionary = Ambience.compute_weights(w, tile, 900.0, false)
	var day_near: Dictionary = Ambience.compute_weights(w, tile, 60.0, false)
	var night_near: Dictionary = Ambience.compute_weights(w, tile, 60.0, true)
	assert_fn.call(float(day_far["wind"]) > float(day_near["wind"]), "High above the city the wind is louder than at street level")
	assert_fn.call(float(day_near["insects"]) == 0.0 and float(night_near["insects"]) > 0.2, "Insects are heard only at night")
	assert_fn.call(float(day_near["birds"]) > float(night_near["birds"]), "Birds sing more by day than by night")
	assert_fn.call(float(day_near["traffic"]) == 0.0, "An empty map has no traffic noise")
	var best: float = 0.0
	for ty: int in range(0, w.height, 8):
		for tx: int in range(0, w.width, 8):
			best = maxf(best, float(Ambience.compute_weights(w, Vector2i(tx, ty), 60.0, false)["water"]))
	assert_fn.call(best > 0.5 and best > float(day_near["water"]), "Near water you hear water, and more than on dry land")


static func _test_music(assert_fn: Callable) -> void:
	var none: Array[String] = []
	var all: Array[Dictionary] = MusicLibrary.tracks("user://no_such_music")
	var names: Dictionary = {}
	var short: Array[String] = []
	for t: Dictionary in all:
		names[t["name"]] = true
		var stream: AudioStream = MusicLibrary.open(t)
		if stream == null or stream.get_length() < 120.0:
			short.append(str(t["id"]))
	assert_fn.call(all.size() >= 10 and names.size() == all.size(), "There are at least ten music tracks with different names")
	assert_fn.call(short.is_empty(), "Every track opens and lasts two minutes or more (wrong: %s)" % str(short))
	for mood: Dictionary in MusicLibrary.MOODS:
		if str(mood["id"]) != MusicLibrary.OWN:
			assert_fn.call(MusicLibrary.allowed(all, str(mood["id"]), none).size() >= 3, "'%s' has enough tracks to play on its own" % mood["name"])
	var beat: Array[Dictionary] = MusicLibrary.allowed(all, "beat", ["last_tram"] as Array[String])
	assert_fn.call(beat.size() == 2 and not beat.any(func(t: Dictionary) -> bool: return str(t["id"]) == "last_tram"), "A track that is switched off is left out")

	var last: String = str(beat[0]["id"])
	assert_fn.call(str(MusicPlayer.pick_next(beat, last)["id"]) != last, "The next track is never the one just played")
	assert_fn.call(str(MusicPlayer.pick_next(beat.slice(0, 1), last)["id"]) == last, "With one track left it is played again")
	assert_fn.call(MusicPlayer.pick_next([] as Array[Dictionary], last).is_empty(), "With nothing ticked no music plays")

	var dir: String = "user://test_own_music"
	DirAccess.make_dir_recursive_absolute(dir)
	SoundBank.make_layer("wind").save_to_wav(dir.path_join("My Song.wav"))
	for file_name: String in ["notes.txt", "broken.mp3"]:
		FileAccess.open(dir.path_join(file_name), FileAccess.WRITE).store_string("not music")
	var own: Array[Dictionary] = MusicLibrary.allowed(MusicLibrary.tracks(dir), MusicLibrary.OWN, none)
	assert_fn.call(own.size() == 2, "Music files in the player's folder join the list, other files don't")
	for t: Dictionary in own:
		var stream: AudioStream = MusicLibrary.open(t)
		var plays: bool = stream != null and stream.get_length() > 0.0
		assert_fn.call(plays == (str(t["name"]) == "My Song"), "The player's file '%s' %s" % [t["name"], "plays" if plays else "is refused"])
	for file_name: String in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(file_name))
	DirAccess.remove_absolute(dir)
