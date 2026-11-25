"""Makes every sound effect (and the background music) in sounds/, from scratch.

Nothing here is recorded or downloaded: each sound is synthesised from sine waves, noise and
filters, so they're all original to Dimension Shift and free to use with the game.

Run (needs Python 3 with numpy and scipy, and ffmpeg for the .ogg files):
    python3 tools/make_sounds.py
"""
import os
import subprocess
import tempfile
import wave

import numpy as np
from scipy import signal

RATE = 44100
OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "sounds")
rng = np.random.default_rng(7)


# --- Building blocks ---------------------------------------------------------------------------

def t_of(seconds):
    return np.arange(int(seconds * RATE)) / RATE


def env(n, attack, release, curve=3.0):
    """Attack then a curved decay over n samples (attack and release in seconds)."""
    a = max(1, int(attack * RATE))
    e = np.ones(n)
    e[:a] = np.linspace(0, 1, a)
    r = min(n - a, int(release * RATE))
    if r > 0:
        e[n - r:] *= np.linspace(1, 0, r) ** curve
    return e


def sweep(f0, f1, seconds, shape="exp"):
    """A sine whose pitch glides from f0 to f1."""
    n = int(seconds * RATE)
    if shape == "exp":
        f = f0 * (f1 / f0) ** np.linspace(0, 1, n)
    else:
        f = np.linspace(f0, f1, n)
    return np.sin(2 * np.pi * np.cumsum(f) / RATE)


def noise(seconds, color="white"):
    n = int(seconds * RATE)
    x = rng.standard_normal(n)
    if color == "pink":
        x = signal.lfilter([0.049922035, -0.095993537, 0.050612699, -0.004408786], [1, -2.494956002, 2.017265875, -0.522189400], x)
    elif color == "brown":
        x = np.cumsum(x)
        x = signal.lfilter([1, -1], [1, -0.995], x)
    return x / (np.max(np.abs(x)) + 1e-9)


def band(x, lo, hi, order=2):
    sos = signal.butter(order, [lo, hi], btype="band", fs=RATE, output="sos")
    return signal.sosfilt(sos, x)


def low(x, cutoff, order=2):
    return signal.sosfilt(signal.butter(order, cutoff, btype="low", fs=RATE, output="sos"), x)


def high(x, cutoff, order=2):
    return signal.sosfilt(signal.butter(order, cutoff, btype="high", fs=RATE, output="sos"), x)


def moving_band(x, centers, q=4.0, block=512):
    """A band-pass whose centre frequency follows `centers` (one per sample), block by block."""
    out = np.zeros_like(x)
    zi = None
    for start in range(0, len(x), block):
        c = float(np.clip(centers[min(start, len(centers) - 1)], 40, RATE / 2.5))
        b, a = signal.iirpeak(c, q, fs=RATE)
        if zi is None:
            zi = signal.lfilter_zi(b, a) * 0
        out[start:start + block], zi = signal.lfilter(b, a, x[start:start + block], zi=zi)
    return out


def pluck(freq, seconds, damping=0.996):
    """A plucked string (Karplus-Strong)."""
    n = int(seconds * RATE)
    period = int(RATE / freq)
    buf = rng.uniform(-1, 1, period)
    out = np.zeros(n)
    for i in range(n):
        out[i] = buf[i % period]
        buf[i % period] = damping * 0.5 * (buf[i % period] + buf[(i + 1) % period])
    return out


def mix(*parts):
    n = max(len(p) for p in parts)
    out = np.zeros(n)
    for p in parts:
        out[:len(p)] += p
    return out


def normalize(x, peak=0.9):
    return x / (np.max(np.abs(x)) + 1e-9) * peak


def make_loop(x, fade_seconds):
    """Crossfades the end into the start so the sound loops without a click."""
    f = int(fade_seconds * RATE)
    head = x[:f].copy()
    body = x[f:].copy()
    ramp = np.linspace(0, 1, f)
    body[-f:] = body[-f:] * (1 - ramp) + head * ramp
    return body


def save(name, x, peak=0.9):
    x = normalize(x, peak)
    os.makedirs(OUT, exist_ok=True)
    with tempfile.NamedTemporaryFile(suffix=".wav", delete=False) as tmp:
        path = tmp.name
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes((x * 32767).astype(np.int16).tobytes())
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", path, "-c:a", "libvorbis", "-q:a", "5",
                    os.path.join(OUT, name + ".ogg")], check=True)
    os.remove(path)


# --- Sound effects -----------------------------------------------------------------------------

def wind():
    # Soft, low rushing air that swells and gusts, 12 s, seamless loop.
    seconds = 13.0
    t = t_of(seconds)
    base = noise(seconds, "pink")
    gust = 0.55 + 0.25 * np.sin(2 * np.pi * t / 6.5) + 0.2 * np.sin(2 * np.pi * t / 2.6 + 1.0)
    centers = 380 + 260 * np.sin(2 * np.pi * t / 6.5 + 0.4) + 80 * np.sin(2 * np.pi * t / 1.7)
    whistle = moving_band(base, centers, q=2.5)
    rumble = low(noise(seconds, "brown"), 180)
    return make_loop(whistle * gust + 0.5 * rumble * gust, 1.0)


def jump():
    t = 0.16
    tone = sweep(260, 620, t) * env(int(t * RATE), 0.004, 0.12)
    air = band(noise(t), 1500, 5000) * env(int(t * RATE), 0.002, 0.1) * 0.25
    return mix(tone, air)


def double_jump():
    t = 0.28
    a = sweep(500, 1300, t) * env(int(t * RATE), 0.004, 0.22)
    b = sweep(750, 1950, t) * env(int(t * RATE), 0.004, 0.22) * 0.4
    air = band(noise(t), 2000, 7000) * env(int(t * RATE), 0.01, 0.2) * 0.4
    return mix(a, b, air)


def land():
    t = 0.12
    thump = sweep(140, 55, t) * env(int(t * RATE), 0.002, 0.1)
    dust = low(noise(t), 1200) * env(int(t * RATE), 0.001, 0.06) * 0.6
    return mix(thump, dust)


def squish():
    # Crushed: a wet splat and a falling groan.
    t = 0.5
    splat = low(noise(t), 900) * env(int(t * RATE), 0.002, 0.35, 4)
    groan = sweep(230, 50, t) * env(int(t * RATE), 0.005, 0.45) * 0.8
    return mix(splat, groan)


def spikes():
    # Impaled: a sharp metallic stab that rings, and a thud.
    t = 0.7
    n = int(t * RATE)
    tt = t_of(t)
    ring = sum(np.sin(2 * np.pi * f * tt) * np.exp(-tt * d) for f, d in [(1180, 9), (1710, 12), (2870, 16), (4150, 22)])
    stab = high(noise(t), 2500) * env(n, 0.0005, 0.05, 6)
    thud = sweep(180, 45, t) * env(n, 0.002, 0.3) * 0.9
    return mix(ring * 0.5 * env(n, 0.001, 0.6), stab, thud)


def fall():
    # Falling out of the world: a long falling whistle and rising rush of air.
    t = 1.3
    n = int(t * RATE)
    whistle = sweep(1300, 160, t) * env(n, 0.05, 0.4) * 0.6
    rush = band(noise(t), 300, 2500) * np.linspace(0.2, 1, n) * env(n, 0.05, 0.3)
    return mix(whistle, rush * 0.7)


def platform_hum():
    # A moving platform's motor: a low hum with a soft mechanical tick, seamless 2 s loop.
    seconds = 2.0
    tt = t_of(seconds)
    hum = np.sin(2 * np.pi * 60 * tt) + 0.5 * np.sin(2 * np.pi * 120 * tt) + 0.2 * np.sin(2 * np.pi * 180 * tt)
    hum *= 0.8 + 0.2 * np.sin(2 * np.pi * 4 * tt)
    ticks = np.zeros_like(tt)
    for k in range(8):  # 4 ticks a second, a whole number per loop.
        i = int(k * RATE / 4)
        click = band(noise(0.03), 1500, 4000) * env(int(0.03 * RATE), 0.001, 0.025)
        ticks[i:i + len(click)] += click * 0.35
    return hum * 0.6 + ticks


def gravity_field():
    # Entering a gravity field: a deep "whoom" that swirls up.
    t = 0.75
    n = int(t * RATE)
    tt = t_of(t)
    base = sweep(110, 420, t) * (0.7 + 0.3 * np.sin(2 * np.pi * 14 * tt))
    shimmer = moving_band(noise(t), np.linspace(400, 3000, n), q=6) * 0.5
    return mix(base, shimmer) * env(n, 0.12, 0.4)


def camera_lock():
    # Entering a camera lock field: a heavy latch: two clicks and a low clunk.
    t = 0.35
    n = int(t * RATE)
    c1 = band(noise(0.02), 1800, 6000) * env(int(0.02 * RATE), 0.0005, 0.015)
    c2 = np.zeros(int(0.09 * RATE))
    c2 = np.concatenate([c2, c1 * 0.8])
    clunk = sweep(160, 90, t) * env(n, 0.003, 0.25) * 0.8
    return mix(c1, c2, clunk)


def coin():
    # Classic two-note ding.
    def note(f, s):
        tt = t_of(s)
        return (np.sin(2 * np.pi * f * tt) + 0.3 * np.sin(2 * np.pi * 2 * f * tt)) * env(len(tt), 0.002, s * 0.9)
    return np.concatenate([note(988, 0.07), note(1319, 0.32)])


def powerup():
    # Rising arpeggio with a sparkle.
    parts = []
    for f in [523, 659, 784, 1047, 1319]:
        tt = t_of(0.09)
        parts.append((np.sin(2 * np.pi * f * tt) + 0.4 * np.sin(2 * np.pi * 2 * f * tt)) * env(len(tt), 0.003, 0.06))
    tail_t = t_of(0.5)
    tail = sum(np.sin(2 * np.pi * f * tail_t) for f in [1047, 1319, 1568]) * env(len(tail_t), 0.01, 0.45)
    sparkle = band(noise(0.95), 5000, 12000) * 0.15
    return mix(np.concatenate(parts + [tail * 0.6]), sparkle * env(int(0.95 * RATE), 0.2, 0.6))


def goal():
    # Little fanfare: an arpeggio up into a held major chord.
    notes = [523, 659, 784, 1047]
    parts = []
    for f in notes:
        tt = t_of(0.13)
        parts.append(_brass(f, tt) * env(len(tt), 0.01, 0.05))
    hold_t = t_of(1.3)
    chord = sum(_brass(f, hold_t) for f in [523, 659, 784, 1047]) * env(len(hold_t), 0.02, 1.0)
    return np.concatenate(parts + [chord * 0.6])


def _brass(f, tt):
    vibrato = 1 + 0.004 * np.sin(2 * np.pi * 5.5 * tt)
    phase = 2 * np.pi * f * np.cumsum(vibrato) / RATE
    return np.sin(phase) + 0.5 * np.sin(2 * phase) + 0.25 * np.sin(3 * phase) + 0.12 * np.sin(4 * phase)


def ice_slide():
    # Sliding on ice: a bright, scraping hiss with a glassy shimmer, seamless 3 s loop.
    seconds = 3.5
    tt = t_of(seconds)
    hiss = high(noise(seconds), 3000) * (0.8 + 0.2 * np.sin(2 * np.pi * 3 * tt))
    shimmer = moving_band(noise(seconds), 5200 + 900 * np.sin(2 * np.pi * 0.7 * tt), q=10) * 0.8
    return make_loop(hiss * 0.6 + shimmer, 0.5)


def honey_step(variant):
    # A sticky squelch: a short resonant blip that bends down, in a few pitches.
    t = 0.18
    n = int(t * RATE)
    base = [320, 270, 360][variant]
    centers = np.linspace(base * 2.2, base, n)
    squelch = moving_band(low(noise(t), 2000), centers, q=8) * env(n, 0.01, 0.13)
    blip = sweep(base, base * 0.6, t) * env(n, 0.005, 0.12) * 0.4
    return mix(squelch, blip)


def honey_jump():
    # Pulling free of honey: a stretchy "schlorp" that pops at the end.
    t = 0.32
    n = int(t * RATE)
    stretch = moving_band(low(noise(t), 2500), np.linspace(200, 900, n), q=7) * env(n, 0.03, 0.08)
    pop_t = 0.05
    pop = sweep(900, 300, pop_t) * env(int(pop_t * RATE), 0.001, 0.04)
    return np.concatenate([stretch, pop])


def flatten():
    # Switching between 3D and 2D: a quick airy swoosh.
    t = 0.4
    n = int(t * RATE)
    return moving_band(noise(t), np.geomspace(500, 4500, n), q=3) * env(n, 0.08, 0.25)


# --- Music ------------------------------------------------------------------------------------

def music():
    """"Floating Islands": a calm, original loop (C - G - Am - F at 76 BPM, 8 bars, about 25 s):
    soft pads, a plucked arpeggio and a sparse bell melody."""
    bpm = 76
    beat = 60 / bpm
    bar = beat * 4
    chords = [[60, 64, 67], [55, 59, 62], [57, 60, 64], [53, 57, 60]] * 2
    hz = lambda m: 440.0 * 2 ** ((m - 69) / 12)
    total = int(bar * len(chords) * RATE)
    out = np.zeros(total + RATE * 3)
    for i, chord in enumerate(chords):
        start = int(i * bar * RATE)
        tt = t_of(bar + 1.0)
        pad = sum(np.sin(2 * np.pi * hz(m) * tt) + 0.3 * np.sin(2 * np.pi * hz(m + 12) * tt * 1.002) for m in chord)
        pad = low(pad, 1800) * env(len(tt), 0.9, 1.2, 1.5) * 0.18
        out[start:start + len(pad)] += pad
        bass_t = t_of(bar)
        bass = np.sin(2 * np.pi * hz(chord[0] - 12) * bass_t) * env(len(bass_t), 0.05, bar * 0.8) * 0.25
        out[start:start + len(bass)] += bass
        arp = [chord[0], chord[1], chord[2], chord[1] + 12, chord[2], chord[1], chord[0] + 12, chord[2]]
        for k, m in enumerate(arp):
            s = start + int(k * beat * 0.5 * RATE)
            p = pluck(hz(m + 12), 1.2, 0.995) * 0.12
            out[s:s + len(p)] += p
    melody = [(0, 76), (2, 79), (3, 77), (4, 74), (6, 76), (8, 72), (10, 74), (11, 72), (12, 69), (14, 72),
              (16, 76), (18, 79), (19, 81), (20, 79), (22, 76), (24, 77), (26, 76), (27, 74), (28, 72)]
    for beat_no, m in melody:
        s = int(beat_no * beat * RATE)
        tt = t_of(2.0)
        bell = (np.sin(2 * np.pi * hz(m) * tt) + 0.25 * np.sin(2 * np.pi * hz(m) * 2.76 * tt) * np.exp(-tt * 3)) \
            * np.exp(-tt * 1.6) * 0.16
        out[s:s + len(bell)] += bell
    # Fold the tail that rings past the end back onto the start, so it loops seamlessly.
    loop = out[:total + int(0.05 * RATE)].copy()
    tail = out[len(loop):]
    loop[:len(tail)] += tail
    return make_loop(loop, 0.05)  # And a short crossfade, so the join doesn't click.


def main():
    save("wind", wind(), 0.7)
    save("jump", jump(), 0.7)
    save("double_jump", double_jump(), 0.7)
    save("land", land(), 0.6)
    save("squish", squish())
    save("spikes", spikes())
    save("fall", fall(), 0.8)
    save("platform_hum", platform_hum(), 0.6)
    save("gravity_field", gravity_field(), 0.8)
    save("camera_lock", camera_lock(), 0.8)
    save("coin", coin(), 0.6)
    save("powerup", powerup(), 0.7)
    save("goal", goal(), 0.8)
    save("ice_slide", ice_slide(), 0.6)
    for v in range(3):
        save("honey_step_%d" % v, honey_step(v), 0.7)
    save("honey_jump", honey_jump(), 0.7)
    save("flatten", flatten(), 0.5)
    save("music_floating_islands", music(), 0.8)
    print("Wrote sounds to", OUT)


if __name__ == "__main__":
    main()
