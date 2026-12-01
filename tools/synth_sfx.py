#!/usr/bin/python3
"""Synthesizes the game's UI sounds so they share one warm, wooden voice with the tap sound:
marimba-like mallet notes and soft bells in C major pentatonic, a short room, gentle levels.
No samples, no licences, no credits. Also turns the ambience recordings into seamless, softer loops.

Usage: /usr/bin/python3 tools/synth_sfx.py      (needs numpy and ffmpeg)
Writes App/Resources/Audio/sfx_*.wav and amb_*.m4a. sfx_tap.wav is left alone on purpose."""
import os, subprocess, wave
import numpy as np

SR = 44100
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "App", "Resources", "Audio")
SRC = os.path.join(ROOT, "art", "source", "audio")
rng = np.random.default_rng(7)

def note(name):
    names = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}
    return 440.0 * 2 ** ((names[name[0]] + 12 * (int(name[1:]) + 1) - 69) / 12)

def t(dur): return np.arange(int(SR * dur)) / SR

def lowpass(x, cutoff):
    a = np.exp(-2 * np.pi * cutoff / SR)
    y = np.empty_like(x); acc = 0.0
    for i, v in enumerate(x):
        acc = (1 - a) * v + a * acc; y[i] = acc
    return y

def mallet(f, dur=0.6, decay=0.32, amp=1.0, hard=0.5):
    """Marimba-ish: tuned bar partials (1, ~4, ~10) that die fast above the fundamental, plus a soft knock."""
    x = t(dur)
    y = (np.sin(2 * np.pi * f * x) * np.exp(-x / decay)
         + 0.22 * hard * np.sin(2 * np.pi * f * 3.93 * x) * np.exp(-x / (decay * 0.22))
         + 0.05 * hard * np.sin(2 * np.pi * f * 9.2 * x) * np.exp(-x / (decay * 0.08)))
    knock = lowpass(rng.standard_normal(len(x)) * np.exp(-x / 0.004), 2500) * 0.35 * hard
    y = y + knock
    y *= np.minimum(1, x / 0.0015)  # 1.5 ms attack: no click
    return amp * y

def bell(f, dur=1.4, decay=0.7, amp=1.0):
    x = t(dur)
    parts = [(1, 1.0, 1.0), (2.76, 0.32, 0.45), (5.40, 0.14, 0.25), (8.93, 0.05, 0.12)]
    y = sum(a * np.sin(2 * np.pi * f * r * x) * np.exp(-x / (decay * d)) for r, a, d in parts)
    return amp * y * np.minimum(1, x / 0.003)

def pad(freqs, dur, attack, release, amp=1.0):
    x = t(dur)
    y = sum(np.sin(2 * np.pi * f * x) + 0.5 * np.sin(2 * np.pi * f * 1.003 * x + 1.3) + 0.12 * np.sin(2 * np.pi * f * 2 * x)
            for f in freqs)
    env = np.minimum(1, x / attack) * np.clip((dur - x) / release, 0, 1)
    return amp * y * env / len(freqs)

def mix(length, *events):
    out = np.zeros(int(SR * length))
    for start, sig in events:
        i = int(SR * start); n = min(len(sig), len(out) - i)
        out[i:i + n] += sig[:n]
    return out

def room(x, size=0.22, wet=0.16):
    """Short, dark room so notes sit together instead of sounding dry and synthetic."""
    ir_t = t(size * 3)
    ir = lowpass(rng.standard_normal(len(ir_t)) * np.exp(-ir_t / size), 3500)
    ir /= np.sqrt((ir ** 2).sum())
    n = len(x) + len(ir)
    w = np.fft.irfft(np.fft.rfft(x, n) * np.fft.rfft(ir, n), n)[:len(x)]
    return (1 - wet) * x + wet * w

def finish(x, peak_db, fade=0.08):
    x = x - np.mean(x)
    f = int(SR * fade); x[-f:] *= np.linspace(1, 0, f) ** 2
    return x / np.abs(x).max() * 10 ** (peak_db / 20)

def write(name, x):
    path = os.path.join(OUT, name + ".wav")
    with wave.open(path, "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((np.clip(x, -1, 1) * 32767).astype("<i2").tobytes())
    print("wrote", os.path.relpath(path, ROOT), f"{len(x) / SR:.2f}s")

# Collect: two quick soft mallet notes going up. Plays often, so short, mellow and quiet.
collect = mix(0.42,
              (0.00, mallet(note("E5"), 0.4, 0.16, 0.8, hard=0.35)),
              (0.06, mallet(note("A5"), 0.36, 0.18, 1.0, hard=0.35)))
write("sfx_collect", finish(lowpass(room(collect, 0.15, 0.12), 5200), -14))

# Level up: a rising four-note run that lands on a soft bell.
lv = mix(1.3,
         (0.00, mallet(note("C5"), 0.5, 0.22, 0.75)),
         (0.075, mallet(note("E5"), 0.5, 0.22, 0.8)),
         (0.15, mallet(note("G5"), 0.5, 0.24, 0.85)),
         (0.225, mallet(note("C6"), 0.9, 0.35, 0.9)),
         (0.225, bell(note("C6"), 1.05, 0.45, 0.28)),
         (0.30, bell(note("G6"), 0.95, 0.35, 0.12)))
write("sfx_levelup", finish(room(lv), -4, 0.25))

# Unlock (Pro, finishing the guide): two bells, a fifth apart, calm and bright.
un = mix(1.4,
         (0.00, bell(note("G5"), 1.3, 0.5, 0.7)),
         (0.12, bell(note("D6"), 1.25, 0.5, 0.6)),
         (0.12, mallet(note("D5"), 0.5, 0.25, 0.4, hard=0.3)))
write("sfx_unlock", finish(room(un, 0.3, 0.2), -5, 0.3))

# Restore: a low wooden thump, a wide rising run over a warm swell, and a bell on top.
arp = ["C4", "G4", "C5", "E5", "G5", "C6"]
rs = mix(2.3,
         (0.00, mallet(note("C3"), 0.9, 0.45, 1.0, hard=0.6)),
         (0.00, pad([note("C3"), note("G3"), note("E4")], 2.2, 0.35, 1.2, 0.35)),
         *[(0.09 + i * 0.07, mallet(note(n), 0.7, 0.28, 0.55 + i * 0.05)) for i, n in enumerate(arp)],
         (0.52, bell(note("C6"), 1.7, 0.6, 0.3)),
         (0.60, bell(note("E6"), 1.6, 0.5, 0.14)))
write("sfx_restore", finish(lowpass(room(rs, 0.3, 0.2), 7000), -3, 0.5))

# Error: a muted low double knock, quiet. Says "not yet" without scolding.
er = mix(0.3,
         (0.00, mallet(note("D4"), 0.25, 0.07, 0.9, hard=0.2)),
         (0.09, mallet(note("A3"), 0.22, 0.07, 0.8, hard=0.2)))
write("sfx_error", finish(lowpass(er, 2500), -18, 0.05))

# Ambience: crossfade each loop's tail into its head so there's no click at the seam, tame the hiss.
def load(p):
    raw = subprocess.run(["ffmpeg", "-v", "quiet", "-i", p, "-ac", "1", "-ar", str(SR), "-f", "s16le", "-"],
                         capture_output=True, check=True).stdout
    return np.frombuffer(raw, dtype="<i2").astype(float) / 32768

for name, cutoff, gain_db in [("amb_mill_creek", 4200, -6), ("amb_garden_plots", 6500, -3)]:
    src = os.path.join(SRC, name + "_1.wav")
    if not os.path.exists(src):
        continue
    a = lowpass(load(src), cutoff)
    xf = int(SR * 2.0)
    ramp = np.linspace(0, 1, xf)
    head = a[:xf] * ramp + a[-xf:] * (1 - ramp)
    loop = np.concatenate([head, a[xf:-xf]])
    loop = loop / np.abs(loop).max() * 10 ** ((-6 + gain_db) / 20)
    tmp = os.path.join(OUT, name + "_tmp.wav")
    write(name + "_tmp", loop)
    subprocess.run(["afconvert", "-f", "m4af", "-d", "aac", "-b", "96000", tmp, os.path.join(OUT, name + ".m4a")], check=True)
    os.remove(tmp)
    print("loop", name, f"{len(loop) / SR:.1f}s")
