#!/usr/bin/env python3
"""Fourth polish: rounded/tapered upper arms, a narrow back cape, scarf knot
on the chest. Adds three cape elements to the CloakPivot group.
"""
from __future__ import annotations

import json
import math
import os
import uuid

PATH = os.path.join("assets_src", "models", "heroes", "kenta_parts.bbmodel")
REG = {
    "jacket": (192, 0, 128, 128), "scarf": (320, 64, 96, 96), "trim": (352, 192, 64, 64),
}
OX = [-0.55, 0.55, 1.0, 1.0, 0.55, -0.55, -1.0, -1.0]
OZ = [-1.0, -1.0, -0.55, 0.55, 1.0, 1.0, 0.55, -0.55]


def patch_uv(mat, fi, n):
    x, y, w, h = REG[mat]
    s = min(w, h) * 0.62
    u0 = x + 3 + (fi * 37) % max(1, int(w - s - 6))
    v0 = y + 3 + (fi * 61) % max(1, int(h - s - 6))
    c = [(u0, v0 + s), (u0 + s, v0 + s), (u0 + s, v0), (u0, v0), (u0, v0 + s)]
    return [list(p) for p in c[:n]]


def faces_from_quads(quads, mat):
    out = {}
    for i, idx in enumerate(quads):
        out["f%d" % i] = {
            "vertices": ["v%d" % k for k in idx],
            "uv": {("v%d" % k): uv for k, uv in zip(idx, patch_uv(mat, i, len(idx)))},
            "texture": 0,
        }
    return out


def loft_arm(e, side):
    sx = side * 4.8
    rings = [  # (y, half_width, half_depth), ascending
        (-4.45, 0.70, 0.80),
        (-3.0, 0.82, 0.95),
        (-1.3, 1.00, 1.16),
        (0.10, 1.12, 1.30),
        (0.35, 0.72, 0.90),
    ]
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
    e["origin"] = [sx, 23.52, 0]
    e["vertices"] = verts
    e["faces"] = faces_from_quads(quads, "jacket")


def strip_element(name, sections, mat, group_uuid):
    """sections: (x,y,z,half_width,half_thickness), top->bottom."""
    verts, quads = {}, []
    for s, (x, y, z, w, t) in enumerate(sections):
        verts["v%d" % (s * 4 + 0)] = [round(x - w, 4), y, round(z - t, 4)]
        verts["v%d" % (s * 4 + 1)] = [round(x + w, 4), y, round(z - t, 4)]
        verts["v%d" % (s * 4 + 2)] = [round(x + w, 4), y, round(z + t, 4)]
        verts["v%d" % (s * 4 + 3)] = [round(x - w, 4), y, round(z + t, 4)]
    for b in range(len(sections) - 1):
        for i in range(4):
            a = b * 4 + i
            bb = b * 4 + (i + 1) % 4
            c = (b + 1) * 4 + (i + 1) % 4
            d = b * 4 + i + 4
            quads.append([a, bb, c, d])
    quads.append([3, 2, 1, 0])
    t = (len(sections) - 1) * 4
    quads.append([t, t + 1, t + 2, t + 3])
    e = {
        "name": name, "type": "mesh", "uuid": str(uuid.uuid4()),
        "box_uv": False, "rescale": False, "locked": False, "render_order": "default",
        "allow_mirror_modeling": True, "origin": [0, 22.72, -2.24], "rotation": [0, 0, 0],
        "vertices": verts, "faces": faces_from_quads(quads, mat), "texture": 0,
    }
    return e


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
    for name, side in (("ArmUpperR", 1), ("ArmUpperL", -1)):
        if name in by_name:
            loft_arm(by_name[name], side)

    knot = by_name.get("ScarfKnot")
    if knot:
        for v in knot["vertices"].values():
            v[1] = round(v[1] + 0.12, 4)
            v[2] = round(v[2] + 0.55, 4)

    cloak = next(g for g in data["groups"] if g["name"] == "CloakPivot")
    cape_defs = [
        ("CapeL", [(-2.7, 0.55, -0.28, 0.85, 0.18), (-2.82, -1.6, -0.55, 0.9, 0.2), (-2.95, -4.5, -0.8, 0.7, 0.16)], "jacket"),
        ("CapeC", [(0.0, 0.55, -0.32, 0.85, 0.18), (0.0, -1.5, -0.62, 0.9, 0.2), (0.0, -3.6, -0.9, 0.72, 0.16)], "scarf"),
        ("CapeR", [(2.7, 0.55, -0.28, 0.85, 0.18), (2.82, -1.7, -0.55, 0.9, 0.2), (2.95, -4.1, -0.8, 0.7, 0.16)], "jacket"),
    ]
    added = []
    for name, secs, mat in cape_defs:
        if name in by_name:
            continue
        e = strip_element(name, secs, mat, cloak["uuid"])
        data["elements"].append(e)
        added.append(e["uuid"])
    if added:
        add_child(cloak["uuid"], data["outliner"], added)

    with open(PATH, "w", encoding="utf-8") as f:
        json.dump(data, f, ensure_ascii=False, separators=(",", ":"))
    print("arms rebuilt, cape panels:", len(added), ", knot moved")


if __name__ == "__main__":
    main()
