"""Repaint Quaternius outfit atlases into project hero palettes.

Usage: python tools/quaternius/repaint_outfits.py
Keeps painted shading: shifts hue/saturation/value ranges, no flat fills.
"""
from PIL import Image
import colorsys
import os

SRC_RANGER = r"assets_src/thirdparty/quaternius/outfits/T_Ranger_BaseColor.png"
SRC_PEASANT = r"assets_src/thirdparty/quaternius/outfits/T_Peasant_BaseColor.png"
SRC_MALE_SKIN = r"assets_src/thirdparty/quaternius/outfits/T_Regular_Male_Dark_BaseColor.png"
SRC_FEMALE_SKIN = r"assets_src/thirdparty/quaternius/outfits/T_Regular_Female_Dark_BaseColor.png"
OUT = r"assets_src/textures/heroes"

# cloth_h, cloth_s, cloth_v; leather_h, leather_s, leather_v
PALETTES = {
    "kenta": (228.0, 0.28, 0.62, 30.0, 0.80, 0.74),
    "rin": (355.0, 0.70, 1.50, 28.0, 0.70, 0.55),
    "mira": (48.0, 0.22, 3.20, 32.0, 0.50, 0.90),
    "grom": (210.0, 0.10, 0.55, 22.0, 0.75, 0.50),
    "ten": (270.0, 0.35, 0.30, 24.0, 0.70, 0.40),
}


def remap_px(px, pal):
    ch, cs, cv, lh, ls, lv = pal
    r, g, b = px[0] / 255.0, px[1] / 255.0, px[2] / 255.0
    h, s, v = colorsys.rgb_to_hsv(r, g, b)
    hd = h * 360.0
    if s > 0.18 and 65.0 <= hd <= 175.0:
        hd2, s2, v2 = ch, s * cs, v * cv
    elif s > 0.20 and 8.0 <= hd < 55.0:
        hd2, s2, v2 = lh, s * ls, v * lv
    elif s <= 0.18 and v > 0.35:
        hd2, s2, v2 = 215.0, min(1.0, s + 0.06), v * 0.92
    else:
        hd2, s2, v2 = hd, s, v
    r2, g2, b2 = colorsys.hsv_to_rgb(hd2 / 360.0, min(s2, 1.0), min(v2, 1.0))
    return (int(r2 * 255), int(g2 * 255), int(b2 * 255), px[3] if len(px) > 3 else 255)


def repaint(src, dst, pal):
    img = Image.open(src).convert("RGBA").resize((1024, 1024), Image.LANCZOS)
    out = Image.new("RGBA", img.size)
    s, d = img.load(), out.load()
    for y in range(img.height):
        for x in range(img.width):
            d[x, y] = remap_px(s[x, y], pal)
    os.makedirs(os.path.dirname(dst), exist_ok=True)
    out.save(dst)
    print("saved", dst)


def skin(src, dst):
    img = Image.open(src).convert("RGBA").resize((512, 512), Image.LANCZOS)
    img.save(dst)
    print("saved", dst)


if __name__ == "__main__":
    for src in (SRC_RANGER, SRC_PEASANT):
        if not os.path.exists(src):
            print("missing source texture:", src)
            print("extract T_Ranger_BaseColor.png / T_Peasant_BaseColor.png from the outfit pack first")
            raise SystemExit(1)
    repaint(SRC_RANGER, os.path.join(OUT, "kenta_ranger_atlas.png"), PALETTES["kenta"])
    repaint(SRC_RANGER, os.path.join(OUT, "ten_ranger_atlas.png"), PALETTES["ten"])
    repaint(SRC_RANGER, os.path.join(OUT, "rin_ranger_atlas.png"), PALETTES["rin"])
    repaint(SRC_RANGER, os.path.join(OUT, "mira_ranger_atlas.png"), PALETTES["mira"])
    repaint(SRC_RANGER, os.path.join(OUT, "grom_ranger_atlas.png"), PALETTES["grom"])
    repaint(SRC_PEASANT, os.path.join(OUT, "kenta_peasant_atlas.png"), PALETTES["kenta"])
    repaint(SRC_PEASANT, os.path.join(OUT, "ten_peasant_atlas.png"), PALETTES["ten"])
    repaint(SRC_PEASANT, os.path.join(OUT, "rin_peasant_atlas.png"), PALETTES["rin"])
    repaint(SRC_PEASANT, os.path.join(OUT, "mira_peasant_atlas.png"), PALETTES["mira"])
    repaint(SRC_PEASANT, os.path.join(OUT, "grom_peasant_atlas.png"), PALETTES["grom"])
    for src, dst_name in [
        (SRC_MALE_SKIN, "kenta_skin.png"),
        (SRC_FEMALE_SKIN, "female_skin.png"),
    ]:
        if os.path.exists(src):
            skin(src, os.path.join(OUT, dst_name))
        else:
            print("skip missing source:", src)
