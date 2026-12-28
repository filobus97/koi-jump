#!/usr/bin/env python3
"""Procedural audio generator for Koi Jump.

Synthesises every sound effect and the background music from scratch using only
the Python standard library, and writes mono WAV files (22050 Hz, 16-bit; one
quiet drone is 8-bit) to ``assets/audio/sfx/`` and ``assets/audio/music/``.

Besides the main theme it writes quiet "layers" that AudioManager mixes over it
to suit the place the koi is in. Every layer is exactly as long as the theme,
loops seamlessly and uses only notes of the theme's scale.

The mood is calm, soft and watery with an East-Asian (pentatonic) flavour.
Everything is deterministic (fixed random seeds), so re-running the script
reproduces identical files.

Usage:
    python3 tools/generate_audio.py            # from any directory

The generated audio is original work, licensed under CC BY-SA 4.0
(https://creativecommons.org/licenses/by-sa/4.0/).
"""

import argparse
import math
import os
import random
import struct  # noqa: F401  (kept for clarity: WAV data is packed via array)
import wave
from array import array

SR = 22050  # sample rate in Hz
TAU = 2.0 * math.pi

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SFX_DIR = os.path.join(ROOT, "assets", "audio", "sfx")
MUSIC_DIR = os.path.join(ROOT, "assets", "audio", "music")


# ---------------------------------------------------------------------------
# Small DSP helpers (plain lists of floats)
# ---------------------------------------------------------------------------

def midi(n):
    """MIDI note number -> frequency in Hz."""
    return 440.0 * 2.0 ** ((n - 69) / 12.0)


def silence(seconds):
    return [0.0] * int(round(seconds * SR))


def noise(n, rng):
    """White noise in [-1, 1]."""
    return [rng.uniform(-1.0, 1.0) for _ in range(n)]


def lowpass(x, a):
    """One-pole low-pass; a in (0,1], smaller = darker."""
    y = []
    s = 0.0
    for v in x:
        s += a * (v - s)
        y.append(s)
    return y


def bandpass(x, a_low, a_high):
    """Crude band-pass: difference of two one-pole low-passes."""
    hi = lowpass(x, a_low)
    lo = lowpass(x, a_high)
    return [h - l for h, l in zip(hi, lo)]


def add(dst, src, start=0, gain=1.0, wrap=False):
    """Mix ``src`` into ``dst`` at sample ``start``.

    With ``wrap=True`` anything running past the end wraps to the beginning
    (used to make the music loop seamless)."""
    n = len(dst)
    if wrap:
        for i, v in enumerate(src):
            dst[(start + i) % n] += v * gain
    else:
        end = min(n, start + len(src))
        for i in range(max(0, -start), end - start):
            dst[start + i] += src[i] * gain


def at(seconds):
    return int(round(seconds * SR))


def tone(freq_fn, dur, env_fn, amp=1.0):
    """Sine whose frequency is ``freq_fn(t)`` and amplitude ``env_fn(t)``."""
    out = []
    ph = 0.0
    for i in range(int(round(dur * SR))):
        t = i / SR
        ph += TAU * freq_fn(t) / SR
        out.append(math.sin(ph) * env_fn(t) * amp)
    return out


def bell(freq, dur, amp=1.0, decay=7.0):
    """Soft bell: inharmonic partials with individual decays."""
    parts = ((1.0, 1.0, 1.0), (2.76, 0.35, 1.8), (5.40, 0.12, 3.0))
    n = int(round(dur * SR))
    out = [0.0] * n
    for ratio, a, d in parts:
        w = TAU * freq * ratio / SR
        k = decay * d / SR
        for i in range(n):
            out[i] += a * math.sin(w * i) * math.exp(-k * i)
    # Short attack to avoid a click.
    for i in range(min(n, 40)):
        out[i] *= i / 40.0
    return [v * amp for v in out]


def pluck_sine(freq, dur, amp=1.0, decay=9.0):
    """Cheap pluck: a few decaying harmonics."""
    n = int(round(dur * SR))
    out = [0.0] * n
    for h, a, d in ((1, 1.0, 1.0), (2, 0.4, 1.7), (3, 0.18, 2.6)):
        w = TAU * freq * h / SR
        k = decay * d / SR
        for i in range(n):
            out[i] += a * math.sin(w * i) * math.exp(-k * i)
    for i in range(min(n, 30)):
        out[i] *= i / 30.0
    return [v * amp for v in out]


def karplus_strong(freq, dur, rng, decay=0.9965, bright=0.5):
    """Plucked-string model (koto-like). ``bright`` darkens the excitation."""
    n = int(round(dur * SR))
    period = max(2, int(round(SR / freq)))
    buf = lowpass(noise(period, rng), bright)
    out = [0.0] * n
    idx = 0
    for i in range(n):
        nxt = (idx + 1) % period
        v = decay * 0.5 * (buf[idx] + buf[nxt])
        buf[idx] = v
        out[i] = v
        idx = nxt
    # Slightly soften the attack.
    for i in range(min(n, 20)):
        out[i] *= i / 20.0
    return out


def fade(x, ms=3.0):
    """Linear fade in/out of ``ms`` milliseconds (in place)."""
    f = min(len(x) // 2, int(SR * ms / 1000.0))
    for i in range(f):
        g = i / f
        x[i] *= g
        x[-1 - i] *= g
    return x


def normalise(x, peak_db):
    """Scale so the absolute peak equals ``peak_db`` dBFS."""
    peak = max(abs(v) for v in x) or 1.0
    g = (10.0 ** (peak_db / 20.0)) / peak
    return [v * g for v in x]


def write_wav(path, samples):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    data = array("h", (max(-32767, min(32767, int(round(v * 32767)))) for v in samples))
    if os.sys.byteorder == "big":
        data.byteswap()
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data.tobytes())


def write_wav8(path, samples, rng):
    """8-bit unsigned mono WAV with triangular dither (half the size)."""
    os.makedirs(os.path.dirname(path), exist_ok=True)
    data = bytearray(
        max(0, min(255, int(math.floor(v * 127 + 128.5 + rng.random() - rng.random()))))
        for v in samples
    )
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(1)
        w.setframerate(SR)
        w.writeframes(bytes(data))


def finish_sfx(name, x, peak_db=-3.0):
    x = normalise(fade(x, 3.0), peak_db)
    write_wav(os.path.join(SFX_DIR, name + ".wav"), x)
    print("  sfx/%s.wav  %.2f s" % (name, len(x) / SR))


# ---------------------------------------------------------------------------
# Sound effects
# ---------------------------------------------------------------------------

def make_bounce():
    """Soft water 'plip': a quick down-then-up pitch blip plus a puff of noise."""
    rng = random.Random(1)
    dur = 0.18

    def f(t):
        # Dips from 620 to 330 Hz in 50 ms, then rises to 760 Hz.
        if t < 0.05:
            return 620 - 290 * (t / 0.05)
        return 330 + 430 * ((t - 0.05) / (dur - 0.05)) ** 1.5

    x = tone(f, dur, lambda t: math.exp(-t * 17.0), 1.0)
    n = lowpass(noise(len(x), rng), 0.25)
    add(x, [v * math.exp(-i / SR * 45.0) for i, v in enumerate(n)], 0, 0.25)
    return x


def make_spring():
    """Happy rising 'boing' with gentle vibrato and a soft pluck."""
    dur = 0.45

    def f(t):
        base = 280 + 650 * (1 - math.exp(-t * 6.0))
        return base * (1 + 0.05 * math.sin(TAU * 13 * t))

    x = tone(f, dur, lambda t: min(1.0, t * 80) * math.exp(-t * 4.5), 0.8)
    add(x, pluck_sine(880, 0.3, 0.45, 10.0), at(0.1))
    return x


def make_charm():
    """Airy whoosh with a shimmering high pentatonic arpeggio."""
    rng = random.Random(3)
    dur = 0.9
    n = int(dur * SR)
    wind = bandpass(noise(n, rng), 0.35, 0.03)
    wind = [v * math.sin(math.pi * i / n) ** 2 * 2.2 for i, v in enumerate(wind)]
    x = wind
    # D6 F#6 A6 B6 D7 ... shimmering notes (D major pentatonic)
    for k, m in enumerate((86, 90, 93, 95, 98, 102)):
        add(x, bell(midi(m), 0.4, 0.22, 9.0), at(0.12 + k * 0.1))
    return x


def make_scale():
    """Bright two-note bell chime (a pentatonic fifth: D6 + A6)."""
    x = silence(0.32)
    add(x, bell(midi(86), 0.32, 0.8, 9.0), 0)
    add(x, bell(midi(93), 0.26, 0.7, 10.0), at(0.07))
    return x


def make_crumble():
    """Low crumbly rumble: decaying low-passed noise bursts."""
    rng = random.Random(5)
    x = silence(0.4)
    for t0, g in ((0.0, 1.0), (0.07, 0.8), (0.15, 0.7), (0.24, 0.5)):
        burst = lowpass(lowpass(noise(at(0.16), rng), 0.18), 0.4)
        burst = [v * math.exp(-i / SR * 22.0) for i, v in enumerate(burst)]
        add(x, burst, at(t0), g * 2.5)
    add(x, tone(lambda t: 90 - 40 * t, 0.2, lambda t: math.exp(-t * 18), 0.5), 0)
    return x


def make_slip():
    """Wet squeaky slide: downward glide with a watery wobble."""
    def f(t):
        return (950 - 560 * (t / 0.3)) * (1 + 0.04 * math.sin(TAU * 26 * t))

    x = tone(f, 0.3, lambda t: math.sin(math.pi * min(1.0, t / 0.3)) ** 0.7, 0.7)
    h = tone(lambda t: 2 * f(t), 0.3, lambda t: math.exp(-t * 8), 0.15)
    add(x, h, 0)
    return x


def make_evolve():
    """Rising pentatonic arpeggio ending on a shimmering chord."""
    x = silence(1.4)
    notes = (62, 64, 66, 69, 71, 74, 78, 81)  # D E F# A B D F# A
    for k, m in enumerate(notes):
        add(x, bell(midi(m), 0.5, 0.45, 7.0), at(k * 0.085))
    t0 = 0.75
    for m in (74, 78, 81, 86):
        c = bell(midi(m), 0.65, 0.4, 3.5)
        # Slow tremolo gives the chord its shimmer.
        c = [v * (0.75 + 0.25 * math.sin(TAU * 9 * i / SR)) for i, v in enumerate(c)]
        add(x, c, at(t0))
    return x


def make_game_over():
    """Gentle descending phrase ending in a soft low splash."""
    rng = random.Random(7)
    x = silence(1.2)
    for k, m in enumerate((81, 78, 76, 74)):  # A F# E D
        add(x, pluck_sine(midi(m), 0.45, 0.6, 6.0), at(k * 0.17))
    add(x, pluck_sine(midi(50), 0.6, 0.5, 4.0), at(0.62))
    splash = bandpass(noise(at(0.55), rng), 0.2, 0.02)
    splash = [v * math.exp(-i / SR * 6.0) * 3.0 for i, v in enumerate(splash)]
    add(x, splash, at(0.62), 0.9)
    return x


def make_click():
    """Soft wooden tick."""
    rng = random.Random(9)
    n = at(0.06)
    x = [0.0] * n
    for freq, a, d in ((820, 1.0, 110.0), (1330, 0.5, 150.0)):
        w = TAU * freq / SR
        for i in range(n):
            x[i] += a * math.sin(w * i) * math.exp(-d * i / SR)
    nz = lowpass(noise(n, rng), 0.3)
    for i in range(n):
        x[i] += 0.15 * nz[i] * math.exp(-i / SR * 200)
    return x


# ---------------------------------------------------------------------------
# Pond and cat mode: water sounds. They are played at pitches from 0.7 to 1.35,
# so they sit between about 500 Hz and 2 kHz, where a phone speaker is clear.
# ---------------------------------------------------------------------------

def bubble(f0, dur, amp=1.0, rise=1.0, decay=22.0, attack=0.006):
    """One air bubble: a sine whose pitch rises while it dies away."""
    def env(t):
        soft = 0.5 - 0.5 * math.cos(math.pi * min(1.0, t / attack))
        return soft * math.exp(-t * decay) * min(1.0, (dur - t) / 0.02)

    return tone(lambda t: f0 * (1.0 + rise * (t / dur) ** 1.3), dur, env, amp)


def water_noise(dur, rng, f_start, f_end, env_fn):
    """Noise with the hiss and the rumble taken out. The upper cutoff glides
    from ``f_start`` to ``f_end`` Hz."""
    n = int(round(dur * SR))
    low_cut = 1.0 - math.exp(-TAU * 450.0 / SR)
    s1 = s2 = s3 = floor = 0.0
    out = []
    for i, v in enumerate(noise(n, rng)):
        cutoff = f_start + (f_end - f_start) * i / n
        a = 1.0 - math.exp(-TAU * cutoff / SR)
        s1 += a * (v - s1)
        s2 += a * (s1 - s2)
        s3 += a * (s2 - s3)
        floor += low_cut * (s3 - floor)
        out.append((s3 - floor) * env_fn(i / SR))
    return out


def make_plop():
    """A fingertip on still water: one round, rising 'bloop'."""
    x = bubble(620, 0.2, 1.0, 1.3, 20.0)
    add(x, bubble(1240, 0.2, 0.08, 1.3, 35.0), 0)
    return x


def make_swish():
    """A fish darting off: a soft tail flick and two tiny bubbles behind it."""
    rng = random.Random(11)

    def env(t):
        u = min(1.0, t / 0.3)
        return math.sin(math.pi * u ** 0.6) ** 2

    x = silence(0.35)
    add(x, water_noise(0.3, rng, 2400, 800, env), 0, 2.4)
    add(x, bubble(880, 0.09, 0.28, 0.9, 38.0), at(0.17))
    add(x, bubble(1180, 0.08, 0.18, 0.9, 42.0), at(0.25))
    return x


def make_bubbles():
    """A few small bubbles of different sizes coming up."""
    x = silence(0.8)
    # (start in seconds, pitch in Hz, level)
    for t0, f0, amp in ((0.0, 620, 0.8), (0.16, 930, 0.55), (0.31, 540, 1.0),
                        (0.47, 1150, 0.45), (0.61, 760, 0.65)):
        add(x, bubble(f0, 0.17, amp, 0.8, 26.0, 0.012), at(t0))
    return x


def make_splash():
    """A small fish breaking the surface, then a few light drops."""
    rng = random.Random(13)

    def env(t):
        return min(1.0, t / 0.015) ** 2 * math.exp(-t * 15.0)

    x = silence(0.5)
    add(x, water_noise(0.3, rng, 2600, 700, env), 0, 1.8)
    add(x, bubble(470, 0.16, 0.55, 1.1, 24.0, 0.012), at(0.02))
    # (start in seconds, pitch in Hz, level)
    for t0, f0, amp in ((0.13, 1250, 0.30), (0.19, 980, 0.24), (0.27, 1500, 0.17),
                        (0.33, 1120, 0.13), (0.41, 1350, 0.08)):
        add(x, bubble(f0, 0.07, amp, 0.7, 50.0, 0.004), at(t0))
    return x


# ---------------------------------------------------------------------------
# Music: a seamless pentatonic loop
# ---------------------------------------------------------------------------

BPM = 72
BEATS_PER_BAR = 4
BARS = 11
BEAT = 60.0 / BPM
LOOP_SAMPLES = int(round(BARS * BEATS_PER_BAR * BEAT * SR))  # whole bars
LOOP_SECONDS = LOOP_SAMPLES / SR

# Melody for D major pentatonic (D E F# A B): (beat, midi note, beats held, level)
MELODY = [
    (0, 74, 2, 0.9), (2, 71, 1, 0.7), (3, 69, 1, 0.7),
    (4, 66, 2, 0.8), (6, 69, 2, 0.7),
    (8, 71, 1, 0.8), (9, 69, 1, 0.6), (10, 66, 2, 0.7),
    (12, 64, 2, 0.8), (14, 66, 2, 0.6),
    (16, 69, 1.5, 0.8), (17.5, 71, 0.5, 0.6), (18, 74, 2, 0.9),
    (20, 76, 2, 0.8), (22, 74, 2, 0.7),
    (24, 71, 1, 0.8), (25, 69, 1, 0.6), (26, 71, 2, 0.7),
    (28, 66, 3, 0.8),
    (32, 69, 2, 0.8), (34, 66, 1, 0.6), (35, 64, 1, 0.6),
    (36, 62, 2, 0.8), (38, 64, 2, 0.6),
    (40, 66, 2, 0.7), (42, 62, 2, 0.8),
]
# Occasional high bell notes: (beat, midi note, level)
BELLS = [(6, 86, 0.5), (14.5, 90, 0.4), (22, 93, 0.45), (30, 83, 0.4), (38, 86, 0.45)]
# Low supporting plucks (root / fifth), one per two bars: (beat, midi note)
BASS = [(0, 50), (8, 45), (16, 50), (24, 45), (32, 50), (40, 45)]


def snap(freq):
    """Snap to a frequency with a whole number of cycles per loop, so that a
    sustained sine is exactly periodic over the loop."""
    return max(1, round(freq * LOOP_SECONDS)) / LOOP_SECONDS


def periodic_noise(n, rng, a):
    """Low-passed noise that is exactly periodic over ``n`` samples: the filter
    runs over the same block twice and only the second pass is kept."""
    base = noise(n, rng)
    s = 0.0
    out = [0.0] * n
    for _ in range(2):
        for i in range(n):
            s += a * (base[i] - s)
            out[i] = s
    return out


def make_music():
    rng = random.Random(42)
    n = LOOP_SAMPLES
    mix = [0.0] * n

    # Plucked koto-like melody; tails wrap around the end into the start.
    for beat, m, held, level in MELODY:
        dur = min(3.2, held * BEAT + 1.6)
        note = karplus_strong(midi(m), dur, rng, 0.9965, 0.55)
        add(mix, note, at(beat * BEAT), level * 0.9, wrap=True)
    for beat, m in BASS:
        note = karplus_strong(midi(m), 3.4, rng, 0.998, 0.35)
        add(mix, note, at(beat * BEAT), 0.7, wrap=True)
    for beat, m, level in BELLS:
        add(mix, bell(midi(m), 2.2, level * 0.28, 2.2), at(beat * BEAT), wrap=True)

    # Soft drone on the root and fifth with slow, loop-periodic swells.
    for freq, amp, lfo in ((midi(38), 0.10, 3), (midi(45), 0.07, 5), (midi(50), 0.05, 7)):
        w = TAU * snap(freq) / SR
        wl = TAU * lfo / n
        for i in range(n):
            mix[i] += amp * math.sin(w * i) * (0.6 + 0.4 * math.sin(wl * i))

    # Very quiet water-like noise bed (band-passed, slowly breathing).
    fast = periodic_noise(n, rng, 0.3)
    slow = periodic_noise(n, rng, 0.02)
    wl = TAU * 11 / n
    for i in range(n):
        mix[i] += 0.5 * (fast[i] - slow[i]) * (0.7 + 0.3 * math.sin(wl * i)) * 0.35

    # No fades: the loop must be seamless. Peak at about -6 dBFS.
    mix = normalise(mix, -6.0)
    write_wav(os.path.join(MUSIC_DIR, "waterfall_theme.wav"), mix)
    print("  music/waterfall_theme.wav  %.2f s" % (n / SR))


# ---------------------------------------------------------------------------
# Music layers: one per group of places, mixed over the theme by AudioManager
# ---------------------------------------------------------------------------

# Same loudness target for every layer file; AudioManager sets the mix level.
LAYER_PEAK_DB = -3.0


def add_sine(mix, freq, amp, lfo=0, depth=0.0, phase=0.0):
    """Loop-periodic sine with an optional swell of ``lfo`` cycles per loop."""
    n = len(mix)
    w = TAU * snap(freq) / SR
    wl = TAU * lfo / n
    for i in range(n):
        mix[i] += amp * math.sin(w * i) * (1.0 - depth + depth * math.sin(wl * i + phase))


def add_noise_bed(mix, rng, a_high, a_low, amp, lfo, depth, phase=0.0):
    """Loop-periodic band-passed noise with a slow swell."""
    n = len(mix)
    hi = periodic_noise(n, rng, a_high)
    lo = periodic_noise(n, rng, a_low)
    wl = TAU * lfo / n
    for i in range(n):
        swell = 1.0 - depth + depth * math.sin(wl * i + phase)
        mix[i] += amp * (hi[i] - lo[i]) * swell


def flute(freq, dur, rng):
    """Soft breathy flute: a few harmonics, slow attack, gentle vibrato."""
    n = int(round(dur * SR))
    breath = bandpass(noise(n, rng), 0.3, 0.05)
    out = [0.0] * n
    ph = 0.0
    for i in range(n):
        t = i / SR
        vib = 0.005 * min(1.0, t / 0.8) * math.sin(TAU * 4.6 * t)
        ph += TAU * freq * (1.0 + vib) / SR
        env = min(1.0, t / 0.35) * min(1.0, (dur - t) / 0.7)
        out[i] = env * (math.sin(ph) + 0.16 * math.sin(2 * ph)
                        + 0.05 * math.sin(3 * ph) + 0.12 * breath[i])
    return out


def pad(freq, dur, attack=1.2, release=1.6):
    """Warm slow pad note: two slightly detuned sines and a soft octave."""
    n = int(round(dur * SR))
    out = [0.0] * n
    w1 = TAU * freq * 0.998 / SR
    w2 = TAU * freq * 1.002 / SR
    for i in range(n):
        t = i / SR
        env = min(1.0, t / attack) * min(1.0, (dur - t) / release)
        out[i] = env * (0.5 * math.sin(w1 * i) + 0.5 * math.sin(w2 * i)
                        + 0.12 * math.sin(2 * w1 * i))
    return out


def layer_water():
    """Pond, river and gorge: trickling drops and a soft low flute."""
    rng = random.Random(101)
    mix = [0.0] * LOOP_SAMPLES
    # Long flute notes on chord tones: (beat, midi note, beats held, level).
    phrases = [
        (1, 66, 5, 0.8), (9, 64, 5, 0.7), (17, 69, 3, 0.7), (20, 66, 3, 0.6),
        (25, 64, 5, 0.7), (33, 66, 3, 0.7), (37, 69, 5, 0.6),
    ]
    for beat, m, held, level in phrases:
        add(mix, flute(midi(m), held * BEAT, rng), at(beat * BEAT), level * 0.5, wrap=True)
    # Small bubbling drops: short sine blips that bend upwards.
    for _ in range(90):
        f0 = midi(rng.choice((86, 88, 90, 93, 95)))
        start = rng.randrange(LOOP_SAMPLES)
        drop = tone(lambda t: f0 * (1.0 + 3.0 * t), 0.09,
                    lambda t: min(1.0, t * 300) * math.exp(-t * 45.0))
        add(mix, drop, start, rng.uniform(0.05, 0.13), wrap=True)
    add_noise_bed(mix, rng, 0.45, 0.08, 0.16, 17, 0.35)
    return mix


def layer_air():
    """Summit and sky: wind gusts and a light airy pad."""
    rng = random.Random(202)
    mix = [0.0] * LOOP_SAMPLES
    add_noise_bed(mix, rng, 0.16, 0.03, 1.1, 5, 0.45)
    add_noise_bed(mix, rng, 0.35, 0.12, 0.35, 8, 0.48, 2.0)
    # A4, D5, E5 and A5, each doubled a hair apart for a slow shimmer.
    for k, (m, amp) in enumerate(((69, 0.10), (74, 0.08), (76, 0.06), (81, 0.04))):
        add_sine(mix, midi(m), amp, 3 + k, 0.45, k * 1.7)
        add_sine(mix, midi(m) * 1.003, amp * 0.6, 3 + k, 0.45, k * 1.7)
    return mix


def layer_space():
    """Edge of space to galaxy: glassy bells and a deep slow pad."""
    mix = [0.0] * LOOP_SAMPLES
    # Pad chords, one per two bars, following the theme's bass: (beat, notes).
    chords = [(0, (50, 57, 66)), (8, (57, 64, 71)), (16, (50, 57, 66)),
              (24, (57, 64, 69)), (32, (50, 57, 66)), (40, (57, 64, 71))]
    for beat, notes in chords:
        length = (8 if beat < 40 else 4) * BEAT + 1.6
        for m in notes:
            add(mix, pad(midi(m), length), at(beat * BEAT), 0.16, wrap=True)
    bells = [(2, 90), (7, 93), (11.5, 88), (15, 95), (19, 86), (23.5, 93),
             (27, 88), (31.5, 95), (35, 90), (39, 93), (42.5, 98)]
    for k, (beat, m) in enumerate(bells):
        chime = bell(midi(m), 3.0, 1.0, 1.6)
        add(mix, chime, at(beat * BEAT), 0.13, wrap=True)
        add(mix, chime, at((beat + 0.75) * BEAT), 0.05 if k % 2 else 0.035, wrap=True)
    return mix


def layer_deep():
    """Deep space: a darker low drone. It has harmonics a phone can play."""
    rng = random.Random(404)
    mix = [0.0] * LOOP_SAMPLES
    for k, (m, amp) in enumerate(((38, 0.30), (45, 0.22), (50, 0.20),
                                  (57, 0.10), (62, 0.05))):
        add_sine(mix, midi(m), amp, 2 + k % 3, 0.3, k * 1.3)
        # A second sine a fraction higher gives a slow beating.
        add_sine(mix, midi(m) + 0.22, amp * 0.55, 2 + k % 3, 0.3, k * 1.3)
    add_noise_bed(mix, rng, 0.05, 0.008, 0.45, 3, 0.4)
    return mix


def make_layers():
    for name, make in (("layer_water", layer_water), ("layer_air", layer_air),
                       ("layer_space", layer_space)):
        mix = normalise(make(), LAYER_PEAK_DB)
        write_wav(os.path.join(MUSIC_DIR, name + ".wav"), mix)
        print("  music/%s.wav  %.2f s" % (name, len(mix) / SR))
    # The drone is smooth and low, so 8 bits are enough and save space.
    mix = normalise(layer_deep(), LAYER_PEAK_DB)
    write_wav8(os.path.join(MUSIC_DIR, "layer_deep.wav"), mix, random.Random(405))
    print("  music/layer_deep.wav  %.2f s" % (len(mix) / SR))


# ---------------------------------------------------------------------------

def main():
    parser = argparse.ArgumentParser(description="Generate Koi Jump audio (CC BY-SA 4.0).")
    parser.add_argument("--no-music", action="store_true", help="skip the (slower) music tracks")
    args = parser.parse_args()

    print("Writing audio to", os.path.join(ROOT, "assets", "audio"))
    finish_sfx("bounce", make_bounce())
    finish_sfx("spring", make_spring())
    finish_sfx("charm", make_charm())
    finish_sfx("scale", make_scale())
    finish_sfx("crumble", make_crumble())
    finish_sfx("slip", make_slip())
    finish_sfx("evolve", make_evolve())
    finish_sfx("game_over", make_game_over())
    finish_sfx("click", make_click())
    finish_sfx("plop", make_plop(), -6.0)
    finish_sfx("swish", make_swish(), -7.0)
    finish_sfx("bubbles", make_bubbles(), -14.0)
    finish_sfx("splash", make_splash(), -6.0)
    if not args.no_music:
        make_music()
        make_layers()
    print("Done.")


if __name__ == "__main__":
    main()
