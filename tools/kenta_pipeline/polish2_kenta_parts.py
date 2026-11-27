#!/usr/bin/env python3
"""Second polish pass: blade UV atlas offset, remove chest V and outer cape
panels, narrow the shoulder mantle.
"""
from __future__ import annotations

import json
import os

PATH = os.path.join("assets_src", "models", "heroes", "kenta_parts.bbmodel")
REMOVE = {"ChestV", "Cape0", "Cape3"}
BLADE_U0, BLADE_V0 = 448.0, 256.0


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


def main():
    with open(PATH, encoding="utf-8") as f:
        data = json.load(f)
    by_name = {e.get("name"): e for e in data["elements"]}

    removed = [n for n in REMOVE if n in by_name]
    rm = {by_name[n]["uuid"] for n in removed}
    data["elements"] = [e for e in data["elements"] if e.get("uuid") not in rm]
    data["outliner"] = remove_from_outliner(data.get("outliner", []), rm)

    for e in data["elements"]:
        name = e.get("name", "")
        if name.startswith("Mantle"):
            for v in e["vertices"].values():
                v[0] = round(v[0] * 0.75, 4)
                v[2] = round(v[2] - 0.03, 4)

    blade = by_name.get("BladeKatana")
    if blade is not None:
        for face in blade.get("faces", {}).values():
            uv = face.get("uv")
            if isinstance(uv, dict):
                for k, pair in uv.items():
                    uv[k] = [round(float(pair[0]) + BLADE_U0, 2), round(float(pair[1]) + BLADE_V0, 2)]
            elif isinstance(uv, list):
                face["uv"] = [[round(float(p[0]) + BLADE_U0, 2), round(float(p[1]) + BLADE_V0, 2)] for p in uv]

    with open(PATH, "w", encoding="utf-8") as f:
        json.dump(data, f, ensure_ascii=False, separators=(",", ":"))
    print("removed:", ", ".join(sorted(removed)), "| blade uvs offset")


if __name__ == "__main__":
    main()
