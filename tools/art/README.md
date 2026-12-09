# tools/art — Duizendpoot art scripts (Phase 1)

Python 3 + Pillow + numpy. See `art/SPEC.md` for what the art must look like.

| Script | What it does |
| --- | --- |
| `pixel.py` | Shared palette (writes `art/palette.gpl`) and image helpers |
| `make_placeholders.py` | Placeholder sheets for every file in SPEC §7, plus each form's `form.json` |
| `prep_form0.py` | Shrinks `working/duizendpoot-0.png` 10× to the palette, cuts the head, builds the segment (idle + 6-frame walk) and tail; overwrites those placeholders |
| `prep_forms12.py` | Forms 1 and 2 drafts from the real form 0 head (`python tools/art/prep_forms12.py <art folder>`, `art` = the repo for real): head_idle, segment idle + walk, tail_idle, form.json; refills the other head_* placeholders at the new size. Not part of `build_art.py` |
| `make_icons.py` | App icon `art/ui/app_icon.ico` (256/128/64/48 = centipede from the logo, 32/16 = form 0 head) and tray icon `art/ui/tray_icon.png` (form 0 head, 48 px): `python tools/art/make_icons.py ..\working`, then `--import`. Not part of `build_art.py` |
| `build_preview.py` | Writes a self-contained `preview.html` (live walking pet, all sheets, palette) |
| `build_art.py` | Runs all of the above in order |

Usage, from the repo root:

    python tools/art/build_art.py <working folder> <output folder>

- Output to a folder **outside** the repo (e.g. `..\working\art-preview`) to review first; Godot then imports nothing.
- After review, output to the repo root (`.`) to write `art\` for real.
- Real art always wins: `prep_form0.py` runs after the placeholders. Once a piece is hand-edited in LibreSprite, stop regenerating that file (see SPEC §10).
