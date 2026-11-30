#!/usr/bin/env python3
"""Slices a generated icon sheet (an even grid on a flat background) into individual transparent PNGs.
No paid background removal: the background colour is sampled from the sheet's corners and masked locally,
keeping a soft edge so the painted look survives.

Usage: .venv-art/bin/python tools/slice_sheet.py SHEET.png COLS ROWS name1,name2,... [--size 256] [--prefix item_]
Use "-" for a cell to skip it. Output: art/generated/<prefix><name>.png
"""
import argparse, os
import numpy as np
from PIL import Image, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("sheet"); ap.add_argument("cols", type=int); ap.add_argument("rows", type=int); ap.add_argument("names")
    ap.add_argument("--size", type=int, default=256); ap.add_argument("--prefix", default="item_")
    ap.add_argument("--soft", type=float, default=14); ap.add_argument("--hard", type=float, default=40)
    ap.add_argument("--keep-bg", action="store_true", help="crop only, keep the background (characters)")
    a = ap.parse_args()
    names = a.names.split(",")
    assert len(names) == a.cols * a.rows, f"{len(names)} names for {a.cols}x{a.rows} cells"
    src = Image.open(a.sheet)
    native_alpha = src.mode in ("RGBA", "LA") and np.asarray(src.convert("RGBA"))[..., 3].min() < 250
    im = src.convert("RGB")
    arr = np.asarray(im).astype(np.float32)
    h, w, _ = arr.shape
    k = max(8, w // 60)
    corners = np.concatenate([arr[:k, :k].reshape(-1, 3), arr[:k, -k:].reshape(-1, 3), arr[-k:, :k].reshape(-1, 3), arr[-k:, -k:].reshape(-1, 3)])
    bg = np.median(corners, axis=0)
    dist = np.sqrt(((arr - bg) ** 2).sum(axis=2))
    # soft alpha ramp between `soft` and `hard` colour distance from the background
    alpha = np.clip((dist - a.soft) / (a.hard - a.soft), 0, 1)
    alpha_img = Image.fromarray((alpha * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(0.8))
    if native_alpha:   # the model already gave us transparency: use it as-is
        alpha_img = src.convert("RGBA").split()[3]
    cw, ch = w / a.cols, h / a.rows
    out_dir = os.path.join(ROOT, "art", "generated")
    for idx, name in enumerate(names):
        if name == "-": continue
        c, r = idx % a.cols, idx // a.cols
        box = (int(c * cw), int(r * ch), int((c + 1) * cw), int((r + 1) * ch))
        cell_a = np.asarray(alpha_img.crop(box)).astype(np.float32) / 255
        ys, xs = np.where(cell_a > 0.25)
        if len(xs) == 0:
            print(f"EMPTY {name}"); continue
        x0, x1, y0, y1 = xs.min(), xs.max(), ys.min(), ys.max()
        pad = int(max(x1 - x0, y1 - y0) * 0.08) + 4
        x0, y0 = max(0, x0 - pad), max(0, y0 - pad)
        x1, y1 = min(box[2] - box[0], x1 + pad), min(box[3] - box[1], y1 + pad)
        rgb = im.crop(box).crop((x0, y0, x1, y1))
        if a.keep_bg:
            piece = rgb.convert("RGBA")
        else:
            piece = rgb.convert("RGBA")
            piece.putalpha(alpha_img.crop(box).crop((x0, y0, x1, y1)))
        side = max(piece.size)
        canvas = Image.new("RGBA", (side, side), (0, 0, 0, 0) if not a.keep_bg else tuple(int(v) for v in bg) + (255,))
        canvas.paste(piece, ((side - piece.size[0]) // 2, (side - piece.size[1]) // 2), piece)
        canvas = canvas.resize((a.size, a.size), Image.LANCZOS)
        path = os.path.join(out_dir, f"{a.prefix}{name}.png")
        canvas.save(path)
        print(f"OK {os.path.relpath(path, ROOT)}")

if __name__ == "__main__":
    main()
