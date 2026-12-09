"""Forms 1 and 2 art drafts (art track, Dec 8, 2026).

Built from the real form 0 head (art/forms/form0/head_idle.png) so the face, eyes and
outline style match, plus each form's gear from Michael's references
(working/duizendpoot-1.png, -2.png), redrawn side-on:
- Form 1: face widened a little, sharper brows, a cat mouth, a dark mossy cap with a
  snail-shell curl at the back, twig antlers with a leaf each.
- Form 2: face widened more, armored helmet with plate seams, a brown goggle band,
  small dragonfly wings behind the helmet (drawn into the head frame).
Segments are the form 0 band and legs at the bigger sizes (form 2: armour plate edge,
teal legs); tails are the form 0 tail, bigger (form 2: an armour cuff).

Usage, from the repo root:
    python tools/art/prep_forms12.py <art folder>
<art folder> = a review folder outside the repo (e.g. ..\\working\\art-preview\\art), or
art to write the repo's art\\forms\\form1 and form2 for real (overwrites head_idle,
segment_idle, segment_walk, tail_idle and form.json in both, and refills the other head_*
placeholder sheets with copies of the new head so their frame size matches). Once a piece is
hand-edited in LibreSprite, don't run this into the repo again (SPEC §10).
"""
import os
import sys
import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(__file__))
from pixel import NAME, OUTLINE, PAL, blank, c, save_json, save_strip

O = OUTLINE
K, KS, KH = c("key"), c("key_sh"), c("key_hi")
STEP = [(-1, 0), (0, 0), (1, 0), (1, 1), (0, 1), (-1, 1)]  # same walk cycle as form 0


# ---------------------------------------------------------------- helpers

def load_idx(path):
    a = np.array(Image.open(path).convert("RGBA"))
    lut = {tuple(PAL[i]): i for i in range(len(PAL))}
    g = blank(a.shape[1], a.shape[0])
    for y in range(a.shape[0]):
        for x in range(a.shape[1]):
            if a[y, x, 3] >= 128:
                g[y, x] = lut[tuple(int(v) for v in a[y, x, :3])]
    return g


def widen(g, at_x, n):
    """Repeat column at_x n more times (pixel art stays clean)."""
    return np.concatenate([g[:, :at_x + 1]] + [g[:, at_x:at_x + 1]] * n + [g[:, at_x + 1:]], 1)


def heighten(g, at_y, n):
    return np.concatenate([g[:at_y + 1]] + [g[at_y:at_y + 1]] * n + [g[at_y + 1:]], 0)


def ellipse_mask(h, w, cy, cx, ry, rx):
    yy, xx = np.mgrid[0:h, 0:w]
    return ((yy - cy) / ry) ** 2 + ((xx - cx) / rx) ** 2 <= 1.0


def line(g, pts, col):
    for y, x in pts:
        if 0 <= y < g.shape[0] and 0 <= x < g.shape[1]:
            g[y, x] = col


def face(base, add_w, add_h):
    """Form 0's face (no antennae: rows from 6 down), widened between the eyes
    and made taller under the eyes."""
    f = base[6:].copy()
    f = widen(f, 9, add_w)
    f = heighten(f, 13, add_h)  # row 13 of the cut = under the eyes
    return f


# ---------------------------------------------------------------- heads

def _place_face(base, add_w, add_h, W, H, fx, fy):
    f = face(base, add_w, add_h)
    g = blank(W, H)
    for (y, x), v in np.ndenumerate(f):
        if v >= 0:
            g[fy + y, fx + x] = v
    return g, f.shape[1]


def _brows(g, fx, fy, n):
    """Sharper brows above form 0's eyes (eye tops are face row 5): low on the inside."""
    line(g, [(fy + 3, fx + 2), (fy + 3, fx + 3), (fy + 4, fx + 4), (fy + 4, fx + 5)], O)
    r = 12 + n                                   # right eye's left edge after widening
    line(g, [(fy + 4, fx + r + 1), (fy + 4, fx + r + 2), (fy + 3, fx + r + 3), (fy + 3, fx + r + 4)], O)


def _outline(g, mask, over=True):
    """1-px outline around mask; over=True also paints over drawn pixels next to it."""
    h, w = g.shape
    todo = []
    for y in range(h):
        for x in range(w):
            if mask[y, x] or (not over and g[y, x] >= 0):
                continue
            for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                yy, xx = y + a, x + b
                if 0 <= yy < h and 0 <= xx < w and mask[yy, xx]:
                    todo.append((y, x))
                    break
    for y, x in todo:
        g[y, x] = O


def head1(base):
    n = 2
    W, H, fx, fy = 30, 30, 1, 12
    g, fw = _place_face(base, n, 1, W, H, fx, fy)
    yy, xx = np.mgrid[0:H, 0:W]
    _brows(g, fx, fy, n)
    mx, my = fx + 9, fy + 12                     # cat mouth "w"
    line(g, [(my, mx), (my + 1, mx + 1), (my, mx + 2), (my + 1, mx + 3), (my, mx + 4)], O)
    # Twig antlers (drawn first, the cap covers their roots): brown, forked, a leaf each.
    for ax, lean in ((fx + 6, -1), (fx + 15, 1)):
        stem = [(fy - 3, ax), (fy - 4, ax), (fy - 5, ax), (fy - 6, ax + lean), (fy - 7, ax + lean),
                (fy - 8, ax + lean), (fy - 9, ax + 2 * lean), (fy - 10, ax + 2 * lean)]
        fork = [(fy - 6, ax - lean), (fy - 7, ax - 2 * lean), (fy - 8, ax - 2 * lean)]
        m = np.zeros(g.shape, bool)
        for y, x in stem + fork:
            g[y, x] = c("brown_lt") if (y, x) in stem[:3] else c("brown")
            m[y, x] = True
        for ly, lx in ((fy - 9, ax + 3 * lean), (fy - 8, ax + 3 * lean)):  # leaf off the tip
            g[ly, lx] = c("green")
            m[ly, lx] = True
        g[fy - 10, ax + 3 * lean] = c("green_hi")
        m[fy - 10, ax + 3 * lean] = True
        _outline(g, m, over=False)
    # Mossy cap over the top of the head, a teal rim stripe like the reference.
    cap = ellipse_mask(H, W, fy + 1.5, fx + fw / 2 - 0.5, 5.5, fw / 2 + 0.5) & (yy <= fy + 2)
    g[cap] = c("olive_dk")
    g[cap & (yy <= fy - 2) & (xx < fx + fw / 2)] = c("green_dk")
    g[cap & (yy == fy + 2)] = c("teal_dk")
    _outline(g, cap)
    # Snail-shell curl on the back of the cap, behind the right eye.
    sy, sx = fy + 0, fx + fw + 1
    shell = ellipse_mask(H, W, sy, sx, 3.7, 3.7)
    g[shell] = c("brown_lt")
    line(g, [(sy - 2, sx - 1), (sy - 2, sx), (sy - 2, sx + 1), (sy - 1, sx + 2), (sy, sx + 2),
             (sy + 1, sx + 2), (sy + 2, sx + 1), (sy + 2, sx), (sy + 1, sx - 1), (sy, sx - 1)], c("brown"))
    g[sy, sx] = c("brown_dk")
    g[sy - 1, sx - 2] = c("orange_hi")             # shine
    _outline(g, shell)
    return _trim(g)


def head2(base):
    n = 4
    W, H, fx, fy = 40, 32, 1, 13
    g, fw = _place_face(base, n, 2, W, H, fx, fy)
    yy, xx = np.mgrid[0:H, 0:W]
    _brows(g, fx, fy, n)
    mx, my = fx + 10, fy + 13                    # small smug smile
    line(g, [(my, mx), (my + 1, mx + 1), (my + 1, mx + 2), (my + 1, mx + 3), (my, mx + 4)], O)
    # Dragonfly wings behind the helmet, up and back.
    for wy, wx, ry, rx in ((fy - 6, fx + fw + 4, 2.6, 7.0), (fy - 1.5, fx + fw + 5, 2.3, 6.2)):
        m = ellipse_mask(H, W, wy, wx, ry, rx) & (xx >= fx + fw - 4)
        g[m] = c("wing")
        g[m & (yy < wy)] = c("wing_hi")
        line(g, [(int(round(wy)), x) for x in range(fx + fw - 2, int(wx + rx) - 1)], c("armor_pale"))
        _outline(g, m)
    # Armoured helmet: dome over the top, hood down the back of the head.
    dome = ellipse_mask(H, W, fy + 1.5, fx + fw / 2, 8.0, fw / 2 + 1.5) & (yy <= fy + 1)
    hood = ellipse_mask(H, W, fy + 3, fx + fw + 0.5, 9.0, 4.5) & (xx >= fx + fw - 2)
    helm = dome | hood
    g[helm] = c("armor")
    g[helm & (yy <= fy - 3) & (xx < fx + fw / 2 + 2)] = c("armor_lt")
    g[helm & (xx >= fx + fw + 1)] = c("armor_dk")
    for sx in (fx + 7, fx + 14, fx + 21):       # plate seams
        g[helm & (xx == sx) & (yy >= fy - 6) & (yy <= fy - 1)] = c("armor_dk")
    # Goggle band along the rim, with rivets.
    band_ = helm & (yy >= fy) & (yy <= fy + 1) & (xx <= fx + fw - 1)
    g[band_ & (yy == fy)] = c("brown_lt")
    g[band_ & (yy == fy + 1)] = c("brown")
    for rx_ in (fx + 4, fx + 11, fx + 18):
        g[fy, rx_] = c("orange_hi")
    _outline(g, helm)
    return _trim(g)


def _trim(g):
    ys = np.where((g >= 0).any(1))[0]
    xs = np.where((g >= 0).any(0))[0]
    return g[ys.min():, :xs.max() + 1]


# ---------------------------------------------------------------- body

def band(w, h, top, bot, inner, plate=False):
    """The form 0 band at another size: rounded, key colours, outline."""
    g = blank(w, h)
    l0 = (w - inner - 2) // 2
    rows = {}
    for y in range(top, bot + 1):
        k = min(y - top, bot - y)
        pad = 2 if k == 0 else (1 if k == 1 else 0)
        rows[y] = (l0 + pad, l0 + inner + 1 - pad)
    inside = lambda y, x: y in rows and rows[y][0] <= x <= rows[y][1]
    hi_end = top + (bot - top) // 3
    sh_start = bot - (bot - top) // 4
    split = l0 + inner * 2 // 3
    for y, (l, r) in rows.items():
        for x in range(l, r + 1):
            if not all(inside(y + a, x + b) for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                g[y, x] = O
            elif y <= hi_end:
                g[y, x] = KH if x <= split else K
            elif y < sh_start:
                g[y, x] = K if x <= split else KS
            else:
                g[y, x] = KS
    if plate:  # armour plate edge: a shadow line under the top plate
        y = hi_end + 1
        for x in range(rows[y][0] + 1, rows[y][1]):
            g[y, x] = KS
    return g, rows


def segment(w, h, top, bot, inner, hip_y, foot_y, near_x, far_x, near_col, far_col,
            tip_col=O, plate=False, frame=None):
    g = blank(w, h)
    (nd, nl), (fd, fl) = ((0, 0), (0, 0)) if frame is None else (STEP[frame % 6], STEP[(frame + 3) % 6])
    _leg(g, far_x, fd, fl, far_col, hip_y, foot_y, tip_col)
    b, _ = band(w, h, top, bot, inner, plate)
    g[b >= 0] = b[b >= 0]
    _leg(g, near_x, nd, nl, near_col, hip_y, foot_y, tip_col)
    return g


def _leg(g, hip_x, dx, lift, color, hip_y, foot_y, tip_col):
    fy = foot_y - lift
    n = fy - hip_y
    pts = [(y, hip_x + round(dx * (i + 1) / n)) for i, y in enumerate(range(hip_y + 1, fy + 1))]
    for y, x in pts:
        g[y, x] = color
    y, x = pts[-1]
    g[y + 1, x] = tip_col
    for y, x in pts[:-1]:
        if x + 1 < g.shape[1] and g[y, x + 1] == -1:
            g[y, x + 1] = O


def tail(w, h, cuff=False):
    g = blank(w, h)
    cy, cx, ry, rx = (h - 1) / 2, 1.0, (h - 2) / 2, w - 3.0
    inside = lambda y, x: ((y - cy) / ry) ** 2 + ((x - cx) / rx) ** 2 <= 1.0
    for y in range(h):
        for x in range(w):
            if not inside(y, x):
                continue
            edge = not all(inside(y + a, x + b) or x + b < 0 for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1)))
            if edge:
                g[y, x] = O
            elif cuff and x <= 3:
                g[y, x] = c("armor_lt") if y < cy - 1 else (c("armor") if y < cy + 2 else c("armor_dk"))
            elif cuff and x == 4:
                g[y, x] = O
            elif y <= cy - ry / 2 and x <= rx / 2 + 1:
                g[y, x] = c("orange_hi")
            elif y >= cy + ry / 2 or x >= rx * 0.85:
                g[y, x] = c("orange_dk")
            else:
                g[y, x] = c("orange")
    return g


# ---------------------------------------------------------------- forms

ANIMS_HEAD = {
    "idle": {"frames": 1, "fps": 0, "loop": False},
    "blink": {"frames": 2, "fps": 12, "loop": False},
    "eat": {"frames": 4, "fps": 8, "loop": True},
    "happy": {"frames": 2, "fps": 6, "loop": True},
    "sleep": {"frames": 1, "fps": 0, "loop": False},
    "sulk": {"frames": 2, "fps": 2, "loop": True},
    "bath": {"frames": 2, "fps": 6, "loop": True},
}
ANIMS_SEG = {"walk": {"frames": 6, "fps": 10, "loop": True}, "idle": {"frames": 1, "fps": 0, "loop": False}}
ANIMS_TAIL = {"idle": {"frames": 1, "fps": 0, "loop": False}, "wag": {"frames": 4, "fps": 8, "loop": True}}
KEY = ["#ff00ff", "#c000c0", "#ff80ff"]

FORMS = {
    1: dict(head=head1, pitch=4, max_grown=10,
            seg=dict(w=10, h=18, top=1, bot=13, inner=6, hip_y=12, foot_y=16, near_x=3, far_x=7,
                     near_col=c("orange"), far_col=c("orange_dk")),
            tail=(12, 14), cuff=False,
            sets=[["#bbea44", "#92c62a", "#def676"], ["#1eb0b0", "#138a90", "#5ad8d2"]]),
    2: dict(head=head2, pitch=5, max_grown=15,
            seg=dict(w=11, h=20, top=1, bot=15, inner=7, hip_y=14, foot_y=18, near_x=3, far_x=8,
                     near_col=c("teal"), far_col=c("teal_sh"), tip_col=c("orange_dk"), plate=True),
            tail=(14, 16), cuff=True,
            sets=[["#1eb0b0", "#138a90", "#5ad8d2"], ["#195a54", "#164139", "#418b78"]]),
}


def build(form, base, out_root):
    spec = FORMS[form]
    head = spec["head"](base)
    s = spec["seg"]
    seg_idle = segment(**s)
    seg_walk = [segment(**s, frame=i) for i in range(6)]
    tw, th = spec["tail"]
    t = tail(tw, th, spec["cuff"])
    hh, hw = head.shape
    # Neck: like form 0 (2 px in from the face's right edge, 4 up from the chin).
    face_right = max(x for x in range(hw) if head[hh - 2, x] >= 0)  # chin row: face only
    neck = [face_right - 1, hh - 5]
    out = os.path.join(out_root, "forms", "form%d" % form)
    save_strip(os.path.join(out, "head_idle.png"), [head])
    # Expression sheets stay placeholders (not in real_art, so the game shows head_idle),
    # but must match the new head frame size: copies of the idle head for now.
    for anim, a in ANIMS_HEAD.items():
        if anim != "idle":
            save_strip(os.path.join(out, "head_%s.png" % anim), [head] * a["frames"])
    save_strip(os.path.join(out, "segment_idle.png"), [seg_idle])
    save_strip(os.path.join(out, "segment_walk.png"), seg_walk)
    save_strip(os.path.join(out, "tail_idle.png"), [t])
    j = {
        "form": form, "pitch": spec["pitch"], "base_segments": 6, "max_grown": spec["max_grown"],
        "head": {"frame": [hw, hh], "neck": neck, "anims": ANIMS_HEAD},
        "segment": {"frame": [s["w"], s["h"]], "center": [s["w"] // 2, (s["top"] + s["bot"]) // 2],
                    "ground_y": s["foot_y"] + 1, "anims": ANIMS_SEG},
        "tail": {"frame": [tw, th], "joint": [2, (th - 1) // 2], "anims": ANIMS_TAIL},
        "band_palettes": {"key": KEY, "sets": spec["sets"]},
        "real_art": ["head_idle", "segment_walk", "segment_idle", "tail_idle"],
    }
    save_json(os.path.join(out, "form.json"), j)
    print("form %d: head %s neck %s, segment %s, tail %s" % (form, (hw, hh), neck, (s["w"], s["h"]), (tw, th)))
    return head, seg_idle, seg_walk, t, j


def main(art_root, base_head="art/forms/form0/head_idle.png"):
    base = load_idx(base_head)
    for f in (1, 2):
        build(f, base, art_root)


if __name__ == "__main__":
    main(sys.argv[1])
