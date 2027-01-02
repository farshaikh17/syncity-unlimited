class_name Synth
extends RefCounted
## Builds every sound in the game from maths, so no sound files or licences are needed.
## All sounds are original. Sample buffers are PackedFloat32Array in the range -1..1.

const AMBIENCE_RATE: int = 16000
const TABLE_SIZE: int = 2048

static var _table: PackedFloat32Array = PackedFloat32Array()


static func noise(rng: RandomNumberGenerator, count: int) -> PackedFloat32Array:
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(count)
	for i: int in range(count):
		out[i] = rng.randf() * 2.0 - 1.0
	return out


static func lowpass(src: PackedFloat32Array, cutoff: float, rate: int) -> PackedFloat32Array:
	var a: float = 1.0 - exp(-TAU * cutoff / float(rate))
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(src.size())
	var y: float = 0.0
	for i: int in range(src.size()):
		y += a * (src[i] - y)
		out[i] = y
	return out


## Keeps what is above the cutoff.
static func highpass(src: PackedFloat32Array, cutoff: float, rate: int) -> PackedFloat32Array:
	var low: PackedFloat32Array = lowpass(src, cutoff, rate)
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(src.size())
	for i: int in range(src.size()):
		out[i] = src[i] - low[i]
	return out


static func peak(src: PackedFloat32Array) -> float:
	var p: float = 0.0
	for v: float in src:
		p = maxf(p, absf(v))
	return p


## Scales so the loudest sample hits the given level.
static func normalize(src: PackedFloat32Array, level: float) -> PackedFloat32Array:
	var p: float = peak(src)
	if p < 0.00001:
		return src
	var g: float = level / p
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(src.size())
	for i: int in range(src.size()):
		out[i] = src[i] * g
	return out


## Turns a buffer that is "fade" samples longer than the loop into a loop whose end blends into its start.
static func make_loop(src: PackedFloat32Array, fade: int) -> PackedFloat32Array:
	var length: int = src.size() - fade
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(length)
	for i: int in range(length):
		out[i] = src[i]
	for i: int in range(mini(fade, length)):
		var a: float = float(i) / float(fade)
		out[i] = src[i] * a + src[length + i] * (1.0 - a)
	return out


static func to_stream(src: PackedFloat32Array, rate: int, looped: bool) -> AudioStreamWAV:
	var data: PackedByteArray = PackedByteArray()
	data.resize(src.size() * 2)
	for i: int in range(src.size()):
		data.encode_s16(i * 2, int(clampf(src[i], -1.0, 1.0) * 32000.0))
	var stream: AudioStreamWAV = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = rate
	stream.data = data
	if looped:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_begin = 0
		stream.loop_end = src.size()
	return stream


## One cycle of a soft, slightly bright tone used by pads and plucks.
static func table() -> PackedFloat32Array:
	if _table.is_empty():
		_table.resize(TABLE_SIZE)
		for i: int in range(TABLE_SIZE):
			var ph: float = TAU * float(i) / float(TABLE_SIZE)
			_table[i] = sin(ph) + 0.30 * sin(2.0 * ph) + 0.10 * sin(3.0 * ph) + 0.04 * sin(4.0 * ph)
	return _table


# ---------------------------------------------------------------- ambience layers
# Each returns the loop length plus "fade" extra samples, to be passed through make_loop.

static func layer_wind(rng: RandomNumberGenerator, count: int, rate: int) -> PackedFloat32Array:
	var low: PackedFloat32Array = lowpass(noise(rng, count), 380.0, rate)
	var mid: PackedFloat32Array = lowpass(noise(rng, count), 1100.0, rate)
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(count)
	var seconds: float = float(count) / float(rate)
	for i: int in range(count):
		var t: float = float(i) / float(rate)
		var gust: float = 0.55 + 0.30 * sin(TAU * t / seconds * 1.0 + 1.3) + 0.15 * sin(TAU * t / seconds * 3.0)
		out[i] = low[i] * 2.4 * gust + mid[i] * 0.9 * gust * gust
	return normalize(out, 0.8)


static func layer_traffic(rng: RandomNumberGenerator, count: int, rate: int) -> PackedFloat32Array:
	var rumble: PackedFloat32Array = lowpass(noise(rng, count), 210.0, rate)
	var hiss: PackedFloat32Array = lowpass(noise(rng, count), 1300.0, rate)
	var hiss_low: PackedFloat32Array = lowpass(hiss, 260.0, rate)
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(count)
	var seconds: float = float(count) / float(rate)
	var passes: Array[Vector2] = []
	for k: int in range(maxi(3, int(seconds * 0.9))):
		passes.append(Vector2(rng.randf() * seconds, 0.5 + rng.randf() * 0.9))
	for i: int in range(count):
		var t: float = float(i) / float(rate)
		var pass_gain: float = 0.0
		for p: Vector2 in passes:
			var d: float = (t - p.x) / p.y
			if absf(d) < 3.0:
				pass_gain += exp(-d * d)
		out[i] = rumble[i] * 3.0 + (hiss[i] - hiss_low[i]) * 1.6 * pass_gain
	return normalize(out, 0.8)


static func layer_industry(rng: RandomNumberGenerator, count: int, rate: int) -> PackedFloat32Array:
	var body: PackedFloat32Array = lowpass(noise(rng, count), 520.0, rate)
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(count)
	var seconds: float = float(count) / float(rate)
	var clanks: Array[float] = []
	for k: int in range(maxi(2, int(seconds * 0.5))):
		clanks.append(rng.randf() * seconds)
	var tbl: PackedFloat32Array = table()
	for i: int in range(count):
		var t: float = float(i) / float(rate)
		# Whole numbers of hum cycles fit the loop, so it never clicks.
		var hum: float = sin(TAU * 55.0 * t) * 0.5 + sin(TAU * 110.0 * t) * 0.28 + sin(TAU * 165.0 * t) * 0.14
		var wobble: float = 0.75 + 0.25 * sin(TAU * t / seconds * 2.0)
		var v: float = hum * wobble * 0.55 + body[i] * 1.1
		for c: float in clanks:
			var dt: float = t - c
			if dt >= 0.0 and dt < 0.45:
				var e: float = exp(-dt * 16.0)
				v += e * 0.30 * (sin(TAU * 740.0 * dt) + 0.6 * sin(TAU * 1210.0 * dt) + 0.4 * sin(TAU * 1930.0 * dt))
		out[i] = v
	if tbl.is_empty():
		return out
	return normalize(out, 0.8)


## Building sites: hammers in short runs, and someone sawing now and then.
static func layer_construction(rng: RandomNumberGenerator, count: int, rate: int) -> PackedFloat32Array:
	var grit: PackedFloat32Array = noise(rng, count)
	var saw: PackedFloat32Array = lowpass(highpass(noise(rng, count), 900.0, rate), 3200.0, rate)
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(count)
	var seconds: float = float(count) / float(rate)
	var blows: Array[float] = []
	var at: float = rng.randf() * 0.4
	while at < seconds:
		for k: int in range(rng.randi_range(2, 5)):
			blows.append(at + float(k) * 0.28)
		at += 1.4 + rng.randf() * 1.0
	var saw_from: float = seconds * 0.55
	for i: int in range(count):
		var t: float = float(i) / float(rate)
		var v: float = 0.0
		for b: float in blows:
			var dt: float = t - b
			if dt >= 0.0 and dt < 0.16:
				v += exp(-dt * 38.0) * (sin(TAU * 310.0 * dt) + 0.5 * sin(TAU * 870.0 * dt) + grit[i] * exp(-dt * 90.0))
		var s: float = t - saw_from
		if s >= 0.0 and s < 1.8:
			# Five strokes, each swelling and dying away.
			v += saw[i] * 0.9 * absf(sin(PI * s / 0.36))
		out[i] = v
	return normalize(out, 0.8)


static func layer_crowd(rng: RandomNumberGenerator, count: int, rate: int) -> PackedFloat32Array:
	var voice: PackedFloat32Array = lowpass(highpass(noise(rng, count), 260.0, rate), 1700.0, rate)
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(count)
	var block: int = int(0.11 * float(rate))
	var level: float = 0.5
	var target: float = 0.5
	var smooth: float = 0.0
	var a: float = 1.0 - exp(-TAU * 7.0 / float(rate))
	for i: int in range(count):
		if i % block == 0:
			target = 0.15 + rng.randf() * 0.85
		level += (target - level) * 0.0012
		smooth += (target - smooth) * a
		out[i] = voice[i] * (0.35 + smooth * 0.9) * (0.7 + 0.3 * level)
	return normalize(out, 0.8)


static func layer_water(rng: RandomNumberGenerator, count: int, rate: int) -> PackedFloat32Array:
	var wash: PackedFloat32Array = lowpass(highpass(noise(rng, count), 140.0, rate), 1000.0, rate)
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(count)
	var seconds: float = float(count) / float(rate)
	var bubbles: Array[Vector3] = []
	for k: int in range(int(seconds * 3.0)):
		bubbles.append(Vector3(rng.randf() * seconds, 380.0 + rng.randf() * 700.0, 0.12 + rng.randf() * 0.2))
	for i: int in range(count):
		var t: float = float(i) / float(rate)
		var swell: float = 0.55 + 0.45 * sin(TAU * t / seconds * 3.0 + 0.7)
		var v: float = wash[i] * 3.0 * swell
		for b: Vector3 in bubbles:
			var dt: float = t - b.x
			if dt >= 0.0 and dt < 0.09:
				v += sin(TAU * (b.y + dt * 4200.0) * dt) * exp(-dt * 38.0) * b.z
		out[i] = v
	return normalize(out, 0.8)


static func layer_birds(rng: RandomNumberGenerator, count: int, rate: int) -> PackedFloat32Array:
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(count)
	var seconds: float = float(count) / float(rate)
	for k: int in range(maxi(3, int(seconds * 1.1))):
		var start: float = rng.randf() * (seconds - 0.8)
		var base: float = 2100.0 + rng.randf() * 2300.0
		var syllables: int = 2 + rng.randi() % 4
		var sweep: float = (rng.randf() - 0.4) * 2600.0
		var length: float = 0.05 + rng.randf() * 0.06
		var gain: float = 0.30 + rng.randf() * 0.35
		for s: int in range(syllables):
			var s_start: int = int((start + float(s) * length * 1.5) * float(rate))
			var s_len: int = int(length * float(rate))
			var phase: float = 0.0
			for j: int in range(s_len):
				var idx: int = s_start + j
				if idx >= count:
					break
				var u: float = float(j) / float(s_len)
				phase += TAU * (base + sweep * (u - 0.5)) / float(rate)
				var env: float = sin(PI * u)
				out[idx] += sin(phase) * env * env * gain
	return normalize(out, 0.7)


static func layer_insects(rng: RandomNumberGenerator, count: int, rate: int) -> PackedFloat32Array:
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(count)
	var seconds: float = float(count) / float(rate)
	var bugs: Array[Vector3] = []
	for k: int in range(3):
		bugs.append(Vector3(3700.0 + rng.randf() * 1100.0, 3.0 + float(k), rng.randf()))
	for i: int in range(count):
		var t: float = float(i) / float(rate)
		var v: float = 0.0
		for b: Vector3 in bugs:
			var chirp_phase: float = fposmod(t * b.y + b.z, 1.0)
			if chirp_phase < 0.55:
				var pulse: float = fposmod(t * 34.0, 1.0)
				v += sin(TAU * b.x * t) * sin(PI * pulse) * sin(PI * chirp_phase / 0.55)
		out[i] = v * 0.33 * (0.8 + 0.2 * sin(TAU * t / seconds))
	return normalize(out, 0.6)


# ---------------------------------------------------------------- one-shot sounds

## A rising and falling two-tone wail, used for sirens.
static func siren(seconds: float, low_hz: float, high_hz: float) -> PackedFloat32Array:
	var rate: int = AMBIENCE_RATE
	var count: int = int(seconds * float(rate))
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(count)
	var phase: float = 0.0
	for i: int in range(count):
		var t: float = float(i) / float(rate)
		var sweep: float = 0.5 - 0.5 * cos(TAU * t / 1.6)
		phase += TAU * (low_hz + (high_hz - low_hz) * sweep) / float(rate)
		var fade: float = minf(1.0, minf(t * 6.0, (seconds - t) * 6.0))
		out[i] = (sin(phase) + 0.35 * sin(phase * 2.0) + 0.15 * sin(phase * 3.0)) * fade * 0.5
	return out


## A short burst of filtered noise with a falling tone, for bulldozing and construction.
static func thud(rng: RandomNumberGenerator, seconds: float, tone_hz: float, grit: float) -> PackedFloat32Array:
	var rate: int = AMBIENCE_RATE
	var count: int = int(seconds * float(rate))
	var grit_noise: PackedFloat32Array = lowpass(noise(rng, count), 1400.0, rate)
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(count)
	for i: int in range(count):
		var t: float = float(i) / float(rate)
		var e: float = exp(-t * 9.0) * minf(1.0, t * 400.0)
		out[i] = (sin(TAU * tone_hz * (1.0 - 0.4 * t / seconds) * t) * 0.6 + grit_noise[i] * grit) * e
	return out
