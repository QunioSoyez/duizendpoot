"""Placeholder sheets for every art file in art/SPEC.md §7 (SPEC §9).

Plain palette shapes with the exact file name, frame size and frame count. Each frame
shows a letter for the animation (top-left) and its frame number counted from 1, plus a
dot that moves each frame, so you can see an animation playing. Real art replaces these
file by file (prep_form0.py does that for form 0's head idle, segment and tail idle).
"""
import os
import sys
import numpy as np

sys.path.insert(0, os.path.dirname(__file__))
from pixel import OUTLINE, blank, c, save_json, save_strip, text, write_gpl

HEAD_ANIMS = {"idle": (1, 0, False, "I"), "blink": (2, 12, False, "B"), "eat": (4, 8, True, "E"),
              "happy": (2, 6, True, "H"), "sleep": (1, 0, False, "Z"), "sulk": (2, 2, True, "S"),
              "bath": (2, 6, True, "A")}
SEG_ANIMS = {"walk": (6, 10, True, "W"), "idle": (1, 0, False, "I")}
TAIL_ANIMS = {"idle": (1, 0, False, "I"), "wag": (4, 8, True, "W")}

GREEN_TEAL = [["#bbea44", "#92c62a", "#def676"], ["#1eb0b0", "#138a90", "#5ad8d2"]]
TEAL_ARMOR = [["#1eb0b0", "#138a90", "#5ad8d2"], ["#195a54", "#164139", "#418b78"]]
# Sizes from SPEC §3. Form 0's head is 20x22: the size the real head came out when cut.
FORMS = [
    dict(form=0, head=(20, 22), seg=(9, 16), tail=(10, 12), pitch=4, max_grown=10,
         head_color="green", sets=GREEN_TEAL),
    dict(form=1, head=(24, 24), seg=(10, 18), tail=(12, 14), pitch=4, max_grown=10,
         head_color="green", sets=GREEN_TEAL),
    dict(form=2, head=(28, 28), seg=(11, 20), tail=(14, 16), pitch=5, max_grown=15,
         head_color="armor_lt", sets=TEAL_ARMOR),
]
OTHER = {  # path: (w, h, frames, color, letter). Items/emotes/icons/fx: real 32x32 art by Michael (Dec 7) is in the repo; don't copy these placeholders over it.
    "home/log.png": (48, 24, 2, "brown", "L"),  # frame 2 = pet inside (eyes); see log_frames
    "items/food.png": (32, 32, 1, "orange", "F"),
    "items/sponge.png": (32, 32, 1, "wing", "S"),
    "items/ball.png": (32, 32, 1, "orange_hi", "B"),
    "items/leaf.png": (32, 32, 1, "green_dk", "L"),
    "emotes/food.png": (32, 32, 1, "white", "F"),
    "emotes/stink.png": (32, 32, 1, "white", "S"),
    "emotes/question.png": (32, 32, 1, "white", "Z"),
    "emotes/heart_broken.png": (32, 32, 1, "white", "B"),
    "emotes/heart.png": (32, 32, 1, "white", "H"),
    "ui/icon_food.png": (32, 32, 1, "orange", "F"),
    "ui/icon_sponge.png": (32, 32, 1, "wing", "S"),
    "ui/icon_ball.png": (32, 32, 1, "orange_hi", "B"),
    "ui/icon_sleep.png": (32, 32, 1, "teal", "Z"),
    # SPEC says 1-4 frames for particles; these counts are a placeholder choice.
    "fx/sparkle.png": (32, 32, 1, "wing_hi", ""),
    "fx/bubble.png": (32, 32, 1, "teal_hi", ""),
    "fx/zzz.png": (32, 32, 1, "white", ""),
    "fx/pop.png": (32, 32, 1, "orange_hi", ""),
}


def box(w, h, fill, radius=1, top=0, bottom=0, left=0, right=0):
    """Rounded rectangle with outline, inset by the given margins."""
    g = blank(w, h)
    x0, y0, x1, y1 = left, top, w - 1 - right, h - 1 - bottom
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            dx = min(x - x0, x1 - x)
            dy = min(y - y0, y1 - y)
            if dx + dy < radius:
                continue
            edge = dx == 0 or dy == 0 or dx + dy == radius
            g[y, x] = OUTLINE if edge else fill
    return g


def mark(g, i, n, label, ink=OUTLINE):
    h, w = g.shape
    if label and w >= 8 and h >= 8:
        lx, ly = (4, 5) if min(w, h) >= 16 else (2, 2)   # clear of the rounded corner
        text(g, label, lx, ly, ink)
    if w >= 8 and h >= 8:
        text(g, str(i + 1), w - 5, h - 7, ink)
    if n > 1:  # moving dot along the bottom so playback is visible
        x = 1 + round(i * (w - 3) / (n - 1))
        g[h - 1, min(x, w - 1)] = c("white") if ink == OUTLINE else OUTLINE
    return g


def head_frames(f, anim):
    w, h = f["head"]
    n, _, _, label = HEAD_ANIMS[anim]
    return [mark(box(w, h, c(f["head_color"]), radius=3, top=2), i, n, label) for i in range(n)]


def seg_frames(f, anim):
    w, h = f["seg"]
    n, _, _, label = SEG_ANIMS[anim]
    frames = []
    for i in range(n):
        g = box(w, h, c("key"), radius=1, left=1, right=1, bottom=4)
        hip = h - 5
        for leg_x, phase, col in ((2, 0, "orange"), (w - 3, 3, "orange_dk")):
            dx = 0 if n == 1 else [-1, 0, 1, 1, 0, -1][(i + phase) % 6]
            for y in range(hip + 1, h - 1):
                g[y, leg_x + (dx if y > hip + 1 else 0)] = c(col)
            g[h - 1, leg_x + dx] = OUTLINE
        if w >= 9:
            text(g, str(i + 1), (w - 3) // 2, 3, OUTLINE)
        frames.append(g)
    return frames


def tail_frames(f, anim):
    w, h = f["tail"]
    n, _, _, label = TAIL_ANIMS[anim]
    return [mark(box(w, h, c("orange"), radius=3, left=0, top=1, bottom=1), i, n, "")
            for i in range(n)]


# Log home (Phase 5): a hole in the left end; frame 2 has eyes peeking out of it.
# LOG_HOLE (art px) is the placeholder hole's centre. Michael's real log (Dec 7) has its hole at
# (10, 13) = home.gd DOOR, so don't regenerate log.png from here.
LOG_HOLE = (7, 12)


def log_frames():
    w, h = 48, 24
    frames = []
    for i in range(2):
        g = box(w, h, c("brown"), radius=2)
        text(g, "L", 20, 5, OUTLINE)
        hx, hy = LOG_HOLE
        for y in range(h):
            for x in range(w):
                d = ((x - hx) / 4.5) ** 2 + ((y - hy) / 7.5) ** 2
                if d <= 1.0:
                    g[y, x] = OUTLINE
                elif d <= 1.6 and g[y, x] != OUTLINE:
                    g[y, x] = c("brown_lt")  # rim
        if i == 1:
            for ex in (hx - 2, hx + 2):
                g[hy - 2, ex] = c("white")
                g[hy - 1, ex] = c("white")
        frames.append(g)
    return frames


def anims_json(table):
    return {k: {"frames": n, "fps": fps, "loop": loop} for k, (n, fps, loop, _) in table.items()}


def form_json(f):
    hw, hh = f["head"]
    sw, sh = f["seg"]
    tw, th = f["tail"]
    return {
        "form": f["form"],
        "pitch": f["pitch"],
        "base_segments": 6,
        "max_grown": f["max_grown"],
        "head": {"frame": [hw, hh], "neck": [hw - 3, round(hh * 0.77)], "anims": anims_json(HEAD_ANIMS)},
        "segment": {"frame": [sw, sh], "center": [sw // 2, (sh - 4) // 2], "ground_y": sh - 1,
                    "anims": anims_json(SEG_ANIMS)},
        "tail": {"frame": [tw, th], "joint": [2, th // 2 - 1], "anims": anims_json(TAIL_ANIMS)},
        "band_palettes": {"key": ["#ff00ff", "#c000c0", "#ff80ff"], "sets": f["sets"]},
        "real_art": [],
    }


def main(art_root):
    write_gpl(os.path.join(art_root, "palette.gpl"))
    count = 0
    for f in FORMS:
        d = os.path.join(art_root, "forms", f"form{f['form']}")
        for a in HEAD_ANIMS:
            save_strip(os.path.join(d, f"head_{a}.png"), head_frames(f, a)); count += 1
        for a in SEG_ANIMS:
            save_strip(os.path.join(d, f"segment_{a}.png"), seg_frames(f, a)); count += 1
        for a in TAIL_ANIMS:
            save_strip(os.path.join(d, f"tail_{a}.png"), tail_frames(f, a)); count += 1
        save_json(os.path.join(d, "form.json"), form_json(f))
    for path, (w, h, n, color, label) in OTHER.items():
        radius = 2 if min(w, h) >= 10 else 1
        if path == "home/log.png":
            frames = log_frames()
        else:
            frames = [mark(box(w, h, c(color), radius=radius), i, n, label) for i in range(n)]
        save_strip(os.path.join(art_root, path), frames); count += 1
    print(f"placeholders: {count} sheets")


if __name__ == "__main__":
    main(sys.argv[1])
