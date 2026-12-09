"""App and tray icons (Phase 7 step 7, design §9 Round 8 P10).

- art/ui/app_icon.ico: the exe, Start menu and installer icon. 256, 128, 64 and 48 px =
  the centipede cut from the logo (head and front of the body, no lettering); 32 and 16 px =
  the form 0 pixel head, which stays readable that small (Michael's pick, Dec 8).
- art/ui/tray_icon.png: the tray icon, the form 0 head on a 24x24 square at 2x (48x48,
  hard pixels; Windows shrinks it to the tray size).

Usage, from the repo root:
    python tools/art/make_icons.py <working folder>
<working folder> = the folder with Duizendpoot-logo_nobkgd.png (..\\working).
Reads art/forms/form0/head_idle.png from the repo, so re-run it after the head is redrawn,
then --import once (the tray PNG is a Godot resource; the .ico is only read at export).
"""
import os
import sys
from PIL import Image

LOGO = "Duizendpoot-logo_nobkgd.png"
# The centipede's head and front body in the 1108x512 logo, above the lettering.
LOGO_BOX = (355, 30, 625, 245)
HEAD = os.path.join("art", "forms", "form0", "head_idle.png")
OUT_ICO = os.path.join("art", "ui", "app_icon.ico")
OUT_TRAY = os.path.join("art", "ui", "tray_icon.png")
PIXEL_SIZES = (16, 32)
LOGO_SIZES = (48, 64, 128, 256)  # Godot's export warns if 64 or 128 is missing
TRAY_SQUARE = 24
TRAY_SCALE = 2


def square(img, anchor_bottom=False):
    """Trim the transparent border and pad to a square (centered; or sitting on the bottom)."""
    img = img.crop(img.getbbox())
    s = max(img.size)
    out = Image.new("RGBA", (s, s))
    y = s - img.height if anchor_bottom else (s - img.height) // 2
    out.paste(img, ((s - img.width) // 2, y))
    return out


def pixel_head(head, size):
    """The head centered on a size x size square at the biggest whole scale that fits."""
    k = max(1, min(size // head.width, size // head.height))
    big = head.resize((head.width * k, head.height * k), Image.NEAREST)
    if big.width > size or big.height > size:  # head bigger than the icon: shrink it
        big = square(head).resize((size, size), Image.NEAREST)
    out = Image.new("RGBA", (size, size))
    out.paste(big, ((size - big.width) // 2, (size - big.height) // 2))
    return out


def main():
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    working = sys.argv[1]
    head = Image.open(HEAD).convert("RGBA")
    head = head.crop(head.getbbox())
    logo = Image.open(os.path.join(working, LOGO)).convert("RGBA")
    centipede = square(logo.crop(LOGO_BOX), anchor_bottom=True)

    icons = {s: pixel_head(head, s) for s in PIXEL_SIZES}
    for s in LOGO_SIZES:
        icons[s] = centipede.resize((s, s), Image.LANCZOS)
    sizes = sorted(icons)
    # Pillow writes one entry per size; append_images gives each size its own picture
    # instead of shrinking the biggest one.
    big = icons[sizes[-1]]
    big.save(OUT_ICO, format="ICO", sizes=[(s, s) for s in sizes],
             append_images=[icons[s] for s in sizes[:-1]])

    tray = Image.new("RGBA", (TRAY_SQUARE, TRAY_SQUARE))
    tray.paste(head, ((TRAY_SQUARE - head.width) // 2, (TRAY_SQUARE - head.height) // 2))
    tray = tray.resize((TRAY_SQUARE * TRAY_SCALE,) * 2, Image.NEAREST)
    tray.save(OUT_TRAY)
    print("Wrote %s (%s px) and %s (%d px)" % (
        OUT_ICO, "/".join(str(s) for s in sizes), OUT_TRAY, TRAY_SQUARE * TRAY_SCALE))


if __name__ == "__main__":
    main()
