#!/usr/bin/env python3
"""Fifth polish: short sleeve caps + skin biceps (so arms read as limbs, not
boards), push the back cape behind the jacket, generate sleeve-cap meshes.
"""
from __future__ import annotations

import json
import math
import os
import uuid

PATH = os.path.join("assets_src", "models", "heroes", "kenta_parts.bbmodel")
SKIN = (0, 0, 96, 96)
JACKET = (192, 0, 128, 128)


def patch_uv(region, fi, n):
    x, y, w, h = region
    s = min(w, h) * 0.62
    u0 = x + 3 + (fi * 37) % max(1, int(w - s - 6))
    v0 = y + 3 + (fi * 61) % max(1, int(h - s - 6))
    c = [(u0, v0 + s), (u0 + s, v0 + s), (u0 + s, v0), (u0, v0), (u0, v0 + s)]
    return [list(p) for p in c[:n]]


def set_all_uv(e, region):
    for i, face in enumerate(e["faces"].values()):
        keys = face["vertices"]
        uvs = patch_uv(region, i, len(keys))
        face["uv"] = {k: uv for k, uv in zip(keys, uvs)}


def sleeve_cap(name, sx, side):
    """Tapered closed ring: short jacket sleeve over the deltoid."""
    yb, yt = -0.85, 0.5
    obw, obd = 1.18, 1.30
    otw, otd = 0.92, 1.06
    ibw, ibd = 1.04, 1.16
    itw, itd = 0.80, 0.94
    verts, faces = {}, []
    rings = [
        (yb, obw, obd), (yt, otw, otd),
        (yb, ibw, ibd), (yt, itw, itd),
    ]
    for r, (y, w, d) in enumerate(rings):
        for i in range(8):
            a = 2 * math.pi * i / 8 + math.pi / 8
            verts["v%d" % (r * 8 + i)] = [round(w * math.cos(a), 4), y, round(d * math.sin(a), 4)]
    O0, O1, I0, I1 = 0, 8, 16, 24
    quads = []
    for i in range(8):
        n = (i + 1) % 8
        quads.append([O0 + i, O1 + i, O1 + n, O0 + n])      # outer
        quads.append([I0 + i, I0 + n, I1 + n, I1 + i])      # inner
        quads.append([O1 + i, I1 + i, I1 + n, O1 + n])      # top
        quads.append([O0 + i, O0 + n, I0 + n, I0 + i])      # bottom
    out = {}
    for fi, idx in enumerate(quads):
        out["f%d" % fi] = {
            "vertices": ["v%d" % k for k in idx],
            "uv": {("v%d" % k): uv for k, uv in zip(idx, patch_uv(JACKET, fi, 4))},
            "texture": 0,
        }
    return {
        "name": name, "type": "mesh", "uuid": str(uuid.uuid4()), "box_uv": False,
        "rescale": False, "locked": False, "render_order": "default",
        "allow_mirror_modeling": True, "origin": [sx, 23.52, 0], "rotation": [0, 0, 0],
        "vertices": verts, "faces": out, "texture": 0,
    }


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

    for name in ("ArmUpperR", "ArmUpperL"):
        if name in by_name:
            set_all_uv(by_name[name], SKIN)

    for name in ("CapeL", "CapeC", "CapeR"):
        e = by_name.get(name)
        if e:
            for v in e["vertices"].values():
                v[2] = round(v[2] - 0.18, 4)

    added = []
    for side, s in ((1, "R"), (-1, "L")):
        nm = "SleeveCap" + s
        if nm in by_name:
            continue
        e = sleeve_cap(nm, side * 4.8, side)
        data["elements"].append(e)
        added.append((groups["Arm" + s]["uuid"], e["uuid"]))
    for gu, eu in added:
        add_child(gu, data["outliner"], [eu])

    with open(PATH, "w", encoding="utf-8") as f:
        json.dump(data, f, ensure_ascii=False, separators=(",", ":"))
    print("sleeve caps:", len(added), "| arms skin, cape pushed back")


if __name__ == "__main__":
    main()
