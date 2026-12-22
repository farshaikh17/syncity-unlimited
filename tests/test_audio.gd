class_name TestAudio
extends RefCounted
## Tests for the generated sounds, the volume channels and the street-sound mix.


static func run(assert_fn: Callable) -> void:
	run_cache(assert_fn)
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

	var seen: Dictionary = {}
	for i: int in range(MusicMaker.track_count()):
		seen[MusicMaker.track_name(i)] = true
	assert_fn.call(MusicMaker.track_count() >= 6 and seen.size() == MusicMaker.track_count(), "There are at least six music tracks with different names")
	var track: AudioStreamWAV = MusicMaker.compose(0, 2)
	assert_fn.call(track.data.size() > 22050 * 2 * 8 and track.loop_mode == AudioStreamWAV.LOOP_DISABLED, "A track is made and plays once")
	var again: AudioStreamWAV = MusicMaker.compose(0, 2)
	assert_fn.call(again.data == track.data, "The same track is always the same music")

	assert_fn.call(MusicPlayer.pick_next([0, 1, 2] as Array[int], 1) != 1, "The next track is never the one just played")
	assert_fn.call(MusicPlayer.pick_next([4] as Array[int], 4) == 4, "With one track ready it is played again")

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
	s.save_to_file(path)
	var back: GameSettings = GameSettings.new()
	back.load_from_file(path)
	assert_fn.call(absf(back.master_volume - 0.35) < 0.001 and not back.music_on and back.music_volume == 0.0, "Volume choices are saved and loaded")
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


static func run_cache(assert_fn: Callable) -> void:
	var bank: SoundBank = SoundBank.new()
	bank.cache_dir = "user://test_sound_cache"
	bank._bars = 2
	var made: AudioStreamWAV = bank._load_or_compose(0)
	assert_fn.call(ResourceLoader.exists(bank._cache_path(0)), "A finished track is saved for the next start")
	var loaded: AudioStreamWAV = bank._load_or_compose(0)
	assert_fn.call(loaded.data == made.data, "A saved track plays exactly like the one made fresh")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(bank._cache_path(0)))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(bank.cache_dir))
