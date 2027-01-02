class_name TestSfxActions
extends RefCounted
## Every action has its own sound: building, bulldozing and a refused action.


static func run(check: Callable) -> void:
	check.call(Sfx.sound_for_build(true, false) == "build", "Sound: placing something makes the building sound")
	check.call(Sfx.sound_for_build(true, true) == "bulldoze", "Sound: bulldozing makes the bulldoze sound")
	check.call(Sfx.sound_for_build(false, true) == "error" and Sfx.sound_for_build(false, false) == "error", "Sound: a refused action makes the error sound")
	for sound_name: String in ["build", "bulldoze", "error", "click"]:
		var stream: AudioStreamWAV = Sfx.make_stream(sound_name)
		check.call(stream != null and stream.get_length() > 0.0, "Sound: '%s' has audio data" % sound_name)
	var select: AudioStreamWAV = Sfx.make_stream("select")
	check.call(select != null and select.get_length() > 0.0, "Sound: 'select' (clicking a building, car or person) has audio data")
	var fire: FireSystem = FireSystem.new()
	check.call(fire.has_signal("fire_started"), "Sound: a fire starting is announced by a signal the siren listens to")
