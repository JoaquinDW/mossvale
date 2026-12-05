#!/usr/bin/env python3
"""Imports art/generated/*.png into the asset catalogs, one imageset per file, keyed by its scheme name
(zone_mill_creek, item_trout, building_mill, villager_tomas, char_farmer_idle...). Re-run after adding art.
Uses macOS `sips` for resizing, so no extra dependencies. The app icon comes from art/generated/appicon.png."""
import json, os, shutil, subprocess, sys, glob
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "art", "generated")
APP = os.path.join(ROOT, "App", "Resources", "Assets.xcassets")
WID = os.path.join(ROOT, "Widgets", "Assets.xcassets")
MAX = {"zone": 640, "building": 640, "tile": 640, "villager": 600, "char": 512, "item": 256, "pet": 256, "skill": 192, "ui": 192, "vignette": 360, "pose": 360, "gear": 256, "bed": 400, "stove": 400, "scene": 2400, "angler": 900, "fx": 400, "map": 3504, "walker": 360, "guardian": 600}

def write_json(path, obj):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w") as f: json.dump(obj, f, indent=2)

def imageset(catalog, name, src, max_px):
    d = os.path.join(catalog, "Art", f"{name}.imageset")
    if os.path.isdir(d): shutil.rmtree(d)
    os.makedirs(d)
    ext = os.path.splitext(src)[1].lower()
    # Tiles, icons and characters keep their transparency (PNG); only opaque portraits and scenes become JPEG.
    out = os.path.join(d, f"{name}{'.jpg' if name.startswith(('villager_', 'scene_', 'map_')) else '.png'}")
    fmt = ["-s", "format", "jpeg", "-s", "formatOptions", "82"] if out.endswith(".jpg") else ["-s", "format", "png"]
    subprocess.run(["sips", "-Z", str(max_px), *fmt, src, "--out", out], check=True, capture_output=True)
    # "lossy" lets Xcode compress at build time (keeps alpha); the source art stays lossless in art/generated.
    write_json(os.path.join(d, "Contents.json"), {"images": [{"idiom": "universal", "filename": os.path.basename(out)}],
               "info": {"author": "xcode", "version": 1}, "properties": {"compression-type": "lossy"}})

def base(catalog):
    write_json(os.path.join(catalog, "Contents.json"), {"info": {"author": "xcode", "version": 1}})
    write_json(os.path.join(catalog, "Art", "Contents.json"), {"info": {"author": "xcode", "version": 1}, "properties": {"provides-namespace": False}})

base(APP); base(WID)
# Paper colour (launch screen)
write_json(os.path.join(APP, "Paper.colorset", "Contents.json"), {"colors": [{"idiom": "universal", "color": {"color-space": "srgb", "components": {"red": "0.957", "green": "0.925", "blue": "0.859", "alpha": "1.000"}}}], "info": {"author": "xcode", "version": 1}})
write_json(os.path.join(APP, "AccentColor.colorset", "Contents.json"), {"colors": [{"idiom": "universal", "color": {"color-space": "srgb", "components": {"red": "0.431", "green": "0.545", "blue": "0.353", "alpha": "1.000"}}}], "info": {"author": "xcode", "version": 1}})

n = 0
for src in sorted(glob.glob(os.path.join(SRC, "*.png"))):
    name = os.path.splitext(os.path.basename(src))[0]
    if name.startswith("appicon") or name.startswith("sheet_"): continue
    prefix = name.split("_")[0]
    imageset(APP, name, src, MAX.get(prefix, 1024)); n += 1
    if name.startswith("zone_"):
        imageset(WID, name, src, 300)

# App icon (single 1024 universal icon)
icon_src = os.path.join(SRC, "appicon.png")
icon_dir = os.path.join(APP, "AppIcon.appiconset")
if os.path.isdir(icon_dir): shutil.rmtree(icon_dir)
os.makedirs(icon_dir)
if os.path.exists(icon_src):
    subprocess.run(["sips", "-z", "1024", "1024", "-s", "format", "png", icon_src, "--out", os.path.join(icon_dir, "icon.png")], check=True, capture_output=True)
    write_json(os.path.join(icon_dir, "Contents.json"), {"images": [{"idiom": "universal", "platform": "ios", "size": "1024x1024", "filename": "icon.png"}], "info": {"author": "xcode", "version": 1}})
else:
    write_json(os.path.join(icon_dir, "Contents.json"), {"images": [{"idiom": "universal", "platform": "ios", "size": "1024x1024"}], "info": {"author": "xcode", "version": 1}})
print(f"imported {n} images")
