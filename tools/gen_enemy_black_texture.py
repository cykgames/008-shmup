"""Generate the shaded basic enemy sprite (self-authored, CC0).

VFX pass 2: the base Kenney enemyBlack1.png is a near-black flat decal that
vanishes against the dark backdrop. This redraws the same silhouette with
3-tone gunmetal shading, a lit cockpit slit, panel seams, wingtip accents and
a cool rim light on the shadow-side edges, so the chaser reads as 3D metal.

The silhouette matches the base art's alpha mask (same outline points), so
the collision polygon in simple_enemy.tscn is untouched.

Usage: python tools/gen_enemy_black_texture.py
Output: Sprites/enemies/enemyBlack1.png
"""
from __future__ import annotations

import math
import pathlib

from PIL import Image, ImageDraw

ROOT = pathlib.Path(__file__).resolve().parent.parent
SIZE = 64
C = SIZE // 2

PAL = {
    "outline": (10, 10, 16, 255),
    "dark": (44, 48, 62, 255),
    "mid": (86, 92, 112, 255),
    "light": (140, 148, 170, 255),
    "canopy": (255, 90, 60, 255),
    "canopy_hot": (255, 200, 160, 255),
    "accent": (240, 150, 48, 255),
    "rim": (150, 180, 220, 255),
}

# Same silhouette as the base Kenney enemy (scaled to 64 px), nose up.
BODY = [
    (C, 4),
    (C + 6, 12),
    (C + 8, 22),
    (C + 20, 34),
    (C + 22, 48),
    (C + 14, 56),
    (C + 6, 50),
    (C + 4, 58),
    (C - 4, 58),
    (C - 6, 50),
    (C - 14, 56),
    (C - 22, 48),
    (C - 20, 34),
    (C - 8, 22),
    (C - 6, 12),
]


def _shade(x: int, y: int) -> tuple:
    t = ((C - x) * 0.6 + (C - y) * 0.8) / 30.0
    t = max(-1.0, min(1.0, t))
    if t > 0.35:
        return PAL["light"]
    if t > -0.25:
        return PAL["mid"]
    return PAL["dark"]


def main() -> int:
    img = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    px = img.load()

    mask = Image.new("L", (SIZE, SIZE), 0)
    ImageDraw.Draw(mask).polygon(BODY, fill=255)
    mp = mask.load()
    for y in range(SIZE):
        for x in range(SIZE):
            if mp[x, y]:
                px[x, y] = _shade(x, y)

    d = ImageDraw.Draw(img)

    # Panel seams.
    seam = PAL["outline"]
    d.line([(C, 10), (C, 50)], fill=seam, width=1)
    for sx in (-1, 1):
        d.line([(C + sx * 7, 24), (C + sx * 18, 36)], fill=seam, width=1)

    # Cockpit slit (hot red-orange, the base ship's signature colour).
    d.polygon([(C, 14), (C + 3, 24), (C, 32), (C - 3, 24)],
              fill=PAL["canopy"], outline=PAL["outline"], width=1)
    d.line([(C, 16), (C, 22)], fill=PAL["canopy_hot"], width=1)

    # Wingtip accents.
    for sx in (-1, 1):
        d.line([(C + sx * 19, 36), (C + sx * 21, 46)], fill=PAL["accent"], width=2)

    # Cool rim light on the shadow-side (lower-right) edges.
    n = len(BODY)
    for i in range(n):
        x0, y0 = BODY[i]
        x1, y1 = BODY[(i + 1) % n]
        mx, my = (x0 + x1) / 2.0, (y0 + y1) / 2.0
        ox, oy = mx - C, my - C
        ln = math.hypot(ox, oy) or 1.0
        if (ox / ln) * 0.6 + (oy / ln) * 0.8 > 0.3:
            d.line([(x0, y0), (x1, y1)], fill=PAL["rim"], width=1)

    # Crisp outline last.
    d.polygon(BODY, outline=PAL["outline"], width=2)

    out = ROOT / "Sprites" / "enemies" / "enemyBlack1.png"
    img.save(out, optimize=True)
    print("wrote", out, img.size, out.stat().st_size, "bytes")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())