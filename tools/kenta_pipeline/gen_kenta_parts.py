#!/usr/bin/env python3
"""Build Kenta's beauty-pass part model directly as a .bbmodel.

This supersedes the MCP ops trail: it writes the complete file (groups, mesh
elements, embedded atlas) in one deterministic pass, so the model can be
regenerated without Blockbench.

What it changes vs the pilot:
  * every body/cloth/hair surface is a smooth-shaded loft with 7-12 rings;
  * clothing is continuous (jacket shell + hem, full sleeves, full hakama,
    volumetric scarf collar, one-piece back cape) instead of separate plates;
  * the face gets a real head loft, a curved 1+2 mask, sclera/iris eyes,
    eyelids, brows, a nose bridge and a face texture with eye-socket shadow;
  * hair is a cap + 12 strands + a bun;
  * the atlas uses soft gradients, woven seams and darker/lighter cloth, with
    navy and rust accents instead of one grey armour mass.

Run from the project root:
    python tools/kenta_pipeline/gen_kenta_parts.py
"""
from __future__ import annotations

import base64
import json
import math
import os
import subprocess
import sys
import uuid

FILE = os.path.join("assets_src", "models", "heroes", "kenta_parts.bbmodel")
TMP = os.path.join("assets_src", "models", "_tmp_kenta")
ATLAS = os.path.join(TMP, "kenta_atlas.png")

# Painted atlas regions: x, y, w, h (512 px)
REG = {
    "skin": (0, 0, 96, 96),
    "mask": (96, 0, 96, 96),
    "jacket": (192, 0, 128, 128),
    "shirt": (320, 0, 96, 64),
    "hakama": (416, 0, 96, 96),
    "leather": (0, 96, 96, 96),
    "steel": (96, 96, 96, 96),
    "hair": (192, 128, 128, 96),
    "scarf": (320, 64, 96, 96),
    "wrap": (416, 96, 96, 96),
    "eye": (0, 192, 96, 40),
    "dark": (96, 192, 96, 64),
    "brass": (192, 224, 64, 64),
    "handle": (256, 192, 96, 64),
    "trim": (352, 192, 64, 64),
    "sole": (416, 192, 96, 64),
    "blade": (448, 256, 64, 256),
    "face": (0, 240, 96, 96),
    "navy": (0, 344, 96, 72),
    "rust": (96, 256, 96, 80),
    "shadow": (96, 344, 96, 64),
    "jacket2": (0, 416, 96, 96),
}

BODY = [0.0, 14.4, 0.0]
HEAD = [0.0, 25.15, 0.0]
CLOAK = [0.0, 22.72, -2.24]
HEAD_RINGS = [
    (0.00, 0.38, 0.52, 0.30),
    (0.28, 0.65, 0.92, 0.24),
    (0.62, 0.97, 1.28, 0.16),
    (1.00, 1.22, 1.52, 0.10),
    (1.42, 1.40, 1.68, 0.04),
    (1.90, 1.45, 1.74, 0.00),
    (2.34, 1.40, 1.70, -0.02),
    (2.78, 1.30, 1.60, -0.06),
    (3.18, 1.08, 1.40, -0.12),
    (3.56, 0.74, 1.02, -0.16),
]
ARM = {1: [4.8, 23.52, 0.0], -1: [-4.8, 23.52, 0.0]}
ELBOW = {1: [4.8, 19.04, 0.0], -1: [-4.8, 19.04, 0.0]}
WEAPON = {1: [4.8, 13.92, 0.4], -1: [-4.8, 13.92, 0.4]}
LEG = {1: [2.4, 14.4, 0.0], -1: [-2.4, 14.4, 0.0]}
KNEE = {1: [2.4, 8.0, 0.16], -1: [-2.4, 8.0, 0.16]}
FOOT = {1: [2.4, 1.6, 0.32], -1: [-2.4, 1.6, 0.32]}
SWORD_PIVOT = [4.8, 13.92, 0.4]
SWORD_ROT = (-114.0, 0.0, 10.0)

ELEMENTS = []


# ----------------------------------------------------------------- helpers
def _sub(a, b):
    return (a[0] - b[0], a[1] - b[1], a[2] - b[2])


def _cross(a, b):
    return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


def _dot(a, b):
    return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]


def _vol(verts, faces):
    vol = 0.0
    for idx, _mat, _uv in faces:
        if len(idx) < 3:
            continue
        a = verts[idx[0]]
        for i in range(1, len(idx) - 1):
            b = verts[idx[i]]
            c = verts[idx[i + 1]]
            vol += a[0] * (b[1] * c[2] - b[2] * c[1])
            vol -= a[1] * (b[0] * c[2] - b[2] * c[0])
            vol += a[2] * (b[0] * c[1] - b[1] * c[0])
    return vol / 6.0


def _flip_faces(faces):
    out = []
    for idx, mat, uv in faces:
        out.append((list(reversed(idx)), mat,
                    list(reversed(uv)) if uv is not None else None))
    return out


def _fix_winding(verts, faces):
    if _vol(verts, faces) < 0.0:
        return _flip_faces(faces)
    return faces


def _add_cap(verts, faces, ring, mat, uv):
    """Close a ring with a triangle fan whose boundary edges oppose the sides."""
    edges = set()
    for idx, _m, _u in faces:
        for i in range(len(idx)):
            edges.add((idx[i], idx[(i + 1) % len(idx)]))
    root = ring[0]
    tris = [[root, ring[i], ring[i + 1]] for i in range(1, len(ring) - 1)]
    # the fan boundary edge is root -> ring[1]; if the sides already use that
    # direction, reverse the fan so the shell stays consistently wound
    if (root, ring[1]) in edges:
        tris = [list(reversed(t)) for t in tris]
    for t in tris:
        faces.append((t, mat, uv))


def _rot_xyz(p, deg):
    """Godot-ish ZYX Euler, degrees, around the local origin."""
    x, y, z = (math.radians(v) for v in deg)
    cx, sx = math.cos(x), math.sin(x)
    cy, sy = math.cos(y), math.sin(y)
    cz, sz = math.cos(z), math.sin(z)
    # Rz * Ry * Rx
    v = (p[0], p[1] * cx - p[2] * sx, p[1] * sx + p[2] * cx)
    v = (v[0] * cy + v[2] * sy, v[1], -v[0] * sy + v[2] * cy)
    v = (v[0] * cz - v[1] * sz, v[0] * sz + v[1] * cz, v[2])
    return v


def _rot_around(verts, center, deg):
    out = []
    for p in verts:
        q = (p[0] - center[0], p[1] - center[1], p[2] - center[2])
        q = _rot_xyz(q, deg)
        out.append((q[0] + center[0], q[1] + center[1], q[2] + center[2]))
    return out


def _uv_patch(mat, fi, n, size=0.86):
    x, y, w, h = REG[mat]
    side = min(w, h) * size
    ox = x + 2 + (fi * 37) % max(1, int(w - side - 4))
    oy = y + 2 + (fi * 61) % max(1, int(h - side - 4))
    u0, v0 = ox, oy
    u1, v1 = u0 + side, v0 + side
    corners = [(u0, v1), (u1, v1), (u1, v0), (u0, v0), (u0, v1), (u1, v0)]
    return [list(c) for c in corners[:n]]


def _uv_planar(mat, pts, normal, bounds, pad=0.06):
    """Project a face onto the atlas block; v=0 is the top of the image."""
    x, y, w, h = REG[mat]
    ax = abs(normal[0])
    ay = abs(normal[1])
    az = abs(normal[2])
    if ax >= ay and ax >= az:
        ui, vi = 2, 1
    elif ay >= az:
        ui, vi = 0, 2
    else:
        ui, vi = 0, 1
    lo_u, hi_u = bounds[ui]
    lo_v, hi_v = bounds[vi]
    su = max(hi_u - lo_u, 1e-5)
    sv = max(hi_v - lo_v, 1e-5)
    out = []
    for p in pts:
        u = pad + (p[ui] - lo_u) / su * (1.0 - 2 * pad)
        v = pad + (1.0 - (p[vi] - lo_v) / sv) * (1.0 - 2 * pad)
        out.append([x + u * w, y + v * h])
    return out


def _bounds(verts):
    xs = [p[0] for p in verts]
    ys = [p[1] for p in verts]
    zs = [p[2] for p in verts]
    return [(min(xs), max(xs)), (min(ys), max(ys)), (min(zs), max(zs))]


def add_element(name, group, pivot, verts, faces, smooth=True, explicit_uv=False):
    """verts: list of local points relative to element origin (pivot absolute).

    faces: list of (indices, material, uvs or None). When explicit_uv is False,
    each face is projected into its material block using its dominant normal.
    """
    verts = [tuple(float(c) for c in p) for p in verts]
    faces = _fix_winding(verts, faces)
    bnd = _bounds(verts)
    out_faces = {}
    for fi, (idx, mat, uv) in enumerate(faces):
        pts = [verts[i] for i in idx]
        if uv is None:
            normal = _cross(_sub(pts[1], pts[0]), _sub(pts[2], pts[0]))
            uv = _uv_planar(mat or "jacket", pts, normal, bnd)
        else:
            # lofts/bands/strips hand us 0..1 tube UVs; boxes, sheets and the
            # blade hand us atlas pixels. Detect and map the normalised ones.
            biggest = max((abs(float(c)) for p in uv for c in p[:2]), default=0.0)
            if biggest <= 1.5:
                x, y, w, h = REG[mat or "jacket"]
                uv = [[x + float(p[0]) * w, y + float(p[1]) * h] for p in uv]
        vmap = {}
        for k, i in enumerate(idx):
            vmap["v%d" % i] = [round(float(c), 4) for c in verts[i]]
        out_faces["f%d" % fi] = {
            "vertices": ["v%d" % i for i in idx],
            "uv": {"v%d" % i: [round(float(c), 3) for c in uv[k]] for k, i in enumerate(idx)},
            "texture": 0,
        }
    vmap = {"v%d" % i: [round(float(c), 4) for c in p] for i, p in enumerate(verts)}
    e = {
        "uuid": str(uuid.uuid4()),
        "name": name,
        "origin": [round(float(c), 4) for c in pivot],
        "rotation": [0, 0, 0],
        "export": True,
        "visibility": True,
        "color": 2,
        "type": "mesh",
        "vertices": vmap,
        "faces": out_faces,
        "texture": 0,
    }
    if smooth:
        e["smooth"] = True
    ELEMENTS.append((group, e))
    return e


def ring(y, w, d, zoff=0.0, xoff=0.0, n=8, phase=0.5):
    pts = []
    for k in range(n):
        a = math.pi + 2.0 * math.pi * (k + phase) / n
        pts.append((xoff + w * math.sin(a), y, zoff + d * math.cos(a)))
    return pts


def head_front_z(y, x, margin=0.035):
    """Approximate front surface of the head loft at (y, x), plus clearance."""
    rings = sorted(HEAD_RINGS, key=lambda r: r[0])
    if y <= rings[0][0]:
        r = rings[0]
    elif y >= rings[-1][0]:
        r = rings[-1]
    else:
        r0, r1 = rings[0], rings[-1]
        for i in range(len(rings) - 1):
            if rings[i][0] <= y <= rings[i + 1][0]:
                r0, r1 = rings[i], rings[i + 1]
                break
        t = (y - r0[0]) / max(r1[0] - r0[0], 1e-5)
        r = (y, r0[1] + (r1[1] - r0[1]) * t, r0[2] + (r1[2] - r0[2]) * t,
             r0[3] + (r1[3] - r0[3]) * t)
    w, d, zoff = r[1], r[2], r[3]
    s = min(abs(x) / max(w, 1e-5), 1.0)
    return zoff + d * math.sqrt(max(0.0, 1.0 - s * s)) + margin


def lock(name, group, pivot, base, tip, base_half, tip_half, mat, smooth=True):
    """Tapered hair lock: a closed quad-to-quad prism with flat ends."""
    bx, by, bz = base
    tx, ty, tz = tip
    bw, bd = base_half
    tw, td = tip_half
    v = [
        (bx - bw, by, bz - bd), (bx + bw, by, bz - bd),
        (bx + bw, by, bz + bd), (bx - bw, by, bz + bd),
        (tx - tw, ty, tz - td), (tx + tw, ty, tz - td),
        (tx + tw, ty, tz + td), (tx - tw, ty, tz + td),
    ]
    f = [
        ([0, 4, 5, 1], mat, None), ([1, 5, 6, 2], mat, None),
        ([2, 6, 7, 3], mat, None), ([3, 7, 4, 0], mat, None),
    ]
    _add_cap(v, f, [0, 1, 2, 3], mat, None)
    _add_cap(v, f, [4, 5, 6, 7], mat, None)
    return add_element(name, group, pivot, v, f, smooth=smooth)


def loft(name, group, pivot, rings, mat, n=8, smooth=True):
    """Closed loft of horizontal rings. rings: (y, half_width, half_depth, z, x)."""
    rings = sorted(rings, key=lambda r: r[0])
    verts = []
    for r in rings:
        y, w, d = r[0], r[1], r[2]
        zo = r[3] if len(r) > 3 else 0.0
        xo = r[4] if len(r) > 4 else 0.0
        verts.extend(ring(y, w, d, zo, xo, n))
    faces = []
    rows = len(rings)
    for b in range(rows - 1):
        v0 = 1.0 - b / (rows - 1)
        v1 = 1.0 - (b + 1) / (rows - 1)
        for i in range(n):
            j = (i + 1) % n
            a = b * n + i
            c = (b + 1) * n + i
            cc = (b + 1) * n + j
            aa = b * n + j
            u0 = i / n
            u1 = (i + 1) / n
            uv = [(u0, v0), (u0, v1), (u1, v1), (u1, v0)]
            faces.append(([a, c, cc, aa], mat, uv))
    # caps: fan and reverse fan; use a small centre patch for UVs
    uv_patch = _uv_patch(mat, 3, 4, 0.7)
    _add_cap(verts, faces, list(range(0, n)), mat, uv_patch[:3])
    top = (rows - 1) * n
    _add_cap(verts, faces, list(range(top, top + n)), mat, uv_patch[:3])
    return add_element(name, group, pivot, verts, faces, smooth=smooth, explicit_uv=True)


def band(name, group, pivot, y0, y1, ow, od, iw, id_, mat, n=10, smooth=True, dip=0.0):
    """Closed ring with thickness: outer wall, inner wall, top and bottom."""
    verts = []
    for y, w, d in ((y0, ow, od), (y1, ow, od), (y0, iw, id_), (y1, iw, id_)):
        for k in range(n):
            a = 2.0 * math.pi * k / n
            verts.append((w * math.cos(a), y - dip * math.cos(a), d * math.sin(a)))
    O0, O1, I0, I1 = 0, n, 2 * n, 3 * n
    faces = []
    for i in range(n):
        j = (i + 1) % n
        u0 = i / n
        u1 = (i + 1) / n
        faces.append(([O0 + i, O1 + i, O1 + j, O0 + j], mat,
                      [(u0, 1.0), (u0, 0.0), (u1, 0.0), (u1, 1.0)]))
        faces.append(([I0 + i, I0 + j, I1 + j, I1 + i], mat,
                      [(u0, 1.0), (u1, 1.0), (u1, 0.0), (u0, 0.0)]))
        faces.append(([O1 + i, I1 + i, I1 + j, O1 + j], mat,
                      [(u0, 0.0), (u0, 1.0), (u1, 1.0), (u1, 0.0)]))
        faces.append(([O0 + i, O0 + j, I0 + j, I0 + i], mat,
                      [(u0, 0.0), (u1, 0.0), (u1, 1.0), (u0, 1.0)]))
    return add_element(name, group, pivot, verts, faces, smooth=smooth, explicit_uv=True)


def box(name, group, pivot, center, half, mat, rot=None, smooth=False):
    cx, cy, cz = center
    hx, hy, hz = half
    v = [
        (cx - hx, cy - hy, cz - hz), (cx + hx, cy - hy, cz - hz),
        (cx + hx, cy + hy, cz - hz), (cx - hx, cy + hy, cz - hz),
        (cx - hx, cy - hy, cz + hz), (cx + hx, cy - hy, cz + hz),
        (cx + hx, cy + hy, cz + hz), (cx - hx, cy + hy, cz + hz),
    ]
    if rot:
        v = _rot_around(v, (cx, cy, cz), rot)
    f = [
        ([4, 5, 6, 7], mat, None), ([1, 0, 3, 2], mat, None),
        ([5, 1, 2, 6], mat, None), ([0, 4, 7, 3], mat, None),
        ([7, 6, 2, 3], mat, None), ([0, 1, 5, 4], mat, None),
    ]
    return add_element(name, group, pivot, v, f, smooth=smooth)


def strip(name, group, pivot, sections, mat, smooth=True):
    """Closed rectangular tube; sections: (x, y, z, half_width, half_thickness)."""
    verts = []
    for x, y, z, w, t in sections:
        verts += [(x - w, y, z - t), (x + w, y, z - t), (x + w, y, z + t), (x - w, y, z + t)]
    faces = []
    rows = len(sections)
    for b in range(rows - 1):
        v0 = 1.0 - b / (rows - 1)
        v1 = 1.0 - (b + 1) / (rows - 1)
        for i in range(4):
            j = (i + 1) % 4
            a = b * 4 + i
            aa = b * 4 + j
            c = (b + 1) * 4 + j
            d = (b + 1) * 4 + i
            u0 = i / 4
            u1 = (i + 1) / 4
            faces.append(([a, aa, c, d], mat,
                          [(u0, v0), (u1, v0), (u1, v1), (u0, v1)]))
    uv = _uv_patch(mat, 5, 4, 0.65)
    _add_cap(verts, faces, list(range(0, 4)), mat, uv)
    t = (rows - 1) * 4
    _add_cap(verts, faces, list(range(t, t + 4)), mat, uv)
    return add_element(name, group, pivot, verts, faces, smooth=smooth, explicit_uv=True)


def spike(name, group, pivot, base, half, tip, mat, smooth=True):
    bx, by, bz = base
    hw, hd = half
    tx, ty, tz = tip
    v = [(bx - hw, by, bz - hd), (bx + hw, by, bz - hd),
         (bx + hw, by, bz + hd), (bx - hw, by, bz + hd), (tx, ty, tz)]
    f = [([0, 1, 2, 3], mat, None), ([0, 4, 1], mat, None), ([1, 4, 2], mat, None),
         ([2, 4, 3], mat, None), ([3, 4, 0], mat, None)]
    return add_element(name, group, pivot, v, f, smooth=smooth)


def sheet_shell(name, group, pivot, outer, mat, thickness=0.10, smooth=True):
    """Closed cloth sheet from a row-major grid of outer points (top to bottom)."""
    rows = len(outer)
    cols = len(outer[0])
    inner = []
    for r in range(rows):
        line = []
        for c in range(cols):
            p = outer[r][c]
            line.append((p[0], p[1], p[2] - thickness))
        inner.append(line)
    verts = []
    for grid in (outer, inner):
        for r in range(rows):
            for c in range(cols):
                verts.append(grid[r][c])
    def oi(r, c):
        return r * cols + c
    def ii(r, c):
        return rows * cols + r * cols + c
    faces = []
    bnd = _bounds(verts)
    for r in range(rows - 1):
        for c in range(cols - 1):
            pts = [outer[r][c], outer[r][c + 1], outer[r + 1][c + 1], outer[r + 1][c]]
            uv = _uv_planar(mat, pts, (0, 0, 1), bnd)
            faces.append(([oi(r, c), oi(r, c + 1), oi(r + 1, c + 1), oi(r + 1, c)], mat, uv))
            pts = [inner[r][c], inner[r + 1][c], inner[r + 1][c + 1], inner[r][c + 1]]
            uv = _uv_planar(mat, pts, (0, 0, -1), bnd)
            faces.append(([ii(r, c), ii(r + 1, c), ii(r + 1, c + 1), ii(r, c + 1)], mat, uv))
    for c in range(cols - 1):
        faces.append(([oi(0, c), ii(0, c), ii(0, c + 1), oi(0, c + 1)], mat, None))
        faces.append(([oi(rows - 1, c), oi(rows - 1, c + 1), ii(rows - 1, c + 1), ii(rows - 1, c)], mat, None))
    for r in range(rows - 1):
        faces.append(([oi(r, 0), oi(r + 1, 0), ii(r + 1, 0), ii(r, 0)], mat, None))
        faces.append(([oi(r + 1, cols - 1), oi(r, cols - 1), ii(r, cols - 1), ii(r + 1, cols - 1)], mat, None))
    return add_element(name, group, pivot, verts, faces, smooth=smooth)


def boot(name, group, pivot, sections, mat, smooth=True):
    v, f = [], []
    for z, w, y0, h in sections:
        v += [(-w, y0, z), (w, y0, z), (w, y0 + h * 0.55, z),
              (w * 0.62, y0 + h, z), (-w * 0.62, y0 + h, z), (-w, y0 + h * 0.55, z)]
    for b in range(len(sections) - 1):
        for i in range(6):
            j = (i + 1) % 6
            a = b * 6 + i
            aa = b * 6 + j
            c = (b + 1) * 6 + j
            d = (b + 1) * 6 + i
            f.append(([a, aa, c, d], mat, None))
    _add_cap(v, f, list(range(0, 6)), mat, None)
    t = (len(sections) - 1) * 6
    _add_cap(v, f, list(range(t, t + 6)), mat, None)
    return add_element(name, group, pivot, v, f, smooth=smooth)


# ----------------------------------------------------------------- body
def build_body():
    loft("Torso", "BodyPivot", BODY, [
        (-2.60, 3.18, 2.30, 0.00),
        (-0.70, 3.10, 2.28, 0.00),
        (0.40, 3.34, 2.44, 0.00),
        (1.50, 3.18, 2.32, 0.00),
        (2.45, 2.92, 2.12, 0.02),
        (3.60, 3.02, 2.20, 0.04),
        (4.80, 3.38, 2.40, 0.06),
        (6.00, 3.82, 2.60, 0.08),
        (7.20, 3.96, 2.66, 0.06),
        (8.25, 3.86, 2.54, 0.04),
        (9.05, 3.20, 2.22, 0.00),
        (9.65, 2.02, 1.74, -0.02),
    ], "jacket", n=12)
    band("JacketHem", "BodyPivot", BODY, -2.62, -2.18, 3.30, 2.42, 3.02, 2.18, "jacket2", 12)
    # The scarf collar covers the neck seam, so there is no separate blue
    # jacket-collar ring (it read as a choker in the first renders).
    # The V-neck and lapel seams are painted into the jacket atlas at the
    # cylinder's front seam, so there are no floating chest plates here.
    # one leather harness, deliberately narrow so it is not chest armour
    box("ChestStrap", "BodyPivot", BODY, (-0.05, 6.05, 2.62), (0.22, 2.55, 0.06),
        "leather", rot=(0, 0, 38))
    box("StrapBuckle", "BodyPivot", BODY, (-0.05, 6.02, 2.73), (0.20, 0.18, 0.06), "brass")
    # sash + belt + buckle
    band("BeltSash", "BodyPivot", BODY, 1.78, 2.34, 3.18, 2.30, 2.90, 2.05, "navy", 10)
    band("Belt", "BodyPivot", BODY, 1.56, 1.96, 3.06, 2.26, 2.84, 2.06, "leather", 10, smooth=False)
    box("Buckle", "BodyPivot", BODY, (0.00, 1.76, 2.32), (0.34, 0.20, 0.06), "brass")
    # pouch: a small rounded leather box on the right hip
    loft("Pouch", "BodyPivot", BODY, [
        (0.35, 0.72, 0.48, 1.36, 2.62),
        (0.85, 0.86, 0.55, 1.40, 2.62),
        (1.40, 0.78, 0.50, 1.36, 2.62),
    ], "leather", n=8, smooth=True)
    box("PouchFlap", "BodyPivot", BODY, (2.62, 1.48, 1.82), (0.62, 0.12, 0.34), "leather",
        rot=(12, 0, 0))
    # two kunai tucked into the sash on the left hip
    _kunai("KunaiA", (-4.02, 2.10, 2.34), (10, 18, 2))
    _kunai("KunaiB", (-4.28, 1.86, 1.62), (-6, 28, 8))


def _kunai(name, origin, rot):
    x, y, z = origin
    # blade: a closed four-sided diamond taper with a small tip ring; using the
    # same loft/cap builder as the body keeps it watertight
    loft(name + "Blade", "BodyPivot", BODY, [
        (y + 0.30, 0.045, 0.18, z, x),
        (y - 1.95, 0.035, 0.30, z, x),
        (y - 2.45, 0.012, 0.34, z, x),
        (y - 2.78, 0.004, 0.01, z, x),
    ], "steel", n=4, smooth=False)
    box(name + "Grip", "BodyPivot", BODY, (x, y + 0.95, z), (0.22, 0.62, 0.22), "handle",
        smooth=False)
    box(name + "Ring", "BodyPivot", BODY, (x, y + 1.82, z), (0.30, 0.22, 0.30), "steel",
        smooth=False)


def build_head():
    loft("Neck", "BodyPivot", BODY, [
        (9.15, 0.62, 0.70, 0.00),
        (9.85, 0.59, 0.66, 0.00),
        (10.55, 0.56, 0.62, 0.00),
    ], "skin", n=8)
    # head rings: chin -> jaw -> cheek -> cheekbone -> eye -> brow -> forehead -> crown
    loft("Head", "BodyPivot", HEAD, HEAD_RINGS, "face", n=12)
    # nose bridge (the mask hides the tip); keep it proud so it reads between
    # the eyes instead of disappearing into the face
    loft("Nose", "BodyPivot", HEAD, [
        (2.42, 0.10, 0.12, 1.66),
        (2.20, 0.14, 0.17, 1.73),
        (1.98, 0.18, 0.21, 1.79),
        (1.84, 0.20, 0.23, 1.74),
    ], "skin", n=6)
    for s, side in (("L", -1), ("R", 1)):
        box("Ear" + s, "BodyPivot", HEAD, (side * 1.44, 2.08, 0.18),
            (0.10, 0.28, 0.18), "skin", smooth=True)
        # eye white + iris are painted into the eye strip; one half per eye
        _eye("Eye" + s, side)
        box("Brow" + s, "BodyPivot", HEAD, (side * 0.52, 2.42, 1.735),
            (0.28, 0.05, 0.04), "hair", rot=(0, 0, side * 7), smooth=False)
    _mask()
    _hair()


def _eye(name, side):
    cx = side * 0.50
    y0, y1 = 2.04, 2.27
    z0, z1 = 1.735, 1.775
    x0, x1 = cx - 0.22, cx + 0.22
    v = [(x0, y0, z0), (x1, y0, z0), (x1, y1, z0), (x0, y1, z0),
         (x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1)]
    # the half of the eye strip: left eye uses 0..48, right eye 48..96
    u0 = 0 if side < 0 else 48
    eye_uv = [[u0 + 4, 228], [u0 + 44, 228], [u0 + 44, 196], [u0 + 4, 196]]
    f = [
        ([4, 5, 6, 7], "eye", eye_uv),
        ([1, 0, 3, 2], "dark", _uv_patch("dark", 1, 4)),
        ([5, 1, 2, 6], "dark", _uv_patch("dark", 2, 4)),
        ([0, 4, 7, 3], "dark", _uv_patch("dark", 3, 4)),
        ([7, 6, 2, 3], "dark", _uv_patch("dark", 4, 4)),
        ([0, 1, 5, 4], "dark", _uv_patch("dark", 5, 4)),
    ]
    add_element(name, "BodyPivot", HEAD, v, f, smooth=False, explicit_uv=True)


def _mask():
    # one curved front plate (5 rows x 5 cols) + two cheek plates. The front is
    # pushed clear of the head surface; the old version sat inside the cheeks.
    rows = [
        (1.82, 0.72, 0.045),
        (1.58, 0.88, 0.000),
        (1.22, 0.90, 0.000),
        (0.86, 0.76, 0.000),
        (0.74, 0.48, 0.000),
    ]
    grid = []
    for y, hw, side_drop in rows:
        xs = [-hw, -0.55 * hw, 0.0, 0.55 * hw, hw]
        line = []
        for x in xs:
            s = abs(x) / max(hw, 1e-5)
            line.append((x, y - side_drop * s * s, head_front_z(y, x, 0.045)))
        grid.append(line)
    sheet_shell("MaskFront", "BodyPivot", HEAD, grid, "mask", thickness=0.05)
    # a soft cloth-covered nose ridge breaks up the flat mask silhouette
    loft("MaskNose", "BodyPivot", HEAD, [
        (1.80, 0.055, 0.040, head_front_z(1.80, 0.0, 0.080)),
        (1.52, 0.095, 0.060, head_front_z(1.52, 0.0, 0.095)),
        (1.18, 0.075, 0.050, head_front_z(1.18, 0.0, 0.075)),
        (0.94, 0.045, 0.030, head_front_z(0.94, 0.0, 0.055)),
    ], "mask", n=6)
    for s, side in (("L", -1), ("R", 1)):
        box("MaskCheek" + s, "BodyPivot", HEAD, (side * 1.05, 1.24, 0.95),
            (0.11, 0.30, 0.20), "mask", rot=(0, side * 12, side * -4), smooth=False)
    box("MaskKnot", "BodyPivot", HEAD, (0.0, 1.46, -1.55), (0.30, 0.20, 0.20), "mask")
    strip("MaskTailA", "BodyPivot", HEAD, [
        (0.24, 1.38, -1.62, 0.18, 0.08),
        (0.42, 0.62, -1.86, 0.22, 0.09),
    ], "mask")
    strip("MaskTailB", "BodyPivot", HEAD, [
        (-0.18, 1.36, -1.64, 0.16, 0.08),
        (-0.38, 0.68, -1.82, 0.19, 0.08),
    ], "navy")


def _hair():
    loft("HairCap", "BodyPivot", HEAD, [
        (2.56, 1.49, 1.78, -0.06),
        (2.82, 1.56, 1.86, -0.08),
        (3.12, 1.45, 1.74, -0.12),
        (3.44, 1.20, 1.46, -0.16),
        (3.74, 0.81, 1.06, -0.20),
        (3.98, 0.39, 0.58, -0.22),
    ], "hair", n=12)
    # 12 strands: 7 fringe, 1 crown, 2 nape, 2 sideburns
    fringe = [
        (-1.30, 2.88, 1.64, -1.40, 2.38, 1.70),
        (-0.88, 2.92, 1.68, -0.96, 2.16, 1.73),
        (-0.44, 2.95, 1.71, -0.48, 2.26, 1.75),
        (0.00, 2.96, 1.72, 0.02, 2.12, 1.76),
        (0.44, 2.95, 1.71, 0.48, 2.24, 1.75),
        (0.88, 2.92, 1.68, 0.96, 2.14, 1.73),
        (1.30, 2.88, 1.64, 1.40, 2.40, 1.70),
    ]
    for i, p in enumerate(fringe):
        lock("Fringe%d" % i, "BodyPivot", HEAD, (p[0], p[1], p[2]),
             (p[3], p[4], p[5]), (0.26, 0.11), (0.10, 0.04), "hair")
    crown = [
        (0.04, 3.74, -0.14, 0.18, 3.22, -0.52),
    ]
    for i, p in enumerate(crown):
        spike("Crown%d" % i, "BodyPivot", HEAD, (p[0], p[1], p[2]),
              (0.28, 0.20), (p[3], p[4], p[5]), "hair")
    for s, side in (("L", -1), ("R", 1)):
        spike("Nape" + s, "BodyPivot", HEAD, (side * 0.66, 2.82, -1.47),
              (0.32, 0.18), (side * 0.90, 2.06, -1.72), "hair")
        box("Sideburn" + s, "BodyPivot", HEAD, (side * 1.38, 2.42, 0.30),
            (0.08, 0.34, 0.17), "hair", rot=(0, side * 6, 0), smooth=True)
    # bun and short tail
    loft("Bun", "BodyPivot", HEAD, [
        (2.92, 0.30, 0.38, -1.55),
        (3.12, 0.52, 0.62, -1.62),
        (3.42, 0.58, 0.68, -1.66),
        (3.70, 0.40, 0.50, -1.62),
        (3.92, 0.14, 0.20, -1.56),
    ], "hair", n=8)
    band("BunTie", "BodyPivot", HEAD, 3.10, 3.28, 0.55, 0.64, 0.40, 0.48, "dark", 8)
    strip("BunTail", "BodyPivot", HEAD, [
        (0.02, 3.06, -1.92, 0.30, 0.16),
        (0.16, 2.38, -2.20, 0.24, 0.14),
        (0.30, 1.74, -2.36, 0.12, 0.09),
    ], "hair")


def build_scarf():
    band("ScarfCollar", "BodyPivot", BODY, 9.82, 10.46, 1.52, 1.38, 0.94, 0.88, "scarf", 12, dip=0.10)
    loft("ScarfKnot", "BodyPivot", BODY, [
        (9.92, 0.30, 0.26, 1.18, -1.00),
        (10.14, 0.44, 0.38, 1.22, -1.02),
        (10.38, 0.32, 0.28, 1.18, -0.98),
    ], "scarf", n=8)
    strip("ScarfTailFront", "BodyPivot", BODY, [
        (-1.28, 9.94, 1.16, 0.24, 0.11),
        (-1.48, 8.60, 1.22, 0.22, 0.12),
        (-1.66, 7.10, 1.14, 0.16, 0.09),
    ], "scarf")
    # one-piece short cape, curved around the back with a pointed ragged hem
    grid = []
    xs = [-3.50, -1.80, 0.0, 1.80, 3.50]
    bottoms = [0.55, -0.40, 0.90, -0.40, 0.55]
    for r, t in enumerate((0.0, 0.26, 0.52, 0.76, 1.0)):
        line = []
        for c, x in enumerate(xs):
            y = 0.85 + (-7.80 - 0.85) * t + (bottoms[c] if r == 4 else 0.0)
            z = -0.14 + (-1.12 + 0.14) * t + 0.55 * (abs(x) / 3.5) ** 2
            line.append((x * (1.0 + 0.16 * t), y, z))
        grid.append(line)
    sheet_shell("Cape", "CloakPivot", CLOAK, grid, "scarf", thickness=0.12)
    strip("ScarfTailBack", "CloakPivot", CLOAK, [
        (-1.18, 0.68, -0.06, 0.34, 0.14),
        (-1.50, -1.20, -0.34, 0.30, 0.13),
        (-1.74, -3.40, -0.58, 0.20, 0.10),
    ], "scarf")


# ----------------------------------------------------------------- limbs
def build_arm(side):
    s = "R" if side > 0 else "L"
    arm_p = ARM[side]
    elbow_p = ELBOW[side]
    weapon_p = WEAPON[side]
    # full sleeve, shoulder -> bicep -> elbow
    loft("Sleeve" + s, "Arm" + s, arm_p, [
        (0.52, 0.86, 0.96),
        (-0.20, 1.04, 1.10),
        (-0.92, 1.12, 1.18),
        (-1.72, 1.08, 1.12),
        (-2.60, 1.02, 1.06),
        (-3.50, 0.96, 1.00),
        (-4.42, 0.90, 0.94),
        (-4.66, 0.84, 0.88),
    ], "jacket2", n=8)
    band("SleeveCuff" + s, "Arm" + s, arm_p, -4.72, -4.34, 0.92, 0.96, 0.80, 0.84, "navy", 8)
    # forearm is a continuous under-sleeve to the wrist; wraps sit on top
    loft("Forearm" + s, "Elbow" + s, elbow_p, [
        (0.20, 0.88, 0.92),
        (-0.60, 0.92, 0.96),
        (-1.45, 0.86, 0.90),
        (-2.30, 0.78, 0.82),
        (-3.15, 0.70, 0.74),
        (-4.00, 0.64, 0.68),
        (-4.86, 0.58, 0.62),
    ], "jacket2", n=8)
    band("WrapForeA" + s, "Elbow" + s, elbow_p, -2.20, -1.94, 0.84, 0.88, 0.74, 0.78, "wrap", 8)
    band("WristCuff" + s, "Elbow" + s, elbow_p, -5.06, -4.74, 0.66, 0.70, 0.58, 0.62, "leather", 8)
    # hand
    loft("Palm" + s, "Weapon" + s, weapon_p, [
        (0.12, 0.42, 0.54),
        (-0.34, 0.52, 0.68),
        (-0.82, 0.50, 0.66),
        (-1.16, 0.42, 0.58),
    ], "leather", n=8)
    if side > 0:
        # right hand curled around the katana
        for i in range(4):
            x = -0.36 + i * 0.24
            box("FingerR%d" % i, "WeaponR", weapon_p, (x, -1.36, 0.32),
                (0.10, 0.24, 0.20), "leather", rot=(-24, 0, 0), smooth=True)
        box("ThumbR", "WeaponR", weapon_p, (-0.48, -0.92, 0.06),
            (0.12, 0.26, 0.18), "leather", rot=(0, 0, 22), smooth=True)
    else:
        for i in range(4):
            x = -0.36 + i * 0.24
            box("FingerL%d" % i, "WeaponL", weapon_p, (x, -1.48, 0.02),
                (0.10, 0.28, 0.16), "leather", rot=(-6, 0, 0), smooth=True)
        box("ThumbL", "WeaponL", weapon_p, (0.48, -1.02, 0.00),
            (0.12, 0.28, 0.17), "leather", rot=(0, 0, -22), smooth=True)
    if side > 0:
        _katana()


def build_leg(side):
    s = "R" if side > 0 else "L"
    leg_p = LEG[side]
    knee_p = KNEE[side]
    foot_p = FOOT[side]
    # baggy hakama thigh, hip -> knee
    loft("Thigh" + s, "Leg" + s, leg_p, [
        (0.42, 1.20, 1.16),
        (-0.55, 1.38, 1.28),
        (-1.65, 1.56, 1.38),
        (-2.85, 1.68, 1.44),
        (-4.05, 1.66, 1.42),
        (-5.25, 1.48, 1.30),
        (-6.46, 1.22, 1.12),
    ], "hakama", n=8)
    band("KneeCuff" + s, "Leg" + s, leg_p, -6.56, -6.16, 1.30, 1.22, 1.16, 1.08, "navy", 8)
    # hakama shin, knee -> ankle
    loft("Shin" + s, "Knee" + s, knee_p, [
        (0.32, 1.14, 1.10),
        (-0.55, 1.22, 1.16),
        (-1.55, 1.14, 1.10),
        (-2.60, 1.06, 1.02),
        (-3.70, 0.98, 0.94),
        (-4.80, 0.90, 0.88),
        (-5.95, 0.82, 0.82),
        (-6.36, 0.78, 0.78),
    ], "hakama", n=8)
    band("ShinWrapA" + s, "Knee" + s, knee_p, -1.72, -1.44, 1.16, 1.12, 1.03, 1.00, "wrap", 8)
    band("AnkleCuff" + s, "Knee" + s, knee_p, -6.34, -5.98, 0.90, 0.88, 0.80, 0.79, "leather", 8)
    boot("Boot" + s, "Foot" + s, foot_p, [
        (-1.10, 0.72, -1.28, 1.30),
        (-0.30, 0.86, -1.28, 1.42),
        (0.70, 0.90, -1.28, 1.10),
        (1.75, 0.88, -1.26, 0.72),
        (2.62, 0.54, -1.22, 0.40),
    ], "leather")
    box("Sole" + s, "Foot" + s, foot_p, (0.0, -1.47, 0.72), (0.98, 0.14, 2.02), "sole")
    band("AnkleWrap" + s, "Foot" + s, foot_p, -0.44, -0.02, 0.92, 0.94, 0.80, 0.82, "wrap", 8)


def _katana():
    p = SWORD_PIVOT
    rot = SWORD_ROT
    # all katana pieces share a local frame; bake the rotation so the element
    # rotations stay zero and the rig only sees the WeaponR pivot
    box("Tsuka", "WeaponR", p, (0.0, 0.15, 0.0), (0.30, 2.0, 0.38), "handle",
        rot=rot, smooth=False)
    box("Pommel", "WeaponR", p, (0.0, -1.92, 0.0), (0.38, 0.18, 0.45), "brass",
        rot=rot, smooth=False)
    # tsuba is a flat ring: build it in the local frame then rotate
    _rotated_band("Tsuba", "WeaponR", p, 2.16, 2.32, 0.78, 0.78, 0.16, 0.16, "brass", 8, rot)
    box("Habaki", "WeaponR", p, (0.0, 2.52, 0.0), (0.23, 0.20, 0.30), "brass",
        rot=rot, smooth=False)
    # blade: loft along local Y with a flat diamond-ish cross-section
    bs = [(2.55, 0.04, 0.28), (4.0, 0.08, 0.43), (9.0, 0.18, 0.46),
          (14.0, 0.40, 0.42), (16.1, 0.64, 0.26), (16.9, 0.015, 0.03)]
    verts = []
    uvs = []

    def _blade_uv(y, z):
        return [max(2.0, min(62.0, 4 + (1 - (z + 0.5) / 1.8) * 56)),
                max(2.0, min(254.0, 3 + (y - 2.55) / 14.9 * 250))]

    for y, t, hw in bs:
        verts += [(-t, y, -hw), (-t, y, hw), (t, y, hw), (t, y, -hw)]
        uvs += [_blade_uv(y, -hw), _blade_uv(y, hw), _blade_uv(y, hw), _blade_uv(y, -hw)]
    verts = [_rot_xyz(v, rot) for v in verts]
    faces = []
    for b in range(len(bs) - 1):
        for i in range(4):
            j = (i + 1) % 4
            a = b * 4 + i
            aa = b * 4 + j
            c = (b + 1) * 4 + j
            d = (b + 1) * 4 + i
            faces.append(([a, d, c, aa], "blade", [uvs[a], uvs[d], uvs[c], uvs[aa]]))
    _add_cap(verts, faces, list(range(0, 4)), "blade", [uvs[i] for i in range(4)])
    last = (len(bs) - 1) * 4
    _add_cap(verts, faces, list(range(last, last + 4)), "blade",
             [uvs[last + i] for i in range(4)])
    add_element("BladeKatana", "WeaponR", p, verts, faces, smooth=False, explicit_uv=True)
    box("TsukaCordA", "WeaponR", p, (0.0, -0.55, 0.0), (0.34, 0.16, 0.42), "trim",
        rot=rot, smooth=False)
    box("TsukaCordB", "WeaponR", p, (0.0, 0.62, 0.0), (0.34, 0.16, 0.42), "trim",
        rot=rot, smooth=False)


def _rotated_band(name, group, pivot, y0, y1, ow, od, iw, id_, mat, n, rot):
    verts = []
    for y, w, d in ((y0, ow, od), (y1, ow, od), (y0, iw, id_), (y1, iw, id_)):
        for k in range(n):
            a = 2.0 * math.pi * k / n
            verts.append(_rot_xyz((w * math.cos(a), y, d * math.sin(a)), rot))
    O0, O1, I0, I1 = 0, n, 2 * n, 3 * n
    faces = []
    for i in range(n):
        j = (i + 1) % n
        faces.append(([O0 + i, O1 + i, O1 + j, O0 + j], mat, None))
        faces.append(([I0 + i, I0 + j, I1 + j, I1 + i], mat, None))
        faces.append(([O1 + i, I1 + i, I1 + j, O1 + j], mat, None))
        faces.append(([O0 + i, O0 + j, I0 + j, I0 + i], mat, None))
    add_element(name, group, pivot, verts, faces, smooth=False)


# ----------------------------------------------------------------- groups
GROUP_NAMES = ["BodyPivot", "ArmL", "ElbowL", "WeaponL", "ArmR", "ElbowR", "WeaponR",
               "LegL", "KneeL", "FootL", "LegR", "KneeR", "FootR", "CloakPivot"]
PARENT = {
    "BodyPivot": None, "ArmL": "BodyPivot", "ElbowL": "ArmL", "WeaponL": "ElbowL",
    "ArmR": "BodyPivot", "ElbowR": "ArmR", "WeaponR": "ElbowR",
    "LegL": "BodyPivot", "KneeL": "LegL", "FootL": "KneeL",
    "LegR": "BodyPivot", "KneeR": "LegR", "FootR": "KneeR",
    "CloakPivot": "BodyPivot",
}


def build_outliner(group_uuids):
    direct = {}
    for group, e in ELEMENTS:
        direct.setdefault(group, []).append(e["uuid"])
    def node(name):
        d = {"uuid": group_uuids[name], "isOpen": True, "children": []}
        for child in GROUP_NAMES:
            if PARENT[child] == name:
                d["children"].append(node(child))
        d["children"].extend(direct.get(name, []))
        return d
    return [node("BodyPivot")]


def main():
    os.makedirs(TMP, exist_ok=True)
    subprocess.check_call([sys.executable, os.path.join("tools", "kenta_pipeline", "gen_kenta_atlas.py"), ATLAS])
    with open(ATLAS, "rb") as f:
        atlas_b64 = base64.b64encode(f.read()).decode("ascii")

    # keep the existing group UUIDs and metadata; the pivots must not change
    with open(FILE, encoding="utf-8") as f:
        old = json.load(f)
    groups = old["groups"]
    group_uuids = {g["name"]: g["uuid"] for g in groups}
    if list(group_uuids.keys()) != GROUP_NAMES:
        # tolerate a different list order but require the same 14 names
        assert set(group_uuids) == set(GROUP_NAMES), group_uuids
    texture = old["textures"][0]
    texture["source"] = "data:image/png;base64," + atlas_b64
    texture["width"] = 512
    texture["height"] = 512

    ELEMENTS.clear()
    build_body()
    build_head()
    build_scarf()
    build_arm(1)
    build_arm(-1)
    build_leg(1)
    build_leg(-1)

    data = {
        "meta": old.get("meta", {"format_version": "5.0", "model_format": "free"}),
        "name": "kenta_parts",
        "model_identifier": "kenta_parts",
        "visible_box": old.get("visible_box", [0, 0, 0]),
        "resolution": {"width": 512, "height": 512},
        "elements": [e for _g, e in ELEMENTS],
        "groups": groups,
        "outliner": build_outliner(group_uuids),
        "textures": [texture],
        "variable_placeholders": [],
        "variable_placeholder_buttons": [],
        "timeline_setups": [],
        "unhandled_root_fields": {},
        "ai_used": False,
        "ai_agents": [],
    }
    with open(FILE, "w", encoding="utf-8") as f:
        json.dump(data, f, ensure_ascii=False, separators=(",", ":"))
    tris = 0
    for _g, e in ELEMENTS:
        for face in e["faces"].values():
            n = len(face["vertices"])
            if n >= 3:
                tris += n - 2
    print("wrote", FILE)
    print("groups:", len(data["groups"]), "elements:", len(data["elements"]), "tris:", tris)
    print("atlas:", ATLAS, os.path.getsize(ATLAS), "bytes")


if __name__ == "__main__":
    main()
