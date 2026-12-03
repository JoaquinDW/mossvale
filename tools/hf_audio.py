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
 # Planting and cooking (phase 17). Earlier batches: see art/prompts.md.
 # name: (prompt, takes, model, extra params)
 "sfx_plant": ("Seeds sprinkled into soft garden soil and a gentle pat of the earth with a hand, close and natural, about half a second, no music, no voice.", 1, "seed_audio", {"format": "wav", "sample_rate": "44100"}),
 "sfx_pot_in": ("Chopped vegetables tumbling into a big pot of warm water with a soft splash and the first gentle bubbles, cozy kitchen, about one second, no music, no voice.", 1, "seed_audio", {"format": "wav", "sample_rate": "44100"}),
 "sfx_pot_out": ("A wooden ladle scooping hot stew into a clay bowl with a soft clink and a little puff of steam, warm and satisfying, about one second, no music, no voice.", 1, "seed_audio", {"format": "wav", "sample_rate": "44100"}),
 "sfx_stir": ("A wooden spoon stirring a thick bubbling stew in an iron pot, a few slow rounds, cozy and close, about one second, no music, no voice.", 1, "seed_audio", {"format": "wav", "sample_rate": "44100"}),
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
