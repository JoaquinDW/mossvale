#!/usr/bin/env python3
"""Generates game audio with Higgsfield Seed Audio and logs it like the art.
Note: Seed Audio is priced by prompt length (11 prompts of ~180 chars cost 12.3 credits); check with
`higgsfield generate cost seed_audio --prompt "<full prompt>"` first.
Usage: python3 tools/hf_audio.py   (edit SOUNDS below). Output: art/source/audio/<name>_<n>.wav"""
import json, os, subprocess, urllib.request
from concurrent.futures import ThreadPoolExecutor
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
LOG = os.path.join(ROOT, "art", "source", "log.jsonl")
SOUNDS = {
 # Music and the swipe-harvest chime (phase 16). Earlier batches: see art/prompts.md.
 # name: (prompt, takes, model, extra params)
 "music_farm": ("A gentle, cheerful acoustic loop for a cozy farming game's home screen: plucked nylon guitar and soft accordion over a light upright bass, a little glockenspiel sparkle now and then, warm and homely, unhurried 86 BPM, F major, rustic European countryside feel, no vocals, only a soft shaker for rhythm, steady energy from start to end so it can loop.", 1, "sonilo_music", {"duration": 60}),
 "music_valley": ("A calm, airy exploration theme for a painted valley map in a cozy game: soft sustained string pads, a wooden flute melody with gentle vibrato, light harp arpeggios, peaceful and a little wistful, slow 72 BPM, D minor turning to F major, no vocals, no percussion, even dynamics so it can loop.", 1, "sonilo_music", {"duration": 60}),
 "sfx_harvest": ("One soft bright pluck-and-bell note, like a glockenspiel struck with a felt mallet over a tiny harp pluck, warm and round, a single clear pitch, quick attack and short gentle decay, about half a second, no music, no voice.", 2, "seed_audio", {"format": "wav", "sample_rate": "44100"}),
 "sfx_clouds": ("A soft airy whoosh of clouds parting with a light breeze, a gentle rising swish and a faint magical shimmer at the end, about one and a half seconds, no music, no voice.", 1, "seed_audio", {"format": "wav", "sample_rate": "44100"}),
 "sfx_sheet": ("A soft paper rustle of a parchment card being unfolded on a wooden table, short and gentle, about half a second, no music, no voice.", 1, "seed_audio", {"format": "wav", "sample_rate": "44100"}),
}
def flags(params):
    out = []
    for k, v in params.items(): out += [f"--{k}", str(v)]
    return out
def price(prompt, model="seed_audio", params=None):
    """Real cost of one take (Seed Audio prices by prompt length, Sonilo by duration)."""
    p = subprocess.run(["higgsfield", "generate", "cost", model, "--prompt", prompt, *flags({k: v for k, v in (params or {}).items() if k == "duration"})], capture_output=True, text=True)
    try: return float(p.stdout.split()[0])
    except Exception: return 1.1
def run(job):
    name, n, prompt, model, params = job
    p = subprocess.run(["higgsfield", "generate", "create", model, "--prompt", prompt, *flags(params),
                        "--wait", "--wait-timeout", "20m", "--json"], capture_output=True, text=True)
    try:
        d = json.loads(p.stdout)[0]
    except Exception:
        return f"FAIL {name}_{n}: {p.stdout[-200:]} {p.stderr[-200:]}"
    url = d.get("result_url") or d.get("results", [{}])[0].get("url")
    ext = os.path.splitext(url.split("?")[0])[1] or ".wav"
    path = os.path.join(ROOT, "art", "source", "audio", f"{name}_{n}{ext}")
    urllib.request.urlretrieve(url, path)
    with open(LOG, "a") as f:
        f.write(json.dumps({"name": f"{name}_{n}", "model": model, "params": params,
                            "prompt": prompt, "job_id": d["id"], "url": url, "file": os.path.relpath(path, ROOT), "cost": price(prompt, model, params)}) + "\n")
    return f"OK {name}_{n} -> {os.path.relpath(path, ROOT)}"
jobs = [(k, i + 1, v[0], v[2], v[3]) for k, v in SOUNDS.items() for i in range(v[1])]
import importlib.util
_spec = importlib.util.spec_from_file_location("hfg", os.path.join(ROOT, "tools", "hf_generate.py")); _hfg = importlib.util.module_from_spec(_spec); _spec.loader.exec_module(_hfg)
total = sum(price(j[2], j[3], j[4]) for j in jobs)
print(f"Batch {total:.2f} credits; spent {_hfg.spent():.2f}/{_hfg.BUDGET}")
assert _hfg.spent() + total <= _hfg.BUDGET, "over budget"
with ThreadPoolExecutor(6) as ex:
    for r in ex.map(run, jobs): print(r, flush=True)
