#!/usr/bin/env python3
"""Generates soft placeholder UI sounds and one ambient creek loop (stdlib only). Replace with produced audio later,
keeping the same file names: sfx_tap, sfx_collect, sfx_levelup, sfx_restore, amb_<zone>."""
import math, os, random, struct, wave
OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "App", "Resources", "Audio")
SR = 44100
def write(name, samples):
    with wave.open(os.path.join(OUT, name + ".wav"), "w") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes(b"".join(struct.pack("<h", int(max(-1, min(1, s)) * 32000)) for s in samples))
def pluck(freqs, dur, decay=6.0, vol=0.35, gap=0.0):
    out = []
    for k, f in enumerate(freqs):
        n = int(SR * dur)
        for i in range(n):
            t = i / SR
            env = math.exp(-decay * t) * min(1, t * 200)
            out.append(vol * env * (math.sin(2 * math.pi * f * t) + 0.3 * math.sin(4 * math.pi * f * t)))
        out += [0.0] * int(SR * gap)
    return out
write("sfx_tap", pluck([880], 0.08, decay=40, vol=0.18))
write("sfx_collect", pluck([660, 990], 0.12, decay=18, vol=0.25))
write("sfx_levelup", pluck([523.25, 659.25, 783.99, 1046.5], 0.16, decay=9, vol=0.25))
write("sfx_restore", pluck([392, 493.88, 587.33, 783.99], 0.45, decay=3.5, vol=0.22, gap=0.02))
# creek: brown-ish noise with slow swells, crossfaded to loop
random.seed(7); n = SR * 8; b = 0.0; data = []
for i in range(n):
    b = 0.985 * b + 0.015 * random.uniform(-1, 1)
    swell = 0.6 + 0.4 * math.sin(2 * math.pi * i / n * 3)
    data.append(b * 6 * swell * 0.5)
fade = SR // 2
for i in range(fade):
    a = i / fade
    data[i] = data[i] * a + data[n - fade + i] * (1 - a)
write("amb_mill_creek", data[: n - fade])
print("ok")
