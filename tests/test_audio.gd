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

	assert_fn.call(Sfx.sound_for_action(true, false, true) == "construct", "A placed building gets the construction cue")
	assert_fn.call(Sfx.sound_for_action(true, false, false) == "build", "Other build actions keep the build cue")
	assert_fn.call(Sfx.sound_for_action(true, true, false) == "bulldoze", "Bulldozing keeps its own cue")
	assert_fn.call(Sfx.sound_for_action(false, false, true) == "error", "A refused building never sounds like construction")
	assert_fn.call(Sfx.sound_for_prize(100) == "cash" and Sfx.sound_for_prize(0) == "goal", "Cash cue is reserved for actual prizes")

	_test_music(assert_fn)
	_test_player_and_menu(assert_fn)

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
	assert_fn.call(AudioServer.get_bus_effect_count(music_bus) == 2, "The music channel lifts the quiet tracks once (amplify and limiter), not once per call")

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


# Keep the test off the player's real settings file while using the same
# settings-changed signal and the real button callbacks.
class TestMusicPage extends MusicPage:
	func _commit() -> void:
		changed.emit()


static func _test_player_and_menu(check: Callable) -> void:
	var p := MusicPlayer.new()
	p.own_dir = "user://no_such_music"
	(Engine.get_main_loop() as SceneTree).root.add_child(p)
	p.set_process(false) # deterministic frame steps below
	var song: Dictionary = MusicLibrary.tracks(p.own_dir)[0]
	p.enabled = false
	check.call(not p.play(song) and p.current_id.is_empty(), "Play cannot falsely report success when music is disabled")
	p.enabled = true
	p._process(0.31)
	check.call(p.is_playing() and not p.current_id.is_empty(), "Re-enabling starts an actual track promptly")
	check.call(p.process_mode == Node.PROCESS_MODE_ALWAYS and p._player.bus == AudioMixer.MUSIC, "Music processes independently and routes to the Music channel")
	p._player.stop() # simulates a stop without finished
	p._process(0.1)
	check.call(p.current_id.is_empty(), "An interrupted track cannot keep a stale now-playing ID")
	p._process(0.31)
	check.call(p.is_playing(), "An interrupted track recovers without requiring a restart")
	p.enabled = false
	check.call(not p.is_playing() and p.current_title.is_empty(), "Disabling music immediately stops playback and clears its title")

	var settings := GameSettings.new()
	var page := TestMusicPage.new()
	page.setup(settings, p)
	page.changed.connect(func() -> void: p.enabled = settings.sound and settings.music_on)
	settings.music_on = false
	page._process(0.0)
	check.call(page._now.text.contains("Music is off"), "Music screen explains a disabled soundtrack")
	settings.music_on = true
	settings.sound = false
	page._process(0.0)
	check.call(page._now.text.contains("Sounds are off"), "Music screen explains a master sound switch")
	settings.sound = true
	settings.master_volume = 0.0
	page._process(0.0)
	check.call(page._now.text.contains("Overall volume is zero"), "Music screen explains zero overall volume")
	settings.master_volume = 0.8
	settings.music_volume = 0.0
	page._process(0.0)
	check.call(page._now.text.contains("Music volume is zero"), "Music screen explains zero music volume")
	settings.music_volume = 0.6
	AudioMixer.apply(settings)
	var bus: int = AudioServer.get_bus_index(AudioMixer.MUSIC)
	check.call(not AudioServer.is_bus_mute(bus) and absf(AudioServer.get_bus_volume_db(bus) - linear_to_db(0.6)) < 0.1, "Restoring music volume unmutes the music channel at the chosen level")
	settings.music_on = false
	page._music_toggle.set_pressed_no_signal(false)
	for row: Node in page._list.get_children():
		if row is HBoxContainer:
			(row.get_child(1) as Button).pressed.emit()
			break
	page._process(0.0)
	check.call(settings.music_on and p.enabled and p.is_playing(), "Explicit Play re-enables music and starts a real track via the settings signal")
	check.call(page._now.text.begins_with("Now playing:"), "Music screen shows an actual playing track")
	var missing_track: Dictionary = song.duplicate()
	missing_track["id"] = "missing_song"
	missing_track["name"] = "Missing song"
	missing_track["mood"] = MusicLibrary.OWN
	missing_track["path"] = "user://no_such_music/missing.txt"
	var included := CheckBox.new()
	included.button_pressed = true
	page._request_track(missing_track, included)
	page._process(0.0)
	check.call(page._feedback.visible and page._feedback.text.contains("Missing song"), "A failed Play request stays visible while the playback status updates")
	included.free()
	settings.music_volume = 0.0
	var current: String = p.current_id
	var ignored := CheckBox.new()
	page._request_track(MusicLibrary.tracks(p.own_dir)[1], ignored)
	ignored.free()
	check.call(p.current_id == current and settings.music_volume == 0.0, "Play never overrides zero music volume")
	page.free()
	p.free()
