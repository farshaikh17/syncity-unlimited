class_name MusicMaker
extends RefCounted
## Composes the game's calm background tracks from maths. Six original pieces, each with its own key, mood and pace.

## name, root note (MIDI), chord roots in scale steps as semitone offsets, chord shape, beats per minute, pluck chance
const TRACKS: Array[Dictionary] = [
	{"name": "First Light", "root": 57, "chords": [0, 5, 3, 7], "minor": false, "bpm": 66, "pluck": 0.55},
	{"name": "Quiet Streets", "root": 62, "chords": [0, 3, 5, 3], "minor": true, "bpm": 58, "pluck": 0.45},
	{"name": "Harbour Lights", "root": 55, "chords": [0, 7, 5, 0], "minor": false, "bpm": 72, "pluck": 0.65},
	{"name": "Rooftop Evening", "root": 60, "chords": [5, 0, 7, 3], "minor": false, "bpm": 62, "pluck": 0.5},
	{"name": "Rain on Glass", "root": 52, "chords": [0, 8, 3, 7], "minor": true, "bpm": 54, "pluck": 0.35},
	{"name": "Long Way Home", "root": 59, "chords": [0, 5, 7, 5], "minor": false, "bpm": 76, "pluck": 0.6},
]

## Raise this whenever the music changes, so old cached tracks are made again.
const VERSION: int = 1

const MAJOR_SCALE: Array[int] = [0, 2, 4, 7, 9, 12, 14, 16]
const MINOR_SCALE: Array[int] = [0, 3, 5, 7, 10, 12, 15, 17]


static func track_count() -> int:
	return TRACKS.size()


static func track_name(index: int) -> String:
	return str(TRACKS[index]["name"])


## Returns the finished track. "bars" sets its length; the game uses 12, tests use fewer.
static func compose(index: int, bars: int = 12) -> AudioStreamWAV:
	var spec: Dictionary = TRACKS[index]
	var rate: int = Synth.MUSIC_RATE
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 7919 * (index + 3)
	var beat: float = 60.0 / float(spec["bpm"])
	var bar_len: float = beat * 4.0
	var tail: float = 1.2
	var total: int = int((bar_len * float(bars) + tail + 2.0) * float(rate))
	var mix: PackedFloat32Array = PackedFloat32Array()
	mix.resize(total)
	var tbl: PackedFloat32Array = Synth.table()
	var minor: bool = bool(spec["minor"])
	var scale: Array[int] = MINOR_SCALE if minor else MAJOR_SCALE
	var root: int = int(spec["root"])
	var chords: Array = spec["chords"] as Array
	for bar: int in range(bars):
		var chord_root: int = root + int(chords[bar % chords.size()])
		var third: int = 3 if minor else 4
		var notes: Array[float] = [float(chord_root - 12), float(chord_root), float(chord_root + third), float(chord_root + 7)]
		if bar % 2 == 1:
			notes.append(float(chord_root + 12 + third))
		var start: int = int(float(bar) * bar_len * float(rate))
		_add_pad(mix, tbl, start, notes, bar_len + tail, rate, 0.75)
		# Plucked melody over the pad.
		for b: int in range(8):
			if rng.randf() < float(spec["pluck"]):
				var step: int = scale[rng.randi() % scale.size()]
				var note: float = float(root + 12 + step + (int(chords[bar % chords.size()]) if rng.randf() < 0.4 else 0))
				var at: int = start + int(float(b) * beat * 0.5 * float(rate))
				_add_pluck(mix, tbl, at, note, rate, 0.22 + rng.randf() * 0.1)
	_add_echo(mix, int(beat * 0.75 * float(rate)), 0.34)
	_add_echo(mix, int(beat * 1.5 * float(rate)), 0.22)
	var out: PackedFloat32Array = Synth.normalize(mix, 0.55)
	# Gentle fade at both ends so tracks never click in or out.
	var fade_in: int = int(2.0 * float(rate))
	var fade_out: int = int(3.0 * float(rate))
	for i: int in range(mini(fade_in, out.size())):
		out[i] *= float(i) / float(fade_in)
	for i: int in range(mini(fade_out, out.size())):
		out[out.size() - 1 - i] *= float(i) / float(fade_out)
	return Synth.to_stream(out, rate, false)


static func _add_pad(mix: PackedFloat32Array, tbl: PackedFloat32Array, start: int, notes: Array[float], seconds: float, rate: int, gain: float) -> void:
	var count: int = int(seconds * float(rate))
	var attack: float = 0.9 * float(rate)
	var release: float = 1.4 * float(rate)
	var per_note: float = gain / float(notes.size())
	var last: int = mini(start + count, mix.size())
	for n: float in notes:
		var inc: float = Synth.midi_to_hz(n) * float(Synth.TABLE_SIZE) / float(rate)
		# A second, slightly detuned copy makes the pad shimmer.
		var inc2: float = inc * 1.0035
		var phase: float = 0.0
		var phase2: float = 0.3 * float(Synth.TABLE_SIZE)
		for i: int in range(start, last):
			var k: float = float(i - start)
			var env: float = minf(1.0, k / attack) * minf(1.0, (float(count) - k) / release)
			phase += inc
			phase2 += inc2
			mix[i] += (tbl[int(phase) & (Synth.TABLE_SIZE - 1)] + tbl[int(phase2) & (Synth.TABLE_SIZE - 1)]) * 0.5 * env * per_note * 0.7


static func _add_pluck(mix: PackedFloat32Array, tbl: PackedFloat32Array, start: int, note: float, rate: int, gain: float) -> void:
	var count: int = int(1.3 * float(rate))
	var inc: float = Synth.midi_to_hz(note) * float(Synth.TABLE_SIZE) / float(rate)
	var phase: float = 0.0
	var last: int = mini(start + count, mix.size())
	for i: int in range(start, last):
		var k: float = float(i - start) / float(rate)
		phase += inc
		var env: float = exp(-k * 3.6) * minf(1.0, k * 250.0)
		mix[i] += tbl[int(phase) & (Synth.TABLE_SIZE - 1)] * env * gain


## Feedback echo that gives the track a sense of space.
static func _add_echo(mix: PackedFloat32Array, delay: int, feedback: float) -> void:
	for i: int in range(delay, mix.size()):
		mix[i] += mix[i - delay] * feedback
