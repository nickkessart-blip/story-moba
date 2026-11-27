#!/usr/bin/env python3
"""Polish pass for kenta_parts.bbmodel after the loft rebuild.

Fixes found in the engine renders:
  * katana handle/guard/cords were not rotated with the blade;
  * mask plates too thick and too tall; eyes/brows oversized;
  * shoulder cape/mantle too wide (looked like rigid wings);
  * lapel plates and chest strap read as armor -> removed;
  * toe-cap and toe straps read as claws -> removed;
  * scarf collar raised to cover the neck;
  * blade shortened and raised so the step pose does not clip the ground.
"""
from __future__ import annotations

import json
import math
import os

PATH = os.path.join("assets_src", "models", "heroes", "kenta_parts.bbmodel")
HEAD = [0.0, 25.15, 0.0]
SWORD_ROT = [-114, 0, 10]
REMOVE = {"LapelL", "LapelR", "ChestStrap", "StrapBuckle", "ToeCapL", "ToeCapR", "StrapL", "StrapR"}

DARK = (96, 192, 96, 64)


def remove_from_outliner(items, uuids):
    keep = []
    for it in items:
        if isinstance(it, str):
            if it not in uuids:
                keep.append(it)
            continue
        if isinstance(it, dict):
            if it.get("uuid") in uuids:
                continue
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


def set_strip_uvs_dark(e):
    # Remap the ChestV faces into the dark cloth block.
    for face in e.get("faces", {}).values():
        keys = face.get("vertices", [])
        if not keys:
            continue
        face["uv"] = {
            k: [DARK[0] + 10 + (i * 14), DARK[1] + 40 - (i * 8)] for i, k in enumerate(keys)
        }


def main():
    with open(PATH, encoding="utf-8") as f:
        data = json.load(f)
    by_name = {e.get("name"): e for e in data["elements"]}

    removed = [n for n in REMOVE if n in by_name]
    rm_uuids = {by_name[n]["uuid"] for n in removed}
    data["elements"] = [e for e in data["elements"] if e.get("uuid") not in rm_uuids]
    data["outliner"] = remove_from_outliner(data.get("outliner", []), rm_uuids)

    # mask: one slim band around the jaw
    for e in data["elements"]:
        name = e.get("name", "")
        if name.startswith("Mask") and name not in ("MaskKnot", "MaskTailA", "MaskTailB"):
            ang = float(e.get("rotation", [0, 0, 0])[1])
            a = math.radians(ang)
            r = 1.46
            cx, cz = math.sin(a) * r, math.cos(a) * r + 0.04
            e["origin"] = [round(cx, 4), round(HEAD[1] + 0.82, 4), round(cz, 4)]
            set_box(e, (-0.72, -0.52, -0.055), (0.72, 0.52, 0.055))

    # eyes: smaller, lower; brows sit just above and are not rotated off the face
    for name, cx in (("EyeL", -0.46), ("EyeR", 0.46)):
        e = by_name[name]
        set_box(e, (cx - 0.17, 2.30, 1.77), (cx + 0.17, 2.48, 1.80))
    for name, cx in (("BrowL", -0.54), ("BrowR", 0.54)):
        e = by_name[name]
        set_box(e, (cx - 0.26, 2.52, 1.76), (cx + 0.26, 2.63, 1.84))
        e["rotation"] = [0, 0, 0]

    # scarf collar: raise and slim so less neck skin shows
    for e in data["elements"]:
        if e.get("name", "").startswith("Scarf") and e["name"][5:].isdigit():
            ang = float(e.get("rotation", [0, 0, 0])[1])
            a = math.radians(ang)
            r = 1.32
            cx, cz = math.sin(a) * r, math.cos(a) * r
            e["origin"] = [round(cx, 4), 24.35, round(cz, 4)]
            set_box(e, (-0.5, -0.55, -0.22), (0.5, 0.55, 0.22))

    # cape/mantle: pull inward and backward so it stops reading as wings
    for e in data["elements"]:
        name = e.get("name", "")
        if name.startswith("Mantle") or name.startswith("Cape"):
            for v in e["vertices"].values():
                v[0] = round(v[0] * 0.78, 4)
                v[2] = round(v[2] - 0.16, 4)
        if name == "ScarfTail":
            for v in e["vertices"].values():
                v[0] = round(v[0] * 0.88, 4)

    # ChestV: dark inner shirt instead of the bright off-white bib
    if "ChestV" in by_name:
        set_strip_uvs_dark(by_name["ChestV"])

    # katana: one rigid orientation for handle, guard, cords and blade
    for name in ("Tsuka", "Pommel", "Tsuba", "Habaki", "TsukaCordA", "TsukaCordB", "BladeKatana"):
        e = by_name.get(name)
        if e is not None:
            e["rotation"] = list(SWORD_ROT)
    blade = by_name["BladeKatana"]
    for v in blade["vertices"].values():
        if v[1] > 2.55:
            v[1] = round(2.55 + (v[1] - 2.55) * 0.95, 4)

    with open(PATH, "w", encoding="utf-8") as f:
        json.dump(data, f, ensure_ascii=False, separators=(",", ":"))
    print("removed:", ", ".join(sorted(removed)))
    print("kept elements:", len(data["elements"]))


if __name__ == "__main__":
    main()
