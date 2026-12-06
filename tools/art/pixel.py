"""Shared helpers for the Duizendpoot art scripts.

Images are handled as 2D numpy arrays of palette indexes (-1 = transparent),
so every pixel is always an exact palette color with alpha 0 or 255 (art/SPEC.md §1).
"""
import json
import os
import numpy as np
from PIL import Image

# Shared palette (art/palette.gpl). 32 colors max for the whole game; 26 used, 6 free
# for the home, items and emotes later. "key*" are the band key colors (SPEC §5):
# the segment is drawn in them and the shader recolors them per segment.
PALETTE = [
    ("outline", "#080808"), ("white", "#ffffff"),
    ("green_hi", "#def676"), ("green", "#bbea44"), ("green_sh", "#92c62a"),
    ("green_dk", "#689a30"), ("olive_dk", "#4c663d"),
    ("teal_hi", "#5ad8d2"), ("teal", "#1eb0b0"), ("teal_sh", "#138a90"), ("teal_dk", "#21706b"),
    ("armor", "#195a54"), ("armor_dk", "#164139"), ("armor_lt", "#418b78"), ("armor_pale", "#79b192"),
    ("wing", "#bbcfa1"), ("wing_hi", "#f1f4ee"),
    ("orange_hi", "#f08a36"), ("orange", "#d8661e"), ("orange_dk", "#b84e12"),
    ("brown_lt", "#a56a44"), ("brown", "#71482e"), ("brown_dk", "#3b2a1a"),
    ("key", "#ff00ff"), ("key_sh", "#c000c0"), ("key_hi", "#ff80ff"),
]
NAME = {n: i for i, (n, _) in enumerate(PALETTE)}
HEX = {n: h for n, h in PALETTE}
PAL = np.array([[int(h[i:i + 2], 16) for i in (1, 3, 5)] for _, h in PALETTE])
OUTLINE = NAME["outline"]


def c(name):
    return NAME[name]


def write_gpl(path):
    lines = ["GIMP Palette", "Name: Duizendpoot", "Columns: 8", "#"]
    for n, h in PALETTE:
        r, g, b = (int(h[i:i + 2], 16) for i in (1, 3, 5))
        lines.append(f"{r:3d} {g:3d} {b:3d}\t{n}")
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w", newline="\n") as f:
        f.write("\n".join(lines) + "\n")


def blank(w, h):
    return np.full((h, w), -1, dtype=int)


def crop_bbox(g):
    ys, xs = np.where(g >= 0)
    return g[ys.min():ys.max() + 1, xs.min():xs.max() + 1]


def paste(dst, src, x, y):
    """Draw src onto dst at (x, y); transparent pixels are skipped."""
    h, w = dst.shape
    for (yy, xx), v in np.ndenumerate(src):
        if v >= 0 and 0 <= y + yy < h and 0 <= x + xx < w:
            dst[y + yy, x + xx] = v


def recolor(g, mapping):
    out = g.copy()
    for a, b in mapping.items():
        out[g == a] = b
    return out


def to_image(g, scale=1):
    h, w = g.shape
    rgba = np.zeros((h, w, 4), np.uint8)
    m = g >= 0
    rgba[m, :3] = PAL[g[m]]
    rgba[m, 3] = 255
    im = Image.fromarray(rgba, "RGBA")
    return im.resize((w * scale, h * scale), Image.NEAREST) if scale > 1 else im


def save_strip(path, frames):
    """Save frames side by side in one row, no gaps (SPEC §1)."""
    h, w = frames[0].shape
    assert all(f.shape == (h, w) for f in frames), path
    os.makedirs(os.path.dirname(path), exist_ok=True)
    to_image(np.hstack(frames)).save(path)


def save_json(path, data):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w", newline="\n") as f:
        json.dump(data, f, indent=2)
        f.write("\n")


def quantize(path, allowed):
    """Load an image and snap every pixel to the nearest allowed palette color."""
    a = np.array(Image.open(path).convert("RGBA"))
    sub = PAL[allowed].astype(float)
    d = ((a[..., None, :3].astype(float) - sub) ** 2).sum(-1)
    idx = np.array(allowed)[d.argmin(-1)]
    idx[a[..., 3] < 128] = -1
    return idx


def downscale(idx, f, outline_thr=0.30, alpha_thr=0.5):
    """Shrink by factor f, keeping outlines: each output pixel becomes the outline
    if at least outline_thr of its block is outline, else the most common color."""
    H, W = idx.shape
    oh, ow = int(H // f), int(W // f)
    out = blank(ow, oh)
    for y in range(oh):
        for x in range(ow):
            b = idx[int(y * f):int((y + 1) * f), int(x * f):int((x + 1) * f)].ravel()
            if (b >= 0).mean() < alpha_thr:
                continue
            s = b[b >= 0]
            if (s == OUTLINE).mean() >= outline_thr:
                out[y, x] = OUTLINE
                continue
            s = s[s != OUTLINE]
            out[y, x] = np.bincount(s).argmax()
    return out


# Tiny 3x5 pixel font for placeholder labels.
FONT = {
    "0": "111101101101111", "1": "010110010010111", "2": "111001111100111",
    "3": "111001111001111", "4": "101101111001001", "5": "111100111001111",
    "6": "111100111101111", "7": "111001010010010", "8": "111101111101111",
    "9": "111101111001111",
    "A": "010101111101101", "B": "110101110101110", "E": "111100110100111",
    "F": "111100110100100", "H": "101101111101101", "I": "111010010010111",
    "L": "100100100100111", "S": "011100010001110", "U": "101101101101111",
    "W": "101101111111101", "Z": "111001010100111",
}


def text(g, s, x, y, color):
    for i, ch in enumerate(s):
        bits = FONT[ch]
        for j, bit in enumerate(bits):
            if bit == "1":
                yy, xx = y + j // 3, x + i * 4 + j % 3
                if 0 <= yy < g.shape[0] and 0 <= xx < g.shape[1]:
                    g[yy, xx] = color
