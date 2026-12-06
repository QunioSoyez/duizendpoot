"""Build the art: placeholders for everything, then real form 0 pieces on top, then the preview.

    python tools/art/build_art.py <working folder> <output folder>

Example (preview outside the repo, so Godot doesn't import anything yet):
    python tools/art/build_art.py ..\\working ..\\working\\art-preview
"""
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
import build_preview
import make_placeholders
import prep_form0

working, out = sys.argv[1], sys.argv[2]
art = os.path.join(out, "art")
make_placeholders.main(art)
prep_form0.main(os.path.join(working, "duizendpoot-0.png"), art)
build_preview.main(working, art, os.path.join(out, "preview.html"))
