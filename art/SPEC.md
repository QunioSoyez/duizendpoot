# Duizendpoot — Sprite Sheet Spec

> Last updated: December 8, 2026 (v1.2 — forms 1 and 2 drafted by `tools\art\prep_forms12.py` from the form 0 head: head, segment and tail are real; heads came out bigger than planned, see §3. v1.1 — Phase 1: drop-in steps in §10; form 0 head frame is 20×22).
> Design: `duizendpoot-design.md` §5.4 (growth) and §6 (art) in the wiki folder.
> All sizes are in **art pixels** (the size the art is drawn at). On screen everything is shown at exactly **2×** (or 3× with the Pet size tray option).
> Numbers marked *(starting)* may shift by a pixel or two when form 0 is cut from its reference. The final numbers live in each form's `form.json`, not in code.

---

## 1. Rules for every image

- **PNG, transparent background.** Every pixel is either fully transparent or fully solid (alpha 0 or 255). No soft edges, no anti-aliasing, no semi-transparent shadows.
- **Facing left.** Everything is drawn with the head on the left, like the form 0 reference. The code flips it to face right.
- **Side view** for every form.
- **Shared palette:** only colors from `art/palette.gpl` (32 colors max for the whole game). LibreSprite and Aseprite can both load `.gpl` palettes.
- **One row per animation:** frames sit side by side in a single row, left to right, no gaps. Every frame in the sheet is the same size.
- **Same frame size for every animation of a piece.** For example, all head sheets for form 0 are 20×20 per frame, so the head never jumps when the animation changes.
- **No rotation in the art.** Movement and bobbing come from code. *(Gotcha: rotating pixel art in Godot makes jagged, uneven pixels. Phase 2 starts with up/down bob only, and tests a very small tilt to see if it still looks OK.)*

---

## 2. The rig: three pieces per form

Each form is built from **3 pieces**. The body is one segment, drawn and animated once, and repeated.

| Piece | What it includes | Notes |
| --- | --- | --- |
| **Head** | Face, antennae, form features (e.g. antlers, helmet) | All facial expressions live here |
| **Segment** | **One body band** with **one pair of legs** (near leg + far leg) | Repeated for every base and grown segment |
| **Tail** | The end piece | Optional small wag |

### How the body is built (code)
- The head moves; each segment follows the one in front of it like a chain, a fixed distance behind (**pitch**). The tail follows the last segment.
- Each segment gets its own small bob, so the body doesn't move as one stiff block.
- **Alternating colors (palette swap):** the segment is drawn **once** in "key" colors. A shader recolors every other segment: even segments use the **green** set, odd segments use the **teal** set (for form 0; each form lists its own sets in `form.json`). Outline and legs are not swapped.
- **Undulating legs:** every segment plays the same walk cycle, but each one starts **1 frame behind** the segment in front (`leg_phase_step`, in the tuning file). That makes a wave run down the legs. The walk cycle speeds up and slows down with the pet's walking speed, and the legs stop on the idle frame when the pet stops.
- **Draw order:** tail at the back, then segments from last to first, then the head in front. Each segment slightly covers the one behind it.

---

## 3. Sizes per form *(starting)*

| | Form 0 | Form 1 | Form 2 (final) |
| --- | --- | --- | --- |
| Head frame | 20×22 | 29×29 (twig antlers, cap, shell) | 38×28 (helmet + wings) |
| Segment frame | 9×16 | 10×18 | 11×20 |
| Band width inside the segment frame | 5 | 6 | 7 |
| Tail frame | 10×12 | 12×14 | 14×16 |
| Pitch (distance between segments) | 4 | 4 | 5 |
| Base segments | 6 | 6 | 6 |
| Grown segments (max) | 10 | 10 | 15 |
| Base length, drawn → on screen at 2× | ~48 → ~96 px | ~56 → ~112 px | ~64 → ~128 px |
| Fully grown length on screen at 2× | ~176 px | ~192 px | ~280 px |

- Each segment frame is a bit wider than its band so the legs have room to swing.
- *(Dec 8:)* form 1 and 2 pieces are drafts built by `tools\art\prep_forms12.py` from the real form 0 head (same face and eyes, widened; sharper brows; gear from `working\duizendpoot-1.png` / `-2.png` redrawn side-on). Form 1: mossy cap with a teal rim, snail-shell curl, twig antlers with leaves, cat mouth; green/teal bands, orange legs. Form 2: armoured helmet with plate seams and a goggle band, hood down the back, dragonfly wings drawn into the head frame (no flutter yet); teal/armour bands with a plate edge, teal legs with orange feet, tail with an armour cuff. Their expression sheets are copies of the idle head until drawn (not in `real_art`, so the game shows `head_idle`).
- A form that has just evolved starts with its base body, so it is **shorter** than the fully grown form before it (e.g. form 0 fully grown ~176 px → form 1 base ~112 px). That follows design answer F2 (new form starts with its base body). The new form's bigger head and segments still make it look more grown up.
- The pet window and its clickable shape are resized whenever the segment count or form changes (design §4).

---

## 4. Animations

FPS values are starting points; they're set per animation in `form.json`.

### Head
| Animation | File | Frames | FPS | Loop | Notes |
| --- | --- | --- | --- | --- | --- |
| Idle | `head_idle.png` | 1 | — | — | Eyes open. Code adds the bob. |
| Blink | `head_blink.png` | 2 | 12 | no | Half-closed, closed. Code plays it at random every few seconds. |
| Eat | `head_eat.png` | 4 | 8 | yes | Mouth open/closed chomp |
| Happy | `head_happy.png` | 2 | 6 | yes | Happy eyes (^ ^), small smile |
| Sleep | `head_sleep.png` | 1 | — | — | Eyes closed. Zzz's are particles in code. |
| Sulk | `head_sulk.png` | 2 | 2 | yes | Sad eyes, antennae droop |
| Bath | `head_bath.png` | 2 | 6 | yes | Eyes squeezed shut. Bubbles are particles in code. |

### Segment
| Animation | File | Frames | FPS | Loop | Notes |
| --- | --- | --- | --- | --- | --- |
| Walk | `segment_walk.png` | 6 | 10 | yes | Leg cycle (near and far leg step in turn). FPS scales with walking speed. |
| Idle | `segment_idle.png` | 1 | — | — | Legs resting |

### Tail
| Animation | File | Frames | FPS | Loop | Notes |
| --- | --- | --- | --- | --- | --- |
| Idle | `tail_idle.png` | 1 | — | — | |
| Wag | `tail_wag.png` | 4 | 8 | yes | Optional; used when happy |

### Effects (code, no sheets)
Grow-a-segment pop and sparkle, evolve flash and sparkles, "fully grown" sparkles, Zzz's, bubbles. These are Godot particles, with small sprite textures listed in §6.

### Form extras (later)
Form 2's small wings may become a 4th piece (`wings_idle.png`, `wings_flutter.png`) attached behind the head. *(Decided Dec 8: drawn into the head frame for now; a separate fluttering piece can come later.)*

---

## 5. `form.json`

One per form, next to its sheets. This is the source of truth for sizes, FPS and attach points. The Godot `SpriteFrames` resources are built from it by a tools script (Phase 1), so changing a number here never needs a code change.

All points are in art pixels, measured from the **top-left of a frame**, with the art facing left.

```json
{
  "form": 0,
  "pitch": 4,
  "base_segments": 6,
  "max_grown": 10,
  "head": {
    "frame": [20, 20],
    "neck": [16, 13],
    "anims": {
      "idle":  { "frames": 1, "fps": 0,  "loop": false },
      "blink": { "frames": 2, "fps": 12, "loop": false },
      "eat":   { "frames": 4, "fps": 8,  "loop": true },
      "happy": { "frames": 2, "fps": 6,  "loop": true },
      "sleep": { "frames": 1, "fps": 0,  "loop": false },
      "sulk":  { "frames": 2, "fps": 2,  "loop": true },
      "bath":  { "frames": 2, "fps": 6,  "loop": true }
    }
  },
  "segment": {
    "frame": [9, 16],
    "center": [4, 7],
    "ground_y": 15,
    "anims": {
      "walk": { "frames": 6, "fps": 10, "loop": true },
      "idle": { "frames": 1, "fps": 0,  "loop": false }
    }
  },
  "tail": {
    "frame": [10, 12],
    "joint": [1, 6],
    "anims": {
      "idle": { "frames": 1, "fps": 0, "loop": false },
      "wag":  { "frames": 4, "fps": 8, "loop": true }
    }
  },
  "band_palettes": {
    "key":  ["#ff00ff", "#c000c0", "#ff80ff"],
    "sets": [
      ["#b5e61d", "#7fb800", "#e2f79a"],
      ["#20b5b5", "#137f8a", "#7fe0e0"]
    ]
  }
}
```

- **`neck`** — where the first segment attaches to the head.
- **`center`** — the middle of the band; the chain positions segments by this point.
- **`ground_y`** — the row the feet stand on, so the whole body lines up on the same floor.
- **`joint`** — where the tail attaches to the last segment.
- **`band_palettes`** — the segment is drawn with the 3 `key` colors (main, shadow, highlight). Even segments are recolored with `sets[0]`, odd with `sets[1]`. Key colors are bright magenta so a missed recolor is obvious. *(The hex values above are examples; the real ones come from `palette.gpl`.)*

---

## 6. Other art *(starting sizes, art pixels)*

| Item | File(s) | Frame | Frames |
| --- | --- | --- | --- |
| Log home | `home/log.png` | 48×24 | 2 (empty; pet inside = eyes in the hole). Hole centre (7, 12) = `Home.DOOR` (Michael's new log, Dec 8; hole inside x 4-9, y 6-18). Move the hole → update `Home.DOOR` |
| Food | `items/food.png` | 32×32 | 1 |
| Sponge | `items/sponge.png` | 32×32 | 1 |
| Ball | `items/ball.png` | 32×32 | 1 |
| Leaf | `items/leaf.png` | 32×32 | 1 |
| Emote bubbles | `emotes/food.png` (same apple as the food item), `stink.png`, `question.png`, `heart_broken.png`, `heart.png`, `evolve.png` (bobs over the head while evolve-ready, design §5.5; placeholder until Michael draws it) | 32×32 | 1 each |
| Toolbar icons | `ui/icon_food.png`, `icon_sponge.png`, `icon_ball.png`, `icon_sleep.png` | 32×32 | 1 each |
| Particles | `fx/sparkle.png`, `bubble.png`, `zzz.png`, `pop.png` | 32×32 | 1 (more frames allowed: one row of square frames; the code counts them) |
| Evolution smoke | `fx/smoke.png` (evolution screen, design §5.5; shown at 3×, `[evolve] smoke_scale`; placeholder until Michael draws it) | 32×32 | 4 (a puff growing; any count, one row of square frames) |

*(Changed Dec 7: Michael drew the items, emotes, icons and particles at **32×32**. They show at **1×** (32 px on screen; tuning `[pet] item_scale`), while the pet stays at 2×. The extra detail was worth the mixed pixel size.)*
| Tray/app icon | from `Duizendpoot-logo` / `favicon.ico` | 16, 32, 48, 256 | — |

---

## 7. Folders and names

```
duizendpoot\                     ← repo root (also the Godot project root)
└─ art\
   ├─ SPEC.md                    ← this file
   ├─ palette.gpl                ← shared palette (LibreSprite/Aseprite)
   ├─ _source\                   ← editable source files; has a .gdignore so Godot skips it
   │  └─ form0\ ...              ← layered .ase/.png working files, reference cuts
   ├─ forms\
   │  ├─ form0\
   │  │  ├─ form.json
   │  │  ├─ head_idle.png, head_blink.png, head_eat.png, head_happy.png,
   │  │  │  head_sleep.png, head_sulk.png, head_bath.png
   │  │  ├─ segment_walk.png, segment_idle.png
   │  │  ├─ tail_idle.png, tail_wag.png
   │  │  └─ form0_frames.tres    ← generated by the tools script; don't hand-edit
   │  ├─ form1\ ...              ← same file names
   │  └─ form2\ ...
   ├─ home\  items\  emotes\  ui\  fx\
tools\                            ← scripts (art prep, SpriteFrames builder)
```

- File names are lowercase with underscores, and **identical across forms**, so the code just swaps the folder.
- The `working\` reference images stay outside the repo. Only the art made for the game goes in `art\` (all rights reserved; see README).

---

## 8. Godot import settings

- Project setting **Default Texture Filter = Nearest** (`rendering/textures/canvas_textures/default_texture_filter`), so pixels stay sharp.
- Textures: no mipmaps, lossless compression.
- Snap 2D transforms to pixels, so pieces never land between pixels.
- Show at exactly 2× (or 3×). Never 1.25× or other non-whole scales: they blur pixel art.
- `art/_source/` has an empty `.gdignore` file so Godot doesn't import working files.

---

## 9. Placeholders

Before the real art exists, every file in §7 gets a **placeholder** with the exact name, frame size and frame count: plain shapes in the palette colors, with the frame number drawn on, so animations can be seen playing. Code is built against the placeholders and never waits on art.

## 10. Dropping in real art

1. Edit the piece in `art\_source\formN\` (LibreSprite or Aseprite, with `art\palette.gpl` loaded).
2. Export it as a PNG strip with the **same file name and frame size** into `art\forms\formN\`, replacing the placeholder. Segment art stays in the magenta key colors.
3. If the frame count or FPS changed, update `form.json`. Add the file to `real_art` in `form.json` so the scripts and preview know it's real.
4. **Once a piece is hand-edited, don't rerun `tools\art\build_art.py` into the repo**: it would overwrite that file with the generated version.
5. From the repo root, import the new PNGs, then rebuild the SpriteFrames:
   ```powershell
   # Import new/changed PNGs without opening the editor
   C:\games\GODOT\Godot_v4.6.2-stable_win64_console.exe --headless --path . --import
   # Rebuild art/forms/formN/formN_frames.tres (fails loudly if a sheet doesn't match form.json)
   C:\games\GODOT\Godot_v4.6.2-stable_win64_console.exe --headless --path . --script res://tools/build_sprite_frames.gd
   ```
6. Check it: `C:\games\GODOT\Godot_v4.6.2-stable_win64_console.exe --path . res://spike/art_test.tscn` (form 0; change `FORM` at the top of `spike\art_test.gd` for others). Segment sheets show magenta in the gallery row; that's normal, only the assembled pet is recolored.
