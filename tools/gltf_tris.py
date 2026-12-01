"""Print triangle counts for .gltf/.glb scenes (JSON accessors only)."""
import json
import struct
import sys


def load_json(path):
    if path.lower().endswith(".glb"):
        with open(path, "rb") as f:
            f.read(12)
            clen, _ctype = struct.unpack("<II", f.read(8))
            return json.loads(f.read(clen).decode("utf-8"))
    with open(path, "r", encoding="utf-8") as f:
        return json.load(f)


def tris(path):
    j = load_json(path)
    total = 0
    for m in j.get("meshes", []):
        for p in m.get("primitives", []):
            idx = p.get("indices")
            acc = j.get("accessors", [])
            if idx is not None and idx < len(acc):
                total += acc[idx].get("count", 0) // 3
            else:
                pos = p.get("attributes", {}).get("POSITION")
                if pos is not None and pos < len(acc):
                    total += acc[pos].get("count", 0) // 3
    return total


if __name__ == "__main__":
    rows = []
    for p in sys.argv[1:]:
        try:
            rows.append((tris(p), p))
        except Exception as exc:  # noqa: BLE001
            print("ERR", p, exc)
    for t, p in sorted(rows, reverse=True):
        print(t, p.replace("\\", "/").split("/")[-2] + "/" + p.replace("\\", "/").split("/")[-1])
