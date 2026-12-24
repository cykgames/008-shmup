"""Generate the two new W6 enemy silhouettes (self-authored, CC0).

The base repo only shipped one enemy PNG (Kenney enemyBlack1.png), so every
wave looked identical. The W6 wave director needs structurally different
hostiles -- a fast swept-wing weaver and a slow armoured hulk.

W6 review SCENE DEFECT-2 / DEFECT-4 / DEFECT-8 said the first attempt failed
at that job: weaver vs tank alpha-mask IoU was 0.552 (the generator drew both
from the same 14-point hull and only moved the pods and swapped the palette),
and the same root cause made the weaver's collision polygon a 44x28 box over a
52x50 sprite (35 % of the visible hull un-hittable, 100 % of the wings
phantom-hit) and the tank's a 40x44 box over a 44x57 sprite (16 % phantom
corners).

This rewrite draws the two families from *different* geometry -- a thin wide
swept dart (fill ratio ~0.28) versus a stubby armoured hexagon (fill ratio
~0.71) -- and the script then measures the result and refuses to write the PNGs
unless the silhouettes are provably distinct:

  * centroid-aligned alpha-mask IoU  < SILHOUETTE_IOU_MAX
  * alpha fill ratios differ by      > FILL_RATIO_DELTA_MIN
  * bounding-box aspect ratios differ by > ASPECT_DELTA_MIN

The same three numbers are asserted by tools/w6_polish_test.gd against the
shipped PNGs, so neither the art nor the generator can regress silently.

Usage: python tools/gen_enemy_textures.py
Output: Sprites/enemies/enemyWeaver.png, Sprites/enemies/enemyTank.png
"""
from __future__ import annotations

import pathlib

from PIL import Image, ImageDraw

ROOT = pathlib.Path(__file__).resolve().parent.parent
SIZE = 64
C = SIZE // 2

SILHOUETTE_IOU_MAX = 0.40
FILL_RATIO_DELTA_MIN = 0.20
ASPECT_DELTA_MIN = 0.25

# (outline, hull, panel, trim)
WEAVER = ((6, 22, 26, 255), (38, 176, 168, 255), (18, 96, 100, 255), (214, 255, 244, 255))
TANK = ((14, 15, 22, 255), (112, 116, 134, 255), (62, 66, 82, 255), (240, 150, 48, 255))

# Thin swept-wing interceptor: a WIDE, FLAT arrow (61 x 37, aspect ~1.65, fill
# ~0.31). Long spars, pinched waist, needle nose.
WEAVER_BODY = [(C, 12), (C + 5, 24), (C + 30, 38), (C + 20, 34), (C + 6, 30),
               (C + 5, 48), (C, 42), (C - 5, 48), (C - 6, 30), (C - 20, 34),
               (C - 30, 38), (C - 5, 24)]

# Stubby armoured hulk: a TALL, NARROW column (41 x 56, aspect ~0.73, fill
# ~0.75). Blunt front, slab shoulders, no spars, no fins, no tail. Deliberately
# the orthogonal extreme of the weaver: centroid-aligned IoU of two blobs with
# the same aspect ratio cannot go below ~0.5 no matter how the interiors
# differ, which is exactly why the first attempt stuck at 0.552.
TANK_BODY = [(C, 3), (C + 14, 10), (C + 20, 26), (C + 18, 44), (C + 12, 58),
             (C - 12, 58), (C - 18, 44), (C - 20, 26), (C - 14, 10)]


def _shade(x: int, y: int, pal: tuple) -> tuple:
    """VFX2: 3-tone hull shading (light from upper-left) so the flat hull
    colour reads as lit metal. `pal` = (dark, mid, light) RGB triples."""
    t = ((C - x) * 0.6 + (C - y) * 0.8) / 30.0
    t = max(-1.0, min(1.0, t))
    if t > 0.35:
        return pal[2] + (255,)
    if t > -0.25:
        return pal[1] + (255,)
    return pal[0] + (255,)


def _shaded_hull(body: list, hull: tuple, pal: tuple) -> Image.Image:
    """Hull polygon filled with per-pixel 3-tone shading instead of flat fill."""
    img = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    mask = Image.new("L", (SIZE, SIZE), 0)
    ImageDraw.Draw(mask).polygon(body, fill=255)
    mp = mask.load()
    px = img.load()
    for y in range(SIZE):
        for x in range(SIZE):
            if mp[x, y]:
                px[x, y] = _shade(x, y, pal)
    return img


def _weaver() -> Image.Image:
    """Fast swept-wing interceptor: long thin spars, pinched waist, twin
    outboard pods hanging off the trailing wing edges, needle nose."""
    outline, hull, panel, trim = WEAVER
    # VFX2: shaded hull (3-tone teal) replaces the flat fill; geometry and
    # palette anchors unchanged so the silhouette gates still pass.
    img = _shaded_hull(WEAVER_BODY, hull, ((18, 96, 100), (38, 176, 168), (120, 230, 220)))
    d = ImageDraw.Draw(img)
    d.polygon(WEAVER_BODY, outline=outline, width=2)
    # Wing slats: thin dark stripes running out along each spar. This is what
    # makes the sprite read as "wings" rather than as a fat hull at 40 px.
    for sx in (-1, 1):
        d.line([(C + sx * 6, 26), (C + sx * 27, 37)], fill=panel, width=3)
        d.line([(C + sx * 8, 30), (C + sx * 18, 34)], fill=panel, width=2)
        # Outboard pod under the trailing edge, exhaust facing back.
        px = C + sx * 22
        d.rounded_rectangle([px - 4, 32, px + 4, 41], radius=3,
                            fill=panel, outline=outline, width=2)
        d.rectangle([px - 2, 38, px + 2, 42], fill=trim)
    # Needle cockpit: a tall narrow slit, not a round canopy.
    d.polygon([(C, 13), (C + 3, 26), (C, 40), (C - 3, 26)], fill=trim,
              outline=outline, width=1)
    return img


def _tank() -> Image.Image:
    """Slow armoured hulk: blunt hexagonal torso, two slab shoulder plates,
    a 2x2 bolt grid and a wide sensor bar. No spars, no fins, no tail -- the
    silhouette shares no extremity with the weaver."""
    outline, hull, panel, trim = TANK
    # VFX2: shaded hull (3-tone gunmetal) replaces the flat fill.
    img = _shaded_hull(TANK_BODY, hull, ((62, 66, 82), (112, 116, 134), (168, 172, 190)))
    d = ImageDraw.Draw(img)
    d.polygon(TANK_BODY, outline=outline, width=2)
    # Shoulder slabs sticking out past the torso on the upper half only, so
    # the top is broader than the bottom (the weaver is the other way round).
    for sx in (-1, 1):
        x0 = C + sx * 17
        d.rounded_rectangle([min(x0 - 6, x0 + 6), 14, max(x0 - 6, x0 + 6), 30],
                            radius=4, fill=panel, outline=outline, width=2)
        d.rectangle([x0 - 4, 26, x0 + 4, 30], fill=outline)
    # Armour banding across the torso.
    for y in (34, 42, 50):
        d.line([(C - 16, y), (C + 16, y)], fill=panel, width=2)
    # 2x2 bolt grid -- reads as "heavy" and has no counterpart on the weaver.
    for sx in (-1, 1):
        for sy in (-1, 1):
            px, py = C + sx * 8, C + sy * 10 + 4
            d.ellipse([px - 4, py - 4, px + 4, py + 4], fill=panel,
                      outline=outline, width=2)
    # Wide horizontal sensor bar instead of a canopy.
    d.rounded_rectangle([C - 10, 8, C + 10, 15], radius=3, fill=trim,
                        outline=outline, width=1)
    return img


# ---------------------------------------------------------------- measurement

def _mask(img: Image.Image) -> list[list[int]]:
    px = img.convert("RGBA").load()
    return [[1 if px[x, y][3] > 32 else 0 for x in range(SIZE)] for y in range(SIZE)]


def _bbox(mask) -> tuple[int, int, int, int]:
    xs = [x for row in range(SIZE) for x in range(SIZE) if mask[row][x]]
    ys = [y for y in range(SIZE) for x in range(SIZE) if mask[y][x]]
    return min(xs), min(ys), max(xs), max(ys)


def _centroid(mask) -> tuple[float, float]:
    sx = sy = n = 0
    for y in range(SIZE):
        for x in range(SIZE):
            if mask[y][x]:
                sx += x
                sy += y
                n += 1
    return sx / n, sy / n


def _aligned(mask, cx: float, cy: float) -> set[tuple[int, int]]:
    """Pixels translated so the centroid sits at the canvas centre."""
    dx = int(round(C - cx))
    dy = int(round(C - cy))
    return {(x + dx, y + dy) for y in range(SIZE) for x in range(SIZE) if mask[y][x]}


def compare(a: Image.Image, b: Image.Image) -> dict:
    ma, mb = _mask(a), _mask(b)
    sa, sb = _aligned(ma, *_centroid(ma)), _aligned(mb, *_centroid(mb))
    inter = len(sa & sb)
    union = len(sa | sb)
    stats = {}
    for name, m in (("weaver", ma), ("tank", mb)):
        x0, y0, x1, y1 = _bbox(m)
        w, h = x1 - x0 + 1, y1 - y0 + 1
        area = sum(sum(row) for row in m)
        stats[name] = {
            "bbox": (w, h),
            "aspect": w / h,
            "fill": area / float(w * h),
            "area": area,
        }
    return {
        "iou": inter / float(union),
        "fill_delta": abs(stats["weaver"]["fill"] - stats["tank"]["fill"]),
        "aspect_delta": abs(stats["weaver"]["aspect"] - stats["tank"]["aspect"]),
        "stats": stats,
    }


def main() -> int:
    out_dir = ROOT / "Sprites" / "enemies"
    out_dir.mkdir(parents=True, exist_ok=True)
    weaver = _weaver()
    tank = _tank()

    rep = compare(weaver, tank)
    for name, s in rep["stats"].items():
        print("%-7s bbox=%dx%d aspect=%.3f fill=%.3f area=%d"
              % (name, s["bbox"][0], s["bbox"][1], s["aspect"], s["fill"], s["area"]))
    print("silhouette iou=%.3f (max %.2f)  fill_delta=%.3f (min %.2f)  "
          "aspect_delta=%.3f (min %.2f)"
          % (rep["iou"], SILHOUETTE_IOU_MAX, rep["fill_delta"], FILL_RATIO_DELTA_MIN,
             rep["aspect_delta"], ASPECT_DELTA_MIN))

    if rep["iou"] >= SILHOUETTE_IOU_MAX:
        print("REFUSING TO WRITE: silhouettes too similar")
        return 1
    if rep["fill_delta"] < FILL_RATIO_DELTA_MIN:
        print("REFUSING TO WRITE: fill ratios too close")
        return 1
    if rep["aspect_delta"] < ASPECT_DELTA_MIN:
        print("REFUSING TO WRITE: aspect ratios too close")
        return 1

    for img, fname in ((weaver, "enemyWeaver.png"), (tank, "enemyTank.png")):
        path = out_dir / fname
        img.save(path, optimize=True)
        print("wrote", path, img.size, path.stat().st_size, "bytes")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
