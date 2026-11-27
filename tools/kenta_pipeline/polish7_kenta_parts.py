#!/usr/bin/env python3
"""Seventh polish: replace the open sleeve-cap rings with solid short sleeves
(closed lofts) so no skin cap shows through at the shoulder.
"""
from __future__ import annotations

import json
import math
import os
import uuid

PATH = os.path.join("assets_src", "models", "heroes", "kenta_parts.bbmodel")
JACKET = (192, 0, 128, 128)
OX = [-0.55, 0.55, 1.0, 1.0, 0.55, -0.55, -1.0, -1.0]
OZ = [-1.0, -1.0, -0.55, 0.55, 1.0, 1.0, 0.55, -0.55]


def patch_uv(region, fi, n):
    x, y, w, h = region
    s = min(w, h) * 0.62
    u0 = x + 3 + (fi * 37) % max(1, int(w - s - 6))
    v0 = y + 3 + (fi * 61) % max(1, int(h - s - 6))
    c = [(u0, v0 + s), (u0 + s, v0 + s), (u0 + s, v0), (u0, v0), (u0, v0 + s)]
    return [list(p) for p in c[:n]]


def make_sleeve(name, sx):
    rings = [(-0.95, 1.22, 1.34), (-0.25, 1.18, 1.30), (0.30, 0.86, 1.02), (0.58, 0.46, 0.62)]
    verts = {}
    for r, (y, w, d) in enumerate(rings):
        for k in range(8):
            verts["v%d" % (r * 8 + k)] = [round(w * OX[k], 4), y, round(d * OZ[k], 4)]
    quads = []
    for b in range(len(rings) - 1):
        for i in range(8):
            a = b * 8 + i
            bb = b * 8 + (i + 1) % 8
            c = (b + 1) * 8 + (i + 1) % 8
            d = b * 8 + i + 8
            quads.append([a, d, c, bb])
    for i in range(1, 7):
        quads.append([0, i, i + 1])
    top = (len(rings) - 1) * 8
    for i in range(1, 7):
        quads.append([top, top + i + 1, top + i])
    out = {}
    for fi, idx in enumerate(quads):
        out["f%d" % fi] = {
            "vertices": ["v%d" % k for k in idx],
            "uv": {("v%d" % k): uv for k, uv in zip(idx, patch_uv(JACKET, fi, 3 if len(idx) == 3 else 4))},
            "texture": 0,
        }
    return {
        "name": name, "type": "mesh", "uuid": str(uuid.uuid4()), "box_uv": False,
        "rescale": False, "locked": False, "render_order": "default",
        "allow_mirror_modeling": True, "origin": [sx, 23.52, 0], "rotation": [0, 0, 0],
        "vertices": verts, "faces": out, "texture": 0,
    }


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


def add_child(group_uuid, items, child_uuids):
    for it in items:
        if isinstance(it, dict):
            if it.get("uuid") == group_uuid:
                it.setdefault("children", []).extend(child_uuids)
                return True
            if isinstance(it.get("children"), list) and add_child(group_uuid, it["children"], child_uuids):
                return True
    return False


def main():
    with open(PATH, encoding="utf-8") as f:
        data = json.load(f)
    by_name = {e.get("name"): e for e in data["elements"]}
    groups = {g["name"]: g for g in data["groups"]}

    old = {n for n in ("SleeveCapR", "SleeveCapL") if n in by_name}
    old_uuid = {by_name[n]["uuid"] for n in old}
    data["elements"] = [e for e in data["elements"] if e.get("uuid") not in old_uuid]
    data["outliner"] = remove_from_outliner(data.get("outliner", []), old_uuid)

    for s, side in (("R", 1), ("L", -1)):
        nm = "SleeveShort" + s
        if nm in by_name:
            continue
        e = make_sleeve(nm, side * 4.8)
        data["elements"].append(e)
        add_child(groups["Arm" + s]["uuid"], data["outliner"], [e["uuid"]])

    with open(PATH, "w", encoding="utf-8") as f:
        json.dump(data, f, ensure_ascii=False, separators=(",", ":"))
    print("solid short sleeves added; removed", sorted(old))


if __name__ == "__main__":
    main()
