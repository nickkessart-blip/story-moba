"""Print GLB animation/skin/mesh stats for candidate characters."""
import json
import struct
import sys


def read_json(path):
    with open(path, "rb") as f:
        magic, ver, total = struct.unpack("<III", f.read(12))
        clen, ctype = struct.unpack("<II", f.read(8))
        data = f.read(clen)
    return json.loads(data.decode("utf-8"))


def stats(path):
    j = read_json(path)
    anims = j.get("animations", [])
    skins = j.get("skins", [])
    tris = 0
    for m in j.get("meshes", []):
        for p in m.get("primitives", []):
            idx = p.get("indices")
            if idx is not None:
                tris += j["accessors"][idx]["count"] // 3
            else:
                tris += j["accessors"][p["attributes"]["POSITION"]]["count"] // 3
    print(path.split("\\")[-1], "tris", tris, "meshes", len(j.get("meshes", [])),
          "skins", len(skins), "joints", len(skins[0]["joints"]) if skins else 0,
          "anims", [a.get("name", "") for a in anims])


if __name__ == "__main__":
    for p in sys.argv[1:]:
        stats(p)
