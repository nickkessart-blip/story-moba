"""Copy a glTF without external textures.

The project overrides Quaternius materials with its own cel shader + painted
atlas, so 4K normal/ORM/basecolor maps would only waste VRAM. Geometry, skin and
material names are preserved.
"""
import json
import os
import sys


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
    os.makedirs(os.path.dirname(dst), exist_ok=True)
    with open(dst, "w", encoding="utf-8") as f:
        json.dump(j, f, separators=(",", ":"))
    print("stripped", src, "->", dst, "materials:", [m.get("name") for m in j.get("materials", [])])


if __name__ == "__main__":
    strip(
        r"assets_src/thirdparty/quaternius/outfits/Male_Ranger.gltf",
        r"assets_src/thirdparty/quaternius/outfits/kenta_body.gltf",
    )
