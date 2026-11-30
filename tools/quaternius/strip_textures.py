"""Strip external textures from a glTF (keep geometry/skin/material names)."""
import json
import sys
import os


def strip(src, dst):
    with open(src, "r", encoding="utf-8") as f:
        j = json.load(f)
    j.pop("textures", None)
    j.pop("images", None)
    j.pop("samplers", None)
    for m in j.get("materials", []):
        pbr = m.get("pbrMetallicRoughness", {})
        pbr.pop("baseColorTexture", None)
        pbr.pop("metallicRoughnessTexture", None)
        m.pop("normalTexture", None)
        m.pop("occlusionTexture", None)
        m.pop("emissiveTexture", None)
    with open(dst, "w", encoding="utf-8") as f:
        json.dump(j, f, separators=(",", ":"))
    print("stripped", os.path.basename(src), "->", os.path.basename(dst))


if __name__ == "__main__":
    strip(sys.argv[1], sys.argv[2])
