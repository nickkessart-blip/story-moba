#!/usr/bin/env python3
"""Final face pass: eye/brow proportions, cleaner mask edge, longer fringe."""
from __future__ import annotations

import json
import math
import os

PATH = os.path.join("assets_src", "models", "heroes", "kenta_parts.bbmodel")


def set_box(e, mn, mx):
    x0, y0, z0 = mn
    x1, y1, z1 = mx
    vals = [
        [x0, y0, z0], [x1, y0, z0], [x1, y1, z0], [x0, y1, z0],
        [x0, y0, z1], [x1, y0, z1], [x1, y1, z1], [x0, y1, z1],
    ]
    e["vertices"] = {"v%d" % i: [round(c, 4) for c in v] for i, v in enumerate(vals)}


def main():
    with open(PATH, encoding="utf-8") as f:
        data = json.load(f)
    by_name = {e.get("name"): e for e in data["elements"]}

    for name, cx in (("EyeL", -0.45), ("EyeR", 0.45)):
        if name in by_name:
            set_box(by_name[name], (cx - 0.16, 2.31, 1.77), (cx + 0.16, 2.47, 1.80))
    for name, cx in (("BrowL", -0.47), ("BrowR", 0.47)):
        if name in by_name:
            set_box(by_name[name], (cx - 0.26, 2.535, 1.765), (cx + 0.26, 2.605, 1.825))

    for e in data["elements"]:
        name = e.get("name", "")
        if name.startswith("Mask") and name not in ("MaskKnot", "MaskTailA", "MaskTailB"):
            ang = float(e.get("rotation", [0, 0, 0])[1])
            a = math.radians(ang)
            r = 1.46
            cx, cz = math.sin(a) * r, math.cos(a) * r + 0.04
            e["origin"] = [round(cx, 4), round(25.97, 4), round(cz, 4)]
            set_box(e, (-0.68, -0.50, -0.05), (0.68, 0.50, 0.05))

    for e in data["elements"]:
        name = e.get("name", "")
        if name.startswith("Fringe"):
            for k, v in e["vertices"].items():
                v[0] = round(v[0] * 1.15, 4)
                if k == "v4":
                    v[1] = round(v[1] - 0.15, 4)
                    v[2] = round(v[2] + 0.10, 4)

    with open(PATH, "w", encoding="utf-8") as f:
        json.dump(data, f, ensure_ascii=False, separators=(",", ":"))
    print("face pass applied")


if __name__ == "__main__":
    main()
