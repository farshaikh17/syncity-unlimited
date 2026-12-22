class_name Sfx
extends Node
## Short interface sounds, made from simple tones when the game starts, so no sound files are needed.

const RATE: int = 22050
## name -> list of [frequency in Hz, start second, length in seconds, loudness]
const TONES: Dictionary = {
	"click": [[620.0, 0.0, 0.05, 0.25]],
	"build": [[196.0, 0.0, 0.10, 0.55], [294.0, 0.05, 0.12, 0.35]],
	"error": [[165.0, 0.0, 0.11, 0.40], [131.0, 0.11, 0.16, 0.40]],
	"goal": [[523.0, 0.0, 0.18, 0.30], [659.0, 0.13, 0.18, 0.30], [784.0, 0.26, 0.45, 0.35]],
}

var enabled: bool = true
var _players: Dictionary = {}


func _ready() -> void:
	for sound_name: String in TONES:
		var p: AudioStreamPlayer = AudioStreamPlayer.new()
		p.stream = make_stream(TONES[sound_name] as Array)
		p.volume_db = -10.0
		add_child(p)
		_players[sound_name] = p


func play(sound_name: String) -> void:
	if enabled and _players.has(sound_name):
		(_players[sound_name] as AudioStreamPlayer).play()


static func make_stream(tones: Array) -> AudioStreamWAV:
	var seconds: float = 0.0
	for tone: Array in tones:
		seconds = maxf(seconds, float(tone[1]) + float(tone[2]))
	var data: PackedByteArray = PackedByteArray()
	var count: int = int(seconds * float(RATE))
	data.resize(count * 2)
	for i: int in range(count):
		var t: float = float(i) / float(RATE)
		var v: float = 0.0
		for tone: Array in tones:
			var local: float = (t - float(tone[1])) / float(tone[2])
			if local >= 0.0 and local < 1.0:
				var fade: float = minf(1.0, local * 20.0) * (1.0 - local) * (1.0 - local)
				var phase: float = TAU * float(tone[0]) * t
				v += (sin(phase) + 0.25 * sin(phase * 2.0)) * fade * float(tone[3])
		data.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 32000.0))
	var stream: AudioStreamWAV = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.data = data
	return stream
