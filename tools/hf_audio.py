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
 # Fishing cast (phase 14). Earlier batches: see art/prompts.md.
 "sfx_cast": ("A quick fishing rod swish through the air followed by the fast buzzing zip of line spinning off a reel. Crisp, natural, close, under one second, no music, no voice.", 2),
 "sfx_plop": ("A small round fishing float landing in calm lake water: one soft deep plop and a few gentle ripples. Natural, close, about one second, no music, no voice.", 2),
 "sfx_reel": ("A short burst of a vintage fishing reel being wound: quick ratchet clicks, mechanical and crisp, about one second, no music, no voice.", 1),
 "sfx_catch": ("A fish leaping up out of calm water with a bright wet splash and falling droplets. Natural, close, about one second, no music, no voice.", 1),
 "sfx_perfect": ("A short magical sparkle chime for a perfect move in a cozy game: soft rising glockenspiel notes with a gentle shimmer, joyful, about one second, no voice.", 1),
}
def price(prompt):
    """Real cost of one take (Seed Audio prices by prompt length)."""
    p = subprocess.run(["higgsfield", "generate", "cost", "seed_audio", "--prompt", prompt], capture_output=True, text=True)
    try: return float(p.stdout.split()[0])
    except Exception: return 1.1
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
                            "prompt": prompt, "job_id": d["id"], "url": url, "file": os.path.relpath(path, ROOT), "cost": price(prompt)}) + "\n")
    return f"OK {name}_{n}"
jobs = [(k, i + 1, v[0]) for k, v in SOUNDS.items() for i in range(v[1])]
with ThreadPoolExecutor(6) as ex:
    for r in ex.map(run, jobs): print(r, flush=True)
