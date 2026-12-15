"""Emit CollisionPolygon2D polygons that match the generated enemy silhouettes.

W6 review SCENE DEFECT-4: the weaver's collision polygon was a 44x28 box over a
52x50 sprite (35 % of the visible hull un-hittable, 100 % of the wings
phantom-hit) and the tank's a 40x44 box over a 44x57 sprite (16 % phantom
corners). Both were authored by hand against the *old* art.

The polygons here are derived from the shipped alpha mask, not hand-authored:
a Moore-neighbour boundary trace, simplified with Douglas-Peucker to a small
vertex count, then mapped through the Sprite2D transform (centered, uniform
scale) into body-local space. Coverage and phantom fraction are measured by
rasterising the candidate polygon and diffing it against the alpha mask:

    coverage = |alpha & poly| / |alpha|        (want >= 0.95)
    phantom  = |poly & ~alpha| / |poly|        (want <= 0.10)

so the match is proven rather than assumed.

Usage: python tools/gen_enemy_collision.py
"""
from __future__ import annotations

import math
import pathlib
import sys

from PIL import Image, ImageDraw

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))

from gen_enemy_textures import C, SIZE, _bbox, _mask, _tank, _weaver  # noqa: E402

# (scene, art file, sprite scale authored in the .tscn)
SHIPS = (
    ("weaver_enemy.tscn", "enemyWeaver.png", 0.45),
    ("tank_enemy.tscn", "enemyTank.png", 0.68),
)

COVERAGE_MIN = 0.95
PHANTOM_MAX = 0.10
SIMPLIFY_TOL = 0.9  # px in texture space
MAX_VERTS = 26


# --------------------------------------------------------------- geometry

def trace_boundary(grid) -> list:
    """Moore-neighbour trace of the 8-connected foreground containing the
    topmost-leftmost pixel. Returns an ordered list of (x, y) pixel centres."""
    H = len(grid)
    W = len(grid[0])

    def on(x, y):
        return 0 <= x < W and 0 <= y < H and grid[y][x] == 1

    start = None
    for y in range(H):
        row = next((x for x in range(W) if grid[y][x]), None)
        if row is not None:
            start = (row, y)
            break
    if start is None:
        return []

    # Clockwise 8-neighbourhood, starting due west.
    deltas = [(-1, 0), (-1, -1), (0, -1), (1, -1), (1, 0), (1, 1), (0, 1), (-1, 1)]
    boundary = [start]
    prev = (start[0] - 1, start[1])          # guaranteed background
    cur = start
    while True:
        # Resume the clockwise scan one step past where we entered from.
        try:
            k = deltas.index((prev[0] - cur[0], prev[1] - cur[1]))
        except ValueError:
            break
        nxt = None
        for step in range(1, 9):
            cand = (cur[0] + deltas[(k + step) % 8][0], cur[1] + deltas[(k + step) % 8][1])
            if on(*cand):
                nxt = cand
                break
        if nxt is None:
            break
        prev, cur = cur, nxt
        if cur == start and len(boundary) > 2:
            break
        boundary.append(cur)
        if len(boundary) > 8 * SIZE * SIZE:
            break
    return boundary


def _perp_dist(p, a, b) -> float:
    if a == b:
        return math.hypot(p[0] - a[0], p[1] - a[1])
    dx, dy = b[0] - a[0], b[1] - a[1]
    num = abs(dy * p[0] - dx * p[1] + b[0] * a[1] - b[1] * a[0])
    return num / math.hypot(dx, dy)


def rdp(points, tol: float) -> list:
    """Douglas-Peucker on an open polyline."""
    if len(points) < 3:
        return points
    dmax, idx = 0.0, 0
    for i in range(1, len(points) - 1):
        d = _perp_dist(points[i], points[0], points[-1])
        if d > dmax:
            dmax, idx = d, i
    if dmax > tol:
        left = rdp(points[:idx + 1], tol)
        right = rdp(points[idx:], tol)
        return left[:-1] + right
    return [points[0], points[-1]]


def simplify_closed(points, tol: float) -> list:
    if len(points) < 4:
        return points
    # Split the closed loop at the two extreme points so RDP never sees a
    # degenerate first==last segment, then re-join.
    i0 = min(range(len(points)), key=lambda i: (points[i][1], points[i][0]))
    rot = points[i0:] + points[:i0]
    far = max(range(len(rot)), key=lambda i: math.hypot(rot[i][0] - rot[0][0],
                                                        rot[i][1] - rot[0][1]))
    a = rdp(rot[:far + 1], tol)
    b = rdp(rot[far:] + [rot[0]], tol)
    out = a[:-1] + b[:-1]
    return out


def decimate(points, max_verts: int) -> list:
    while len(points) > max_verts:
        # Drop the vertex that moves the outline least.
        best, bi = None, 0
        n = len(points)
        for i in range(n):
            p = points[(i - 1) % n]
            q = points[i]
            r = points[(i + 1) % n]
            d = _perp_dist(q, p, r)
            if best is None or d < best:
                best, bi = d, i
        points = points[:bi] + points[bi + 1:]
    return points


def raster(points) -> set:
    img = Image.new("L", (SIZE, SIZE), 0)
    ImageDraw.Draw(img).polygon([(x + 0.5, y + 0.5) for x, y in points], fill=255)
    px = img.load()
    return {(x, y) for y in range(SIZE) for x in range(SIZE) if px[x, y] > 127}


def main() -> int:
    art = {"enemyWeaver.png": _weaver(), "enemyTank.png": _tank()}
    bad = 0
    for tscn, png, scale in SHIPS:
        grid = _mask(art[png])
        alpha = {(x, y) for y in range(SIZE) for x in range(SIZE) if grid[y][x]}
        x0, y0, x1, y1 = _bbox(grid)
        poly_pts = decimate(simplify_closed(trace_boundary(grid), SIMPLIFY_TOL), MAX_VERTS)
        poly = raster(poly_pts)
        inter = len(poly & alpha)
        cov = inter / float(len(alpha))
        phan = (len(poly) - inter) / float(len(poly)) if poly else 1.0
        local = [((px - C) * scale, (py - C) * scale) for px, py in poly_pts]
        ok = cov >= COVERAGE_MIN and phan <= PHANTOM_MAX
        print("### %s  sprite scale %.2f  verts=%d  %s"
              % (tscn, scale, len(local), "OK" if ok else "OUT OF TOLERANCE"))
        print("    coverage=%.3f (min %.2f)  phantom=%.3f (max %.2f)  "
              "poly/visible area=%.3f  visible bbox %.1fx%.1f px"
              % (cov, COVERAGE_MIN, phan, PHANTOM_MAX,
                 len(poly) / float(len(alpha)),
                 (x1 - x0 + 1) * scale, (y1 - y0 + 1) * scale))
        if not ok:
            bad += 1
        print("    polygon = PackedVector2Array(%s)"
              % ", ".join("%.3f, %.3f" % (x, y) for x, y in local))
        print()
    return 1 if bad else 0


if __name__ == "__main__":
    raise SystemExit(main())
