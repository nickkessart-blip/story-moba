"""Report glTF mesh/triangle/surface stats without Godot."""
import json
import os
import sys


def stats(path):
    with open(path, "r", encoding="utf-8") as f:
        j = json.load(f)
    total = 0
    rows = []
    for m in j.get("meshes", []):
        tri = 0
        for p in m.get("primitives", []):
            idx = p.get("indices")
            if idx is not None:
                tri += j["accessors"][idx]["count"] // 3
            else:
                tri += j["accessors"][p["attributes"]["POSITION"]]["count"] // 3
        total += tri
        rows.append((m.get("name", "?"), tri, len(m.get("primitives", []))))
    bones = 0
    if j.get("skins"):
        bones = len(j["skins"][0]["joints"])
    print(os.path.basename(path), "tris", total, "surfaces", sum(r[2] for r in rows), "bones", bones,
          "materials", [m.get("name") for m in j.get("materials", [])])
    for r in rows:
        print("  ", r)
    # material per primitive
    return total


if __name__ == "__main__":
    for p in sys.argv[1:]:
        stats(p)
