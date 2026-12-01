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
 "sfx_tap": ("A single very short soft wooden click, like pressing a wooden button in a strategy game. Warm, muted, dry, no reverb, no music, a fraction of a second long.", 2),
 "sfx_collect": ("A short satisfying soft pop followed by a tiny bright wooden chime, the sound of collecting an item in a polished mobile strategy game. Under half a second, no music.", 2),
 "sfx_levelup": ("A short warm uplifting game level-up sound: three quick rising plucked notes on harp and soft marimba ending in a gentle shimmer. About one second, no voice.", 2),
 "sfx_restore": ("A warm triumphant building-restored sound for a strategy game: a soft rising string swell with wooden percussion and gentle bell chimes and sparkle, about two seconds, no voice.", 2),
 "amb_mill_creek": ("Calm natural ambience: a gentle creek flowing over stones, a slow creaking wooden water wheel, distant songbirds. No music, no voices, steady and loopable.", 1),
 "amb_old_woods": ("Calm natural forest ambience: soft wind in oak leaves, distant birdsong, an occasional far woodpecker. No music, no voices, steady and loopable.", 1),
 "amb_garden_plots": ("Calm countryside farm ambience: light breeze, distant hens clucking, soft birdsong, rustling crops. No music, no voices, steady and loopable.", 1),
}
def run(job):
    name, n, prompt = job
    p = subprocess.run(["higgsfield", "generate", "create", "seed_audio", "--prompt", prompt, "--format", "wav",
                        "--sample_rate", "44100", "--wait", "--json"], capture_output=True, text=True)
    try:
        d = json.loads(p.stdout)[0]
    except Exception:
        return f"FAIL {name}_{n}: {p.stdout[-200:]} {p.stderr[-200:]}"
    url = d.get("result_url") or d.get("results", [{}])[0].get("url")
    path = os.path.join(ROOT, "art", "source", "audio", f"{name}_{n}.wav")
    urllib.request.urlretrieve(url, path)
    with open(LOG, "a") as f:
        f.write(json.dumps({"name": f"{name}_{n}", "model": "seed_audio", "params": {"format": "wav", "sample_rate": "44100"},
                            "prompt": prompt, "job_id": d["id"], "url": url, "file": os.path.relpath(path, ROOT), "cost": 0.1}) + "\n")
    return f"OK {name}_{n}"
jobs = [(k, i + 1, v[0]) for k, v in SOUNDS.items() for i in range(v[1])]
with ThreadPoolExecutor(6) as ex:
    for r in ex.map(run, jobs): print(r, flush=True)
