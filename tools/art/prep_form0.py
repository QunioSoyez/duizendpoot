"""Form 0 art prep (Phase 1).

- Shrinks working/duizendpoot-0.png 10x to the shared palette (outline-preserving).
- Cuts the head (with antennae) out of the shrunk reference.
- Builds the body segment and tail in the same colors and style. The reference bands
  are tilted and 6 px apart, so the segment is redrawn upright instead of cut.
- Writes the real form 0 pieces over the placeholders, plus form.json.
"""
import os
import sys
import numpy as np

sys.path.insert(0, os.path.dirname(__file__))
from pixel import (NAME, OUTLINE, blank, c, crop_bbox, downscale, quantize, save_json,
                   save_strip, to_image)

SHRINK = 10.0           # reference px per art px (native grid is ~5.85, so ~1.7 native px each)
HEAD_BOX = (19, 21)     # head lives at x <= 19, y <= 21 in the cropped shrunk reference
HEAD_SEED = (9, 10)     # (y, x) inside the head
ANTENNA_SEEDS = [(2, 2), (2, 14)]

K, KS, KH = c("key"), c("key_sh"), c("key_hi")
SEG_W, SEG_H = 9, 16
# Rounded band: per row, the [left, right] span of the shape, outline included.
BAND_ROWS = {1: (3, 5), 2: (2, 6), **{y: (1, 7) for y in range(3, 11)}, 11: (2, 6), 12: (3, 5)}
LEG_HIP_Y, LEG_FOOT_Y = 11, 14      # foot tip lands on ground_y = 15
NEAR_LEG_X, FAR_LEG_X = 3, 6
# Walk cycle: (foot x offset, lifted). Forward is left; the far leg runs 3 frames behind.
STEP = [(-1, 0), (0, 0), (1, 0), (1, 1), (0, 1), (-1, 1)]


def _flood(g, seeds, ok):
    H, W = g.shape
    m = np.zeros(g.shape, bool)
    st = list(seeds)
    while st:
        y, x = st.pop()
        if not (0 <= y < H and 0 <= x < W) or m[y, x] or not ok(y, x):
            continue
        m[y, x] = True
        st += [(y + 1, x), (y - 1, x), (y, x + 1), (y, x - 1)]
    return m


def cut_head(small):
    bx, by = HEAD_BOX
    inbox = lambda y, x: x <= bx and y <= by
    oranges = {c("orange"), c("orange_dk"), c("orange_hi")}
    m = _flood(small, [HEAD_SEED], lambda y, x: inbox(y, x) and small[y, x] > OUTLINE)
    m |= _flood(small, ANTENNA_SEEDS, lambda y, x: inbox(y, x) and small[y, x] in oranges)
    ring = m.copy()
    for dy in (-1, 0, 1):
        for dx in (-1, 0, 1):
            ring |= np.roll(np.roll(m, dy, 0), dx, 1)
    ring &= (small == OUTLINE) | m
    ring &= np.fromfunction(lambda y, x: (x <= bx) & (y <= by), small.shape)
    # Fill holes (the eyes) by flooding the outside.
    H, W = small.shape
    border = [(y, x) for y in range(H) for x in (0, W - 1)] + [(y, x) for x in range(W) for y in (0, H - 1)]
    outside = _flood(small, border, lambda y, x: not ring[y, x])
    return crop_bbox(np.where(~outside, small, -1))


def band():
    g = blank(SEG_W, SEG_H)
    inside = lambda y, x: y in BAND_ROWS and BAND_ROWS[y][0] <= x <= BAND_ROWS[y][1]
    for y, (l, r) in BAND_ROWS.items():
        for x in range(l, r + 1):
            if not all(inside(y + a, x + b) for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                g[y, x] = OUTLINE
            elif y <= 4:
                g[y, x] = KH if x <= 5 else K
            elif y <= 8:
                g[y, x] = K if x <= 5 else KS
            else:
                g[y, x] = KS
    return g


def leg(g, hip_x, dx, lift, color):
    foot_y = LEG_FOOT_Y - lift
    n = foot_y - LEG_HIP_Y
    pts = [(y, hip_x + round(dx * (i + 1) / n)) for i, y in enumerate(range(LEG_HIP_Y + 1, foot_y + 1))]
    for y, x in pts:
        g[y, x] = color
    y, x = pts[-1]
    g[y + 1, x] = OUTLINE                      # dark foot tip
    for y, x in pts[:-1]:
        if x + 1 < SEG_W and g[y, x + 1] == -1:
            g[y, x + 1] = OUTLINE              # outline on the back side only
    return g


def segment(frame=None):
    g = blank(SEG_W, SEG_H)
    if frame is None:
        (nd, nl), (fd, fl) = (0, 0), (0, 0)
    else:
        (nd, nl), (fd, fl) = STEP[frame % 6], STEP[(frame + 3) % 6]
    leg(g, FAR_LEG_X, fd, fl, c("orange_dk"))
    b = band()
    g[b >= 0] = b[b >= 0]
    leg(g, NEAR_LEG_X, nd, nl, c("orange"))
    return g


def tail():
    g = blank(10, 12)
    cy, cx, ry, rx = 5.5, 1.0, 5.0, 7.0
    inside = lambda y, x: ((y - cy) / ry) ** 2 + ((x - cx) / rx) ** 2 <= 1.0
    for y in range(12):
        for x in range(10):
            if not inside(y, x):
                continue
            edge = not all(inside(y + a, x + b) or x + b < 0 for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1)))
            if edge:
                g[y, x] = OUTLINE
            elif y <= 3 and x <= 4:
                g[y, x] = c("orange_hi")
            elif y >= 8 or x >= 6:
                g[y, x] = c("orange_dk")
            else:
                g[y, x] = c("orange")
    return g


def form_json(head):
    return {
        "form": 0,
        "pitch": 4,
        "base_segments": 6,
        "max_grown": 10,
        "head": {
            "frame": [head.shape[1], head.shape[0]],
            "neck": [17, 17],
            "anims": {
                "idle": {"frames": 1, "fps": 0, "loop": False},
                "blink": {"frames": 2, "fps": 12, "loop": False},
                "eat": {"frames": 4, "fps": 8, "loop": True},
                "happy": {"frames": 2, "fps": 6, "loop": True},
                "sleep": {"frames": 1, "fps": 0, "loop": False},
                "sulk": {"frames": 2, "fps": 2, "loop": True},
                "bath": {"frames": 2, "fps": 6, "loop": True},
            },
        },
        "segment": {
            "frame": [SEG_W, SEG_H],
            "center": [4, 7],
            "ground_y": 15,
            "anims": {
                "walk": {"frames": 6, "fps": 10, "loop": True},
                "idle": {"frames": 1, "fps": 0, "loop": False},
            },
        },
        "tail": {
            "frame": [10, 12],
            "joint": [2, 5],
            "anims": {
                "idle": {"frames": 1, "fps": 0, "loop": False},
                "wag": {"frames": 4, "fps": 8, "loop": True},
            },
        },
        "band_palettes": {
            "key": ["#ff00ff", "#c000c0", "#ff80ff"],
            "sets": [["#bbea44", "#92c62a", "#def676"], ["#1eb0b0", "#138a90", "#5ad8d2"]],
        },
        "real_art": ["head_idle", "segment_walk", "segment_idle", "tail_idle"],
    }


def main(ref, art_root):
    allowed = [i for n, i in NAME.items() if not n.startswith("key")]
    small = crop_bbox(downscale(quantize(ref, allowed), SHRINK))
    src = os.path.join(art_root, "_source", "form0")
    os.makedirs(src, exist_ok=True)
    to_image(small).save(os.path.join(src, "ref_shrunk.png"))
    head = cut_head(small)
    to_image(head).save(os.path.join(src, "head_cut.png"))

    out = os.path.join(art_root, "forms", "form0")
    save_strip(os.path.join(out, "head_idle.png"), [head])
    save_strip(os.path.join(out, "segment_idle.png"), [segment()])
    save_strip(os.path.join(out, "segment_walk.png"), [segment(i) for i in range(6)])
    save_strip(os.path.join(out, "tail_idle.png"), [tail()])
    save_json(os.path.join(out, "form.json"), form_json(head))
    print("form 0: head", head.shape[::-1], "segment", (SEG_W, SEG_H), "tail (10, 12)")
    return head


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
