#!/usr/bin/env python3
"""Kenta skinned pilot: a single welded low-poly human body + clothes + katana.

The whole body (torso, neck, head, both arms, both legs) is ONE manifold mesh
built by lofting cross-sections; the arms are sewn into the shoulder openings
and the legs into the split pelvis, so the silhouette has no mannequin seams.
Clothing, mask, hair and the sword are separate closed shells layered on top.

16 model units = 1 m, hero stands on y=0 and faces +Z, 28.8 u tall.

Usage:
    python tools/gen_kenta_skinned.py                # write the .bbmodel
    python tools/gen_kenta_skinned.py --body-only    # body shell only (QA)
    python tools/gen_kenta_skinned.py --json         # stats as JSON

Output: assets_src/models/heroes/kenta_skinned.bbmodel (embedded 512 atlas).
The atlas grain is sampled from the project CC0 board, everything else is
painted here (gradients, folds, wear).
"""
from __future__ import annotations

import argparse
import base64
import io
import json
import math
import random
import sys
import uuid
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parents[1]
ATLAS_SRC = ROOT / "docs" / "models" / "cc0_textures.png"
OUT_PATH = ROOT / "assets_src" / "models" / "heroes" / "kenta_skinned.bbmodel"
TMP_PATH = ROOT / "assets_src" / "models" / "_tmp_kenta2" / "body_only.bbmodel"

U = 16.0                 # units per metre
RES = 512                # atlas size == project resolution
PATCH = 128              # atlas patch size in UV units

# patch grid: 4 x 4
ZONES = {
    "skin": (0, 0), "skin_dark": (1, 0), "jacket": (2, 0), "pants": (3, 0),
    "khaki": (0, 1), "scarf": (1, 1), "leather": (2, 1), "steel": (3, 1),
    "hair": (0, 2), "mask": (1, 2), "wrap": (2, 2), "iron": (3, 2),
    "gold": (0, 3), "eye": (1, 3), "shadow": (2, 3), "highlight": (3, 3),
}

# --------------------------------------------------------------------------
# atlas
# --------------------------------------------------------------------------
PATCHES = {
    "skin": ("stone", (0.50, 0.39, 0.33), (0.86, 0.74, 0.63), 0.55, 0.36),
    "skin_dark": ("stone", (0.45, 0.34, 0.29), (0.78, 0.65, 0.55), 0.50, 0.34),
    "jacket": ("metal", (0.13, 0.15, 0.20), (0.38, 0.41, 0.48), 0.42, 0.60),
    "pants": ("metal", (0.15, 0.15, 0.15), (0.40, 0.39, 0.33), 0.40, 0.52),
    "khaki": ("stone", (0.24, 0.22, 0.17), (0.54, 0.49, 0.39), 0.55, 0.45),
    "scarf": ("stone", (0.21, 0.20, 0.17), (0.62, 0.58, 0.48), 0.60, 0.42),
    "leather": ("wood", (0.15, 0.10, 0.07), (0.42, 0.29, 0.19), 0.50, 0.44),
    "steel": ("metal", (0.26, 0.29, 0.34), (0.86, 0.88, 0.91), 0.30, 0.75),
    "hair": ("stone", (0.07, 0.07, 0.10), (0.32, 0.33, 0.39), 0.35, 0.65),
    "mask": ("stone", (0.38, 0.36, 0.31), (0.79, 0.76, 0.69), 0.22, 0.40),
    "wrap": ("stone", (0.30, 0.29, 0.25), (0.70, 0.67, 0.58), 0.26, 0.42),
    "iron": ("wood", (0.07, 0.07, 0.08), (0.26, 0.24, 0.24), 0.40, 0.38),
    "gold": ("wood", (0.36, 0.26, 0.09), (0.86, 0.70, 0.31), 0.30, 0.55),
    "eye": ("ink", (0.02, 0.02, 0.03), (0.14, 0.11, 0.09), 0.10, 0.30),
    "shadow": ("ink", (0.04, 0.05, 0.06), (0.20, 0.21, 0.24), 0.15, 0.30),
    "highlight": ("stone", (0.52, 0.47, 0.38), (0.94, 0.90, 0.80), 0.18, 0.35),
}
SRC = {"stone": (0, 0), "wood": (512, 0), "metal": (1024, 0), "grass": (0, 512),
       "leather": (512, 512), "ink": (1024, 512)}
ORDER = ["skin", "skin_dark", "jacket", "pants", "khaki", "scarf", "leather", "steel",
         "hair", "mask", "wrap", "iron", "gold", "eye", "shadow", "highlight"]


def _crop(board, name, rng):
    x, y = SRC[name]
    x += rng.randint(0, 384)
    y += rng.randint(0, 384)
    return board.crop((x, y, x + PATCH, y + PATCH)).convert("L")


def _colorize(gray, dark, light, contrast):
    px = gray.load()
    out = Image.new("RGB", (PATCH, PATCH))
    op = out.load()
    k = 0.55 + contrast
    for y in range(PATCH):
        for x in range(PATCH):
            v = max(0.0, min(1.0, (px[x, y] / 255.0 - 0.5) * k + 0.5))
            op[x, y] = tuple(int(255 * (dark[i] + (light[i] - dark[i]) * v)) for i in range(3))
    return out


def _paint(tile, name, rng):
    w = h = PATCH
    overlay = Image.new("RGB", (w, h), (128, 128, 128))
    d = ImageDraw.Draw(overlay)
    for y in range(h):
        t = y / (h - 1)
        lift = int(18 * (1.0 - t) - 12 * t)
        d.line([(0, y), (w, y)], fill=(128 + lift,) * 3)
    folds = 2 if name in ("eye", "shadow", "steel", "gold") else 5
    for _ in range(folds):
        x0 = rng.randint(-20, w)
        y0 = rng.randint(-10, h)
        pts = []
        for i in range(9):
            t = i / 8.0
            pts.append((x0 + t * rng.randint(70, 150),
                        y0 + t * h * rng.uniform(0.5, 1.1) + math.sin(t * 6.0) * rng.randint(5, 12)))
        d.line(pts, fill=(128 + rng.randint(10, 26),) * 3, width=rng.randint(2, 6))
        d.line([(p[0] + 2, p[1] + 3) for p in pts], fill=(128 - rng.randint(12, 30),) * 3,
               width=rng.randint(1, 3))
    for _ in range(2 if name in ("eye", "skin") else 7):
        x0, y0 = rng.randint(0, w), rng.randint(0, h)
        ln = rng.randint(4, 16)
        d.line([(x0, y0), (x0 + ln, y0 + rng.randint(-2, 2))],
               fill=(150,) * 3 if rng.random() < 0.5 else (108,) * 3, width=1)
    overlay = overlay.filter(ImageFilter.GaussianBlur(1.4))
    out = Image.new("RGB", (w, h))
    pp, op, oo = tile.load(), overlay.load(), out.load()
    for y in range(h):
        for x in range(w):
            r, g, b = pp[x, y]
            m = (op[x, y][0] - 128) / 128.0
            oo[x, y] = (max(0, min(255, int(r * (1.0 + m * 0.55)))),
                        max(0, min(255, int(g * (1.0 + m * 0.55)))),
                        max(0, min(255, int(b * (1.0 + m * 0.55)))))
    return out


def _edge_shade(tile):
    mask = Image.new("L", (PATCH, PATCH), 0)
    ImageDraw.Draw(mask).rectangle((7, 7, PATCH - 8, PATCH - 8), fill=255)
    mask = mask.filter(ImageFilter.GaussianBlur(5))
    dark = Image.new("RGB", (PATCH, PATCH), (0, 0, 0))
    return Image.composite(tile, Image.blend(tile, dark, 0.14), mask)


def build_atlas() -> Image.Image:
    rng = random.Random(11)
    board = Image.open(ATLAS_SRC).convert("RGB")
    atlas = Image.new("RGB", (PATCH * 4, PATCH * 4), (0, 0, 0))
    for i, name in enumerate(ORDER):
        src, dark, light, grain, contrast = PATCHES[name]
        gray = _crop(board, src, rng).filter(ImageFilter.GaussianBlur(grain))
        tile = _edge_shade(_paint(_colorize(gray, dark, light, contrast), name, rng))
        atlas.paste(tile, ((i % 4) * PATCH, (i // 4) * PATCH))
    return atlas


# --------------------------------------------------------------------------
# mesh helpers
# --------------------------------------------------------------------------
class Mesh:
    def __init__(self, name: str, group: str, zone: str):
        self.name = name
        self.group = group
        self.zone = zone
        self.v: list[tuple] = []
        self.f: list[list[int]] = []

    def add(self, p) -> int:
        self.v.append((float(p[0]), float(p[1]), float(p[2])))
        return len(self.v) - 1

    def _push(self, ids, _inside=None):
        self.f.append(list(ids))

    def tri(self, ids, inside=None):
        self._push(ids)

    def quad(self, ids, inside=None):
        self._push([ids[0], ids[1], ids[2]])
        self._push([ids[0], ids[2], ids[3]])

    def ring(self, center, rx, rz, normal, sides, phase=0.0):
        if abs(normal[1]) > 0.9:
            u, v = (1.0, 0.0, 0.0), (0.0, 0.0, 1.0)
        else:
            u = _norm(_cross((0.0, 1.0, 0.0), normal))
            v = _norm(_cross(normal, u))
        out = []
        for i in range(sides):
            a = phase + i * 2.0 * math.pi / sides
            out.append(self.add((center[0] + u[0] * math.cos(a) * rx + v[0] * math.sin(a) * rz,
                                 center[1] + u[1] * math.cos(a) * rx + v[1] * math.sin(a) * rz,
                                 center[2] + u[2] * math.cos(a) * rx + v[2] * math.sin(a) * rz)))
        return out

    def band(self, A, B, ca, cb, skip=()):
        inside = tuple((ca[k] + cb[k]) / 2.0 for k in range(3))
        n = len(A)
        for i in range(n):
            if i in skip:
                continue
            j = (i + 1) % n
            self.quad([A[i], A[j], B[j], B[i]], inside)

    def cap(self, R, apex, inside):
        ci = self.add(apex)
        for i in range(len(R)):
            self.tri([R[i], R[(i + 1) % len(R)], ci], inside)

    def orient(self):
        """Make every face wind the same way (BFS over shared edges), then face out."""
        edge = {}
        for fi, f in enumerate(self.f):
            for i in range(len(f)):
                a, b = f[i], f[(i + 1) % len(f)]
                edge.setdefault((min(a, b), max(a, b)), []).append(fi)
        seen = [False] * len(self.f)
        for start in range(len(self.f)):
            if seen[start]:
                continue
            seen[start] = True
            comp = [start]
            stack = [start]
            while stack:
                fi = stack.pop()
                f = self.f[fi]
                for i in range(len(f)):
                    a, b = f[i], f[(i + 1) % len(f)]
                    for fj in edge[(min(a, b), max(a, b))]:
                        if fj == fi or seen[fj]:
                            continue
                        g = self.f[fj]
                        same = any(g[j] == a and g[(j + 1) % len(g)] == b
                                   for j in range(len(g)))
                        if same:
                            self.f[fj] = list(reversed(g))
                        seen[fj] = True
                        comp.append(fj)
                        stack.append(fj)
            vol = 0.0
            for fi in comp:
                f = self.f[fi]
                for i in range(1, len(f) - 1):
                    a, b, c = self.v[f[0]], self.v[f[i]], self.v[f[i + 1]]
                    vol += (a[0] * (b[1] * c[2] - c[1] * b[2])
                            - a[1] * (b[0] * c[2] - c[0] * b[2])
                            + a[2] * (b[0] * c[1] - c[0] * b[1])) / 6.0
            if vol < 0:
                for fi in comp:
                    self.f[fi] = list(reversed(self.f[fi]))
        return self

    def volume(self):
        vol = 0.0
        for f in self.f:
            for i in range(1, len(f) - 1):
                a, b, c = self.v[f[0]], self.v[f[i]], self.v[f[i + 1]]
                vol += (a[0] * (b[1] * c[2] - c[1] * b[2])
                        - a[1] * (b[0] * c[2] - c[0] * b[2])
                        + a[2] * (b[0] * c[1] - c[0] * b[1])) / 6.0
        return vol

    def audit(self):
        edges = {}
        for f in self.f:
            for i in range(len(f)):
                k = (f[i], f[(i + 1) % len(f)])
                edges[k] = edges.get(k, 0) + 1
        open_e = dup_e = 0
        for (a, b), c in edges.items():
            if (b, a) not in edges:
                open_e += 1
            if c > 1:
                dup_e += 1
        return {"open": open_e, "dup": dup_e, "volume": round(self.volume(), 7)}


def _sub(a, b):
    return (a[0] - b[0], a[1] - b[1], a[2] - b[2])


def _cross(a, b):
    return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


def _dot(a, b):
    return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]


def _norm(a):
    ln = math.sqrt(_dot(a, a)) or 1.0
    return (a[0] / ln, a[1] / ln, a[2] / ln)


def mirror_copy(m: Mesh, v_start: int, f_start: int, vmap: dict):
    """Mirror in X everything added since v_start / f_start; keep outward winding."""
    local = {}
    for i in range(v_start, len(m.v)):
        p = m.v[i]
        local[i] = len(m.v)
        m.v.append((-p[0], p[1], p[2]))
    for f in m.f[f_start:]:
        src = [vmap.get(i, i) if i < v_start else local[i] for i in f]
        m.f.append(list(reversed(src)))


def loft(m: Mesh, rings, sides, phase=0.0, skip_last=(), cap_last=True, cap_first=True):
    """rings: list of (y, rx, rz, cz); returns ring index lists."""
    idx = []
    centers = []
    for y, rx, rz, cz in rings:
        c = (0.0, y, cz)
        idx.append(m.ring(c, rx, rz, (0.0, 1.0, 0.0), sides, phase))
        centers.append(c)
    for k in range(len(idx) - 1):
        m.band(idx[k], idx[k + 1], centers[k], centers[k + 1], skip_last if k == 0 else ())
    return idx, centers


# --------------------------------------------------------------------------
# body: one welded shell
# --------------------------------------------------------------------------
TORSO = [
    (0.845, 0.128, 0.094, 0.008),
    (0.935, 0.155, 0.114, 0.004),
    (1.045, 0.140, 0.102, 0.006),
    (1.170, 0.172, 0.120, 0.004),
    (1.310, 0.208, 0.132, 0.000),
    (1.360, 0.216, 0.133, -0.001),
    (1.425, 0.240, 0.130, -0.004),
    (1.470, 0.212, 0.120, -0.003),
    (1.505, 0.138, 0.100, 0.000),
    (1.525, 0.080, 0.082, 0.002),
]
HEAD = [
    (1.575, 0.052, 0.058, 0.004),
    (1.600, 0.060, 0.072, 0.012),
    (1.635, 0.072, 0.084, 0.010),
    (1.672, 0.078, 0.089, 0.004),
    (1.710, 0.079, 0.089, 0.000),
    (1.748, 0.075, 0.084, -0.003),
    (1.782, 0.058, 0.066, -0.008),
    (1.800, 0.029, 0.035, -0.012),
]
ARM = [  # x, y, z, radius, normal
    (0.245, 1.395, -0.004, 0.038, (0.72, -0.69, 0.0)),
    (0.285, 1.330, 0.000, 0.042, (0.14, -0.99, 0.0)),
    (0.293, 1.250, 0.000, 0.039, (0.0, -1.0, 0.0)),
    (0.296, 1.205, 0.000, 0.0375, (0.0, -1.0, 0.0)),
    (0.297, 1.190, 0.000, 0.0370, (0.0, -1.0, 0.0)),
    (0.298, 1.172, 0.000, 0.0375, (0.0, -1.0, 0.0)),
    (0.299, 1.100, 0.004, 0.0400, (0.0, -1.0, 0.0)),
    (0.300, 1.020, 0.004, 0.0340, (0.0, -1.0, 0.0)),
    (0.300, 0.948, 0.002, 0.0290, (0.0, -1.0, 0.0)),
]
LEG = [  # y, radius
    (0.800, 0.086), (0.690, 0.080), (0.570, 0.068), (0.522, 0.058),
    (0.492, 0.0555), (0.466, 0.0555), (0.400, 0.0590), (0.300, 0.049),
    (0.185, 0.0355), (0.120, 0.0325),
]


def build_body() -> Mesh:
    m = Mesh("Body", "Body", "skin")
    T, C = [], []
    for y, rx, rz, cz in TORSO:
        c = (0.0, y, cz)
        T.append(m.ring(c, rx, rz, (0.0, 1.0, 0.0), 8, math.pi / 8))
        C.append(c)
    # crotch verts sit exactly on the rim chord between the two front / back verts
    cf = m.add((0.0, TORSO[0][0], TORSO[0][2] * math.sin(math.radians(67.5))))
    cb = m.add((0.0, TORSO[0][0], -TORSO[0][2] * math.sin(math.radians(67.5))))
    for k in range(len(T) - 1):
        if k == 0:
            m.band(T[0], T[1], C[0], C[1], (1, 5))
            m.tri([T[0][1], cf, T[1][1]], (0.0, 0.89, 0.06))
            m.quad([cf, T[0][2], T[1][2], T[1][1]], (0.0, 0.89, 0.06))
            m.tri([T[0][5], cb, T[1][5]], (0.0, 0.89, -0.06))
            m.quad([cb, T[0][6], T[1][6], T[1][5]], (0.0, 0.89, -0.06))
        else:
            m.band(T[k], T[k + 1], C[k], C[k + 1], (7, 3) if k == 5 else ())
    H, HC = [], []
    for y, rx, rz, cz in HEAD:
        c = (0.0, y, cz)
        H.append(m.ring(c, rx, rz, (0.0, 1.0, 0.0), 8, math.pi / 8))
        HC.append(c)
    m.band(T[-1], H[0], C[-1], HC[0])
    for k in range(len(H) - 1):
        m.band(H[k], H[k + 1], HC[k], HC[k + 1])
    m.cap(H[-1], (0.0, 1.812, -0.012), (0.0, 1.780, -0.010))

    # right arm sewn into the hole between torso rings 4 and 5
    v0, f0 = len(m.v), len(m.f)
    hole = [T[5][7], T[6][7], T[6][0], T[5][0]]      # back-bottom, back-top, front-top, front-bottom
    rings = []
    for x, y, z, r, nrm in ARM:
        rings.append(m.ring((x, y, z), r, r, nrm, 8, 0.0))
    # 4 -> 8 bridge: hole corners land on ring verts 7,1,3,5
    corners = [7, 1, 3, 5]
    ins = (0.19, 1.368, 0.0)
    for i in range(4):
        a, b = hole[i], hole[(i + 1) % 4]
        c, e = corners[i], corners[(i + 1) % 4]
        d = (c + 1) % 8
        m.tri([a, b, rings[0][e]], ins)
        m.tri([a, rings[0][e], rings[0][d]], ins)
        m.tri([a, rings[0][d], rings[0][c]], ins)
    for k in range(len(rings) - 1):
        m.band(rings[k], rings[k + 1], (ARM[k][0], ARM[k][1], ARM[k][2]),
               (ARM[k + 1][0], ARM[k + 1][1], ARM[k + 1][2]))
    m.cap(rings[-1], (0.300, 0.936, 0.002), (0.300, 0.960, 0.002))
    mirror_copy(m, v0, f0, {T[6][7]: T[6][4], T[6][0]: T[6][3],
                            T[5][0]: T[5][3], T[5][7]: T[5][4]})

    # split pelvis, right leg, then mirror
    r0 = T[0]
    loop = [cf, r0[1], r0[0], r0[7], r0[6], cb]     # inner-front .. inner-back
    v0, f0 = len(m.v), len(m.f)
    rings = []
    for y, r in LEG:
        rings.append(m.ring((0.15, y, 0.0), r, r, (0.0, 1.0, 0.0), 6, math.pi / 6))
    for j in range(6):
        m.quad([loop[j], loop[(j + 1) % 6], rings[0][(2 - (j + 1)) % 6], rings[0][(2 - j) % 6]],
               (0.075, 0.822, 0.0))
    for k in range(len(rings) - 1):
        m.band(rings[k], rings[k + 1], (0.15, LEG[k][0], 0.0), (0.15, LEG[k + 1][0], 0.0))
    m.cap(rings[-1], (0.15, 0.108, 0.0), (0.15, 0.132, 0.0))
    mirror_copy(m, v0, f0, {r0[0]: r0[3], r0[1]: r0[2], r0[6]: r0[5], r0[7]: r0[4],
                            cf: cf, cb: cb})
    return m


# --------------------------------------------------------------------------
# hands, boots
# --------------------------------------------------------------------------
def build_hand(sign: int) -> Mesh:
    m = Mesh("Hand" + ("R" if sign > 0 else "L"), "Body", "skin")
    if sign < 0:
        m.name = "HandL"
    palm = [(0.958, 0.029, 0.026, 0.008), (0.930, 0.036, 0.029, 0.010),
            (0.895, 0.038, 0.030, 0.012), (0.872, 0.034, 0.028, 0.012)]
    idx, cen = loft(m, palm, 6, phase=math.pi / 6)
    m.cap(idx[0], (sign * 0.30, 0.965, 0.008), (sign * 0.30, 0.940, 0.008))
    m.cap(idx[-1], (sign * 0.30, 0.866, 0.012), (sign * 0.30, 0.892, 0.012))
    fingers = [(-0.024, 0.800), (-0.008, 0.792), (0.008, 0.798), (0.023, 0.812)]
    for dx, y_end in fingers:
        a = m.ring((sign * (0.30 + dx), 0.884, 0.010), 0.0090, 0.0090, (0, -1, 0), 4)
        b = m.ring((sign * (0.30 + dx * 1.15), y_end, 0.012), 0.0072, 0.0072, (0, -1, 0), 4)
        m.band(a, b, (sign * (0.30 + dx), 0.884, 0.010), (sign * (0.30 + dx * 1.15), y_end, 0.012))
        m.cap(a, (sign * (0.30 + dx), 0.892, 0.010), (sign * (0.30 + dx), 0.874, 0.010))
        m.cap(b, (sign * (0.30 + dx * 1.15), y_end - 0.006, 0.012),
              (sign * (0.30 + dx * 1.15), y_end + 0.004, 0.012))
    # thumb, pointing forward
    a = m.ring((sign * 0.290, 0.930, 0.040), 0.010, 0.010, (0, -0.35, 1), 4)
    b = m.ring((sign * 0.283, 0.892, 0.058), 0.008, 0.008, (0, -0.35, 1), 4)
    m.band(a, b, (sign * 0.29, 0.930, 0.040), (sign * 0.283, 0.892, 0.058))
    m.cap(a, (sign * 0.29, 0.938, 0.038), (sign * 0.29, 0.920, 0.042))
    m.cap(b, (sign * 0.283, 0.884, 0.064), (sign * 0.283, 0.900, 0.052))
    return m


def build_boot(sign: int) -> Mesh:
    m = Mesh("FootR" if sign > 0 else "FootL", "Body", "leather")
    rings = [(0.160, 0.038, 0.045, 0.010), (0.105, 0.045, 0.080, 0.028),
             (0.055, 0.048, 0.110, 0.038), (0.010, 0.046, 0.112, 0.038)]
    idx = [m.ring((sign * 0.15, y, cz), rx, rz, (0, 1, 0), 6, math.pi / 6)
           for y, rx, rz, cz in rings]
    for k in range(len(idx) - 1):
        m.band(idx[k], idx[k + 1], (sign * 0.15, rings[k][0], rings[k][3]),
               (sign * 0.15, rings[k + 1][0], rings[k + 1][3]))
    m.cap(idx[0], (sign * 0.15, 0.168, 0.010), (sign * 0.15, 0.140, 0.010))
    m.cap(idx[-1], (sign * 0.15, 0.004, 0.038), (sign * 0.15, 0.030, 0.038))
    return m


# --------------------------------------------------------------------------
# outfit
# --------------------------------------------------------------------------
def tube(m, rings, sides, phase=0.0, cx=0.0):
    idx, cen = loft(m, rings, sides, phase=phase)
    if cx:
        pass
    return idx, cen


def build_outfit() -> list[Mesh]:
    out: list[Mesh] = []

    j = Mesh("Jacket", "Outfit", "jacket")
    idx, cen = loft(j, [
        (0.925, 0.170, 0.128, 0.004), (0.985, 0.167, 0.126, 0.004),
        (1.045, 0.154, 0.116, 0.006), (1.120, 0.176, 0.126, 0.006),
        (1.210, 0.198, 0.138, 0.004), (1.300, 0.222, 0.146, 0.000),
        (1.365, 0.232, 0.148, -0.001), (1.425, 0.252, 0.143, -0.004),
        (1.462, 0.226, 0.132, -0.003), (1.492, 0.158, 0.110, 0.000),
        (1.512, 0.118, 0.098, 0.002)], 8, math.pi / 8)
    j.cap(idx[0], (0.0, 0.917, 0.004), (0.0, 0.944, 0.004))
    j.cap(idx[-1], (0.0, 1.522, 0.002), (0.0, 1.498, 0.002))
    out.append(j)

    # standing collar
    col = Mesh("Collar", "Outfit", "jacket")
    idx, cen = loft(col, [(1.470, 0.112, 0.104, 0.000), (1.500, 0.106, 0.100, 0.002),
                          (1.528, 0.094, 0.092, 0.004)], 8, math.pi / 8)
    col.cap(idx[0], (0.0, 1.462, 0.000), (0.0, 1.484, 0.000))
    col.cap(idx[-1], (0.0, 1.536, 0.004), (0.0, 1.514, 0.004))
    out.append(col)

    # sleeves
    for sign, name in ((1, "SleeveR"), (-1, "SleeveL")):
        s = Mesh(name, "Outfit", "jacket")
        rings = [(0.232, 1.414, -0.004, 0.022, (0.80, -0.60, 0)),
                 (0.248, 1.398, -0.005, 0.064, (0.72, -0.69, 0)),
                 (0.287, 1.330, 0.000, 0.051, (0.14, -0.99, 0)),
                 (0.294, 1.248, 0.000, 0.048, (0, -1, 0)),
                 (0.296, 1.204, 0.000, 0.0465, (0, -1, 0)),
                 (0.299, 1.178, 0.000, 0.0475, (0, -1, 0))]
        rr = [s.ring((sign * x, y, z), r, r, n, 8, 0.0) for x, y, z, r, n in rings]
        for k in range(len(rr) - 1):
            s.band(rr[k], rr[k + 1], (sign * rings[k][0], rings[k][1], rings[k][2]),
                   (sign * rings[k + 1][0], rings[k + 1][1], rings[k + 1][2]))
        s.cap(rr[0], (sign * 0.230, 1.420, -0.004), (sign * 0.230, 1.398, -0.004))
        s.cap(rr[-1], (sign * 0.299, 1.168, 0.0), (sign * 0.299, 1.192, 0.0))
        out.append(s)

    # forearm wraps
    for sign, name in ((1, "WrapForeR"), (-1, "WrapForeL")):
        w = Mesh(name, "Outfit", "wrap")
        rr = [w.ring((sign * 0.299, y, 0.002), r, r, (0, -1, 0), 6, math.pi / 6)
              for y, r in [(1.150, 0.049), (1.080, 0.048), (1.010, 0.042), (0.952, 0.037)]]
        for k in range(3):
            w.band(rr[k], rr[k + 1], (sign * 0.299, [1.150, 1.080, 1.010, 0.952][k], 0.002),
                   (sign * 0.299, [1.150, 1.080, 1.010, 0.952][k + 1], 0.002))
        w.cap(rr[0], (sign * 0.299, 1.162, 0.002), (sign * 0.299, 1.136, 0.002))
        w.cap(rr[-1], (sign * 0.299, 0.940, 0.002), (sign * 0.299, 0.966, 0.002))
        out.append(w)

    # pants: hip block + legs
    hip = Mesh("PantsHip", "Outfit", "pants")
    idx, cen = loft(hip, [(1.070, 0.156, 0.124, 0.004), (1.010, 0.162, 0.128, 0.002),
                          (0.950, 0.168, 0.132, 0.000), (0.895, 0.164, 0.128, 0.000),
                          (0.850, 0.152, 0.118, 0.000), (0.800, 0.128, 0.104, 0.000),
                          (0.772, 0.104, 0.088, 0.000)], 8, math.pi / 8)
    hip.cap(idx[0], (0.0, 1.080, 0.004), (0.0, 1.054, 0.004))
    hip.cap(idx[-1], (0.0, 0.762, 0.000), (0.0, 0.792, 0.000))
    out.append(hip)
    for sign, name in ((1, "PantsR"), (-1, "PantsL")):
        p = Mesh(name, "Outfit", "pants")
        rr = [p.ring((sign * 0.15, y, 0.0), r, r, (0, 1, 0), 6, math.pi / 6)
              for y, r in [(1.020, 0.118), (0.950, 0.122), (0.850, 0.118), (0.720, 0.107),
                           (0.600, 0.096), (0.520, 0.087), (0.440, 0.078)]]
        for k in range(6):
            p.band(rr[k], rr[k + 1], (sign * 0.15, [1.020, 0.950, 0.850, 0.720, 0.600, 0.520, 0.440][k], 0),
                   (sign * 0.15, [1.020, 0.950, 0.850, 0.720, 0.600, 0.520, 0.440][k + 1], 0))
        p.cap(rr[0], (sign * 0.15, 1.032, 0.0), (sign * 0.15, 1.004, 0.0))
        p.cap(rr[-1], (sign * 0.15, 0.428, 0.0), (sign * 0.15, 0.456, 0.0))
        out.append(p)

    # shin wraps
    for sign, name in ((1, "WrapShinR"), (-1, "WrapShinL")):
        w = Mesh(name, "Outfit", "wrap")
        ys = [0.430, 0.360, 0.280, 0.200, 0.150]
        rs = [0.080, 0.076, 0.066, 0.055, 0.052]
        rr = [w.ring((sign * 0.15, y, 0.0), r, r, (0, 1, 0), 6, math.pi / 6)
              for y, r in zip(ys, rs)]
        for k in range(len(rr) - 1):
            w.band(rr[k], rr[k + 1], (sign * 0.15, ys[k], 0.0), (sign * 0.15, ys[k + 1], 0.0))
        w.cap(rr[0], (sign * 0.15, 0.440, 0.0), (sign * 0.15, 0.414, 0.0))
        w.cap(rr[-1], (sign * 0.15, 0.140, 0.0), (sign * 0.15, 0.166, 0.0))
        out.append(w)

    # belt + buckle
    b = Mesh("Belt", "Outfit", "leather")
    idx, cen = loft(b, [(1.015, 0.172, 0.136, 0.002), (1.062, 0.170, 0.134, 0.002)], 8, math.pi / 8)
    b.cap(idx[0], (0.0, 1.006, 0.002), (0.0, 1.030, 0.002))
    b.cap(idx[-1], (0.0, 1.070, 0.002), (0.0, 1.046, 0.002))
    out.append(b)
    bk = Mesh("Buckle", "Outfit", "gold")
    _box(bk, -0.030, 0.030, 1.020, 1.052, 0.132, 0.148)
    out.append(bk)
    # hanging belt end
    bt = Mesh("BeltTail", "Outfit", "leather")
    _box(bt, 0.052, 0.082, 0.960, 1.020, 0.126, 0.140)
    out.append(bt)

    # shoulder mantle (cloak only on the shoulders)
    mn = Mesh("Mantle", "Outfit", "scarf")
    idx, cen = loft(mn, [(1.585, 0.088, 0.084, 0.004), (1.548, 0.104, 0.096, 0.002),
                         (1.508, 0.134, 0.118, 0.000), (1.468, 0.205, 0.158, -0.002),
                         (1.432, 0.262, 0.184, -0.004), (1.398, 0.256, 0.180, -0.004),
                         (1.408, 0.200, 0.142, -0.004)], 8, math.pi / 8)
    mn.cap(idx[0], (0.0, 1.594, 0.004), (0.0, 1.568, 0.004))
    mn.cap(idx[-1], (0.0, 1.416, -0.004), (0.0, 1.390, -0.004))
    out.append(mn)
    for i, (ang, ln, wd) in enumerate([(-2.5, 0.050, 0.048), (-1.5, 0.030, 0.040),
                                       (-0.5, 0.058, 0.046), (0.6, 0.036, 0.042),
                                       (1.5, 0.048, 0.044), (2.4, 0.030, 0.038)]):
        t = Mesh("MantleTatter%d" % i, "Outfit", "scarf")
        x = math.sin(ang) * 0.238
        z = -math.cos(ang) * 0.166 - 0.005
        a = t.ring((x, 1.404, z), wd, 0.016, (0, 1, 0), 4, math.pi / 4)
        b = t.ring((x * 1.05, 1.372 - ln, z), wd * 0.55, 0.011, (0, 1, 0), 4, math.pi / 4)
        t.band(a, b, (x, 1.404, z), (x * 1.05, 1.372 - ln, z))
        t.cap(a, (x, 1.412, z), (x, 1.392, z))
        t.cap(b, (x * 1.05, 1.364 - ln, z), (x * 1.05, 1.384 - ln, z))
        out.append(t)

    # mask over the lower face
    mk = Mesh("Mask", "Outfit", "mask")
    idx, cen = loft(mk, [(1.560, 0.040, 0.054, 0.020), (1.590, 0.064, 0.078, 0.014),
                         (1.630, 0.076, 0.088, 0.008), (1.668, 0.081, 0.092, 0.004),
                         (1.700, 0.081, 0.091, 0.001)], 8, math.pi / 8)
    mk.cap(idx[0], (0.0, 1.552, 0.020), (0.0, 1.578, 0.020))
    mk.cap(idx[-1], (0.0, 1.706, 0.001), (0.0, 1.682, 0.001))
    out.append(mk)

    # hair cap, tufts, ponytail
    hr = Mesh("Hair", "Outfit", "hair")
    idx, cen = loft(hr, [(1.712, 0.073, 0.083, 0.002), (1.726, 0.086, 0.097, 0.001),
                         (1.752, 0.083, 0.093, -0.002), (1.780, 0.067, 0.076, -0.006),
                         (1.798, 0.044, 0.051, -0.010), (1.808, 0.016, 0.020, -0.012)], 8,
                    math.pi / 8)
    hr.cap(idx[0], (0.0, 1.704, 0.002), (0.0, 1.730, 0.002))
    hr.cap(idx[-1], (0.0, 1.812, -0.012), (0.0, 1.788, -0.012))
    out.append(hr)
    for i, (dx, dy, dz) in enumerate([(-0.040, 0.030, 0.074), (0.0, 0.042, 0.084),
                                      (0.042, 0.026, 0.072)]):
        tf = Mesh("HairTuft%d" % i, "Outfit", "hair")
        a = tf.ring((dx, 1.742, dz), 0.025, 0.012, (0, 1, 0), 4, math.pi / 4)
        b = tf.ring((dx * 1.15, 1.712 - dy * 0.3, dz + 0.008), 0.012, 0.008, (0, 1, 0), 4, math.pi / 4)
        tf.band(a, b, (dx, 1.742, dz), (dx * 1.15, 1.712, dz))
        tf.cap(a, (dx, 1.750, dz), (dx, 1.732, dz))
        tf.cap(b, (dx * 1.15, 1.702 - dy * 0.3, dz), (dx * 1.15, 1.720, dz))
        out.append(tf)
    pt = Mesh("Ponytail", "Outfit", "hair")
    pts = [(1.780, 0.050, 0.034, -0.086), (1.735, 0.048, 0.032, -0.110),
           (1.670, 0.042, 0.028, -0.132), (1.610, 0.034, 0.024, -0.150),
           (1.550, 0.023, 0.017, -0.167), (1.495, 0.011, 0.009, -0.179)]
    rr = [pt.ring((0, y, z), rx, rz, (0, 1, 0), 4, math.pi / 4) for y, rx, rz, z in pts]
    for k in range(len(rr) - 1):
        pt.band(rr[k], rr[k + 1], (0, pts[k][0], pts[k][3]), (0, pts[k + 1][0], pts[k + 1][3]))
    pt.cap(rr[0], (0.0, 1.790, -0.086), (0.0, 1.766, -0.086))
    pt.cap(rr[-1], (0.0, 1.485, -0.181), (0.0, 1.510, -0.179))
    out.append(pt)

    # eyes and brows
    for name, x0, x1, y0, y1 in (("EyeR", 0.014, 0.045, 1.702, 1.714),
                                 ("EyeL", -0.045, -0.014, 1.702, 1.714),
                                 ("BrowR", 0.011, 0.048, 1.723, 1.731),
                                 ("BrowL", -0.048, -0.011, 1.723, 1.731)):
        e = Mesh(name, "Outfit", "eye" if name.startswith("Eye") else "hair")
        _box(e, x0, x1, y0, y1, 0.080, 0.093)
        out.append(e)

    # jacket lapels
    for sign, name in ((1, "LapelR"), (-1, "LapelL")):
        lp = Mesh(name, "Outfit", "jacket")
        rr = [lp.ring((sign * -0.030, y, z), w, 0.011, (0, 1, 0), 4, math.pi / 4)
              for y, w, z in [(1.455, 0.082, 0.146), (1.300, 0.074, 0.150),
                              (1.160, 0.064, 0.136), (1.085, 0.056, 0.130)]]
        for k in range(3):
            lp.band(rr[k], rr[k + 1], (sign * -0.03, 1.3, 0.14), (sign * -0.03, 1.1, 0.14))
        lp.cap(rr[0], (sign * -0.03, 1.466, 0.146), (sign * -0.03, 1.442, 0.146))
        lp.cap(rr[-1], (sign * -0.03, 1.073, 0.130), (sign * -0.03, 1.097, 0.130))
        out.append(lp)
    return out


def _box(m: Mesh, x0, x1, y0, y1, z0, z1):
    v = [m.add(p) for p in ((x0, y0, z0), (x1, y0, z0), (x1, y1, z0), (x0, y1, z0),
                            (x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1))]
    faces = [(4, 5, 6), (4, 6, 7), (1, 0, 3), (1, 3, 2), (5, 1, 2), (5, 2, 6),
             (0, 4, 7), (0, 7, 3), (0, 1, 5), (0, 5, 4), (3, 7, 6), (3, 6, 2)]
    c = ((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2)
    for f in faces:
        m.tri([v[i] for i in f], c)


def build_weapon() -> Mesh:
    m = Mesh("Katana", "Weapon", "iron")
    a = (-0.170, 0.960, -0.180)
    b = (0.205, 1.440, -0.200)
    c = (0.300, 1.565, -0.208)
    _seg(m, a, b, 0.024, 0.020, 4)
    _seg(m, (b[0] + 0.012, b[1] + 0.012, b[2]), c, 0.016, 0.014, 4)
    return m


def _seg(m: Mesh, a, b, r1, r2, sides):
    d = _sub(b, a)
    dz = _norm(d)
    up = (0.0, 0.0, 1.0) if abs(dz[1]) > 0.9 else (0.0, 1.0, 0.0)
    ax = _norm(_cross(up, dz))
    ay = _cross(dz, ax)
    rings = []
    for t, r in ((0.0, r1), (1.0, r2)):
        cc = (a[0] + d[0] * t, a[1] + d[1] * t, a[2] + d[2] * t)
        rr = []
        for i in range(sides):
            ang = math.pi / sides + i * 2 * math.pi / sides
            rr.append(m.add((cc[0] + ax[0] * r * math.cos(ang) + ay[0] * r * math.sin(ang),
                             cc[1] + ax[1] * r * math.cos(ang) + ay[1] * r * math.sin(ang),
                             cc[2] + ax[2] * r * math.cos(ang) + ay[2] * r * math.sin(ang))))
        rings.append(rr)
    m.band(rings[0], rings[1], a, b)
    m.cap(rings[0], (a[0] - dz[0] * 0.01, a[1] - dz[1] * 0.01, a[2] - dz[2] * 0.01),
          (a[0] + dz[0] * 0.01, a[1] + dz[1] * 0.01, a[2] + dz[2] * 0.01))
    m.cap(rings[1], (b[0] + dz[0] * 0.01, b[1] + dz[1] * 0.01, b[2] + dz[2] * 0.01),
          (b[0] - dz[0] * 0.01, b[1] - dz[1] * 0.01, b[2] - dz[2] * 0.01))


# --------------------------------------------------------------------------
# export
# --------------------------------------------------------------------------
def uv_for(zone: str, p) -> tuple[float, float]:
    col, row = ZONES[zone]
    if zone == "eye":
        return col * PATCH + 64.0, row * PATCH + 64.0
    nx = max(0.04, min(0.96, 0.5 + p[0] * 1.55))
    ny = max(0.04, min(0.96, (1.82 - p[1]) / 1.80))
    return col * PATCH + 10.0 + 108.0 * nx, row * PATCH + 10.0 + 108.0 * ny


def key(i: int) -> str:
    alphabet = "abcdefghijklmnopqrstuvwxyz0123456789"
    s = ""
    n = i
    for _ in range(4):
        s += alphabet[n % 36]
        n //= 36
    return s


def element(m: Mesh, tex_idx: int = 0) -> dict:
    vkeys = [key(i) for i in range(len(m.v))]
    verts = {}
    uvs = {}
    for i, p in enumerate(m.v):
        verts[vkeys[i]] = [round(p[0] * U, 3), round(p[1] * U, 3), round(p[2] * U, 3)]
        uvs[vkeys[i]] = uv_for(m.zone, p)
    faces = {}
    for fi, f in enumerate(m.f):
        ks = [vkeys[i] for i in f]
        faces["f%05d" % fi] = {
            "vertices": ks,
            "uv": {k: [round(uvs[k][0], 2), round(uvs[k][1], 2)] for k in ks},
            "texture": tex_idx,
        }
    return {
        "uuid": str(uuid.uuid5(uuid.NAMESPACE_DNS, "kenta:" + m.name)),
        "name": m.name,
        "origin": [0, 0, 0],
        "rotation": [0, 0, 0],
        "export": True,
        "visibility": True,
        "color": 0,
        "type": "mesh",
        "vertices": verts,
        "faces": faces,
    }


def write_model(meshes: list[Mesh], path: Path, name: str) -> dict:
    groups = {}
    outliner = []
    for gname in ("Body", "Outfit", "Weapon"):
        g = {
            "uuid": str(uuid.uuid5(uuid.NAMESPACE_DNS, "kenta:group:" + gname)),
            "name": gname,
            "origin": [0, 0, 0],
            "rotation": [0, 0, 0],
            "export": True,
            "visibility": True,
            "mirror_uv": False,
            "reset": False,
            "color": 0,
            "autouv": 0,
            "shade": True,
            "locked": False,
            "children": [],
        }
        groups[gname] = g
        outliner.append({"uuid": g["uuid"], "isOpen": True, "children": g["children"]})
    elements = []
    for m in meshes:
        el = element(m)
        elements.append(el)
        groups[m.group]["children"].append(el["uuid"])

    atlas = build_atlas()
    buf = io.BytesIO()
    atlas.save(buf, format="PNG")
    src = "data:image/png;base64," + base64.b64encode(buf.getvalue()).decode("ascii")

    data = {
        "meta": {"format_version": "5.0", "model_format": "free", "box_uv": False},
        "name": name,
        "model_identifier": "",
        "visible_box": [1, 1, 0],
        "resolution": {"width": RES, "height": RES},
        "elements": elements,
        "groups": list(groups.values()),
        "outliner": outliner,
        "textures": [{
            "uuid": str(uuid.uuid5(uuid.NAMESPACE_DNS, "kenta:atlas")),
            "name": "kenta_atlas",
            "source": src,
            "path": "",
            "width": RES,
            "height": RES,
            "uv_width": RES,
            "uv_height": RES,
            "wrap_mode": "limited",
            "folder": "",
            "namespace": "",
            "id": "0",
            "particle": False,
            "use_as_default": False,
            "layers_enabled": False,
            "sync_to_project": "",
            "render_mode": "default",
            "render_sides": "auto",
            "frame_time": 1,
            "frame_order_type": "loop",
            "frame_order": "",
            "frame_interpolate": False,
            "visible": True,
            "internal": True,
            "saved": False,
            "relative_path": "",
        }],
        "variable_placeholders": "",
        "variable_placeholder_buttons": [],
        "timeline_setups": [],
        "unhandled_root_fields": {},
        "ai_used": True,
        "ai_agents": "opencode",
    }
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(data, ensure_ascii=False), encoding="utf-8")
    atlas_path = path.with_name(path.stem + "_atlas_preview.png")
    atlas.save(atlas_path)
    return {
        "path": str(path),
        "tris": sum(len(m.f) for m in meshes),
        "elements": len(meshes),
        "bytes": path.stat().st_size,
        "atlas": str(atlas_path),
    }


def main(argv) -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--body-only", action="store_true")
    ap.add_argument("--json", action="store_true")
    args = ap.parse_args(argv)

    body = build_body()
    meshes = [body]
    if not args.body_only:
        meshes += [build_hand(1), build_hand(-1), build_boot(1), build_boot(-1)]
        meshes += build_outfit()
        meshes.append(build_weapon())
    for m in meshes:
        m.orient()
    checks = {m.name: m.audit() for m in meshes}
    bad = {k: v for k, v in checks.items() if v["open"] or v["dup"] or v["volume"] <= 0}
    heights = [p[1] for m in meshes for p in m.v]
    widths = [p[0] for m in meshes for p in m.v]
    info = write_model(meshes, TMP_PATH if args.body_only else OUT_PATH,
                       "Kenta body" if args.body_only else "Kenta (skinned)")
    info["bad_meshes"] = bad
    info["height_u"] = round((max(heights) - min(heights)) * U, 2)
    info["width_u"] = round((max(widths) - min(widths)) * U, 2)
    info["checks"] = checks
    if args.json:
        print(json.dumps(info, ensure_ascii=False, indent=1))
    else:
        print("%s tris=%d elements=%d h=%.2fu w=%.2fu %.0f KB" % (
            info["path"], info["tris"], info["elements"], info["height_u"],
            info["width_u"], info["bytes"] / 1024))
        if bad:
            print("MANIFOLD FAIL:", json.dumps(bad, indent=1))
            return 1
        print("manifold ok")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
