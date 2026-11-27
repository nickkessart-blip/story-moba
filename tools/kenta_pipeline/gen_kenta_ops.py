#!/usr/bin/env python3
"""Generate Kenta's lofted part geometry as bbmodel_edit operations.

Authoring source for assets_src/models/heroes/kenta_parts.bbmodel.
Every body part is a loft of 8-gon cross-sections (not a box/cylinder stack);
boxes are used only for fingers, buckles, straps and blades.

Run from the project root:
    python tools/gen_kenta_ops.py

Writes:
    assets_src/models/_tmp_kenta/ops.json        list of operations
    assets_src/models/_tmp_kenta/edit_args.json  {file, operations} for bbmcp call-file
"""
from __future__ import annotations

import json
import os

FILE = "heroes/kenta_parts.bbmodel"
OUT_DIR = os.path.join("assets_src", "models", "_tmp_kenta")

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
}

OPS: list[dict] = []


def group(name, origin, parent=None):
    OPS.append({"op": "add_group", "name": name, "origin": list(origin), "parent": parent})


def patch_uv(mat, fi, n):
    x, y, w, h = REG[mat]
    s = min(w, h) * 0.62
    jx = (fi * 37) % max(1, int(w - s - 6))
    jy = (fi * 61) % max(1, int(h - s - 6))
    u0, v0 = x + 3 + jx, y + 3 + jy
    u1, v1 = u0 + s, v0 + s
    corners = [(u0, v1), (u1, v1), (u1, v0), (u0, v0), (u0, v1)]
    return [list(c) for c in corners[:n]]


def _cross(a, b):
    return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


def _sub(a, b):
    return (a[0] - b[0], a[1] - b[1], a[2] - b[2])


def _dot(a, b):
    return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]


def add_mesh(name, parent, origin, verts, faces, mat="jacket", orient=False, rotation=None, uvs=None):
    """faces: list of (indices, material) or (indices, material, uv-per-vertex)."""
    if orient:
        c = [sum(v[i] for v in verts) / len(verts) for i in range(3)]
        fixed = []
        for face in faces:
            idx = face[0]
            p = [verts[i] for i in idx]
            fc = [sum(q[i] for q in p) / len(p) for i in range(3)]
            n = _cross(_sub(p[1], p[0]), _sub(p[2], p[0]))
            if _dot(n, _sub(fc, c)) < 0:
                idx = list(reversed(idx))
            fixed.append((idx,) + tuple(face[1:]))
        faces = fixed
    vmap = {}
    for i, v in enumerate(verts):
        vmap["v%d" % i] = [round(float(c), 4) for c in v]
    out_faces = []
    for fi, face in enumerate(faces):
        idx, fmat = face[0], face[1]
        uv = face[2] if len(face) > 2 else patch_uv(fmat or mat, fi, len(idx))
        out_faces.append({"vertices": ["v%d" % i for i in idx], "uv": uv})
    op = {
        "op": "add_mesh",
        "name": name,
        "parent": parent,
        "origin": [round(float(c), 4) for c in origin],
        "texture": 0,
        "vertices": vmap,
        "faces": out_faces,
    }
    if rotation:
        op["rotation"] = list(rotation)
    OPS.append(op)


OX = [-0.55, 0.55, 1.0, 1.0, 0.55, -0.55, -1.0, -1.0]
OZ = [-1.0, -1.0, -0.55, 0.55, 1.0, 1.0, 0.55, -0.55]


def loft(name, parent, origin, rings, mat="jacket", caps=True, rotate=None):
    """rings: (y, half_width, half_depth, z_offset) sorted ascending by y."""
    rings = sorted(rings, key=lambda r: r[0])
    verts = []
    for r in rings:
        y, w, d = r[0], r[1], r[2]
        zo = r[3] if len(r) > 3 else 0.0
        xo = r[4] if len(r) > 4 else 0.0
        for k in range(8):
            verts.append((xo + w * OX[k], y, zo + d * OZ[k]))
    faces = []
    for b in range(len(rings) - 1):
        for i in range(8):
            a = b * 8 + i
            bb = b * 8 + (i + 1) % 8
            c = (b + 1) * 8 + (i + 1) % 8
            d = (b + 1) * 8 + i
            faces.append(([a, d, c, bb], mat))
    if caps:
        for i in range(1, 7):
            faces.append(([0, i, i + 1], mat))
        top = (len(rings) - 1) * 8
        for i in range(1, 7):
            faces.append(([top, top + i + 1, top + i], mat))
    add_mesh(name, parent, origin, verts, faces, mat=mat, rotation=rotate)


def box(name, parent, origin, mn, mx, mat, rotation=None):
    x0, y0, z0 = mn
    x1, y1, z1 = mx
    v = [
        (x0, y0, z0), (x1, y0, z0), (x1, y1, z0), (x0, y1, z0),
        (x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1),
    ]
    f = [
        ([4, 5, 6, 7], mat), ([1, 0, 3, 2], mat), ([5, 1, 2, 6], mat),
        ([0, 4, 7, 3], mat), ([7, 6, 2, 3], mat), ([0, 1, 5, 4], mat),
    ]
    add_mesh(name, parent, origin, v, f, mat=mat, rotation=rotation)


def rbox(name, parent, center, mn, mx, mat, rotation):
    box(name, parent, center, mn, mx, mat, rotation=rotation)


def strip(name, parent, origin, sections, mat, rotate=None):
    """sections: (x, y, z, half_width, half_thickness) vertical cloth strip."""
    v, f = [], []
    for s in sections:
        x, y, z, w, t = s
        v += [(x - w, y, z - t), (x + w, y, z - t), (x + w, y, z + t), (x - w, y, z + t)]
    for b in range(len(sections) - 1):
        for i in range(4):
            a = b * 4 + i
            bb = b * 4 + (i + 1) % 4
            c = (b + 1) * 4 + (i + 1) % 4
            d = (b + 1) * 4 + i
            f.append(([a, bb, c, d], mat))
    f.append(([0, 1, 2, 3], mat))
    t = (len(sections) - 1) * 4
    f.append(([t, t + 1, t + 2, t + 3], mat))
    add_mesh(name, parent, origin, v, f, mat=mat, orient=True, rotation=rotate)


def band(name, parent, origin, y0, y1, ow, od, iw, id_, mat, sides=8):
    """Closed ring (belt / cuff): outer and inner walls, top and bottom."""
    v, f = [], []
    for y, ww, dd in ((y0, ow, od), (y1, ow, od), (y0, iw, id_), (y1, iw, id_)):
        for i in range(sides):
            a = 2 * 3.141592653589793 * i / sides + 3.141592653589793 / sides
            v.append((ww * __import__("math").cos(a), y, dd * __import__("math").sin(a)))
    O0, O1, I0, I1 = 0, sides, sides * 2, sides * 3
    for i in range(sides):
        n = (i + 1) % sides
        f.append(([O0 + i, O1 + i, O1 + n, O0 + n], mat))
        f.append(([I0 + i, I0 + n, I1 + n, I1 + i], mat))
        f.append(([O1 + i, I1 + i, I1 + n, O1 + n], mat))
        f.append(([O0 + i, O0 + n, I0 + n, I0 + i], mat))
    add_mesh(name, parent, origin, v, f, mat=mat)


def wedge(name, parent, origin, base_w, base_d, tip, mat, rotation=None):
    v = [(-base_w, 0, -base_d), (base_w, 0, -base_d), (base_w, 0, base_d), (-base_w, 0, base_d), tip]
    f = [([0, 1, 2, 3], mat), ([0, 4, 1], mat), ([1, 4, 2], mat), ([2, 4, 3], mat), ([3, 4, 0], mat)]
    add_mesh(name, parent, origin, v, f, mat=mat, orient=True, rotation=rotation)


def boot(name, parent, origin, sections, mat, sole_mat):
    """Loft along Z with 6-gon cross-sections (flat bottom, rounded top)."""
    v, f = [], []
    for z, w, y0, h in sections:
        v += [(-w, y0, z), (w, y0, z), (w, y0 + h * 0.55, z),
              (w * 0.62, y0 + h, z), (-w * 0.62, y0 + h, z), (-w, y0 + h * 0.55, z)]
    for b in range(len(sections) - 1):
        for i in range(6):
            a = b * 6 + i
            bb = b * 6 + (i + 1) % 6
            c = (b + 1) * 6 + (i + 1) % 6
            d = (b + 1) * 6 + i
            f.append(([a, bb, c, d], mat))
    # Blockbench meshes allow at most 4 vertices per face: fan the 6-gon caps.
    for i in range(1, 5):
        f.append(([0, i, i + 1], mat))
    t = (len(sections) - 1) * 6
    for i in range(1, 5):
        f.append(([t, t + i + 1, t + i], mat))
    add_mesh(name, parent, origin, v, f, mat=mat, orient=True)


# ----------------------------------------------------------------- rig
group("BodyPivot", [0, 14.4, 0])
group("ArmL", [-4.8, 23.52, 0], "BodyPivot")
group("ElbowL", [-4.8, 19.04, 0], "ArmL")
group("WeaponL", [-4.8, 13.92, 0.4], "ElbowL")
group("ArmR", [4.8, 23.52, 0], "BodyPivot")
group("ElbowR", [4.8, 19.04, 0], "ArmR")
group("WeaponR", [4.8, 13.92, 0.4], "ElbowR")
group("LegL", [-2.4, 14.4, 0], "BodyPivot")
group("KneeL", [-2.4, 8.0, 0.16], "LegL")
group("FootL", [-2.4, 1.6, 0.32], "KneeL")
group("LegR", [2.4, 14.4, 0], "BodyPivot")
group("KneeR", [2.4, 8.0, 0.16], "LegR")
group("FootR", [2.4, 1.6, 0.32], "KneeR")
group("CloakPivot", [0, 22.72, -2.24], "BodyPivot")

# ----------------------------------------------------------------- torso
# pelvis -> waist -> ribs -> chest -> shoulder girdle -> neck base
loft("Torso", "BodyPivot", [0, 14.4, 0], [
    (0.0, 3.35, 2.45, 0.00),
    (1.5, 3.15, 2.35, 0.00),
    (3.2, 2.82, 2.08, 0.03),
    (5.0, 3.35, 2.35, 0.08),
    (6.8, 3.85, 2.65, 0.10),
    (8.3, 3.72, 2.48, 0.06),
    (9.25, 2.12, 1.92, 0.00),
], "jacket")

# inner shirt V at the open jacket collar
strip("ChestV", "BodyPivot", [0, 14.4, 0], [
    (0.0, 8.55, 2.47, 0.62, 0.09),
    (0.0, 6.1, 2.50, 0.34, 0.08),
    (0.0, 4.8, 2.36, 0.12, 0.07),
], "shirt")
# jacket lapels along the V
strip("LapelL", "BodyPivot", [0, 14.4, 0], [
    (-2.35, 8.45, 2.30, 0.42, 0.12),
    (-1.45, 6.3, 2.52, 0.30, 0.11),
    (-0.82, 4.9, 2.40, 0.16, 0.10),
], "trim")
strip("LapelR", "BodyPivot", [0, 14.4, 0], [
    (2.35, 8.45, 2.30, 0.42, 0.12),
    (1.45, 6.3, 2.52, 0.30, 0.11),
    (0.82, 4.9, 2.40, 0.16, 0.10),
], "jacket")
# diagonal leather harness
rbox("ChestStrap", "BodyPivot", [0, 14.4, 0], [-0.36, 2.3, 2.28], [0.36, 8.1, 2.55], "leather", [0, 0, 47])
box("StrapBuckle", "BodyPivot", [0, 14.4, 0], [-0.46, 4.9, 2.42], [0.46, 5.35, 2.62], "brass")

# short coat skirt (hips only, front open)
for k, (cx, cz, w) in enumerate([(-3.0, -1.55, 0.95), (3.0, -1.55, 0.95),
                                 (-1.55, -1.9, 1.0), (1.55, -1.9, 1.0)]):
    strip("CoatTail%d" % k, "BodyPivot", [0, 14.4, 0], [
        (cx * 0.72, 2.1, cz * 0.65, w, 0.18),
        (cx * 1.02, 0.3, cz * 0.95, w + 0.06, 0.20),
        (cx * 1.1, -1.35 + (k % 2) * 0.35, cz * 1.02, w - 0.04, 0.16),
    ], "jacket")
strip("CoatFrontL", "BodyPivot", [0, 14.4, 0], [(-2.1, 1.8, 1.95, 0.8, 0.16), (-2.3, -0.45, 2.02, 0.85, 0.17)], "jacket")
strip("CoatFrontR", "BodyPivot", [0, 14.4, 0], [(2.1, 1.8, 1.95, 0.8, 0.16), (2.3, -0.45, 2.02, 0.85, 0.17)], "jacket")

# belt / buckle / pouch / kunai
band("Belt", "BodyPivot", [0, 16.55, 0.02], -0.42, 0.58, 2.98, 2.28, 2.74, 2.05, "leather", 10)
box("Buckle", "BodyPivot", [0, 16.6, 2.3], [-0.52, -0.38, -0.10], [0.52, 0.38, 0.10], "brass")
box("Pouch", "BodyPivot", [3.0, 15.85, 1.55], [-0.95, -1.15, -0.55], [0.95, 1.05, 0.55], "leather")
box("PouchFlap", "BodyPivot", [3.0, 16.9, 1.74], [-1.0, -0.15, -0.26], [1.0, 0.17, 0.3], "leather")


def kunai(name, origin, rot):
    v = [(-0.04, 0.35, 0.15), (0.04, 0.35, 0.15), (0.04, 0.35, -0.15), (-0.04, 0.35, -0.15),
         (0.0, -2.75, 0.0), (0.0, -2.4, 0.38), (0.0, -2.4, -0.38)]
    f = [([0, 1, 4], "steel"), ([1, 2, 5], "steel"), ([2, 3, 6], "steel"), ([3, 0, 4], "steel"),
         ([0, 3, 2, 1], "steel"), ([4, 6, 5], "steel")]
    add_mesh(name + "Blade", "BodyPivot", origin, v, f, mat="steel", orient=True, rotation=rot)
    box(name + "Grip", "BodyPivot", origin, [-0.25, 0.3, -0.25], [0.25, 1.5, 0.25], "handle", rotation=rot)
    box(name + "Ring", "BodyPivot", origin, [-0.34, 1.5, -0.34], [0.34, 2.0, 0.34], "steel", rotation=rot)


kunai("KunaiA", [-4.1, 16.7, 2.45], [8, 18, 0])
kunai("KunaiB", [-4.35, 16.5, 1.75], [-4, 30, 6])

# ----------------------------------------------------------------- head
loft("Neck", "BodyPivot", [0, 23.55, 0], [
    (0.0, 0.7, 0.76), (1.8, 0.64, 0.70),
], "skin")
HEAD = [0, 25.15, 0]
loft("Head", "BodyPivot", HEAD, [
    (0.10, 0.78, 1.00, 0.30),
    (0.62, 1.12, 1.30, 0.24),
    (1.22, 1.40, 1.56, 0.14),
    (1.92, 1.54, 1.70, 0.05),
    (2.50, 1.49, 1.64, -0.02),
    (3.12, 1.20, 1.40, -0.10),
    (3.52, 0.60, 0.80, -0.16),
], "skin")
box("EarL", "BodyPivot", HEAD, [-1.56, 1.88, -0.24], [-1.4, 2.36, 0.10], "skin")
box("EarR", "BodyPivot", HEAD, [1.4, 1.88, -0.24], [1.56, 2.36, 0.10], "skin")
box("EarInnerL", "BodyPivot", HEAD, [-1.58, 1.98, -0.12], [-1.52, 2.22, 0.04], "skin")
box("EarInnerR", "BodyPivot", HEAD, [1.52, 1.98, -0.12], [1.58, 2.22, 0.04], "skin")

# mask: five plates wrapping the lower face (nose/mouth/chin)
import math
for ang in (-90, -45, 0, 45, 90):
    a = math.radians(ang)
    r = 1.55
    cx = math.sin(a) * r
    cz = math.cos(a) * r + 0.06
    cy = HEAD[1] + 0.92
    rbox("Mask%d" % (ang + 90), "BodyPivot", [cx, cy, cz],
         [-0.78, -0.66, -0.15], [0.78, 0.66, 0.17], "mask", [0, ang, 0])
box("MaskKnot", "BodyPivot", HEAD, [-0.4, 1.1, -1.78], [0.4, 1.5, -1.56], "mask")
strip("MaskTailA", "BodyPivot", HEAD, [(0.25, 1.18, -1.74, 0.2, 0.09), (0.48, 0.05, -2.0, 0.25, 0.1)], "mask")
strip("MaskTailB", "BodyPivot", HEAD, [(-0.2, 1.14, -1.76, 0.18, 0.08), (-0.42, 0.12, -1.96, 0.22, 0.09)], "mask")

# eyes: thin plates on the face plane, atlas halves
def eye_plate(name, cx, u0):
    x0, x1 = cx - 0.39, cx + 0.39
    y0, y1 = 2.22, 2.52
    z0, z1 = 1.755, 1.795
    v = [(x0, y0, z0), (x1, y0, z0), (x1, y1, z0), (x0, y1, z0),
         (x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1)]
    uv = [[u0 + 2, 226], [u0 + 46, 226], [u0 + 46, 202], [u0 + 2, 202]]
    f = [([4, 5, 6, 7], "mask", uv), ([1, 0, 3, 2], "mask"), ([5, 1, 2, 6], "mask"),
         ([0, 4, 7, 3], "mask"), ([7, 6, 2, 3], "mask"), ([0, 1, 5, 4], "mask")]
    add_mesh(name, "BodyPivot", HEAD, v, f, mat="mask")


eye_plate("EyeL", -0.62, 0)
eye_plate("EyeR", 0.62, 48)
rbox("BrowL", "BodyPivot", HEAD, [-1.02, 2.62, 1.77], [-0.24, 2.75, 1.86], "hair", [0, 0, -7])
rbox("BrowR", "BodyPivot", HEAD, [0.24, 2.62, 1.77], [1.02, 2.75, 1.86], "hair", [0, 0, 7])

# hair: skull cap, fringe, crown/nape spikes, sideburns, ponytail
loft("HairCap", "BodyPivot", HEAD, [
    (2.72, 1.57, 1.70, -0.08), (3.06, 1.5, 1.62, -0.10),
    (3.42, 1.22, 1.36, -0.14), (3.74, 0.58, 0.72, -0.18),
], "hair")
fringe = [(-1.2, 3.0, 1.18, -1.02, -0.6, 0.5), (-0.62, 3.08, 1.3, -0.66, -0.68, 0.52),
          (0.0, 3.12, 1.32, -0.12, -0.64, 0.52), (0.62, 3.08, 1.28, 0.5, -0.7, 0.5),
          (1.2, 3.0, 1.16, 0.98, -0.58, 0.47)]
for i, p in enumerate(fringe):
    wedge("Fringe%d" % i, "BodyPivot", [p[0], p[1], p[2]], 0.34, 0.16, [p[3], p[4], p[5]], "hair")
for i, p in enumerate([(-0.55, 3.5, -0.2, -0.7, 0.32, -0.34), (0.1, 3.56, -0.15, 0.25, 0.3, -0.48),
                       (0.7, 3.46, -0.2, 0.9, 0.28, -0.3)]):
    wedge("CrownSpike%d" % i, "BodyPivot", [p[0], p[1], p[2]], 0.28, 0.2, [p[3], p[4], p[5]], "hair")
wedge("NapeSpikeL", "BodyPivot", [-0.68, 2.8, -1.48], 0.34, 0.18, [-0.92, -0.5, -0.34], "hair")
wedge("NapeSpikeR", "BodyPivot", [0.64, 2.78, -1.48], 0.34, 0.18, [0.88, -0.55, -0.3], "hair")
box("SideburnL", "BodyPivot", HEAD, [-1.58, 2.02, 0.14], [-1.43, 2.78, 0.48], "hair")
box("SideburnR", "BodyPivot", HEAD, [1.43, 2.02, 0.14], [1.58, 2.78, 0.48], "hair")
strip("HairTail1", "BodyPivot", HEAD, [(0, 2.95, -1.55, 0.48, 0.28), (0.22, 2.18, -2.5, 0.44, 0.26)], "hair")
strip("HairTail2", "BodyPivot", HEAD, [(0.22, 2.18, -2.5, 0.44, 0.26), (0.55, 1.34, -3.3, 0.33, 0.2)], "hair")
strip("HairTail3", "BodyPivot", HEAD, [(0.55, 1.34, -3.3, 0.33, 0.2), (0.9, 0.55, -3.75, 0.15, 0.11)], "hair")
box("HairTie", "BodyPivot", HEAD, [-0.38, 2.78, -1.7], [0.38, 3.02, -1.5], "dark")

# ----------------------------------------------------------------- scarf / cape
for k in range(8):
    ang = k * 45 + 22.5
    a = math.radians(ang)
    r = 1.36
    cx, cz = math.sin(a) * r, math.cos(a) * r
    cy = 14.4 + 9.55
    rbox("Scarf%d" % k, "BodyPivot", [cx, cy, cz], [-0.55, -0.45, -0.28], [0.55, 0.45, 0.28], "scarf", [0, ang, 0])
strip("ScarfKnot", "BodyPivot", [0, 14.4, 0], [(-1.62, 9.5, 1.32, 0.4, 0.32), (-1.9, 8.75, 1.3, 0.27, 0.24)], "scarf")

# short ragged cape panels (upper back only)
for i, (cx, x0) in enumerate([(-3.0, -4.55), (0.0, -1.55), (3.0, 1.55)]):
    strip("Mantle%d" % i, "CloakPivot", [0, 22.72, -2.24], [
        (cx * 0.85, 0.95, -0.18, 1.5, 0.14),
        (cx * 1.05, 0.15, -0.30, 1.55, 0.16),
    ], "jacket")
# short ragged cape panels (upper back only)
for i, (cx, bottom) in enumerate([(-3.45, -4.6), (-1.15, -5.2), (1.15, -4.9), (3.45, -4.4)]):
    strip("Cape%d" % i, "CloakPivot", [0, 22.72, -2.24], [
        (cx * 0.92, 0.3, -0.32, 1.22, 0.14),
        (cx * 1.04, -2.0, -0.55, 1.26, 0.16),
        (cx * 1.14, bottom, -0.75, 1.18, 0.12),
    ], "jacket")
# scarf tail down the back-left
strip("ScarfTail", "CloakPivot", [0, 22.72, -2.24], [
    (-1.25, 1.6, 0.0, 0.45, 0.2), (-1.7, -1.5, -0.45, 0.42, 0.18), (-1.95, -6.2, -0.85, 0.28, 0.14),
], "scarf")

# ----------------------------------------------------------------- arms
def arm(side):
    s = "L" if side < 0 else "R"
    sx = side * 4.8
    # deltoid -> bicep -> elbow
    loft("ArmUpper" + s, "Arm" + s, [sx, 23.52, 0], [
        (-4.45, 0.74, 0.84, 0.0, -0.16),
        (-1.3, 1.08, 1.22, 0.0, -0.04),
        (0.45, 1.34, 1.42, 0.0, 0.0),
    ], "jacket")
    band("SleeveCuff" + s, "Arm" + s, [sx, 23.52, 0], -4.5, -4.22, 0.82, 0.92, 0.72, 0.82, "trim", 8)
    # elbow -> forearm -> wrist
    loft("Forearm" + s, "Elbow" + s, [sx, 19.04, 0], [
        (-4.5, 0.56, 0.66), (-1.9, 0.83, 0.92), (0.0, 0.78, 0.86),
    ], "wrap")
    band("WrapA" + s, "Elbow" + s, [sx, 19.04, 0], -2.35, -2.1, 0.88, 0.95, 0.8, 0.87, "leather", 8)
    band("WrapB" + s, "Elbow" + s, [sx, 19.04, 0], -3.5, -3.25, 0.74, 0.82, 0.66, 0.74, "leather", 8)
    # hand at the wrist pivot
    hx, hy, hz = sx, 13.92, 0.4
    wo = "Weapon" + s
    box("Palm" + s, wo, [hx, hy, hz], [-0.5, -1.35, -0.38], [0.5, -0.05, 0.52], "skin")
    if s == "R":
        for i in range(4):
            x0 = -0.48 + i * 0.24
            box("FingerR%d" % i, wo, [hx, hy, hz], [x0, -1.3, 0.4], [x0 + 0.21, -0.6, 0.66], "skin")
        rbox("ThumbR", wo, [hx - 0.44, hy - 0.82, hz + 0.0], [-0.16, -0.3, -0.24], [0.16, 0.3, 0.24], "skin", [0, 0, 18])
    else:
        for i in range(4):
            x0 = -0.47 + i * 0.24
            box("FingerL%d" % i, wo, [hx, hy, hz], [x0, -2.05, 0.12], [x0 + 0.21, -1.3, 0.46], "skin")
        rbox("ThumbL", wo, [hx + 0.45, hy - 0.9, hz - 0.02], [-0.16, -0.32, -0.24], [0.16, 0.32, 0.24], "skin", [0, 0, -16])


arm(1)
arm(-1)

# ----------------------------------------------------------------- legs
def leg(side):
    s = "L" if side < 0 else "R"
    sx = side * 2.4
    # thigh: hip -> mid -> knee
    loft("Thigh" + s, "Leg" + s, [sx, 14.4, 0], [
        (-6.3, 1.12, 1.36), (-2.1, 1.62, 1.9), (0.45, 1.58, 1.84),
    ], "hakama")
    band("PantsCuff" + s, "Leg" + s, [sx, 14.4, 0], -6.4, -6.08, 1.2, 1.44, 1.08, 1.3, "leather", 8)
    # shin: knee -> calf -> ankle
    loft("Shin" + s, "Knee" + s, [sx, 8.0, 0.16], [
        (-6.3, 0.58, 0.72), (-3.6, 1.0, 1.1), (-1.5, 1.02, 1.12), (0.05, 1.02, 1.16),
    ], "wrap")
    band("HakamaCuff" + s, "Knee" + s, [sx, 8.0, 0.16], -1.35, -0.95, 1.12, 1.22, 1.0, 1.1, "hakama", 8)
    band("ShinA" + s, "Knee" + s, [sx, 8.0, 0.16], -2.6, -2.35, 1.0, 1.08, 0.92, 1.0, "leather", 8)
    band("ShinB" + s, "Knee" + s, [sx, 8.0, 0.16], -4.4, -4.15, 0.86, 0.94, 0.78, 0.86, "leather", 8)
    # boot at the ankle pivot
    boot("Boot" + s, "Foot" + s, [sx, 1.6, 0.32], [
        (-1.15, 0.74, -1.35, 1.35), (-0.35, 0.9, -1.35, 1.45),
        (0.75, 0.92, -1.35, 1.05), (1.85, 0.9, -1.35, 0.6), (2.65, 0.55, -1.3, 0.35),
    ], "leather", "sole")
    box("Sole" + s, "Foot" + s, [sx, 1.6, 0.32], [-1.0, -1.62, -1.2], [1.0, -1.34, 2.8], "sole")
    band("Ankle" + s, "Foot" + s, [sx, 1.6, 0.32], -0.42, 0.04, 0.9, 0.96, 0.78, 0.84, "wrap", 8)
    box("Strap" + s, "Foot" + s, [sx, 1.6, 0.32], [-0.92, -1.25, 1.0], [0.92, -1.05, 1.35], "dark")
    box("ToeCap" + s, "Foot" + s, [sx, 1.6, 0.32], [-0.72, -1.36, 2.1], [0.72, -1.12, 2.62], "dark")


leg(1)
leg(-1)

# ----------------------------------------------------------------- katana
KO = [4.8, 13.92, 0.4]
box("Tsuka", "WeaponR", KO, [-0.3, -1.85, -0.38], [0.3, 2.15, 0.38], "handle")
box("Pommel", "WeaponR", KO, [-0.38, -2.08, -0.45], [0.38, -1.8, 0.45], "brass")
band("Tsuba", "WeaponR", KO, 2.15, 2.31, 0.8, 0.8, 0.15, 0.15, "brass", 8)
box("Habaki", "WeaponR", KO, [-0.23, 2.31, -0.3], [0.23, 2.72, 0.3], "brass")
BS = [(2.55, 0.02, 0.27, 0.07), (4.0, 0.09, 0.43, 0.085), (9.0, 0.25, 0.46, 0.085),
      (14.2, 0.48, 0.42, 0.075), (16.6, 0.74, 0.27, 0.06)]
bv, bf = [], []
for y, zc, hw, t in BS:
    bv += [(-t, y, zc - hw), (-t, y, zc + hw), (t, y, zc + hw), (t, y, zc - hw)]
bv.append((0, 17.45, 0.9))
for b in range(len(BS) - 1):
    for i in range(4):
        a = b * 4 + i
        bb = b * 4 + (i + 1) % 4
        c = (b + 1) * 4 + (i + 1) % 4
        d = b * 4 + i + 4
        bf.append(([a, d, c, bb], "blade"))
last = (len(BS) - 1) * 4
for i in range(4):
    bf.append(([last + i, last + (i + 1) % 4, len(bv) - 1], "blade"))
bf.append(([0, 1, 2, 3], "blade"))
# blade UV: u across (edge bright), v along the length
blade_faces = []
for idx, mat in bf:
    uv = []
    for i in idx:
        p = bv[i]
        u = 4 + (1 - (p[2] + 0.5) / 1.8) * 56
        v = 3 + (p[1] - 2.55) / 14.9 * 250
        uv.append([max(2, min(62, u)), max(2, min(254, v))])
    blade_faces.append((idx, mat, uv))
add_mesh("BladeKatana", "WeaponR", KO, bv, blade_faces, mat="blade", orient=True, rotation=[-122, 0, 10])
box("TsukaCordA", "WeaponR", KO, [-0.34, -0.5, -0.42], [0.34, -0.33, 0.42], "trim")
box("TsukaCordB", "WeaponR", KO, [-0.34, 0.6, -0.42], [0.34, 0.77, 0.42], "trim")

os.makedirs(OUT_DIR, exist_ok=True)
with open(os.path.join(OUT_DIR, "ops.json"), "w", encoding="utf-8") as f:
    json.dump(OPS, f, ensure_ascii=False)
with open(os.path.join(OUT_DIR, "edit_args.json"), "w", encoding="utf-8") as f:
    json.dump({"file": FILE, "operations": OPS}, f, ensure_ascii=False)

print("ops:", len(OPS))
print("groups:", sum(1 for o in OPS if o["op"] == "add_group"))
print("meshes:", sum(1 for o in OPS if o["op"] == "add_mesh"))
print("faces:", sum(len(o.get("faces", [])) for o in OPS if o["op"] == "add_mesh"))
