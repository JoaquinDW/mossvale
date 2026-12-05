#!/usr/bin/env python3
"""Runs a batch of Higgsfield generations with a hard credit cap and full logging.

Usage: python3 tools/hf_generate.py jobs.json
jobs.json: [{"name": "building_mill", "model": "gpt_image_2_5", "params": {"quality": "high", "resolution": "1k",
             "aspect_ratio": "1:1", "background": "transparent"}, "refs": ["<upload id>"], "prompt": "...",
             "out": "generated" | "sheets"}]

Costs are asked from `higgsfield generate cost` per job before anything runs, and the batch is trimmed so the
v1 total never exceeds BUDGET. Each result is appended to art/source/log.jsonl (model, params, reference, prompt,
job id, url, cost), which is the record behind art/prompts.md and art/CREDITS.md.
"""
import json, os, subprocess, sys, urllib.request
from concurrent.futures import ThreadPoolExecutor

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ART = os.path.join(ROOT, "art")
LOG = os.path.join(ART, "source", "log.jsonl")
BUDGET = 250.0   # +50 approved for the fishing cast, +50 for gem and shop art (Dec 2026)
# anchor + 2 icon options (4.75, before this log) and the unlogged part of the stopped batch (16)
UNLOGGED = 4.75 + 16.0   # charged jobs whose results were never logged

def spent():
    total = UNLOGGED
    if os.path.exists(LOG):
        for line in open(LOG):
            total += json.loads(line)["cost"]
    return total

def args_for(job):
    a = []
    for k, v in job.get("params", {}).items():
        a += [f"--{k}", str(v)]
    for r in job.get("refs", []):
        a += ["--image", r]
    return a

def cost(job):
    # Estimate with the real prompt: some models (e.g. audio) price by prompt length.
    for _ in range(3):   # the cost endpoint occasionally returns nothing; retry before giving up
        p = subprocess.run(["higgsfield", "generate", "cost", job["model"], "--prompt", job["prompt"], *args_for(job)], capture_output=True, text=True)
        out = p.stdout.strip().split()
        if out:
            return float(out[0])
    raise RuntimeError(f"no cost for {job['name']}: {p.stderr[-200:]}")

def run(job):
    cmd = ["higgsfield", "generate", "create", job["model"], "--prompt", job["prompt"], *args_for(job), "--wait", "--wait-timeout", "20m", "--json"]
    p = subprocess.run(cmd, capture_output=True, text=True)
    try:
        d = json.loads(p.stdout)[0]
        assert d["status"] == "completed", d["status"]
    except Exception as e:
        return job, None, f"{e}: {p.stdout[-300:]} {p.stderr[-300:]}"
    sub = "generated" if job.get("out", "generated") == "generated" else os.path.join("source", "sheets")
    path = os.path.join(ART, sub, f'{job["name"]}.png')
    os.makedirs(os.path.dirname(path), exist_ok=True)
    urllib.request.urlretrieve(d["result_url"], path)
    return job, {"name": job["name"], "model": job["model"], "params": job.get("params", {}), "refs": job.get("refs", []),
                 "prompt": job["prompt"], "job_id": d["id"], "url": d["result_url"],
                 "file": os.path.relpath(path, ROOT), "cost": job["_cost"]}, None

def main():
    jobs = json.load(open(sys.argv[1]))
    total = spent()
    accepted = []
    for j in jobs:
        j["_cost"] = cost(j)
        if total + j["_cost"] > BUDGET:
            print(f"SKIP {j['name']}: would exceed {BUDGET} (at {total:.2f})")
            continue
        total += j["_cost"]
        accepted.append(j)
    print(f"Running {len(accepted)} jobs; total after batch: {total:.2f}/{BUDGET}", flush=True)
    with ThreadPoolExecutor(max_workers=8) as ex:
        for job, entry, err in ex.map(run, accepted):
            if err:
                print(f"FAIL {job['name']}: {err}", flush=True)
                continue
            with open(LOG, "a") as f:
                f.write(json.dumps(entry, ensure_ascii=False) + "\n")
            print(f"OK   {job['name']} ({job['_cost']})", flush=True)
    print(f"Spent so far: {spent():.2f}/{BUDGET}")

if __name__ == "__main__":
    main()
