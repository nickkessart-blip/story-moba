"""Repaint the Quaternius Ranger atlas into Kenta's graphite/violet palette.

Green cloth -> cold graphite-indigo, leather -> worn dark brown, steel -> cool steel.
Keeps the painted shading (multiplies value instead of flat fill).
"""
from PIL import Image
import colorsys
import sys

SRC = r"assets_src/thirdparty/quaternius/outfits/T_Ranger_BaseColor.png"
DST = r"assets_src/textures/heroes/kenta_ranger_atlas.png"


def remap(px):
    r, g, b = px[0] / 255.0, px[1] / 255.0, px[2] / 255.0
    h, s, v = colorsys.rgb_to_hsv(r, g, b)
    hd = h * 360.0
    if s > 0.18 and 65.0 <= hd <= 175.0:
        # cloth: graphite with a violet cast
        if v < 0.42:
            hd2, s2, v2 = 238.0, s * 0.55, v * 1.02
        else:
            hd2, s2, v2 = 228.0, s * 0.20, v * 0.40
    elif s > 0.20 and 8.0 <= hd < 55.0:
        # leather: keep warm, darken and desaturate a little
        hd2, s2, v2 = hd, s * 0.80, v * 0.74
    elif s <= 0.18 and v > 0.35:
        # steel / highlights: cool them down
        hd2, s2, v2 = 215.0, min(1.0, s + 0.06), v * 0.92
    else:
        hd2, s2, v2 = hd, s, v
    r2, g2, b2 = colorsys.hsv_to_rgb(hd2 / 360.0, min(s2, 1.0), min(v2, 1.0))
    return (int(r2 * 255), int(g2 * 255), int(b2 * 255), px[3] if len(px) > 3 else 255)


def main():
    img = Image.open(SRC).convert("RGBA")
    img = img.resize((1024, 1024), Image.LANCZOS)
    out = Image.new("RGBA", img.size)
    src = img.load()
    dst = out.load()
    w, h = img.size
    for y in range(h):
        for x in range(w):
            dst[x, y] = remap(src[x, y])
    import os
    os.makedirs(os.path.dirname(DST), exist_ok=True)
    out.save(DST)
    print("saved", DST, out.size)

    skin_src = r"assets_src/thirdparty/quaternius/outfits/T_Regular_Male_Dark_BaseColor.png"
    skin_dst = r"assets_src/textures/heroes/kenta_skin.png"
    skin = Image.open(skin_src).convert("RGBA").resize((512, 512), Image.LANCZOS)
    skin.save(skin_dst)
    print("saved", skin_dst, skin.size)


if __name__ == "__main__":
    main()

