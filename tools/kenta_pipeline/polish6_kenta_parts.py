#!/usr/bin/env python3
"""Sixth polish: make the short back cape read as a scarf cape (ochre, longer,
ragged) and set explicit cape section heights.
"""
from __future__ import annotations

import json
import os

PATH = os.path.join("assets_src", "models", "heroes", "kenta_parts.bbmodel")
SCARF = (320, 64, 96, 96)
BOTTOM = {"CapeL": -5.1, "CapeC": -4.2, "CapeR": -4.8}


def patch_uv(region, fi, n):
    x, y, w, h = region
    s = min(w, h) * 0.62
    u0 = x + 3 + (fi * 37) % max(1, int(w - s - 6))
    v0 = y + 3 + (fi * 61) % max(1, int(h - s - 6))
    c = [(u0, v0 + s), (u0 + s, v0 + s), (u0 + s, v0), (u0, v0), (u0, v0 + s)]
    return [list(p) for p in c[:n]]


def main():
    with open(PATH, encoding="utf-8") as f:
        data = json.load(f)
    for e in data["elements"]:
        name = e.get("name", "")
        if name not in BOTTOM:
            continue
        for i, face in enumerate(e["faces"].values()):
            keys = face["vertices"]
            face["uv"] = {k: uv for k, uv in zip(keys, patch_uv(SCARF, i, len(keys)))}
        v = e["vertices"]
        # three sections, 4 verts each: top / middle / ragged bottom
        for i in range(4):
            v["v%d" % i][0] = round(v["v%d" % i][0] * 1.1, 4)
            v["v%d" % i][1] = 0.7
            v["v%d" % i][2] = -0.30
            v["v%d" % (4 + i)][0] = round(v["v%d" % (4 + i)][0] * 1.1, 4)
            v["v%d" % (4 + i)][1] = -1.7
            v["v%d" % (4 + i)][2] = -0.58
            v["v%d" % (8 + i)][0] = round(v["v%d" % (8 + i)][0] * 1.1, 4)
            v["v%d" % (8 + i)][1] = BOTTOM[name] - (0.35 if i in (0, 3) else 0.0)
            v["v%d" % (8 + i)][2] = -0.90
    with open(PATH, "w", encoding="utf-8") as f:
        json.dump(data, f, ensure_ascii=False, separators=(",", ":"))
    print("cape recolored/lengthened")


if __name__ == "__main__":
    main()
