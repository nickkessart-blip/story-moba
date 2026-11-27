#!/usr/bin/env python3
"""QA-аудит .bbmodel: замкнутость мешей, вывернутые грани, отключённые лица.

Blockbench рисует модели двусторонне, поэтому незамкнутые оболочки и вывернутые
грани там не видны. В Godot они превращаются в дырки. Скрипт ловит это до
интеграции.

Использование:
    python tools/bb_audit.py                       # все модели в assets_src/models
    python tools/bb_audit.py props/shrine_lantern.bbmodel
    python tools/bb_audit.py --allow-open          # не падать на открытых мешах

Код возврата 1, если есть ошибки (открытые меши, несогласованный обход,
вывернутый объём, отключённые лица кубов, грани без UV).
"""

from __future__ import annotations

import argparse
import glob
import json
import math
import os
import sys

ROUND = 3  # точность сварки вершин в units модели


def _v(p):
    return (float(p[0]), float(p[1]), float(p[2]))


def _cross(a, b):
    return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


def _sub(a, b):
    return (a[0] - b[0], a[1] - b[1], a[2] - b[2])


def _q(p):
    return (round(p[0], ROUND), round(p[1], ROUND), round(p[2], ROUND))


def audit_mesh(mesh):
    verts = mesh.get("vertices", {})
    faces = mesh.get("faces", {})
    weld = {}
    points = []

    def index(key):
        pos = _q(_v(verts[key]))
        if pos not in weld:
            weld[pos] = len(points)
            points.append(pos)
        return weld[pos]

    edge_count = {}
    triangles = []
    degenerate = 0
    for face in faces.values():
        keys = face.get("vertices", [])
        if len(keys) < 3:
            degenerate += 1
            continue
        idx = [index(k) for k in keys]
        for i in range(len(idx)):
            a, b = idx[i], idx[(i + 1) % len(idx)]
            edge_count[(a, b)] = edge_count.get((a, b), 0) + 1
        for i in range(1, len(idx) - 1):
            triangles.append((idx[0], idx[i], idx[i + 1]))

    boundary = 0
    same_direction = 0
    for (a, b), count in edge_count.items():
        if edge_count.get((b, a), 0) == 0:
            boundary += 1
        if count > 1:
            same_direction += 1

    volume = 0.0
    for a, b, c in triangles:
        p0, p1, p2 = points[a], points[b], points[c]
        volume += (
            p0[0] * (p1[1] * p2[2] - p2[1] * p1[2])
            - p0[1] * (p1[0] * p2[2] - p2[0] * p1[2])
            + p0[2] * (p1[0] * p2[1] - p2[0] * p1[1])
        ) / 6.0

    area = 0.0
    tiny = 0
    for a, b, c in triangles:
        n = _cross(_sub(points[b], points[a]), _sub(points[c], points[a]))
        tri_area = 0.5 * math.sqrt(n[0] ** 2 + n[1] ** 2 + n[2] ** 2)
        area += tri_area
        if tri_area < 1e-7:
            tiny += 1

    return {
        "vertices": len(verts),
        "welded": len(points),
        "faces": len(faces),
        "triangles": len(triangles),
        "boundary_edges": boundary,
        "same_direction_edges": same_direction,
        "volume": round(volume, 3),
        "degenerate": degenerate + tiny,
        "area": round(area, 2),
    }


def audit(path):
    data = json.load(open(path, encoding="utf-8"))
    cubes = [e for e in data.get("elements", []) if "from" in e and "to" in e]
    meshes = [e for e in data.get("elements", []) if "vertices" in e]

    disabled = 0
    no_uv = 0
    cube_tris = 0
    disabled_examples = []
    for cube in cubes:
        for name, face in cube.get("faces", {}).items():
            if face.get("texture") is None:
                disabled += 1
                if len(disabled_examples) < 5:
                    disabled_examples.append("%s/%s" % (cube.get("name", "?"), name))
            if "uv" not in face:
                no_uv += 1
        cube_tris += 12

    open_meshes = []
    inconsistent = []
    negative = []
    mesh_tris = 0
    for mesh in meshes:
        info = audit_mesh(mesh)
        mesh_tris += info["triangles"]
        if info["boundary_edges"]:
            open_meshes.append((mesh.get("name", "?"), info["boundary_edges"]))
        if info["same_direction_edges"]:
            inconsistent.append((mesh.get("name", "?"), info["same_direction_edges"]))
        if info["volume"] < 0:
            negative.append((mesh.get("name", "?"), info["volume"]))

    textures = data.get("textures", [])
    result = {
        "path": os.path.relpath(path).replace("\\", "/"),
        "name": data.get("name", ""),
        "cubes": len(cubes),
        "meshes": len(meshes),
        "tris": cube_tris + mesh_tris,
        "textures": [
            {"name": t.get("name"), "w": t.get("width"), "h": t.get("height"), "mode": t.get("render_mode", "default")}
            for t in textures
        ],
        "disabled_faces": disabled,
        "disabled_examples": disabled_examples,
        "faces_without_uv": no_uv,
        "open_meshes": len(open_meshes),
        "open_examples": open_meshes[:5],
        "inconsistent_meshes": len(inconsistent),
        "inconsistent_examples": inconsistent[:5],
        "negative_meshes": len(negative),
        "negative_examples": negative[:5],
        "errors": 0,
    }
    result["errors"] = (
        result["disabled_faces"]
        + result["faces_without_uv"]
        + result["inconsistent_meshes"]
        + result["negative_meshes"]
        + result["open_meshes"]
    )
    return result


def main(argv):
    parser = argparse.ArgumentParser(description="QA-аудит .bbmodel")
    parser.add_argument("files", nargs="*", help="пути .bbmodel; по умолчанию все в assets_src/models")
    parser.add_argument("--allow-open", action="store_true", help="не считать открытые меши ошибкой")
    parser.add_argument("--json", action="store_true", help="вывести только JSON")
    args = parser.parse_args(argv)

    paths = args.files
    if not paths:
        paths = sorted(glob.glob(os.path.join("assets_src", "models", "**", "*.bbmodel"), recursive=True))

    results = [audit(p) for p in paths]
    failed = 0
    for r in results:
        errors = r["errors"]
        if args.allow_open:
            errors -= r["open_meshes"]
        if errors:
            failed += 1
        if args.json:
            continue
        flags = []
        if r["disabled_faces"]:
            flags.append("disabled=%d" % r["disabled_faces"])
        if r["faces_without_uv"]:
            flags.append("no_uv=%d" % r["faces_without_uv"])
        if r["open_meshes"]:
            flags.append("open=%d" % r["open_meshes"])
        if r["inconsistent_meshes"]:
            flags.append("winding=%d" % r["inconsistent_meshes"])
        if r["negative_meshes"]:
            flags.append("inside_out=%d" % r["negative_meshes"])
        status = "FAIL" if errors else "ok"
        print("%-52s %-4s tris=%-6d cubes=%-4d meshes=%-4d %s" % (
            r["path"], status, r["tris"], r["cubes"], r["meshes"], " ".join(flags)
        ))
        if r["open_examples"]:
            print("     open:", ", ".join("%s(%d)" % e for e in r["open_examples"]))
        if r["inconsistent_examples"]:
            print("     winding:", ", ".join("%s(%d)" % e for e in r["inconsistent_examples"]))
        if r["disabled_examples"]:
            print("     disabled:", ", ".join(r["disabled_examples"]))

    if args.json:
        print(json.dumps(results, ensure_ascii=False, indent=2))

    if failed:
        print("\n%d model(s) with errors; закрой оболочки/включи лица или запусти с --allow-open" % failed)
        return 1
    print("\nAll models pass.")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
