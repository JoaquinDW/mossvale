#!/usr/bin/env python3
"""Slices a character pose sheet (native alpha, even grid) into pose sprites that share one canvas:
same scale for every pose, feet on the bottom edge, horizontally centred, optionally mirrored.
That keeps the character from jumping in size or position when the app swaps poses.

Usage: .venv-art/bin/python tools/slice_poses.py SHEET.png COLS ROWS name1,name2,... [--flip name,name] [--prefix pose_]
Output: art/generated/<prefix><name>.png
"""
import argparse, os
import numpy as np
from PIL import Image, ImageOps

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

def keep_main(piece, min_share=0.015):
    """Drops loose specks the model left around a pose (stray strokes, bits of a neighbour's prop):
    keeps the largest connected blob of opaque pixels and any blob at least `min_share` of its size."""
    a = np.asarray(piece).copy()
    mask = a[..., 3] > 40
    h, w = mask.shape
    labels = np.zeros((h, w), dtype=np.int32)
    sizes = [0]
    for y0 in range(h):
        for x0 in np.flatnonzero(mask[y0] & (labels[y0] == 0)):
            if labels[y0, x0]: continue
            lab = len(sizes); sizes.append(0)
            stack = [(y0, x0)]; labels[y0, x0] = lab
            while stack:
                y, x = stack.pop(); sizes[lab] += 1
                for ny, nx in ((y + 1, x), (y - 1, x), (y, x + 1), (y, x - 1)):
                    if 0 <= ny < h and 0 <= nx < w and mask[ny, nx] and not labels[ny, nx]:
                        labels[ny, nx] = lab; stack.append((ny, nx))
    biggest = max(sizes)
    keep = [i for i, n in enumerate(sizes) if i and n >= biggest * min_share]
    kept = np.isin(labels, keep)
    # grow the kept area by 2 px so the soft (low-alpha) edges around it survive
    grown = kept.copy()
    for _ in range(2):
        g = grown.copy()
        g[1:] |= grown[:-1]; g[:-1] |= grown[1:]; g[:, 1:] |= grown[:, :-1]; g[:, :-1] |= grown[:, 1:]
        grown = g
    a[..., 3] = np.where(grown, a[..., 3], 0)
    return Image.fromarray(a)

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("sheet"); ap.add_argument("cols", type=int); ap.add_argument("rows", type=int); ap.add_argument("names")
    ap.add_argument("--flip", default=""); ap.add_argument("--prefix", default="pose_")
    a = ap.parse_args()
    names, flip = a.names.split(","), set(filter(None, a.flip.split(",")))
    src = Image.open(a.sheet).convert("RGBA")
    w, h = src.size
    cw, ch = w // a.cols, h // a.rows
    pieces = {}
    for i, name in enumerate(names):
        c, r = i % a.cols, i // a.cols
        cell = src.crop((c * cw, r * ch, (c + 1) * cw, (r + 1) * ch))
        al = np.asarray(cell)[..., 3]
        ys, xs = np.where(al > 40)
        piece = keep_main(cell.crop((xs.min(), ys.min(), xs.max() + 1, ys.max() + 1)))
        al2 = np.asarray(piece)[..., 3]
        ys2, xs2 = np.where(al2 > 40)
        piece = piece.crop((xs2.min(), ys2.min(), xs2.max() + 1, ys2.max() + 1))
        pieces[name] = ImageOps.mirror(piece) if name in flip else piece
    cw_out = max(p.size[0] for p in pieces.values()) + 8
    ch_out = max(p.size[1] for p in pieces.values()) + 8
    for name, p in pieces.items():
        canvas = Image.new("RGBA", (cw_out, ch_out), (0, 0, 0, 0))
        canvas.paste(p, ((cw_out - p.size[0]) // 2, ch_out - p.size[1] - 4), p)
        out = os.path.join(ROOT, "art", "generated", f"{a.prefix}{name}.png")
        canvas.save(out)
        print("OK", os.path.relpath(out, ROOT), canvas.size)

if __name__ == "__main__":
    main()
