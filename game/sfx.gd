class_name Sfx
extends Node
## Short sounds for what the player does: wood, gravel, bells and coins. All made by us in code when the game starts
## (struck notes that ring and die away, mixed with filtered noise), so no sound files are needed.

const RATE: int = 32000
const NAMES: Array[String] = ["click", "select", "open", "close", "build", "construct", "bulldoze", "error", "warn", "goal", "cash", "siren"]
## Partials of a struck thing: [pitch times the note, loudness, how much faster it dies].
const WOOD: Array = [[1.0, 1.0, 1.0], [2.76, 0.35, 2.2], [5.4, 0.12, 3.5]]
const BELL: Array = [[1.0, 1.0, 1.0], [2.0, 0.45, 1.3], [2.98, 0.22, 1.8], [4.2, 0.10, 2.6]]
const METAL: Array = [[1.0, 1.0, 1.0], [1.51, 0.6, 1.2], [2.27, 0.35, 1.6]]

var enabled: bool = true
var _players: Dictionary = {}


func _ready() -> void:
	AudioMixer.ensure_buses()
	for sound_name: String in NAMES:
		var p: AudioStreamPlayer = AudioStreamPlayer.new()
		if sound_name == "siren":
			p.stream = Synth.to_stream(Synth.normalize(Synth.siren(3.2, 620.0, 900.0), 0.7), Synth.AMBIENCE_RATE, false)
			p.volume_db = -22.0
		else:
			p.stream = make_stream(sound_name)
			p.volume_db = -10.0
		p.bus = AudioMixer.EFFECTS
		add_child(p)
		_players[sound_name] = p


## Which sound a finished action makes: a failed one is the error, a bulldozed one is the crash, the rest is building.
static func sound_for_build(ok: bool, bulldozing: bool) -> String:
	return sound_for_action(ok, bulldozing, false)


## A deliberate building placement gets a short construction sound; roads and zones retain the general build cue.
static func sound_for_action(ok: bool, bulldozing: bool, placing_building: bool) -> String:
	if not ok:
		return "error"
	if bulldozing:
		return "bulldoze"
	return "construct" if placing_building else "build"


static func sound_for_prize(prize: int) -> String:
	return "cash" if prize > 0 else "goal"


func play(sound_name: String) -> void:
	if enabled and _players.has(sound_name):
		var player: AudioStreamPlayer = _players[sound_name] as AudioStreamPlayer
		# Do not restart long effects on every placement, reward or fire.
		if sound_name in ["construct", "cash", "siren"] and player.playing:
			return
		player.play()


static func make_stream(sound_name: String) -> AudioStreamWAV:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 91
	var out: PackedFloat32Array = PackedFloat32Array()
	var level: float = 0.6
	match sound_name:
		"click":
			out = _empty(0.07)
			_hiss(out, rng, 0.0, 0.018, 900.0, 5000.0, 0.8)
			_strike(out, 0.0, 1150.0, 0.06, 0.5, WOOD)
			level = 0.4
		"select":
			out = _empty(0.3)
			_strike(out, 0.0, 880.0, 0.2, 0.6, BELL)
			_strike(out, 0.05, 1318.5, 0.25, 0.5, BELL)
			level = 0.35
		"open", "close":
			out = _empty(0.22)
			var up: bool = sound_name == "open"
			_swell(out, rng, 0.0, 0.18, 300.0, 2600.0, 0.7)
			_strike(out, 0.02, 392.0 if up else 523.3, 0.12, 0.25, WOOD)
			_strike(out, 0.08, 523.3 if up else 392.0, 0.13, 0.25, WOOD)
			level = 0.35
		"build":
			# Two knocks of timber and a little gravel settling.
			out = _empty(0.45)
			_strike(out, 0.0, 165.0, 0.16, 1.0, WOOD)
			_strike(out, 0.09, 220.0, 0.16, 0.7, WOOD)
			_hiss(out, rng, 0.0, 0.05, 200.0, 2500.0, 0.7)
			_hiss(out, rng, 0.11, 0.3, 700.0, 3500.0, 0.25)
		"construct":
			out = _empty(0.6)
			for i: int in range(3):
				_strike(out, 0.17 * float(i), 310.0 + 25.0 * float(i % 2), 0.14, 0.8, WOOD)
				_hiss(out, rng, 0.17 * float(i), 0.03, 800.0, 4000.0, 0.5)
			level = 0.45
		"bulldoze":
			out = _empty(0.85)
			_hiss(out, rng, 0.0, 0.8, 40.0, 420.0, 1.0)
			_strike(out, 0.0, 70.0, 0.4, 0.8, WOOD)
			for i: int in range(14):
				_hiss(out, rng, 0.04 + rng.randf() * 0.6, 0.02 + rng.randf() * 0.05, 500.0, 3000.0, 0.25 + rng.randf() * 0.45)
			level = 0.7
		"error":
			out = _empty(0.4)
			_strike(out, 0.0, 233.1, 0.18, 0.8, WOOD)
			_strike(out, 0.13, 174.6, 0.26, 0.9, WOOD)
			level = 0.5
		"warn":
			out = _empty(0.7)
			_strike(out, 0.0, 587.3, 0.25, 0.8, WOOD)
			_strike(out, 0.18, 587.3, 0.25, 0.7, WOOD)
			_strike(out, 0.36, 440.0, 0.34, 0.9, WOOD)
			level = 0.5
		"goal":
			# A rising chord of bells that keeps ringing.
			out = _empty(1.8)
			var notes: Array[float] = [523.3, 659.3, 784.0, 1046.5]
			for i: int in range(notes.size()):
				_strike(out, 0.11 * float(i), notes[i], 1.8 - 0.11 * float(i), 0.6, BELL)
		"cash":
			out = _empty(0.45)
			_hiss(out, rng, 0.0, 0.02, 3000.0, 9000.0, 0.5)
			_strike(out, 0.0, 1975.5, 0.18, 0.5, METAL)
			_strike(out, 0.08, 2637.0, 0.34, 0.6, METAL)
			level = 0.4
		_:
			out = _empty(0.05)
	return Synth.to_stream(Synth.normalize(out, level), RATE, false)


static func _empty(seconds: float) -> PackedFloat32Array:
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(int(seconds * float(RATE)))
	return out


## One struck note added at a time: its partials start at once and fade, the high ones first.
static func _strike(out: PackedFloat32Array, at: float, hz: float, seconds: float, loud: float, partials: Array) -> void:
	var first: int = int(at * float(RATE))
	var count: int = mini(int(seconds * float(RATE)), out.size() - first)
	for part: Array in partials:
		var step: float = TAU * hz * float(part[0]) / float(RATE)
		var gain: float = loud * float(part[1])
		var decay: float = 6.0 * float(part[2]) / maxf(1.0, float(count))
		for i: int in range(count):
			var fade: float = minf(1.0, float(i) / 60.0) * minf(1.0, float(count - i) / 200.0)
			out[first + i] += sin(step * float(i)) * exp(-decay * float(i)) * fade * gain


## A burst of noise between two pitches that starts hard and dies away: grit, gravel and taps.
static func _hiss(out: PackedFloat32Array, rng: RandomNumberGenerator, at: float, seconds: float, low_hz: float, high_hz: float, loud: float) -> void:
	var first: int = int(at * float(RATE))
	var count: int = mini(int(seconds * float(RATE)), out.size() - first)
	var band: PackedFloat32Array = Synth.highpass(Synth.lowpass(Synth.noise(rng, count), high_hz, RATE), low_hz, RATE)
	for i: int in range(count):
		var t: float = float(i) / maxf(1.0, float(count))
		out[first + i] += band[i] * minf(1.0, float(i) / 30.0) * (1.0 - t) * (1.0 - t) * loud


## Noise that rises and falls again, like something sliding past.
static func _swell(out: PackedFloat32Array, rng: RandomNumberGenerator, at: float, seconds: float, low_hz: float, high_hz: float, loud: float) -> void:
	var first: int = int(at * float(RATE))
	var count: int = mini(int(seconds * float(RATE)), out.size() - first)
	var band: PackedFloat32Array = Synth.highpass(Synth.lowpass(Synth.noise(rng, count), high_hz, RATE), low_hz, RATE)
	for i: int in range(count):
		var bell: float = sin(PI * float(i) / maxf(1.0, float(count)))
		out[first + i] += band[i] * bell * bell * loud
