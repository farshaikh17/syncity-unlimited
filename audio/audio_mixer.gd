class_name AudioMixer
extends RefCounted
## The game's sound channels. Each has its own volume slider in Settings.

const MUSIC: String = "Music"
const AMBIENCE: String = "Ambience"
const EFFECTS: String = "Effects"


## Adds the channels once. Safe to call again.
static func ensure_buses() -> void:
	for bus_name: String in [MUSIC, AMBIENCE, EFFECTS]:
		if AudioServer.get_bus_index(bus_name) == -1:
			AudioServer.add_bus()
			var idx: int = AudioServer.bus_count - 1
			AudioServer.set_bus_name(idx, bus_name)
			AudioServer.set_bus_send(idx, "Master")
			if bus_name == MUSIC:
				_add_music_lift(idx)


## The game's own tracks are recorded quietly (about -22 dB on average, so at the default slider they
## were almost inaudible). The Music channel lifts them, and a limiter keeps the loudest notes from clipping.
const MUSIC_LIFT_DB: float = 10.0


static func _add_music_lift(bus: int) -> void:
	var lift: AudioEffectAmplify = AudioEffectAmplify.new()
	lift.volume_db = MUSIC_LIFT_DB
	AudioServer.add_bus_effect(bus, lift)
	var limit: AudioEffectLimiter = AudioEffectLimiter.new()
	limit.ceiling_db = -1.0
	AudioServer.add_bus_effect(bus, limit)


static func slider_to_db(level: float) -> float:
	if level <= 0.001:
		return -80.0
	return linear_to_db(clampf(level, 0.0, 1.0))


static func apply(s: GameSettings) -> void:
	ensure_buses()
	_set_bus(AudioServer.get_bus_index("Master"), s.master_volume if s.sound else 0.0)
	_set_bus(AudioServer.get_bus_index(MUSIC), s.music_volume)
	_set_bus(AudioServer.get_bus_index(AMBIENCE), s.ambience_volume)
	_set_bus(AudioServer.get_bus_index(EFFECTS), s.effects_volume)


static func _set_bus(bus: int, level: float) -> void:
	if bus < 0:
		return
	AudioServer.set_bus_volume_db(bus, slider_to_db(level))
	AudioServer.set_bus_mute(bus, level <= 0.001)
