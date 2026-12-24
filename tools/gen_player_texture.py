"""Generate the shaded player ship sprite (self-authored, CC0).

VFX pass 2: the base Kenney playerShip1_orange.png reads as a flat orange
decal. This redraws the same silhouette (the collision polygon in
player.tscn is unchanged) with 3-tone hull shading, a lit cockpit canopy,
panel lines, engine nozzles and a cool rim light on the trailing edges, so
the ship reads as 3D metal.

The silhouette is identical to the base art's alpha mask (same outline
points), so hitboxes and tests are untouched.

Usage: python tools/gen_player_texture.py
Output: Sprites/playerShip1_orange.png
"""
from __future__ import annotations

import math
import pathlib

from PIL import Image, ImageDraw

ROOT = pathlib.Path(__file__).resolve().parent.parent
SIZE = 128
C = SIZE // 2

# Palette: (outline, hull_dark, hull_mid, hull_light, canopy, canopy_hot,
#           engine, rim)
PAL = {
    "outline": (16, 12, 20, 255),
    "dark": (96, 34, 26, 255),
    "mid": (196, 66, 44, 255),
    "light": (244, 122, 74, 255),
    "canopy": (70, 150, 210, 255),
    "canopy_hot": (200, 240, 255, 255),
    "engine": (60, 200, 255, 255),
    "rim": (255, 214, 170, 255),
}

# Same outline as the base Kenney ship (scaled to 128 px canvas), nose up.
BODY = [
    (C, 6),            # nose
    (C + 7, 26),
    (C + 12, 44),
    (C + 30, 66),      # right wing leading
    (C + 46, 96),
    (C + 44, 112),     # right wing tip
    (C + 26, 104),
    (C + 14, 96),
    (C + 12, 112),     # right engine block
    (C + 4, 118),
    (C - 4, 118),
    (C - 12, 112),
    (C - 14, 96),
    (C - 26, 104),
    (C - 44, 112),     # left wing tip
    (C - 46, 96),
    (C - 30, 66),
    (C - 12, 44),
    (C - 7, 26),
]


def _shade(x: int, y: int) -> tuple:
    """3-tone hull shading: light from upper-left, dark lower-right."""
    # Diagonal light axis: positive = toward the light.
    t = ((C - x) * 0.6 + (C - y) * 0.8) / 60.0
    t = max(-1.0, min(1.0, t))
    if t > 0.35:
        return PAL["light"]
    if t > -0.25:
        return PAL["mid"]
    return PAL["dark"]


def main() -> int:
    img = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    px = img.load()

    # 1. Hull with per-pixel 3-tone shading.
    hull_mask = Image.new("L", (SIZE, SIZE), 0)
    ImageDraw.Draw(hull_mask).polygon(BODY, fill=255)
    hull_px = hull_mask.load()
    for y in range(SIZE):
        for x in range(SIZE):
            if hull_px[x, y]:
                px[x, y] = _shade(x, y)

    d = ImageDraw.Draw(img)

    # 2. Panel lines: darker seams along the fuselage and wing roots.
    seam = (70, 26, 22, 255)
    d.line([(C, 14), (C, 100)], fill=seam, width=2)
    for sx in (-1, 1):
        d.line([(C + sx * 8, 40), (C + sx * 30, 70)], fill=seam, width=2)
        d.line([(C + sx * 14, 96), (C + sx * 40, 104)], fill=seam, width=2)

    # 3. Wing leading-edge highlights (catch the light).
    for sx in (-1, 1):
        d.line([(C + sx * 12, 46), (C + sx * 29, 67)], fill=PAL["rim"], width=2)

    # 4. Cockpit canopy: teardrop with a hot specular dot.
    d.polygon([(C, 30), (C + 6, 46), (C + 5, 62), (C, 68), (C - 5, 62),
               (C - 6, 46)], fill=PAL["canopy"], outline=PAL["outline"], width=2)
    d.ellipse([C - 3, 36, C + 1, 44], fill=PAL["canopy_hot"])

    # 5. Engine nozzles at the tail (cyan glow cores).
    for sx in (-1, 1):
        ex = C + sx * 8
        d.rounded_rectangle([ex - 4, 108, ex + 4, 120], radius=3,
                            fill=(40, 40, 52, 255), outline=PAL["outline"], width=2)
        d.rectangle([ex - 2, 114, ex + 2, 120], fill=PAL["engine"])

    # 6. Rim light on the trailing (lower-right) edges: redraw the outline
    #    offset toward the light on the dark side only.
    for i, (x, y) in enumerate(BODY):
        nx, ny = BODY[(i + 1) % len(BODY)]
        # Edge normal pointing away from centre.
        mx, my = (x + nx) / 2.0, (y + ny) / 2.0
        ox, oy = mx - C, my - C
        ln = math.hypot(ox, oy) or 1.0
        ox, oy = ox / ln, oy / ln
        # Only the lower-right (shadow side) gets the warm rim.
        if ox * 0.6 + oy * 0.8 > 0.25:
            d.line([(x, y), (nx, ny)], fill=PAL["rim"], width=2)

    # 7. Dark outline last so the silhouette stays crisp.
    d.polygon(BODY, outline=PAL["outline"], width=2)

    out = ROOT / "Sprites" / "playerShip1_orange.png"
    img.save(out, optimize=True)
    print("wrote", out, img.size, out.stat().st_size, "bytes")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())