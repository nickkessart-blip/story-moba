#!/usr/bin/env python3
"""Third polish pass: drop the shoulder-cape boards, narrow the eyes and map
them to the iris, make the scarf tail longer/tattered.
"""
from __future__ import annotations

import json
import os

PATH = os.path.join("assets_src", "models", "heroes", "kenta_parts.bbmodel")
REMOVE = {"Mantle0", "Mantle1", "Mantle2", "Cape1", "Cape2", "ShoulderDrape"}


def remove_from_outliner(items, uuids):
    keep = []
    for it in items:
        if isinstance(it, str):
            if it not in uuids:
                keep.append(it)
        elif isinstance(it, dict):
            if it.get("uuid") not in uuids:
                if isinstance(it.get("children"), list):
                    it["children"] = remove_from_outliner(it["children"], uuids)
                keep.append(it)
    return keep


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

    removed = [n for n in REMOVE if n in by_name]
    rm = {by_name[n]["uuid"] for n in removed}
    data["elements"] = [e for e in data["elements"] if e.get("uuid") not in rm]
    data["outliner"] = remove_from_outliner(data.get("outliner", []), rm)

    for name, cx, u0 in (("EyeL", -0.46, 12.0), ("EyeR", 0.46, 60.0)):
        e = by_name[name]
        set_box(e, (cx - 0.14, 2.32, 1.77), (cx + 0.14, 2.46, 1.80))
        # front face is the one at z ~1.80
        for face in e["faces"].values():
            keys = face.get("vertices", [])
            if len(keys) != 4:
                continue
            zs = [e["vertices"][k][2] for k in keys]
            if min(zs) > 1.79:
                face["uv"] = {
                    keys[0]: [u0, 224.0], keys[1]: [u0 + 28.0, 224.0],
                    keys[2]: [u0 + 28.0, 204.0], keys[3]: [u0, 204.0],
                }

    tail = by_name.get("ScarfTail")
    if tail is not None:
        # widen, lengthen and fray the hanging end
        v = tail["vertices"]
        for i in range(0, 4):
            v["v%d" % i][0] = round(v["v%d" % i][0] * 1.18, 4)
        for i in range(4, 8):
            v["v%d" % i][0] = round(v["v%d" % i][0] * 1.15, 4)
            v["v%d" % i][1] = round(v["v%d" % i][1] - 0.4, 4)
        fray = {-6.2: -8.8, -6.0: -8.1}
        for i in range(8, 12):
            v["v%d" % i][0] = round(v["v%d" % i][0] * 1.2, 4)
            v["v%d" % i][1] = round(v["v%d" % i][1] - 2.0, 4)

    with open(PATH, "w", encoding="utf-8") as f:
        json.dump(data, f, ensure_ascii=False, separators=(",", ":"))
    print("removed:", ", ".join(sorted(removed)), "| eyes narrowed, scarf tail extended")


if __name__ == "__main__":
    main()
