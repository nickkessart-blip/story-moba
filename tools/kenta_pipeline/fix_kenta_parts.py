#!/usr/bin/env python3
"""Repair thin tapered plates and kunai blades in kenta_parts.bbmodel.

The generic strip auto-orient flipped side faces on very thin tapered plates
(ChestV, LapelL/R) and the old kunai blade was not a closed surface. Rebuild
them with explicit, consistent winding; no other nodes are touched.
"""
from __future__ import annotations

import json
import math
import os

PATH = os.path.join("assets_src", "models", "heroes", "kenta_parts.bbmodel")
REG = {
    "skin": (0, 0, 96, 96), "mask": (96, 0, 96, 96), "jacket": (192, 0, 128, 128),
    "shirt": (320, 0, 96, 64), "hakama": (416, 0, 96, 96), "leather": (0, 96, 96, 96),
    "steel": (96, 96, 96, 96), "hair": (192, 128, 128, 96), "scarf": (320, 64, 96, 96),
    "wrap": (416, 96, 96, 96), "eye": (0, 192, 96, 40), "dark": (96, 192, 96, 64),
    "brass": (192, 224, 64, 64), "handle": (256, 192, 96, 64), "trim": (352, 192, 64, 64),
    "sole": (416, 192, 96, 64), "blade": (448, 256, 64, 256),
}


def patch_uv(mat, fi, n):
    x, y, w, h = REG[mat]
    s = min(w, h) * 0.62
    u0 = x + 3 + (fi * 37) % max(1, int(w - s - 6))
    v0 = y + 3 + (fi * 61) % max(1, int(h - s - 6))
    c = [(u0, v0 + s), (u0 + s, v0 + s), (u0 + s, v0), (u0, v0), (u0, v0 + s)]
    return [list(p) for p in c[:n]]


def plate_faces(n_sections, mat):
    """Closed vertical plate: sections top->bottom, 4 verts each.

    Side quads keep the [upper_i, upper_next, lower_next, lower_i] order.
    Top cap is reversed so both caps point outward.
    """
    faces = []
    fi = 0
    for b in range(n_sections - 1):
        for i in range(4):
            a = b * 4 + i
            bb = b * 4 + (i + 1) % 4
            c = (b + 1) * 4 + (i + 1) % 4
            d = (b + 1) * 4 + i
            faces.append(([a, bb, c, d], mat, patch_uv(mat, fi, 4)))
            fi += 1
    faces.append(([3, 2, 1, 0], mat, patch_uv(mat, fi, 4)))
    t = (n_sections - 1) * 4
    faces.append(([t, t + 1, t + 2, t + 3], mat, patch_uv(mat, fi + 1, 4)))
    return faces


def set_faces(element, faces):
    out = {}
    for i, (idx, mat, uv) in enumerate(faces):
        out["f%d" % i] = {"vertices": ["v%d" % k for k in idx], "uv": uv, "texture": 0}
    element["faces"] = out


def main():
    with open(PATH, encoding="utf-8") as f:
        data = json.load(f)
    by_name = {e.get("name"): e for e in data["elements"]}
    fixed = []
    for name, mat in (("ChestV", "shirt"), ("LapelL", "trim"), ("LapelR", "jacket")):
        e = by_name[name]
        n = len(e["vertices"]) // 4
        set_faces(e, plate_faces(n, mat))
        fixed.append(name)

    # Kunai blades: closed 4-gon tapered blade with a near-point tip.
    blade_sections = [
        (0.32, 0.045, 0.15),
        (-1.45, 0.035, 0.2),
        (-2.55, 0.025, 0.13),
        (-2.78, 0.006, 0.015),
    ]
    for name in ("KunaiABlade", "KunaiBBlade"):
        e = by_name[name]
        verts = {}
        for s, (y, hx, hz) in enumerate(blade_sections):
            verts["v%d" % (s * 4 + 0)] = [-hx, y, -hz]
            verts["v%d" % (s * 4 + 1)] = [hx, y, -hz]
            verts["v%d" % (s * 4 + 2)] = [hx, y, hz]
            verts["v%d" % (s * 4 + 3)] = [-hx, y, hz]
        e["vertices"] = verts
        set_faces(e, plate_faces(len(blade_sections), "steel"))
        fixed.append(name)

    with open(PATH, "w", encoding="utf-8") as f:
        json.dump(data, f, ensure_ascii=False, separators=(",", ":"))
    print("fixed:", ", ".join(fixed))


if __name__ == "__main__":
    main()
