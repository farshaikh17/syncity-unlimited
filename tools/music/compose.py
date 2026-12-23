"""Composes the game's background music. Everything here is our own work: the notes come from the rules below and the
instruments are computed, so no recording or sample of anyone else is used.

Needs numpy and ffmpeg. Run from the repository root:  python3 tools/music/compose.py [track_id ...]
The same track always comes out the same. Finished files go to assets/music/.
"""
import subprocess
import sys
import zlib
from pathlib import Path

import numpy as np

RATE = 44100
OUT = Path("assets/music")

MAJOR = [0, 2, 4, 5, 7, 9, 11]
MINOR = [0, 2, 3, 5, 7, 8, 10]

# Chords are steps of the scale (0 = home). Every part is eight bars. "form" says which parts follow each other: i and o
# open and close, C is a new tune over the chords of B.
TRACKS = {
    # Soft piano
    "morning_window": dict(mood="piano", key=60, scale=MAJOR, bpm=68, a=[0, 5, 3, 4, 0, 5, 1, 4], b=[3, 4, 2, 5, 3, 4, 0, 0], form="iABACAo"),
    "paper_boats": dict(mood="piano", key=65, scale=MAJOR, bpm=62, a=[0, 2, 3, 3, 0, 2, 1, 4], b=[5, 2, 3, 0, 5, 2, 1, 4], form="iABACAo"),
    "snow_on_the_line": dict(mood="piano", key=57, scale=MINOR, bpm=58, a=[0, 5, 2, 6, 0, 5, 3, 3], b=[3, 6, 2, 5, 3, 6, 0, 0], form="iABACAo"),
    "after_the_rain": dict(mood="piano", key=62, scale=MAJOR, bpm=72, a=[0, 4, 5, 3, 0, 4, 3, 3], b=[1, 4, 0, 5, 1, 4, 0, 0], form="iABACAo"),
    # Soft beat
    "corner_cafe": dict(mood="beat", key=58, scale=MAJOR, bpm=78, a=[1, 4, 0, 5, 1, 4, 0, 0], b=[3, 2, 1, 0, 3, 2, 1, 4], form="iABACAo"),
    "last_tram": dict(mood="beat", key=57, scale=MINOR, bpm=74, a=[0, 3, 5, 4, 0, 3, 5, 6], b=[5, 6, 0, 0, 5, 6, 2, 4], form="iABACAo"),
    "blueprints": dict(mood="beat", key=63, scale=MAJOR, bpm=82, a=[3, 2, 1, 0, 3, 2, 1, 4], b=[5, 1, 3, 4, 5, 1, 3, 4], form="iABACAo"),
    # Wide and slow
    "above_the_clouds": dict(mood="drift", key=62, scale=MAJOR, bpm=54, a=[0, 3, 5, 3, 0, 3, 1, 4], b=[5, 3, 0, 4, 5, 3, 1, 1], form="iABACAo"),
    "river_at_night": dict(mood="drift", key=55, scale=MINOR, bpm=50, a=[0, 5, 3, 0, 0, 5, 6, 6], b=[2, 6, 3, 5, 2, 6, 0, 0], form="iABACAo"),
    "far_lights": dict(mood="drift", key=60, scale=MAJOR, bpm=52, a=[3, 0, 4, 5, 3, 0, 1, 1], b=[0, 2, 3, 3, 0, 2, 4, 4], form="iABACAo"),
}

# Melody rhythms: (start, length) in beats inside two bars of four. They leave room to breathe.
RHYTHMS = {
    "piano": [
        [(0, 1.5), (1.5, .5), (2, 2), (4, 1), (5, 1), (6, 2)],
        [(1, 1), (2, 1), (3, 1), (4, 3)],
        [(0, 1), (1, .5), (1.5, 1.5), (4, 1.5), (5.5, 2.5)],
        [(.5, .5), (1, 1), (2, 1.5), (3.5, .5), (4, 4)],
    ],
    "beat": [
        [(.5, .5), (1, .5), (1.5, 1), (3, .5), (3.5, 2.5)],
        [(0, .5), (.5, 1), (2.5, .5), (3, 1), (4.5, .5), (5, 2)],
        [(1.5, .5), (2, 1), (3.5, 1), (5, .5), (5.5, 2)],
    ],
    "drift": [
        [(0, 3), (4, 3)],
        [(1, 3), (5, 1), (6, 2)],
        [(0, 2), (2, 4)],
    ],
}


def hz(note):
    return 440.0 * 2.0 ** ((note - 69) / 12.0)


def scale_note(track, step):
    octave, inside = divmod(int(step), 7)
    return track["key"] + 12 * octave + track["scale"][inside]


class Mix:
    """A stereo recording with a dry part and a part that goes through the room sound."""

    def __init__(self, seconds):
        self.n = int(seconds * RATE)
        self.dry = np.zeros((2, self.n))
        self.wet = np.zeros((2, self.n))

    def add(self, sound, at, gain, pan=0.0, room=0.3):
        i = int(at * RATE)
        if i < 0 or i >= self.n:
            return
        s = sound[: self.n - i]
        angle = (pan + 1.0) * np.pi / 4.0
        for ch, g in enumerate((np.cos(angle), np.sin(angle))):
            self.dry[ch, i:i + len(s)] += s * gain * g
            self.wet[ch, i:i + len(s)] += s * gain * g * room


_cache = {}


def cached(fn):
    def inner(*args):
        k = (fn.__name__,) + args
        if k not in _cache:
            _cache[k] = fn(*args)
        return _cache[k]
    return inner


@cached
def piano(note, bright):
    """A felt piano: overtones slightly sharp as on real strings, high ones dying first, and a soft hammer."""
    seconds = 5.5
    t = np.arange(int(seconds * RATE)) / RATE
    f = hz(note)
    out = np.zeros_like(t)
    rng = np.random.default_rng(note)
    base_decay = 0.55 + (note - 40) * 0.022
    for k in range(1, 13):
        fk = f * k * np.sqrt(1.0 + 0.00035 * k * k)
        if fk > 9000:
            break
        level = np.exp(-(k - 1) * (0.95 - 0.35 * bright)) * (0.75 if k % 7 == 0 else 1.0)
        # Two strings, a hair apart, give the slow shimmer; the sound falls fast first and then rings on.
        beat = 0.5 * (np.sin(2 * np.pi * fk * t + rng.uniform(0, 0.4)) + np.sin(2 * np.pi * fk * 1.0006 * t + rng.uniform(0, 0.4)))
        fall = 0.6 * np.exp(-t * base_decay * (1.6 + 0.9 * k)) + 0.4 * np.exp(-t * base_decay * (0.55 + 0.28 * k))
        out += level * beat * fall
    knock = rng.standard_normal(int(0.03 * RATE))
    knock = np.convolve(knock, np.ones(60) / 60, "same") * np.exp(-np.arange(len(knock)) / (0.006 * RATE))
    out[: len(knock)] += knock * 0.35
    out *= np.minimum(1.0, t / 0.006)
    out[-RATE // 2:] *= np.linspace(1, 0, RATE // 2)
    return out / np.max(np.abs(out))


@cached
def keys(note):
    """A mellow electric piano: a sine whose colour comes from a second one that fades quickly."""
    t = np.arange(int(4.0 * RATE)) / RATE
    f = hz(note)
    colour = 1.1 * np.exp(-t * 3.2)
    tine = 0.16 * np.exp(-t * 9.0) * np.sin(2 * np.pi * f * 7.0 * t)
    out = np.sin(2 * np.pi * f * t + colour * np.sin(2 * np.pi * f * t)) + tine
    out *= np.exp(-t * 0.95) * np.minimum(1.0, t / 0.008) * (1.0 + 0.10 * np.sin(2 * np.pi * 4.3 * t))
    out[-RATE // 2:] *= np.linspace(1, 0, RATE // 2)
    return out / np.max(np.abs(out))


@cached
def pad(note, seconds, seed):
    """Warm strings: several slightly mistuned voices that swell and fade."""
    t = np.arange(int(seconds * RATE)) / RATE
    rng = np.random.default_rng(int(note) * 31 + seed)
    out = np.zeros_like(t)
    for _ in range(4):
        f = hz(note + rng.uniform(-0.055, 0.055))
        phase = rng.uniform(0, 2 * np.pi)
        drift = 0.6 * np.sin(2 * np.pi * rng.uniform(0.07, 0.16) * t + phase)
        for k, level in ((1, 1.0), (2, 0.32), (3, 0.13), (4, 0.05)):
            out += level * np.sin(2 * np.pi * f * k * t + phase * k + drift)
    rise = min(2.2, seconds * 0.4)
    env = np.minimum(1.0, t / rise) * np.minimum(1.0, (seconds - t) / rise)
    return out * np.sin(env * np.pi / 2) ** 2 / 5.0


@cached
def bass(note, seconds):
    t = np.arange(int((seconds + 0.25) * RATE)) / RATE
    f = hz(note)
    out = np.sin(2 * np.pi * f * t) + 0.28 * np.sin(4 * np.pi * f * t) * np.exp(-t * 3)
    return out * np.minimum(1.0, t / 0.012) * np.exp(-t * 0.8) * np.clip((seconds + 0.25 - t) / 0.25, 0, 1)


@cached
def kick():
    t = np.arange(int(0.32 * RATE)) / RATE
    return np.sin(2 * np.pi * (46 * t + 2.6 * (1 - np.exp(-t * 32)))) * np.exp(-t * 13) * np.minimum(1, t / 0.003)


def soft_noise(seconds, low, high, seed):
    """Noise between two pitches, made in the frequency domain so that its edges are smooth."""
    n = int(seconds * RATE)
    spec = np.fft.rfft(np.random.default_rng(seed).standard_normal(n))
    f = np.fft.rfftfreq(n, 1 / RATE)
    spec *= np.exp(-((np.log2(np.maximum(f, 1) / np.sqrt(low * high)) / (0.5 * np.log2(high / low))) ** 2))
    out = np.fft.irfft(spec, n)
    return out / np.max(np.abs(out))


@cached
def snare(seed):
    s = soft_noise(0.28, 700, 4200, seed)
    t = np.arange(len(s)) / RATE
    return (s * np.exp(-t * 20) + 0.4 * np.sin(2 * np.pi * 185 * t) * np.exp(-t * 28)) * np.minimum(1, t / 0.004)


@cached
def shaker(seed):
    s = soft_noise(0.12, 4500, 10000, 100 + seed)
    t = np.arange(len(s)) / RATE
    return s * np.minimum(1, t / 0.014) * np.exp(-t * 42)


def voicing(track, degree, before):
    """The chord's notes placed as near as possible to the chord before, the way a hand would move."""
    steps = [degree, degree + 2, degree + 4, degree + 6]
    if degree in (0, 3) and track["scale"] is MAJOR:
        steps[0] = degree + 8  # the ninth, sweeter than doubling the bass
    classes = [scale_note(track, s) % 12 for s in steps]
    centre = np.mean(before) if before else 62
    best = None
    for shift in range(-7, 8):
        low = centre + shift - 6
        notes = sorted(int(low + ((c - low) % 12)) for c in classes)
        if notes[0] < 52 or notes[-1] > 74 or any(b - a == 1 for a, b in zip(notes, notes[1:])):
            continue
        cost = abs(np.mean(notes) - 62) * 0.5 + (sum(abs(a - b) for a, b in zip(notes, before)) if before else 0)
        if best is None or cost < best[0]:
            best = (cost, notes)
    return best[1] if best else sorted(52 + (c - 52) % 12 for c in classes)


def melody(track, chords, rng, high):
    """Eight bars: a two-bar idea, the idea again over new chords, an answer, and an ending that comes to rest."""
    shapes = RHYTHMS[track["mood"]]
    idea = shapes[rng.integers(len(shapes))]
    answer = shapes[rng.integers(len(shapes))]
    contour = np.cumsum(rng.choice([-2, -1, -1, 1, 1, 2], size=12))
    out = []
    place = 7 + (4 if high else 2)
    for phrase in range(4):
        rhythm = answer if phrase == 2 else idea
        for i, (start, length) in enumerate(rhythm):
            chord = chords[phrase * 2 + int(start // 4)]
            aim = place + contour[i % len(contour)] + (1 if phrase == 1 else 0) - (1 if phrase == 3 else 0)
            aim = int(np.clip(aim, 7, 16))
            if start % 2 == 0 or length >= 1.5 or i == len(rhythm) - 1:
                tones = [s for s in range(5, 19) if (s - chord) % 7 in (0, 2, 4)]
                aim = min(tones, key=lambda s: (abs(s - aim), s))
            out.append((phrase * 8 + start, length, scale_note(track, aim)))
    return out


def room(wet, seconds, seed):
    """The sound of a large quiet room: noise that fades, darker the longer it lasts."""
    n = int(seconds * RATE)
    t = np.arange(n) / RATE
    size = 1 << int(np.ceil(np.log2(wet.shape[1] + n)))
    out = np.zeros_like(wet)
    for ch in range(2):
        rng = np.random.default_rng(seed + ch)
        noise = rng.standard_normal(n)
        dark = np.convolve(noise, np.hanning(24) / np.hanning(24).sum(), "same") * 2.2
        impulse = (noise * 0.25 * np.exp(-t * 14 / seconds) + dark * np.exp(-t * 6.2 / seconds)) * np.minimum(1, t / 0.018)
        impulse /= np.sqrt(np.sum(impulse ** 2))
        out[ch] = np.fft.irfft(np.fft.rfft(wet[ch], size) * np.fft.rfft(impulse, size), size)[: wet.shape[1]]
    return out


def compose(name):
    track = TRACKS[name]
    mood = track["mood"]
    rng = np.random.default_rng(zlib.crc32(name.encode()))
    beat = 60.0 / track["bpm"]
    bar = beat * 4
    form = track["form"]
    lengths = {"i": 4, "o": 4}
    bars = sum(lengths.get(p, 8) for p in form)
    mix = Mix(bars * bar + 7.0)
    swing = 0.12 * beat if mood == "beat" else 0.0
    chords_of = {"i": track["a"][:4], "A": track["a"], "B": track["b"], "C": track["b"], "o": track["a"][:3] + [0]}
    tunes = {p: melody(track, chords_of[p], rng, p != "A") for p in "ABC"}

    def human(amount=0.012):
        return rng.uniform(-amount, amount)

    at_bar = 0
    before = None
    for index, part in enumerate(form):
        chords = chords_of[part]
        full = part in "ABC"
        for i, degree in enumerate(chords):
            start = (at_bar + i) * bar
            notes = voicing(track, degree, before)
            before = notes
            low = scale_note(track, degree) - 12
            while low > 50:
                low -= 12
            while low < 36:
                low += 12
            last = part == "o" and i == len(chords) - 1
            if mood == "piano":
                mix.add(piano(low, 0.2), start + abs(human()), 0.34, -0.25, 0.35)
                if last:
                    for k, n in enumerate(notes):
                        mix.add(piano(n, 0.2), start + 0.09 * k, 0.24, -0.1 + 0.1 * k, 0.5)
                else:
                    # The left hand rolls through the chord in quiet eighths.
                    order = [low + 7] + notes + notes[1:3][::-1]
                    for k, n in enumerate(order[:7]):
                        if part == "i" and k % 2 == 1:
                            continue
                        mix.add(piano(n, 0.15), start + (k + 1) * beat / 2 + human(), rng.uniform(0.11, 0.16), (n - 60) / 40, 0.4)
                if full and index > 1:
                    for n in notes[:3]:
                        mix.add(pad(n, round(bar + 2.0, 3), 1), start - 0.6, 0.045, (n - 62) / 14, 0.8)
            elif mood == "beat":
                hits = [(0, 0.17)] if part in "io" else [(0, 0.17), (2.5, 0.12)]
                for when, loud in hits:
                    for k, n in enumerate(notes):
                        mix.add(keys(n), start + when * beat + (swing if when % 1 else 0) + 0.012 * k + human(0.006), loud, (k - 1.5) / 5, 0.3)
                if full:
                    mix.add(bass(low, round(beat * 1.4, 3)), start, 0.36, 0, 0.03)
                    mix.add(bass(low + (7 if i % 2 else 0), round(beat * 0.9, 3)), start + 2.5 * beat + swing, 0.27, 0, 0.03)
                    mix.add(kick(), start, 0.5, 0, 0.04)
                    mix.add(kick(), start + 2.5 * beat + swing, 0.36, 0, 0.04)
                    for b in (1, 3):
                        mix.add(snare(int(rng.integers(4))), start + b * beat + 0.012, 0.13, 0.08, 0.28)
                    for e in range(8):
                        mix.add(shaker(int(rng.integers(6))), start + e * beat / 2 + (swing if e % 2 else 0) + human(0.005),
                                0.05 if e % 2 else 0.032, 0.3, 0.12)
                elif last:
                    mix.add(bass(low, round(beat * 3.5, 3)), start, 0.3, 0, 0.03)
            else:
                mix.add(pad(low, round(bar + 4.5, 3), 0), start - 1.5, 0.22, 0, 0.5)
                for k, n in enumerate(notes):
                    mix.add(pad(n, round(bar + 4.0, 3), k), start - 1.2 + 0.25 * k, 0.12, (k - 1.5) / 2, 0.9)
                if not last:
                    for _ in range(2 if full else 1):
                        n = notes[rng.integers(len(notes))] + 12
                        mix.add(keys(n), start + rng.integers(0, 8) * beat / 2, rng.uniform(0.05, 0.08), rng.uniform(-0.7, 0.7), 1.4)
        if full:
            quiet = 0.8 if index == 1 else 1.0
            for when, length, note in tunes[part]:
                t = at_bar * bar + when * beat + (swing if (when * 2) % 2 else 0) + human()
                accent = 1.0 if when % 4 == 0 else rng.uniform(0.78, 0.92)
                if mood == "piano":
                    mix.add(piano(note, 0.45), t, 0.36 * accent * quiet, 0.12, 0.5)
                elif mood == "beat":
                    mix.add(keys(note + (12 if note < 66 else 0)), t, 0.2 * accent * quiet, 0.15, 0.55)
                else:
                    mix.add(piano(note, 0.1), t, 0.17 * accent * quiet, rng.uniform(-0.3, 0.3), 1.6)
        at_bar += len(chords)

    seconds = {"piano": 2.6, "beat": 1.5, "drift": 5.0}[mood]
    sound = mix.dry + room(mix.wet, seconds, zlib.crc32(name.encode()) % 9999) * {"piano": 0.5, "beat": 0.45, "drift": 0.6}[mood]
    # Take off the highs that sound sharp over hours, and the rumble below hearing.
    size = sound.shape[1]
    f = np.fft.rfftfreq(size, 1 / RATE)
    shape = 1 / np.sqrt(1 + (f / 6500) ** 4) * (f ** 2 / (f ** 2 + 30 ** 2))
    sound = np.fft.irfft(np.fft.rfft(sound, axis=1) * shape, size, axis=1)
    fade = int(5.0 * RATE)
    sound[:, -fade:] *= np.cos(np.linspace(0, np.pi / 2, fade)) ** 2
    sound[:, : RATE // 20] *= np.linspace(0, 1, RATE // 20)
    return sound


def loudness(path):
    text = subprocess.run(["ffmpeg", "-hide_banner", "-nostats", "-i", str(path), "-af", "ebur128", "-f", "null", "-"],
                          capture_output=True, text=True).stderr
    return float(text.rsplit("I:", 1)[1].split("LUFS")[0])


def write(name, sound):
    raw = Path("/tmp") / (name + ".f32")
    wav = Path("/tmp") / (name + ".wav")
    sound.T.astype("<f4").tofile(raw)
    source = ["-f", "f32le", "-ar", str(RATE), "-ac", "2", "-i", str(raw)]
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", *source, "-c:a", "pcm_f32le", str(wav)], check=True)
    # All tracks are equally loud to the ear, and none ever reaches the limit.
    gain = 10 ** ((-20.0 - loudness(wav)) / 20)
    gain = min(gain, 0.84 / np.max(np.abs(sound)))
    OUT.mkdir(parents=True, exist_ok=True)
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", *source, "-af", "volume=%f" % gain, "-c:a", "libvorbis", "-q:a", "3",
                    "-map_metadata", "-1", "-fflags", "+bitexact", "-flags:a", "+bitexact", str(OUT / (name + ".ogg"))], check=True)
    print("%-18s %5.1f s  peak %.2f  loudness %.1f" % (name, sound.shape[1] / RATE, np.max(np.abs(sound)) * gain, loudness(OUT / (name + ".ogg"))))
    raw.unlink()
    wav.unlink()


if __name__ == "__main__":
    for track_name in sys.argv[1:] or TRACKS:
        _cache.clear()
        write(track_name, compose(track_name))
