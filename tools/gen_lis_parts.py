#!/usr/bin/env python3
"""Лис — человеческий low-poly герой из частей для Blockbench (.bbmodel).

Генерирует:
  assets_src/models/heroes/lis_parts.bbmodel   (встроенный painted-атлас 512)
  assets_src/models/heroes/lis_atlas.png       (атлас отдельным файлом для ревью)

Конвенции рига (origin абсолютные, 16 u = 1 м, лицо в +Z, рост 28.8 u):
  BodyPivot [0,14.4,0]; Head [0,25.2,0]; CloakPivot [0,22.72,-2.24];
  ArmL/R [±4.8,23.52,0] > ElbowL/R [±4.8,19.04,0] > WeaponL/R [±4.8,13.92,0.4];
  LegL/R [±2.4,14.4,0] > KneeL/R [±2.4,8.0,0.16] > FootL/R [±2.4,1.6,0.32].

Геометрия — замкнутые меши (loft/фаски), один element на группу, UV в
единицах resolution (512). Проверка: python tools/bb_audit.py heroes/lis_parts.bbmodel
"""

from __future__ import annotations

import base64
import io
import json
import math
import os
import random
import sys
import uuid

from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageStat

U = 512          # resolution проекта и сторона атласа
CELL = 128       # ячейка атласа
TAU = math.tau
D2R = math.pi / 180.0

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MODEL_DIR = os.path.join(ROOT, "assets_src", "models", "heroes")
MODEL_PATH = os.path.join(MODEL_DIR, "lis_parts.bbmodel")
ATLAS_PATH = os.path.join(MODEL_DIR, "lis_atlas.png")
CC0_DIR = os.path.join(ROOT, "assets_src", "textures", "cc0")

random.seed(20261127)

# --------------------------------------------------------------------------
# атлас
# --------------------------------------------------------------------------

# name -> (cell col, row, base rgb, style)
REGIONS = {
    "orange":    (0, 0, (214, 104, 36), "cloth"),
    "orange_lt": (1, 0, (234, 138, 62), "cloth"),
    "orange_dk": (2, 0, (166, 68, 22), "cloth"),
    "navy":      (3, 0, (37, 51, 92), "cloth"),
    "navy_dk":   (0, 1, (22, 30, 58), "cloth"),
    "cream":     (1, 1, (225, 213, 187), "cloth"),
    "skin":      (2, 1, (231, 175, 129), "skin"),
    "blonde":    (3, 1, (227, 186, 84), "hair"),
    "mask":      (0, 2, (241, 237, 226), "skin"),
    "red":       (1, 2, (188, 54, 40), "cloth"),
    "steel":     (2, 2, (170, 178, 188), "metal"),
    "dark":      (3, 2, (31, 29, 35), "flat"),
    "leather":   (0, 3, (87, 55, 36), "cloth"),
    "eye":       (1, 3, (76, 158, 210), "eye"),
    "mask_red":  (2, 3, (199, 71, 45), "cloth"),
    "hair_dk":   (3, 3, (186, 145, 57), "hair"),
}


def _gradient(base: tuple[int, int, int], top: float, bottom: float) -> Image.Image:
    col = Image.new("RGB", (1, CELL))
    px = col.load()
    for y in range(CELL):
        t = y / (CELL - 1)
        k = top + (bottom - top) * t
        px[0, y] = tuple(max(0, min(255, int(c * k + 0.5))) for c in base)
    return col.resize((CELL, CELL), Image.BILINEAR)


def _grain(strength: float, scale: int = 2) -> Image.Image:
    small = Image.effect_noise((CELL // scale, CELL // scale), 34).convert("L")
    small = small.resize((CELL, CELL), Image.BICUBIC)
    return small


def _cc0_overlay(filename: str, cell: tuple[int, int], strength: float) -> Image.Image | None:
    path = os.path.join(CC0_DIR, filename)
    if not os.path.exists(path):
        return None
    src = Image.open(path).convert("L")
    w, h = src.size
    # стабильный кроп по ячейке: без случайности, чтобы атлас воспроизводился
    x = (cell[0] * 197) % max(w - CELL, 1)
    y = (cell[1] * 241) % max(h - CELL, 1)
    crop = src.crop((x, y, x + CELL, y + CELL)).filter(ImageFilter.GaussianBlur(0.6))
    mean = ImageStat.Stat(crop).mean[0]
    crop = crop.point(lambda v: max(0, min(255, int(128 + (v - mean) * strength * 2.4))))
    return crop


def build_atlas() -> Image.Image:
    atlas = Image.new("RGB", (U, U), (128, 128, 128))
    for name, (cx, cy, base, style) in REGIONS.items():
        if style == "flat":
            cell = Image.new("RGB", (CELL, CELL), base)
        elif style == "metal":
            cell = _gradient(base, 1.10, 0.78)
        elif style == "hair":
            cell = _gradient(base, 1.14, 0.82)
        elif style == "skin":
            cell = _gradient(base, 1.06, 0.88)
        elif style == "eye":
            cell = _gradient(base, 1.06, 0.80)
        else:
            cell = _gradient(base, 1.09, 0.84)

        # ручные мазки: пара мягких полос света/тени
        strokes = Image.new("RGBA", (CELL, CELL), (0, 0, 0, 0))
        d = ImageDraw.Draw(strokes)
        rnd = random.Random(hash(name) & 0xFFFF)
        for _ in range(5):
            x0 = rnd.randint(-20, CELL)
            y0 = rnd.randint(0, CELL)
            ln = rnd.randint(24, 90)
            ang = rnd.uniform(-0.5, 0.5)
            x1 = x0 + math.cos(ang) * ln
            y1 = y0 + math.sin(ang) * ln
            light = rnd.random() > 0.45
            col = (255, 255, 255, 16) if light else (0, 0, 0, 18)
            d.line((x0, y0, x1, y1), fill=col, width=rnd.randint(3, 9))
        strokes = strokes.filter(ImageFilter.GaussianBlur(2.6))
        cell = Image.alpha_composite(cell.convert("RGBA"), strokes).convert("RGB")

        noise = _grain(1.0).point(lambda v: int(128 + (v - 128) * 0.12))
        cell = ImageChops.overlay(cell, noise.convert("RGB"))

        if name in ("orange", "orange_lt", "orange_dk", "red", "cream"):
            cc = _cc0_overlay("leather_008.png", (cx, cy), 0.16)
            if cc is not None:
                cell = Image.blend(cell, ImageChops.overlay(cell, cc.convert("RGB")), 0.28)
        elif name in ("navy", "navy_dk", "dark", "leather"):
            cc = _cc0_overlay("leather_008.png", (cx, cy), 0.12)
            if cc is not None:
                cell = Image.blend(cell, ImageChops.overlay(cell, cc.convert("RGB")), 0.20)
        elif name in ("steel",):
            cc = _cc0_overlay("stone_rock030.png", (cx, cy), 0.24)
            if cc is not None:
                cell = ImageChops.overlay(cell, cc.convert("RGB"))

        atlas.paste(cell, (cx * CELL, cy * CELL))
    return atlas


# --------------------------------------------------------------------------
# примитивы геометрии
# --------------------------------------------------------------------------

def sgn(v: float) -> float:
    return -1.0 if v < 0 else 1.0


class Solid:
    """Замкнутое тело: список точек и граней (индексы + регион атласа)."""

    def __init__(self, name: str):
        self.name = name
        self.v: list[tuple[float, float, float]] = []
        self.f: list[tuple[tuple[int, ...], str]] = []

    def vert(self, p) -> int:
        self.v.append((round(float(p[0]), 4), round(float(p[1]), 4), round(float(p[2]), 4)))
        return len(self.v) - 1

    def face(self, idx, region: str) -> None:
        self.f.append((tuple(idx), region))

    # ---- трансформация готового тела ----
    def place(self, rot=(0, 0, 0), trans=(0, 0, 0), scale=1.0) -> "Solid":
        rx, ry, rz = (a * D2R for a in rot)
        cx_, sx_ = math.cos(rx), math.sin(rx)
        cy_, sy_ = math.cos(ry), math.sin(ry)
        cz_, sz_ = math.cos(rz), math.sin(rz)
        out = Solid(self.name)
        for p in self.v:
            x, y, z = (p[0] * scale, p[1] * scale, p[2] * scale)
            # Z
            x, y = x * cz_ - y * sz_, x * sz_ + y * cz_
            # X
            y, z = y * cx_ - z * sx_, y * sx_ + z * cx_
            # Y
            x, z = x * cy_ + z * sy_, -x * sy_ + z * cy_
            out.vert((x + trans[0], y + trans[1], z + trans[2]))
        out.f = list(self.f)
        return out


def ring(cx, cy, cz, rx, rz, n=12, p=0.62, phase=0.0):
    pts = []
    for j in range(n):
        a = TAU * j / n + phase
        c, s = math.cos(a), math.sin(a)
        x = sgn(c) * abs(c) ** p * rx
        z = sgn(s) * abs(s) ** p * rz
        pts.append((cx + x, cy, cz + z))
    return pts


def centroid(pts):
    return (sum(p[0] for p in pts) / len(pts),
            sum(p[1] for p in pts) / len(pts),
            sum(p[2] for p in pts) / len(pts))


def loft(solid: Solid, rings, region_fn, cap_region: str | None = None) -> None:
    """Сшивает кольца снизу вверх; грани ориентированы наружу, торцы закрыты."""
    n = len(rings[0])
    if cap_region is None:
        cap_region = region_fn(0, 0) if callable(region_fn) else region_fn
    # Приводим порядок колец к «снизу вверх», чтобы торцы были согласованы.
    segs = len(rings) - 1
    if centroid(rings[-1])[1] < centroid(rings[0])[1]:
        rings = list(reversed(rings))
        if callable(region_fn):
            base_fn = region_fn
            region_fn = lambda k, j: base_fn(segs - 1 - k, j)  # noqa: E731
    idx = [[solid.vert(p) for p in r] for r in rings]
    for k in range(len(rings) - 1):
        for j in range(n):
            j2 = (j + 1) % n
            reg = region_fn(k, j) if callable(region_fn) else region_fn
            solid.face([idx[k][j], idx[k + 1][j], idx[k + 1][j2], idx[k][j2]], reg)
    # нижний торец смотрит вниз, верхний — вверх
    c = solid.vert(centroid(rings[0]))
    for j in range(n):
        solid.face([c, idx[0][j], idx[0][(j + 1) % n]], cap_region)
    c = solid.vert(centroid(rings[-1]))
    for j in range(n):
        solid.face([c, idx[-1][(j + 1) % n], idx[-1][j]], cap_region)


def rbox(solid: Solid, x0, x1, y0, y1, z0, z1, region, bevel=0.16, n=6, p=0.72) -> None:
    """Скруглённый по вертикали бокс (фаска сверху/снизу)."""
    cx, cz = (x0 + x1) * 0.5, (z0 + z1) * 0.5
    rx, rz = abs(x1 - x0) * 0.5, abs(z1 - z0) * 0.5
    b = min(bevel, rx * 0.6, rz * 0.6, abs(y1 - y0) * 0.3)
    rings = [
        ring(cx, y0, cz, max(rx - b, 0.02), max(rz - b, 0.02), n=n, p=p),
        ring(cx, y0 + b, cz, rx, rz, n=n, p=p),
        ring(cx, y1 - b, cz, rx, rz, n=n, p=p),
        ring(cx, y1, cz, max(rx - b, 0.02), max(rz - b, 0.02), n=n, p=p),
    ]
    loft(solid, rings, region)


def slab(solid: Solid, x0, x1, y0, y1, z0, z1, region, n=6, p=0.92) -> None:
    """Тонкая плоская накладка: две плоскости, без вертикальной фаски."""
    cx, cz = (x0 + x1) * 0.5, (z0 + z1) * 0.5
    rx, rz = abs(x1 - x0) * 0.5, abs(z1 - z0) * 0.5
    loft(solid, [
        ring(cx, y0, cz, rx, rz, n=n, p=p),
        ring(cx, y1, cz, rx, rz, n=n, p=p),
    ], region)


def sphere(solid: Solid, cx, cy, cz, r, region, n=6, squash=1.0) -> None:
    rings = []
    for lat in (-52.0, 0.0, 52.0):
        rr = r * math.cos(lat * D2R)
        rings.append(ring(cx, cy + r * math.sin(lat * D2R) * squash, cz, rr, rr, n=n, p=1.0))
    loft(solid, rings, region)


def spike(solid: Solid, base, tip, w, d, region) -> None:
    bx, by, bz = base
    tx, ty, tz = tip
    dx, dy, dz = tx - bx, ty - by, tz - bz
    ln = math.sqrt(dx * dx + dy * dy + dz * dz)
    if ln < 1e-6:
        return
    ax, ay, az = dx / ln, dy / ln, dz / ln
    # произвольный перпендикуляр
    if abs(ay) < 0.9:
        ux, uy, uz = -az, 0.0, ax
    else:
        ux, uy, uz = 1.0, 0.0, 0.0
    ul = math.sqrt(ux * ux + uy * uy + uz * uz)
    ux, uy, uz = ux / ul, uy / ul, uz / ul
    vx, vy, vz = ay * uz - az * uy, az * ux - ax * uz, ax * uy - ay * ux
    corners = []
    for sw, sd in ((1, 1), (-1, 1), (-1, -1), (1, -1)):
        corners.append((bx + ux * w * sw + vx * d * sd,
                        by + uy * w * sw + vy * d * sd,
                        bz + uz * w * sw + vz * d * sd))
    ci = [solid.vert(c) for c in corners]
    ti = solid.vert(tip)
    for j in range(4):
        solid.face([ci[j], ci[(j + 1) % 4], ti], region)
    solid.face([ci[3], ci[2], ci[1], ci[0]], region)


def torus(solid: Solid, cx, cy, cz, major, minor, region, seg=6, tube=3, axis="z") -> None:
    rings = []
    for i in range(seg + 1):
        a = TAU * i / seg
        # кольцо лежит в плоскости XY, ось отверстия — Z
        mx = cx + math.cos(a) * major
        my = cy + math.sin(a) * major
        pts = []
        for t in range(tube):
            b = TAU * t / tube
            rr = minor * math.cos(b)
            pts.append((mx + math.cos(a) * rr, my + math.sin(a) * rr, cz + minor * math.sin(b)))
        rings.append(pts)
    # сшиваем вручную (loft не умеет замыкать по кругу)
    idx = [[solid.vert(p) for p in r] for r in rings[:-1]]
    for i in range(seg):
        i2 = (i + 1) % seg
        for t in range(tube):
            t2 = (t + 1) % tube
            solid.face([idx[i][t], idx[i2][t], idx[i2][t2], idx[i][t2]], region)


# --------------------------------------------------------------------------
# проверка/ориентация тел
# --------------------------------------------------------------------------

def finalize(solid: Solid) -> dict:
    weld: dict = {}
    ids = []
    pts = []
    for p in solid.v:
        key = (round(p[0], 3), round(p[1], 3), round(p[2], 3))
        if key not in weld:
            weld[key] = len(pts)
            pts.append(key)
        ids.append(weld[key])

    edge: dict = {}
    tris = []
    for idxs, _reg in solid.f:
        ii = [ids[i] for i in idxs]
        if len(set(ii)) < 3:
            raise RuntimeError("%s: вырожденная грань %s" % (solid.name, ii))
        for a, b in zip(ii, ii[1:] + ii[:1]):
            edge[(a, b)] = edge.get((a, b), 0) + 1
        for i in range(1, len(ii) - 1):
            tris.append((ii[0], ii[i], ii[i + 1]))

    boundary = sum(1 for e, c in edge.items() if (e[1], e[0]) not in edge)
    non_manifold = sum(1 for e, c in edge.items() if c != 1)
    winding = sum(1 for e, c in edge.items() if c > 1)

    vol = 0.0
    for a, b, c in tris:
        p0, p1, p2 = pts[a], pts[b], pts[c]
        vol += (p0[0] * (p1[1] * p2[2] - p2[1] * p1[2])
                - p0[1] * (p1[0] * p2[2] - p2[0] * p1[2])
                + p0[2] * (p1[0] * p2[1] - p2[0] * p1[1])) / 6.0

    if boundary or non_manifold:
        raise RuntimeError("%s: открытый/неманифолдный меш boundary=%d nm=%d"
                           % (solid.name, boundary, non_manifold))
    if vol < 0:
        solid.f = [(tuple(reversed(idxs)), reg) for idxs, reg in solid.f]
        vol = -vol

    return {"name": solid.name, "tris": len(tris), "volume": round(vol, 3)}


def mirror(solid: Solid) -> Solid:
    out = Solid(solid.name + "R")
    for p in solid.v:
        out.vert((-p[0], p[1], p[2]))
    out.f = [(tuple(reversed(idxs)), reg) for idxs, reg in solid.f]
    return out


# --------------------------------------------------------------------------
# тело
# --------------------------------------------------------------------------

SHOULDER_X = 4.8
HIP_X = 2.4


def quad_angle(j, n):
    return (j + 0.5) * 360.0 / n


def zone(j, n):
    a = quad_angle(j, n)
    if a <= 32 or a >= 328 or 148 <= a <= 212:
        return "side"
    if 58 <= a <= 122:
        return "front"
    if 238 <= a <= 302:
        return "back"
    return "diag"


def build_torso(part: "Part") -> None:
    # --- единый торс: таз → бёдра → талия → рёбра → грудь → плечи → шея ---
    s = Solid("torso")
    rings = [
        ring(0, 12.90, 0, 1.92, 1.24, 8, 0.62),
        ring(0, 14.30, 0, 2.18, 1.40, 8, 0.62),
        ring(0, 16.20, 0, 1.94, 1.22, 8, 0.62),
        ring(0, 18.40, 0, 2.08, 1.34, 8, 0.62),
        ring(0, 20.80, 0, 2.46, 1.55, 8, 0.62),
        ring(0, 22.70, 0, 3.12, 1.52, 8, 0.62),
        ring(0, 23.60, 0, 2.06, 1.12, 8, 0.62),
    ]

    def torso_reg(k, j):
        # j: 0/7 — правый бок, 3/4 — левый; 1/2 — грудь, 5/6 — спина
        side = j in (0, 7, 3, 4)
        if k >= 5:
            return "navy"          # плечевое ярмо куртки
        if k <= 1:
            return "orange"        # штаны
        if side and k >= 3:
            return "navy"          # тёмно-синие вставки по бокам
        if k == 2 and (j in (1, 2)):
            return "orange_dk"     # тень под кушаком
        return "orange"

    loft(s, rings, torso_reg, cap_region="orange")
    part.add(s)

    # --- воротник-стойка ---
    s = Solid("collar")
    loft(s, [
        ring(0, 23.30, 0, 1.40, 1.22, 8, 0.72),
        ring(0, 24.05, 0, 1.50, 1.32, 8, 0.72),
        ring(0, 24.80, 0, 1.24, 1.12, 8, 0.72),
    ], "cream", cap_region="navy_dk")
    part.add(s)

    # --- шея ---
    s = Solid("neck")
    loft(s, [
        ring(0, 23.20, 0.05, 0.98, 0.90, 6, 0.85),
        ring(0, 24.30, 0.05, 0.88, 0.82, 6, 0.85),
        ring(0, 25.25, 0.05, 0.94, 0.88, 6, 0.85),
    ], "skin", cap_region="skin")
    part.add(s)

    # --- кушак ---
    s = Solid("sash")
    loft(s, [
        ring(0, 16.25, 0, 2.06, 1.32, 8, 0.66),
        ring(0, 16.95, 0, 2.16, 1.40, 8, 0.66),
        ring(0, 17.55, 0, 2.02, 1.30, 8, 0.66),
    ], lambda k, j: "navy_dk" if k != 1 else "navy", cap_region="navy_dk")
    part.add(s)

    s = Solid("sash_knot")
    rbox(s, 0.40, 1.45, 15.55, 17.05, 1.20, 1.90, "navy", bevel=0.18, n=6)
    part.add(s)
    s = Solid("sash_tail_l")
    slab(s, 0.52, 1.00, 12.75, 16.00, 1.26, 1.58, "navy_dk", n=6)
    part.add(s)
    s = Solid("sash_tail_r")
    slab(s, 1.08, 1.56, 13.10, 16.20, 1.24, 1.54, "navy", n=6)
    part.add(s)

    # --- молния / планка куртки ---
    s = Solid("zipper")
    slab(s, -0.11, 0.11, 17.65, 19.60, 1.20, 1.38, "cream", n=6)
    slab(s, -0.11, 0.11, 19.60, 21.60, 1.36, 1.56, "cream", n=6)
    slab(s, -0.11, 0.11, 21.60, 22.95, 1.50, 1.66, "cream", n=6)
    part.add(s)

    # --- сумки на поясе ---
    s = Solid("pouch_l")
    rbox(s, -2.72, -1.86, 12.85, 14.45, -0.05, 0.95, "leather", bevel=0.18, n=6)
    part.add(s)
    s = Solid("pouch_r")
    rbox(s, 1.80, 2.66, 12.70, 14.15, -1.05, 0.00, "leather", bevel=0.18, n=6)
    part.add(s)

    # --- застёжка куртки у ворота ---
    s = Solid("clasp")
    slab(s, -0.34, 0.34, 22.10, 22.72, 1.50, 1.66, "red", n=6)
    part.add(s)


def build_head(part: "Part") -> None:
    # --- череп: 6 колец, лицо с подбородком и скулами ---
    s = Solid("skull")
    loft(s, [
        ring(0, 25.05, 0.10, 0.92, 0.86, 8, 0.70),
        ring(0, 25.65, 0.10, 1.16, 1.04, 8, 0.70),
        ring(0, 26.55, 0.10, 1.29, 1.17, 8, 0.70),
        ring(0, 27.45, 0.10, 1.24, 1.15, 8, 0.70),
        ring(0, 28.10, 0.08, 0.90, 0.90, 8, 0.70),
        ring(0, 28.38, 0.06, 0.42, 0.42, 8, 0.70),
    ], "skin", cap_region="skin")
    part.add(s)

    # --- уши ---
    s = Solid("ear_l")
    rbox(s, -1.38, -1.14, 26.10, 27.08, -0.18, 0.48, "skin", bevel=0.10, n=6)
    part.add(s)
    part.add(mirror(s))

    # --- лисья полумаска (нос/щеки; глаза и брови открыты) ---
    def mask_ring(y, rx, z_back, z_front, n=7):
        pts = []
        for i in range(n):
            t = -1.0 + 2.0 * i / (n - 1)
            x = rx * t
            z = z_back + (z_front - z_back) * math.sqrt(max(0.0, 1.0 - t * t))
            pts.append((x, y, z))
        return pts

    s = Solid("mask")
    mask_rings = [
        mask_ring(25.25, 0.86, 0.56, 1.10),
        mask_ring(25.75, 1.12, 0.62, 1.38),
        mask_ring(26.50, 1.20, 0.66, 1.40),
        mask_ring(26.90, 1.12, 0.70, 1.26),
    ]

    def mask_reg(k, j):
        if j in (1, 4) and k in (1, 2):
            return "mask_red"
        return "mask"

    loft(s, mask_rings, mask_reg, cap_region="mask")
    part.add(s)

    # морда
    s = Solid("muzzle")
    loft(s, [
        ring(0, 25.55, 1.24, 0.56, 0.20, 6, 0.80),
        ring(0, 25.88, 1.38, 0.66, 0.26, 6, 0.80),
        ring(0, 26.30, 1.32, 0.50, 0.20, 6, 0.80),
    ], "mask", cap_region="mask")
    part.add(s)
    s = Solid("nose")
    slab(s, -0.18, 0.18, 25.74, 25.98, 1.56, 1.70, "dark", n=5)
    part.add(s)

    # --- глаза, зрачки, брови ---
    s = Solid("eye_r")
    slab(s, 0.30, 0.98, 27.00, 27.44, 1.28, 1.38, "eye", n=6)
    part.add(s)
    part.add(mirror(s))
    s = Solid("pupil_r")
    slab(s, 0.54, 0.78, 27.10, 27.36, 1.37, 1.41, "dark", n=5)
    part.add(s)
    part.add(mirror(s))
    s = Solid("brow_r")
    slab(s, 0.28, 1.00, 27.54, 27.70, 1.30, 1.39, "dark", n=6)
    part.add(s)
    part.add(mirror(s))

    # --- волосы: шапка, затылок, пряди ---
    s = Solid("hair_cap")
    loft(s, [
        ring(0, 27.58, 0.10, 1.34, 1.27, 8, 0.72),
        ring(0, 27.95, 0.10, 1.37, 1.31, 8, 0.72),
        ring(0, 28.42, 0.05, 1.02, 0.99, 8, 0.72),
        ring(0, 28.66, 0.02, 0.50, 0.48, 8, 0.72),
    ], "blonde", cap_region="blonde")
    part.add(s)

    s = Solid("hair_back")
    rbox(s, -1.30, 1.30, 26.35, 28.05, -1.48, -0.26, "blonde", bevel=0.34, n=6)
    part.add(s)

    spikes = [
        ((0.0, 28.50, 0.10), (0.0, 28.86, 0.32), 0.42, 0.42, "blonde"),
        ((-0.85, 28.30, 0.15), (-1.08, 28.70, 0.55), 0.36, 0.34, "blonde"),
        ((0.85, 28.30, 0.15), (1.08, 28.66, 0.42), 0.36, 0.34, "blonde"),
        ((-0.55, 28.35, -0.75), (-0.66, 28.62, -1.38), 0.34, 0.32, "blonde"),
        ((0.55, 28.35, -0.75), (0.64, 28.58, -1.40), 0.34, 0.32, "blonde"),
        ((0.0, 28.25, -1.05), (0.0, 28.56, -1.82), 0.38, 0.34, "hair_dk"),
        ((-1.22, 27.50, -0.10), (-1.90, 28.10, 0.10), 0.34, 0.32, "blonde"),
        ((1.22, 27.50, -0.10), (1.90, 28.05, 0.10), 0.34, 0.32, "blonde"),
        ((-1.08, 27.86, 0.92), (-1.32, 28.60, 1.52), 0.32, 0.28, "blonde"),
        ((1.08, 27.86, 0.92), (1.32, 28.56, 1.48), 0.32, 0.28, "blonde"),
        ((-0.55, 27.92, 1.16), (-0.74, 27.48, 1.70), 0.32, 0.24, "blonde"),
        ((0.10, 27.96, 1.20), (0.05, 27.46, 1.80), 0.32, 0.24, "blonde"),
        ((0.70, 27.92, 1.14), (0.92, 27.52, 1.68), 0.30, 0.24, "blonde"),
        ((-1.24, 26.92, 0.52), (-1.60, 26.10, 0.92), 0.28, 0.22, "blonde"),
        ((1.24, 26.92, 0.52), (1.60, 26.10, 0.92), 0.28, 0.22, "blonde"),
    ]
    s = Solid("hair_spikes")
    for base, tip, w, d, reg in spikes:
        spike(s, base, tip, w, d, reg)
    part.add(s)


def build_arm(upper: "Part", lower: "Part", right: bool) -> None:
    # Пивот плеча — 4.8; геометрия руки чуть внутрь, чтобы плечи были ~9.6 u.
    sx = 3.92 * (1 if right else -1)
    tag = "R" if right else "L"
    part = upper

    # скруглённое плечо куртки
    s = Solid("deltoid_" + tag)
    sphere(s, sx, 23.10, 0.0, 0.92, "navy", n=8, squash=1.05)
    part.add(s)

    # плечо → бицепс → локоть
    s = Solid("upper_arm_" + tag)
    loft(s, [
        ring(sx, 23.05, 0.0, 0.84, 0.88, 8, 0.78),
        ring(sx, 21.70, 0.0, 0.82, 0.86, 8, 0.78),
        ring(sx, 20.25, 0.0, 0.74, 0.78, 8, 0.78),
        ring(sx, 19.15, 0.0, 0.68, 0.72, 8, 0.78),
    ], lambda k, j: "navy" if k == 0 and j in (0, 3, 4, 7) else "orange",
        cap_region="orange")
    part.add(s)

    s = Solid("elbow_" + tag)
    sphere(s, sx, 19.03, 0.0, 0.70, "orange", n=6)
    part.add(s)

    # предплечье и кисть — в дочерней группе Elbow, иначе локоть не сгибается
    part = lower

    # манжет рукава на локте
    s = Solid("sleeve_cuff_" + tag)
    loft(s, [
        ring(sx, 19.55, 0.0, 0.80, 0.84, 8, 0.80),
        ring(sx, 19.25, 0.0, 0.83, 0.87, 8, 0.80),
        ring(sx, 19.00, 0.0, 0.77, 0.81, 8, 0.80),
    ], "navy", cap_region="navy")
    part.add(s)

    # предплечье → запястье
    s = Solid("forearm_" + tag)
    loft(s, [
        ring(sx, 19.10, 0.0, 0.70, 0.74, 8, 0.78),
        ring(sx, 17.40, 0.02, 0.68, 0.72, 8, 0.78),
        ring(sx, 15.80, 0.02, 0.56, 0.60, 8, 0.78),
        ring(sx, 15.00, 0.02, 0.48, 0.52, 8, 0.78),
    ], "orange", cap_region="orange")
    part.add(s)

    # обмотка запястья
    s = Solid("wrist_wrap_" + tag)
    loft(s, [
        ring(sx, 15.15, 0.02, 0.53, 0.57, 6, 0.80),
        ring(sx, 14.70, 0.02, 0.58, 0.62, 6, 0.80),
        ring(sx, 14.25, 0.02, 0.50, 0.54, 6, 0.80),
    ], "cream", cap_region="cream")
    part.add(s)

    # кисть: ладонь, два блока пальцев, большой палец
    s = Solid("hand_" + tag)
    rbox(s, sx - 0.46, sx + 0.46, 13.45, 14.45, -0.18, 0.56, "skin", bevel=0.16, n=6)
    part.add(s)
    s = Solid("fingers_a_" + tag)
    slab(s, sx - 0.42, sx - 0.04, 12.72, 13.50, -0.14, 0.40, "skin", n=4)
    slab(s, sx + 0.02, sx + 0.42, 12.80, 13.50, -0.14, 0.38, "skin", n=4)
    part.add(s)
    s = Solid("thumb_" + tag)
    tx = sx - 0.56 if right else sx + 0.20
    slab(s, tx, tx + 0.36, 13.55, 14.18, 0.40, 0.78, "skin", n=5)
    part.add(s)


def build_leg(thigh_part: "Part", shin_part: "Part", foot_part: "Part", right: bool) -> None:
    sx = HIP_X * (1 if right else -1)
    tag = "R" if right else "L"
    part = thigh_part

    s = Solid("hip_" + tag)
    sphere(s, sx, 14.20, 0.0, 1.04, "orange", n=8)

    part.add(s)

    # бедро: 4 кольца, лёгкая мышца и сужение к колену
    s = Solid("thigh_" + tag)

    def thigh_reg(k, j):
        outer = j == 0 if right else j == 4
        if outer and k < 2:
            return "navy"
        return "orange"

    loft(s, [
        ring(sx, 14.45, 0.0, 1.14, 1.18, 8, 0.72),
        ring(sx, 12.30, 0.0, 1.08, 1.12, 8, 0.72),
        ring(sx, 10.00, 0.02, 0.96, 1.00, 8, 0.72),
        ring(sx, 8.60, 0.02, 0.86, 0.90, 8, 0.72),
    ], thigh_reg, cap_region="orange")
    part.add(s)

    # манжет штанов над коленом
    s = Solid("knee_band_" + tag)
    loft(s, [
        ring(sx, 8.55, 0.02, 0.92, 0.96, 8, 0.80),
        ring(sx, 8.85, 0.02, 0.97, 1.01, 8, 0.80),
        ring(sx, 9.15, 0.02, 0.91, 0.95, 8, 0.80),
    ], "navy", cap_region="navy")
    part.add(s)

    # голень — в дочерней группе Knee
    part = shin_part

    s = Solid("knee_" + tag)
    sphere(s, sx, 8.05, 0.10, 0.79, "orange_dk", n=6)
    part.add(s)

    # голень: икра → щиколотка
    s = Solid("shin_" + tag)
    loft(s, [
        ring(sx, 8.05, 0.02, 0.84, 0.88, 8, 0.80),
        ring(sx, 6.50, 0.02, 0.88, 0.94, 8, 0.80),
        ring(sx, 4.80, 0.02, 0.76, 0.82, 8, 0.80),
        ring(sx, 2.40, 0.02, 0.56, 0.62, 8, 0.80),
    ], "orange", cap_region="orange")
    part.add(s)

    # обмотки голени
    s = Solid("leg_wrap_" + tag)
    loft(s, [
        ring(sx, 5.00, 0.02, 0.84, 0.90, 6, 0.82),
        ring(sx, 4.20, 0.02, 0.79, 0.85, 6, 0.82),
        ring(sx, 3.40, 0.02, 0.72, 0.78, 6, 0.82),
        ring(sx, 2.55, 0.02, 0.66, 0.72, 6, 0.82),
    ], "cream", cap_region="cream")
    part.add(s)

    # ступня — в дочерней группе Foot
    part = foot_part

    # сандалии: подошва, стопа, ремни, пальцы
    s = Solid("sole_" + tag)
    rbox(s, sx - 0.90, sx + 0.90, 0.04, 0.48, -0.98, 2.18, "navy_dk", bevel=0.20, n=6)
    part.add(s)
    s = Solid("foot_" + tag)
    rbox(s, sx - 0.84, sx + 0.84, 0.38, 1.50, -0.80, 2.12, "skin", bevel=0.30, n=6)
    part.add(s)
    s = Solid("toes_" + tag)
    slab(s, sx - 0.34, sx + 0.34, 0.62, 1.05, 2.00, 2.18, "skin", n=4)
    part.add(s)
    s = Solid("sandal_strap_" + tag)
    slab(s, sx - 0.88, sx + 0.88, 1.16, 1.42, 0.42, 0.90, "navy", n=6)
    slab(s, sx - 0.86, sx + 0.86, 1.08, 1.34, -0.38, 0.06, "navy", n=6)
    part.add(s)
    s = Solid("ankle_wrap_" + tag)
    loft(s, [
        ring(sx, 1.45, 0.02, 0.58, 0.64, 6, 0.82),
        ring(sx, 1.85, 0.02, 0.62, 0.68, 6, 0.82),
        ring(sx, 2.35, 0.02, 0.58, 0.64, 6, 0.82),
    ], "cream", cap_region="cream")
    part.add(s)


def build_cloak(part: "Part") -> None:
    # Короткий плащ-накидка до пояса: объём у плеч, тело не закрывает.
    def cape_ring(y, half_w, z0, depth, thick=0.30, n=7):
        outer = []
        for i in range(n):
            t = -1.12 + 2.24 * i / (n - 1)
            x = half_w * math.sin(t)
            z = z0 - depth * (0.5 + 0.5 * math.cos(t))
            outer.append((x, y, z))
        inner = [(x, y, z + thick) for (x, y, z) in reversed(outer)]
        return outer + inner

    s = Solid("cloak")
    rings = [
        cape_ring(23.25, 2.30, -1.20, 0.50, thick=0.40),
        cape_ring(21.40, 2.55, -1.22, 0.65, thick=0.40),
        cape_ring(18.60, 2.75, -1.22, 0.72, thick=0.40),
        cape_ring(15.20, 2.90, -1.18, 0.68, thick=0.40),
    ]
    n = len(rings[0])

    def cape_reg(k, j):
        return "orange_dk" if j < n // 2 else "navy_dk"

    loft(s, rings, cape_reg, cap_region="navy_dk")
    part.add(s)

    # капюшон, опущенный на спину
    s = Solid("hood")
    loft(s, [
        ring(0, 23.05, -1.82, 1.34, 0.48, 6, 0.80),
        ring(0, 24.00, -1.90, 1.50, 0.62, 6, 0.80),
        ring(0, 24.95, -1.82, 1.18, 0.44, 6, 0.80),
    ], "navy", cap_region="navy_dk")
    part.add(s)

    # завязка у горловины
    s = Solid("cloak_tie")
    slab(s, -0.52, 0.52, 22.35, 23.05, -2.28, -1.98, "red", n=6)
    part.add(s)


def build_kunai() -> Solid:
    s = Solid("kunai")
    # кольцо
    torus(s, 0, 1.92, 0, 0.30, 0.11, "steel", seg=5, tube=3)
    # рукоять
    loft(s, [
        ring(0, 1.52, 0, 0.15, 0.15, 5, 1.0),
        ring(0, 0.62, 0, 0.15, 0.15, 5, 1.0),
    ], "leather", cap_region="leather")
    # гарда
    loft(s, [
        ring(0, 0.56, 0, 0.15, 0.15, 5, 1.0),
        ring(0, 0.44, 0, 0.27, 0.13, 5, 1.0),
    ], "dark", cap_region="dark")
    # клинок — ромбовидный, гранёный
    loft(s, [
        ring(0, 0.46, 0, 0.16, 0.07, 4, 1.0, phase=math.pi / 4),
        ring(0, -0.10, 0, 0.30, 0.09, 4, 1.0, phase=math.pi / 4),
        ring(0, -0.95, 0, 0.17, 0.06, 4, 1.0, phase=math.pi / 4),
        ring(0, -1.45, 0, 0.02, 0.02, 4, 1.0, phase=math.pi / 4),
    ], "steel", cap_region="steel")
    return s


def build_weapon(part: "Part", right: bool) -> None:
    sx = 3.92 * (1 if right else -1)
    if not right:
        return
    k = build_kunai()
    # рукоять в ладони, кольцо над кистью, клинок вниз и чуть вперёд
    part.add(k.place(rot=(-12, 0, 0), trans=(sx + 0.04, 12.96, 0.86), scale=1.10))


def build_belt_kunai(part: "Part") -> None:
    k = build_kunai()
    part.add(k.place(rot=(8, 0, -18), trans=(-2.25, 13.55, 0.60), scale=0.70))
    k2 = build_kunai()
    part.add(k2.place(rot=(-6, 0, 14), trans=(2.22, 13.30, -0.95), scale=0.66))


# --------------------------------------------------------------------------
# сборка .bbmodel
# --------------------------------------------------------------------------

class Part:
    def __init__(self, name: str):
        self.name = name
        self.solids: list[Solid] = []
        self.stats: list[dict] = []

    def add(self, solid: Solid) -> None:
        self.stats.append(finalize(solid))
        self.solids.append(solid)

    def tris(self) -> int:
        return sum(s["tris"] for s in self.stats)


HIERARCHY = [
    ("BodyPivot", [0.0, 14.4, 0.0], [
        ("Head", [0.0, 25.2, 0.0], []),
        ("CloakPivot", [0.0, 22.72, -2.24], []),
        ("ArmL", [-4.8, 23.52, 0.0], [
            ("ElbowL", [-4.8, 19.04, 0.0], [
                ("WeaponL", [-4.8, 13.92, 0.4], []),
            ]),
        ]),
        ("ArmR", [4.8, 23.52, 0.0], [
            ("ElbowR", [4.8, 19.04, 0.0], [
                ("WeaponR", [4.8, 13.92, 0.4], []),
            ]),
        ]),
        ("LegL", [-2.4, 14.4, 0.0], [
            ("KneeL", [-2.4, 8.0, 0.16], [
                ("FootL", [-2.4, 1.6, 0.32], []),
            ]),
        ]),
        ("LegR", [2.4, 14.4, 0.0], [
            ("KneeR", [2.4, 8.0, 0.16], [
                ("FootR", [2.4, 1.6, 0.32], []),
            ]),
        ]),
    ]),
]

KEY_ALPHABET = "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789"
_key_counter = [0]
_face_counter = [0]


def new_key() -> str:
    i = _key_counter[0]
    _key_counter[0] += 1
    out = ""
    for _ in range(4):
        out += KEY_ALPHABET[i % len(KEY_ALPHABET)]
        i //= len(KEY_ALPHABET)
    return out


def new_face_id() -> str:
    _face_counter[0] += 1
    return uuid.uuid5(uuid.NAMESPACE_OID, "lis-face-%d" % _face_counter[0]).hex[:8]


def face_uv(points, region: str) -> list[tuple[float, float]]:
    col, row, _base, _style = REGIONS[region]
    # доминирующая ось нормали → выбор плоскости проекции
    nx = ny = nz = 0.0
    n = len(points)
    for i in range(n):
        p0 = points[i]
        p1 = points[(i + 1) % n]
        nx += (p0[1] - p1[1]) * (p0[2] + p1[2])
        ny += (p0[2] - p1[2]) * (p0[0] + p1[0])
        nz += (p0[0] - p1[0]) * (p0[1] + p1[1])
    if abs(ny) >= abs(nx) and abs(ny) >= abs(nz):
        ua, va = 0, 2
    elif abs(nz) >= abs(nx):
        ua, va = 0, 1
    else:
        ua, va = 2, 1

    umin = min(p[ua] for p in points)
    umax = max(p[ua] for p in points)
    vmin = min(p[va] for p in points)
    vmax = max(p[va] for p in points)
    du = max(umax - umin, 1e-4)
    dv = max(vmax - vmin, 1e-4)

    inset = 0.07 * CELL
    u0 = col * CELL + inset
    v0 = row * CELL + inset
    span = CELL - 2.0 * inset

    out = []
    for p in points:
        tu = (p[ua] - umin) / du
        tv = (vmax - p[va]) / dv  # верх → верх ячейки
        out.append((round(u0 + tu * span, 2), round(v0 + tv * span, 2)))
    return out


def part_element(name: str, part: Part) -> dict:
    verts: dict[str, list[float]] = {}
    faces: dict[str, dict] = {}
    for solid in part.solids:
        keys = []
        for p in solid.v:
            k = new_key()
            verts[k] = [p[0], p[1], p[2]]
            keys.append(k)
        for idxs, reg in solid.f:
            fkeys = [keys[i] for i in idxs]
            pts = [tuple(verts[k]) for k in fkeys]
            uvs = face_uv(pts, reg)
            faces[new_face_id()] = {
                "vertices": fkeys,
                "uv": {k: [uvs[i][0], uvs[i][1]] for i, k in enumerate(fkeys)},
                "texture": 0,
            }
    return {
        "uuid": str(uuid.uuid5(uuid.NAMESPACE_OID, "lis-element-" + name)),
        "name": name,
        "origin": [0, 0, 0],
        "rotation": [0, 0, 0],
        "export": True,
        "visibility": True,
        "color": 0,
        "type": "mesh",
        "vertices": verts,
        "faces": faces,
        "shading": False,
        "locked": False,
        "render_order": 0,
        "allow_mirror_modeling": True,
    }


def build_model():
    body = Part("torso")
    build_torso(body)
    build_belt_kunai(body)

    head = Part("head")
    build_head(head)

    cloak = Part("cloak")
    build_cloak(cloak)

    arm_r = Part("arm_r")
    elb_r = Part("elbow_r")
    build_arm(arm_r, elb_r, True)
    arm_l = Part("arm_l")
    elb_l = Part("elbow_l")
    build_arm(arm_l, elb_l, False)

    weapon_r = Part("weapon_r")
    build_weapon(weapon_r, True)
    weapon_l = Part("weapon_l")

    leg_r = Part("leg_r")
    knee_r = Part("knee_r")
    foot_r = Part("foot_r")
    build_leg(leg_r, knee_r, foot_r, True)
    leg_l = Part("leg_l")
    knee_l = Part("knee_l")
    foot_l = Part("foot_l")
    build_leg(leg_l, knee_l, foot_l, False)

    parts = {
        "BodyPivot": body,
        "Head": head,
        "CloakPivot": cloak,
        "ArmL": arm_l, "ElbowL": elb_l, "WeaponL": weapon_l,
        "ArmR": arm_r, "ElbowR": elb_r, "WeaponR": weapon_r,
        "LegL": leg_l, "KneeL": knee_l, "FootL": foot_l,
        "LegR": leg_r, "KneeR": knee_r, "FootR": foot_r,
    }

    groups = []
    elements = []
    for name, origin, _children in _flatten(HIERARCHY[0]):
        groups.append({
            "uuid": str(uuid.uuid5(uuid.NAMESPACE_OID, "lis-group-" + name)),
            "name": name,
            "origin": origin,
            "rotation": [0, 0, 0],
            "export": True,
            "visibility": True,
            "mirror_uv": False,
            "reset": False,
            "color": 0,
            "autouv": 0,
            "shade": True,
            "locked": False,
        })
        part = parts[name]
        if part and part.solids:
            el = part_element(name.lower() + "_mesh", part)
            elements.append(el)

    def outliner_node(name, origin, children):
        node = {
            "uuid": str(uuid.uuid5(uuid.NAMESPACE_OID, "lis-group-" + name)),
            "isOpen": name in ("BodyPivot", "Head"),
            "children": [],
        }
        part = parts[name]
        if part and part.solids:
            node["children"].append(str(uuid.uuid5(uuid.NAMESPACE_OID, "lis-element-" + name.lower() + "_mesh")))
        for cname, corigin, cchildren in children:
            node["children"].append(outliner_node(cname, corigin, cchildren))
        # пустые группы-концы (WeaponL, FootL) — оставляем в outliner пустыми
        return node

    outliner = [outliner_node(HIERARCHY[0][0], HIERARCHY[0][1], HIERARCHY[0][2])]

    atlas = build_atlas()
    atlas.save(ATLAS_PATH)
    buf = io.BytesIO()
    atlas.save(buf, format="PNG", optimize=True)
    b64 = base64.b64encode(buf.getvalue()).decode("ascii")

    data = {
        "meta": {"format_version": "5.0", "model_format": "free", "box_uv": False},
        "name": "Lis (parts)",
        "model_identifier": "lis_parts",
        "visible_box": [0, 0, 0],
        "resolution": {"width": U, "height": U},
        "elements": elements,
        "groups": groups,
        "outliner": outliner,
        "textures": [{
            "name": "lis_atlas",
            "uuid": str(uuid.uuid5(uuid.NAMESPACE_OID, "lis-atlas")),
            "width": U,
            "height": U,
            "source": "data:image/png;base64," + b64,
            "render_mode": "default",
            "wrap_mode": "clamp",
        }],
        "animations": [],
        "variable_placeholders": "",
        "variable_placeholder_buttons": [],
        "timeline_setups": [],
    }

    os.makedirs(MODEL_DIR, exist_ok=True)
    with open(MODEL_PATH, "w", encoding="utf-8") as fh:
        json.dump(data, fh, ensure_ascii=False, separators=(",", ":"))
    return parts, data


def _flatten(tree):
    name, origin, children = tree
    yield name, origin, children
    for child in children:
        yield from _flatten(child)


def main() -> int:
    parts, data = build_model()
    total = 0
    for name, _origin, _children in _flatten(HIERARCHY[0]):
        p = parts[name]
        if p.stats:
            print("%-12s solids=%2d tris=%4d" % (name, len(p.stats), p.tris()))
            total += p.tris()
    size = os.path.getsize(MODEL_PATH)
    print("TOTAL tris=%d  elements=%d  file=%.0f KB" % (total, len(data["elements"]), size / 1024.0))
    print("OK", os.path.relpath(MODEL_PATH, ROOT), "+", os.path.relpath(ATLAS_PATH, ROOT))
    return 0


if __name__ == "__main__":
    sys.exit(main())
