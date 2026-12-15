"""Generate the two new W6 enemy silhouettes (self-authored, CC0).

The base repo only shipped one enemy PNG (Kenney enemyBlack1.png), so every
wave looked identical. The W6 wave director needs structurally different
hostiles -- a fast swept-wing weaver and a slow armoured hulk -- and the
cheapest way to get genuinely different *silhouettes* (not recolours) without
adding third-party bytes is to draw them here. 64x64 RGBA, ~1 KB each, drawn
facing up (-Y) so the scenes need no sprite rotation.

Usage: python tools/gen_enemy_textures.py
Output: Sprites/enemies/enemyWeaver.png, Sprites/enemies/enemyTank.png
"""
import pathlib

from PIL import Image, ImageDraw

ROOT = pathlib.Path(__file__).resolve().parent.parent
SIZE = 64
C = SIZE // 2

# (outline, hull, panel, trim)
WEAVER = ((8, 26, 30, 255), (46, 168, 160, 255), (28, 112, 112, 255), (222, 255, 240, 255))
TANK = ((16, 18, 26, 255), (104, 110, 128, 255), (66, 72, 88, 255), (236, 148, 60, 255))

WEAVER_BODY = [(C, 4), (C + 7, 22), (C + 11, 34), (C + 26, 46), (C + 24, 54),
               (C + 9, 48), (C + 5, 58), (C, 54), (C - 5, 58), (C - 9, 48),
               (C - 24, 54), (C - 26, 46), (C - 11, 34), (C - 7, 22)]
TANK_BODY = [(C, 3), (C + 14, 12), (C + 24, 30), (C + 20, 52), (C + 8, 60),
             (C - 8, 60), (C - 20, 52), (C - 24, 30), (C - 14, 12)]


def _ship(body, outline, hull, panel, trim, pods):
    img = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.polygon(body, fill=hull, outline=outline, width=2)
    # Centre spine + engine block read as "armour plating" at 40px on screen.
    d.polygon([(C - 4, 14), (C + 4, 14), (C + 6, 40), (C - 6, 40)], fill=panel)
    for sx in (-1, 1):
        px = C + sx * pods[0]
        d.rounded_rectangle([px - 5, pods[1] - 9, px + 5, pods[1] + 9],
                            radius=4, fill=panel, outline=outline, width=2)
        d.rectangle([px - 3, pods[1] + 5, px + 3, pods[1] + 10], fill=trim)
    # Cockpit near the nose.
    d.ellipse([C - 5, 18, C + 5, 30], fill=trim, outline=outline, width=1)
    return img


def main() -> None:
    out_dir = ROOT / "Sprites" / "enemies"
    out_dir.mkdir(parents=True, exist_ok=True)
    weaver = _ship(WEAVER_BODY, *WEAVER, pods=(17, 44))
    weaver_path = out_dir / "enemyWeaver.png"
    weaver.save(weaver_path, optimize=True)
    print("wrote", weaver_path, weaver.size)

    tank = _ship(TANK_BODY, *TANK, pods=(19, 34))
    tank_path = out_dir / "enemyTank.png"
    tank.save(tank_path, optimize=True)
    print("wrote", tank_path, tank.size)


if __name__ == "__main__":
    main()
