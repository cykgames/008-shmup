"""Generate a high-contrast player bullet texture (self-authored, CC0).

The upstream Kenney laserRed01.png is a 9x54 thin red line that disappears
against the dark purple space background on a 1080p phone. This writes a
24x120 vertical capsule: white-hot core, bright yellow body, soft warm glow
falloff. At the scene's 0.4 sprite scale it renders ~14px wide on a 1080-wide
screen (vs ~5px before) with an additive-friendly halo.

Usage: python tools/gen_bullet_texture.py
Output: Sprites/laserBright01.png
"""
import math
import pathlib

from PIL import Image

ROOT = pathlib.Path(__file__).resolve().parent.parent
W, H = 24, 120
HALF = W / 2.0
Y0, Y1 = 12.0, H - 12.0  # capsule spine endpoints


def sample(x: int, y: int):
    dx = abs(x + 0.5 - HALF)
    dy = 0.0
    if y + 0.5 < Y0:
        dy = Y0 - (y + 0.5)
    elif y + 0.5 > Y1:
        dy = (y + 0.5) - Y1
    r = math.hypot(dx, dy)
    if r <= 4.0:
        return (255, 255, 255, 255)          # white-hot core
    if r <= 7.0:
        return (255, 232, 90, 255)           # bright yellow body
    if r >= HALF:
        return (255, 180, 40, 0)             # outside glow
    t = (r - 7.0) / (HALF - 7.0)             # 0..1 glow falloff
    a = int(255 * (1.0 - t) ** 1.6)
    return (255, 190, 50, a)


def main() -> None:
    img = Image.new("RGBA", (W, H))
    px = img.load()
    for y in range(H):
        for x in range(W):
            px[x, y] = sample(x, y)
    out = ROOT / "Sprites" / "laserBright01.png"
    img.save(out)
    print("wrote", out, img.size)


if __name__ == "__main__":
    main()
