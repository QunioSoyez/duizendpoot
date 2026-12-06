# tools/art — Duizendpoot art scripts (Phase 1)

Python 3 + Pillow + numpy. See `art/SPEC.md` for what the art must look like.

| Script | What it does |
| --- | --- |
| `pixel.py` | Shared palette (writes `art/palette.gpl`) and image helpers |
| `make_placeholders.py` | Placeholder sheets for every file in SPEC §7, plus each form's `form.json` |
| `prep_form0.py` | Shrinks `working/duizendpoot-0.png` 10× to the palette, cuts the head, builds the segment (idle + 6-frame walk) and tail; overwrites those placeholders |
| `build_preview.py` | Writes a self-contained `preview.html` (live walking pet, all sheets, palette) |
| `build_art.py` | Runs all of the above in order |

Usage, from the repo root:

    python tools/art/build_art.py <working folder> <output folder>

- Output to a folder **outside** the repo (e.g. `..\working\art-preview`) to review first; Godot then imports nothing.
- After review, output to the repo root (`.`) to write `art\` for real.
- Real art always wins: `prep_form0.py` runs after the placeholders. Once a piece is hand-edited in LibreSprite, stop regenerating that file (see SPEC §10).
