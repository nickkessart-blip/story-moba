"""Find .gltf image/buffer URIs that do not exist next to the file."""
import json
import os
import sys

root = sys.argv[1] if len(sys.argv) > 1 else "assets_src"
missing = []
total = 0
for base, _dirs, files in os.walk(root):
    for name in files:
        if not name.lower().endswith(".gltf"):
            continue
        path = os.path.join(base, name)
        try:
            with open(path, "r", encoding="utf-8") as f:
                doc = json.load(f)
        except Exception as exc:  # noqa: BLE001
            print("BAD", path, exc)
            continue
        for key in ("images", "buffers"):
            for item in doc.get(key, []):
                uri = item.get("uri", "")
                if not uri or uri.startswith("data:"):
                    continue
                total += 1
                target = os.path.normpath(os.path.join(base, uri))
                if not os.path.exists(target):
                    missing.append((path, uri, target))
print("URIS", total, "MISSING", len(missing))
for path, uri, target in missing[:40]:
    print("MISS", path, "->", uri)
