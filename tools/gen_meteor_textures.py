"""Generate shaded meteor sprites (self-authored, CC0).

VFX pass 2: the base Kenney meteorGrey PNGs are flat grey blobs. This redraws
three lumpy rocks with 3-tone shading (light from upper-left), crater rims
(bright upper arc + dark lower arc per crater), speckle grain and a cool rim
light on the shadow-side silhouette edge, so rocks read as 3D stone.

Silhouettes are irregular convex-ish lumps like the base art; the collision
polygons in the meteor .tscn files are untouched (they were already looser
than the art by design).

Usage: python tools/gen_meteor_textures.py
Output: Sprites/meteors/meteorGrey_big4.png, _med2.png, _small2.png
"""
from __future__ import annotations

import math
import pathlib
import random

from PIL import Image, ImageDraw

ROOT = pathlib.Path(__file__).resolve().parent.parent

# (filename, canvas size, lump radius fraction, crater count)
SPEC = (
    ("meteorGrey_big4.png", 128, 0.44, 6),
    ("meteorGrey_med2.png", 96, 0.44, 4),
    ("meteorGrey_small2.png", 64, 0.44, 2),
)

PAL = {
    "outline": (24, 22, 26, 255),
    "dark": (58, 54, 58, 255),
    "mid": (108, 102, 104, 255),
    "light": (168, 160, 158, 255),
    "rim": (150, 170, 200, 255),
}


def _lump_points(rng: random.Random, size: int, frac: float) -> list:
    """Irregular closed lump: radius modulated by a few sine harmonics."""
    c = size / 2.0
    r = size * frac
    n = 14
    k1, k2, k3 = rng.uniform(2, 4), rng.uniform(4, 6), rng.uniform(6, 9)
    p1, p2, p3 = rng.uniform(0, 6.28), rng.uniform(0, 6.28), rng.uniform(0, 6.28)
    pts = []
    for i in range(n):
        a = i / n * math.tau
        rr = r * (1.0 + 0.10 * math.sin(k1 * a + p1)
                  + 0.06 * math.sin(k2 * a + p2)
                  + 0.04 * math.sin(k3 * a + p3))
        pts.append((c + math.cos(a) * rr, c + math.sin(a) * rr))
    return pts


def _shade(x: int, y: int, size: int) -> tuple:
    t = ((size / 2.0 - x) * 0.6 + (size / 2.0 - y) * 0.8) / (size * 0.45)
    t = max(-1.0, min(1.0, t))
    if t > 0.35:
        return PAL["light"]
    if t > -0.25:
        return PAL["mid"]
    return PAL["dark"]


def _gen(seed: int, size: int, frac: float, craters: int) -> Image.Image:
    rng = random.Random(seed)
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    pts = _lump_points(rng, size, frac)

    mask = Image.new("L", (size, size), 0)
    ImageDraw.Draw(mask).polygon(pts, fill=255)
    mp = mask.load()
    px = img.load()
    for y in range(size):
        for x in range(size):
            if mp[x, y]:
                px[x, y] = _shade(x, y, size)

    d = ImageDraw.Draw(img)

    # Craters: dark bowl + bright upper rim arc + dark lower rim arc.
    c = size / 2.0
    for _ in range(craters):
        ang = rng.uniform(0, math.tau)
        dist = rng.uniform(0.0, size * frac * 0.55)
        cx = c + math.cos(ang) * dist
        cy = c + math.sin(ang) * dist
        cr = rng.uniform(size * 0.06, size * 0.13)
        d.ellipse([cx - cr, cy - cr, cx + cr, cy + cr],
                  fill=PAL["dark"], outline=PAL["outline"], width=1)
        # Bright arc on the light side (upper-left) of the rim.
        d.arc([cx - cr, cy - cr, cx + cr, cy + cr], 150, 300,
              fill=PAL["light"], width=2)
        # Dark arc on the shadow side.
        d.arc([cx - cr, cy - cr, cx + cr, cy + cr], -30, 60,
              fill=PAL["outline"], width=2)

    # Speckle grain: a few darker/lighter pits.
    for _ in range(int(size * 0.5)):
        sx = rng.randint(0, size - 1)
        sy = rng.randint(0, size - 1)
        if mp[sx, sy]:
            col = PAL["dark"] if rng.random() < 0.6 else PAL["light"]
            d.point((sx, sy), fill=col)

    # Cool rim light on the shadow-side (lower-right) silhouette edge.
    n = len(pts)
    for i in range(n):
        x0, y0 = pts[i]
        x1, y1 = pts[(i + 1) % n]
        mx, my = (x0 + x1) / 2.0, (y0 + y1) / 2.0
        ox, oy = mx - c, my - c
        ln = math.hypot(ox, oy) or 1.0
        if (ox / ln) * 0.6 + (oy / ln) * 0.8 > 0.3:
            d.line([(x0, y0), (x1, y1)], fill=PAL["rim"], width=2)

    # Crisp dark outline last.
    d.polygon(pts, outline=PAL["outline"], width=2)
    return img


def main() -> int:
    out_dir = ROOT / "Sprites" / "meteors"
    out_dir.mkdir(parents=True, exist_ok=True)
    for i, (fname, size, frac, craters) in enumerate(SPEC):
        img = _gen(4242 + i * 97, size, frac, craters)
        path = out_dir / fname
        img.save(path, optimize=True)
        print("wrote", path, img.size, path.stat().st_size, "bytes")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())