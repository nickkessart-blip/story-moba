#!/usr/bin/env python3
"""Лис — стилизованный low-poly герой из частей для Blockbench (.bbmodel).

Beauty-pass: сглаженные нормали (smooth=True у cloth/skin/hair-элементов),
плотнее кольца, одежда оболочками, лисья полумаска с прорезями для глаз,
взъерошенные пряди и более насыщенный атлас.

Генерирует:
  assets_src/models/heroes/lis_parts.bbmodel   (встроенный painted-атлас 512)
  assets_src/models/heroes/lis_atlas.png       (атлас отдельным файлом для ревью)

Конвенции рига (origin абсолютные, 16 u = 1 м, лицо в +Z, рост ~29 u):
  BodyPivot [0,14.4,0]; Head [0,25.2,0]; CloakPivot [0,22.72,-2.24];
  ArmL/R [±4.8,23.52,0] > ElbowL/R [±4.8,19.04,0] > WeaponL/R [±4.8,13.92,0.4];
  LegL/R [±2.4,14.4,0] > KneeL/R [±2.4,8.0,0.16] > FootL/R [±2.4,1.6,0.32].

Геометрия — замкнутые меши (loft/фаски/оболочки), UV в единицах resolution
(512). Проверка: python tools/bb_audit.py assets_src/models/heroes/lis_parts.bbmodel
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
PH10 = math.radians(18.0)     # фаза колец торса/головы: вершина ровно по центру +Z
PH8 = math.radians(22.5)      # фаза колец конечностей: ровные передний/задний фасеты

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
    "orange":    (0, 0, (238, 118, 42), "cloth"),
    "orange_lt": (1, 0, (250, 158, 74), "cloth"),
    "orange_dk": (2, 0, (184, 77, 27), "cloth"),
    "navy":      (3, 0, (46, 61, 110), "cloth"),
    "navy_dk":   (0, 1, (27, 37, 72), "cloth"),
    "cream":     (1, 1, (233, 219, 190), "cloth"),
    "skin":      (2, 1, (228, 160, 108), "skin"),
    "blonde":    (3, 1, (246, 192, 68), "hair"),
    "mask":      (0, 2, (248, 232, 198), "skin"),
    "red":       (1, 2, (194, 61, 45), "cloth"),
    "steel":     (2, 2, (176, 184, 194), "metal"),
    "dark":      (3, 2, (34, 32, 38), "flat"),
    "leather":   (0, 3, (92, 60, 40), "cloth"),
    "eye":       (1, 3, (226, 160, 58), "eye"),
    "mask_red":  (2, 3, (205, 78, 50), "cloth"),
    "hair_dk":   (3, 3, (200, 150, 52), "hair"),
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
    return small.resize((CELL, CELL), Image.BICUBIC)


def _cc0_overlay(filename: str, cell: tuple[int, int], strength: float) -> Image.Image | None:
    path = os.path.join(CC0_DIR, filename)
    if not os.path.exists(path):
        return None
    src = Image.open(path).convert("L")
    w, h = src.size
    # стабильный кроп по ячейке: без случайности, чтобы атлас воспроизводился
    x = (cell[0] * 197) % max(w - CELL, 1)
    y = (cell[1] * 241) % max(h - CELL, 1)
    crop = src.crop((x, y, x + CELL, y + CELL)).filter(ImageFilter.GaussianBlur(0.7))
    mean = ImageStat.Stat(crop).mean[0]
    return crop.point(lambda v: max(0, min(255, int(128 + (v - mean) * strength * 2.2))))


def _soft_blobs(rnd: random.Random, strength: float) -> Image.Image:
    layer = Image.new("RGBA", (CELL, CELL), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    for _ in range(3):
        x = rnd.randint(-22, CELL + 22)
        y = rnd.randint(-16, CELL + 16)
        r = rnd.randint(30, 70)
        light = rnd.random() > 0.5
        a = int(255 * strength)
        d.ellipse((x - r, y - r, x + r, y + r), fill=(255, 255, 255, a) if light else (0, 0, 0, a))
    return layer.filter(ImageFilter.GaussianBlur(16))


def _cloth_seams(rnd: random.Random) -> Image.Image:
    # Один едва заметный шов у правого края ячейки: при per-face UV он читается
    # как аккуратная строчка, но не превращает каждую грань в клетку.
    layer = Image.new("RGBA", (CELL, CELL), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    y = rnd.randint(0, 8)
    while y < CELL:
        d.line((118, y, 118, min(CELL, y + 7)), fill=(42, 30, 20, 13), width=1)
        y += 15
    return layer.filter(ImageFilter.GaussianBlur(0.55))


def _hair_strands(rnd: random.Random) -> Image.Image:
    layer = Image.new("RGBA", (CELL, CELL), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    for _ in range(22):
        x = rnd.randint(3, CELL - 3)
        y0 = rnd.randint(-8, 40)
        y1 = min(CELL + 8, y0 + rnd.randint(45, 120))
        bright = rnd.random() > 0.42
        col = (255, 246, 210, 26) if bright else (92, 60, 18, 20)
        d.line((x, y0, x + rnd.randint(-2, 2), y1), fill=col, width=rnd.randint(1, 2))
    return layer.filter(ImageFilter.GaussianBlur(0.5))


def _metal_streaks(rnd: random.Random) -> Image.Image:
    layer = Image.new("RGBA", (CELL, CELL), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    for _ in range(9):
        y = rnd.randint(4, CELL - 4)
        d.line((0, y, CELL, y + rnd.randint(-2, 2)),
               fill=(255, 255, 255, 22) if rnd.random() > 0.45 else (20, 24, 30, 24),
               width=rnd.randint(1, 3))
    return layer.filter(ImageFilter.GaussianBlur(0.8))


def _eye_cell(base: tuple[int, int, int]) -> Image.Image:
    cell = _gradient(base, 1.16, 0.74).convert("RGBA")
    d = ImageDraw.Draw(cell)
    # тёмный лимб + мягкий блик — читается как радужка в прорези маски
    d.ellipse((9, 9, CELL - 9, CELL - 9), outline=(38, 28, 18, 95), width=5)
    d.ellipse((18, 18, CELL - 18, CELL - 18), outline=(250, 244, 226, 40), width=2)
    d.ellipse((34, 28, 62, 52), fill=(255, 252, 238, 120))
    return cell.filter(ImageFilter.GaussianBlur(0.9))


def build_atlas() -> Image.Image:
    atlas = Image.new("RGB", (U, U), (128, 128, 128))
    for name, (cx, cy, base, style) in REGIONS.items():
        if style == "flat":
            cell = Image.new("RGB", (CELL, CELL), base)
        elif style == "metal":
            cell = _gradient(base, 1.10, 0.84)
        elif style == "hair":
            cell = _gradient(base, 1.10, 0.90)
        elif style == "skin":
            cell = _gradient(base, 1.015, 0.985)
        elif style == "eye":
            cell = _eye_cell(base)
        else:
            cell = _gradient(base, 1.028, 0.968)

        rnd = random.Random((hash(name) & 0xFFFF) ^ 0x5A17)

        if style == "cloth":
            cell = Image.alpha_composite(cell.convert("RGBA"), _soft_blobs(rnd, 0.045)).convert("RGB")
            cell = Image.alpha_composite(cell.convert("RGBA"), _cloth_seams(rnd)).convert("RGB")
        elif style == "hair":
            cell = Image.alpha_composite(cell.convert("RGBA"), _hair_strands(rnd)).convert("RGB")
        elif style == "metal":
            cell = Image.alpha_composite(cell.convert("RGBA"), _metal_streaks(rnd)).convert("RGB")
        elif style == "skin":
            cell = Image.alpha_composite(cell.convert("RGBA"), _soft_blobs(rnd, 0.035)).convert("RGB")

        cell = cell.convert("RGB")
        noise = _grain(1.0).point(lambda v: int(128 + (v - 128) * 0.06))
        cell = ImageChops.overlay(cell, noise.convert("RGB"))

        if name in ("orange", "orange_lt", "orange_dk", "red", "mask_red", "cream"):
            cc = _cc0_overlay("leather_008.png", (cx, cy), 0.10)
            if cc is not None:
                cell = Image.blend(cell, ImageChops.overlay(cell, cc.convert("RGB")), 0.14)
        elif name in ("navy", "navy_dk", "leather"):
            cc = _cc0_overlay("leather_008.png", (cx, cy), 0.08)
            if cc is not None:
                cell = Image.blend(cell, ImageChops.overlay(cell, cc.convert("RGB")), 0.10)
        elif name == "steel":
            cc = _cc0_overlay("metal_plates006.png", (cx, cy), 0.20)
            if cc is not None:
                cell = ImageChops.overlay(cell, cc.convert("RGB"))

        atlas.paste(cell.convert("RGB"), (cx * CELL, cy * CELL))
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
        self.smooth = True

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
        out.smooth = self.smooth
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


def arc(cx, cy, cz, rx, rz, a0, a1, n=6, p=0.72):
    """Незамкнутая дуга (n+1 точка) в плоскости XZ, углы в градусах."""
    pts = []
    for j in range(n + 1):
        a = (a0 + (a1 - a0) * j / n) * D2R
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
    """Сшивает кольца снизу вверх; торцы закрыты веером (для выпуклых колец)."""
    n = len(rings[0])
    if cap_region is None:
        cap_region = region_fn(0, 0) if callable(region_fn) else region_fn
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
    c = solid.vert(centroid(rings[0]))
    for j in range(n):
        solid.face([c, idx[0][j], idx[0][(j + 1) % n]], cap_region)
    c = solid.vert(centroid(rings[-1]))
    for j in range(n):
        solid.face([c, idx[-1][(j + 1) % n], idx[-1][j]], cap_region)


def band(solid: Solid, levels, region, n=6, p=0.72, thick=0.12,
         inner=None, rim=None) -> None:
    """Изогнутая пластина с толщиной (маска, накидка, канты).

    levels: [(y, a0, a1, rx, rz, cz), ...] снизу вверх.
    Строит внешнюю и внутреннюю поверхности + боковые/торцевые рёбра; обход
    выправляется в finalize(), поэтому здесь важна только топология.
    """
    inner = inner or region
    rim = rim or region
    outer: list[list[int]] = []
    inside: list[list[int]] = []
    for (y, a0, a1, rx, rz, cz) in levels:
        o = arc(0.0, y, cz, rx, rz, a0, a1, n, p)
        rs = max(0.42, 1.0 - thick / max(rx, rz, 1e-6))
        i = arc(0.0, y, cz, rx * rs, rz * rs, a0, a1, n, p)
        outer.append([solid.vert(q) for q in o])
        inside.append([solid.vert(q) for q in i])

    def rg(r, k, j):
        return r(k, j) if callable(r) else r

    for k in range(len(levels) - 1):
        for j in range(n):
            solid.face([outer[k][j], outer[k + 1][j],
                        outer[k + 1][j + 1], outer[k][j + 1]], rg(region, k, j))
            solid.face([inside[k][j + 1], inside[k + 1][j + 1],
                        inside[k + 1][j], inside[k][j]], rg(inner, k, j))
    for k in range(len(levels) - 1):
        solid.face([outer[k][0], inside[k][0], inside[k + 1][0], outer[k + 1][0]],
                   rg(rim, k, 0))
        solid.face([outer[k + 1][n], inside[k + 1][n], inside[k][n], outer[k][n]],
                   rg(rim, k, n))
    for j in range(n):
        solid.face([outer[0][j + 1], inside[0][j + 1], inside[0][j], outer[0][j]],
                   rg(rim, 0, j))
        solid.face([outer[-1][j], inside[-1][j], inside[-1][j + 1], outer[-1][j + 1]],
                   rg(rim, len(levels) - 2, j))


def face_plate(solid: Solid, cols, rows, holes, region_fn, thick=0.12, cz=0.14,
               rim="mask", hole_rim="mask") -> None:
    """Маска-пластина с настоящими прорезями: сетка по дуге, без ячеек-глаз."""
    outer: list[list[int]] = []
    inside: list[list[int]] = []
    for (y, rx, rz) in rows:
        o_row: list[int] = []
        i_row: list[int] = []
        srx, srz = max(0.05, rx - thick), max(0.05, rz - thick)
        for a in cols:
            ar = a * D2R
            c, s = math.cos(ar), math.sin(ar)
            x = sgn(c) * abs(c) ** 0.72
            z = sgn(s) * abs(s) ** 0.72
            o_row.append(solid.vert((x * rx, y, cz + z * rz)))
            i_row.append(solid.vert((x * srx, y, cz + z * srz)))
        outer.append(o_row)
        inside.append(i_row)

    nr, nc = len(rows) - 1, len(cols) - 1
    keep = [[True] * nc for _ in range(nr)]
    for (k, j) in holes:
        keep[k][j] = False

    for k in range(nr):
        for j in range(nc):
            if not keep[k][j]:
                continue
            reg = region_fn(k, j) if callable(region_fn) else region_fn
            solid.face([outer[k][j], outer[k + 1][j],
                        outer[k + 1][j + 1], outer[k][j + 1]], reg)
            solid.face([inside[k][j + 1], inside[k + 1][j + 1],
                        inside[k + 1][j], inside[k][j]], "mask")

    # Рёбра, встречающиеся один раз, — это контур пластины и прорезей.
    hole_set = set(holes)
    edges: dict = {}
    for k in range(nr):
        for j in range(nc):
            if not keep[k][j]:
                continue
            cycle = ((k, j), (k + 1, j), (k + 1, j + 1), (k, j + 1))
            neigh = ((k, j - 1), (k + 1, j), (k, j + 1), (k - 1, j))
            for a, b, cell in zip(cycle, cycle[1:] + cycle[:1], neigh):
                key = (a, b) if a < b else (b, a)
                edges.setdefault(key, []).append((a, b, cell))
    for lst in edges.values():
        if len(lst) != 1:
            continue
        a, b, cell = lst[0]
        reg = hole_rim if cell in hole_set else rim
        solid.face([outer[a[0]][a[1]], outer[b[0]][b[1]],
                    inside[b[0]][b[1]], inside[a[0]][a[1]]], reg)


def frame(axis):
    ax, ay, az = axis
    ln = math.sqrt(ax * ax + ay * ay + az * az)
    if ln < 1e-8:
        return (1.0, 0.0, 0.0), (0.0, 0.0, 1.0)
    ax, ay, az = ax / ln, ay / ln, az / ln
    if abs(ay) < 0.86:
        rx, ry, rz = 0.0, 1.0, 0.0
    else:
        rx, ry, rz = 0.0, 0.0, 1.0
    ux = ry * az - rz * ay
    uy = rz * ax - rx * az
    uz = rx * ay - ry * ax
    ul = math.sqrt(ux * ux + uy * uy + uz * uz) or 1.0
    ux, uy, uz = ux / ul, uy / ul, uz / ul
    vx = ay * uz - az * uy
    vy = az * ux - ax * uz
    vz = ax * uy - ay * ux
    return (ux, uy, uz), (vx, vy, vz)


def bar(solid: Solid, p0, p1, w, d, region) -> None:
    """Брусок между двумя точками: пальцы, ремни, брови, завязки."""
    dx, dy, dz = p1[0] - p0[0], p1[1] - p0[1], p1[2] - p0[2]
    if abs(dx) + abs(dy) + abs(dz) < 1e-6:
        return
    u, v = frame((dx, dy, dz))
    corners = []
    for p in (p0, p1):
        for su, sv in ((1, 1), (-1, 1), (-1, -1), (1, -1)):
            corners.append((p[0] + u[0] * w * 0.5 * su + v[0] * d * 0.5 * sv,
                            p[1] + u[1] * w * 0.5 * su + v[1] * d * 0.5 * sv,
                            p[2] + u[2] * w * 0.5 * su + v[2] * d * 0.5 * sv))
    ci = [solid.vert(c) for c in corners]
    for j in range(4):
        j2 = (j + 1) % 4
        solid.face([ci[j], ci[4 + j], ci[4 + j2], ci[j2]], region)
    solid.face([ci[0], ci[1], ci[2], ci[3]], region)
    solid.face([ci[7], ci[6], ci[5], ci[4]], region)


def lens(solid: Solid, cx, cy, cz, w, h, depth, region, n=8) -> None:
    """Плоская линза/глаз: выпуклый контур, выдавленный по Z."""
    shape = [(-1.00, 0.00), (-0.72, 0.52), (-0.18, 0.96),
             (0.48, 0.82), (1.00, 0.12), (0.72, -0.58),
             (0.02, -0.88), (-0.62, -0.48)]
    if n != 8:
        shape = [(math.cos(TAU * i / n), math.sin(TAU * i / n)) for i in range(n)]
    front = [(cx + x * w, cy + y * h, cz) for x, y in shape]
    back = [(cx + x * w * 0.93, cy + y * h * 0.93, cz - depth) for x, y in shape]
    loft(solid, [front, back], region, cap_region=region)


def lock(solid: Solid, base, mid, tip, w, d, region) -> None:
    """Прядь: два квадратных кольца + остриё, слегка изогнутая."""
    ux, uy, uz = frame((tip[0] - base[0], tip[1] - base[1], tip[2] - base[2]))[0]
    vx, vy, vz = frame((tip[0] - base[0], tip[1] - base[1], tip[2] - base[2]))[1]

    def ring_at(c, s):
        pts = []
        for su, sv in ((1, 1), (-1, 1), (-1, -1), (1, -1)):
            pts.append((c[0] + ux * w * s * su + vx * d * s * sv,
                        c[1] + uy * w * s * su + vy * d * s * sv,
                        c[2] + uz * w * s * su + vz * d * s * sv))
        return pts

    bi = [solid.vert(p) for p in ring_at(base, 1.0)]
    mi = [solid.vert(p) for p in ring_at(mid, 0.58)]
    ti = solid.vert(tip)
    for j in range(4):
        j2 = (j + 1) % 4
        solid.face([bi[j], bi[j2], mi[j2], mi[j]], region)
        solid.face([mi[j], mi[j2], ti], region)
    solid.face([bi[0], bi[1], bi[2], bi[3]], region)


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
    u, v = frame((dx, dy, dz))
    ci = []
    for sw, sd in ((1, 1), (-1, 1), (-1, -1), (1, -1)):
        ci.append(solid.vert((bx + u[0] * w * sw + v[0] * d * sd,
                              by + u[1] * w * sw + v[1] * d * sd,
                              bz + u[2] * w * sw + v[2] * d * sd)))
    ti = solid.vert(tip)
    for j in range(4):
        solid.face([ci[j], ci[(j + 1) % 4], ti], region)
    solid.face([ci[3], ci[2], ci[1], ci[0]], region)


def torus(solid: Solid, cx, cy, cz, major, minor, region, seg=6, tube=3, axis="z") -> None:
    rings = []
    for i in range(seg + 1):
        a = TAU * i / seg
        mx = cx + math.cos(a) * major
        my = cy + math.sin(a) * major
        pts = []
        for t in range(tube):
            b = TAU * t / tube
            rr = minor * math.cos(b)
            pts.append((mx + math.cos(a) * rr, my + math.sin(a) * rr, cz + minor * math.sin(b)))
        rings.append(pts)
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

    faces: list[list] = []
    for idxs, reg in solid.f:
        ii = [ids[i] for i in idxs]
        clean: list[int] = []
        for i in ii:
            if not clean or clean[-1] != i:
                clean.append(i)
        if len(clean) > 2 and clean[0] == clean[-1]:
            clean.pop()
        if len(set(clean)) < 3:
            raise RuntimeError("%s: вырожденная грань %s" % (solid.name, ii))
        faces.append([clean, reg])

    # Рёбра -> две грани. Заодно ловим дырки и неманифолд.
    emap: dict = {}
    for fi, (ii, _reg) in enumerate(faces):
        for a, b in zip(ii, ii[1:] + ii[:1]):
            key = (a, b) if a < b else (b, a)
            emap.setdefault(key, []).append((fi, a < b))
    for key, lst in emap.items():
        if len(lst) != 2:
            raise RuntimeError("%s: открытый/неманифолдный меш edge=%s n=%d"
                               % (solid.name, key, len(lst)))

    # Согласованный обход: соседние грани должны идти по общему ребру встречно.
    flip = [False] * len(faces)
    seen = [False] * len(faces)
    for start in range(len(faces)):
        if seen[start]:
            continue
        seen[start] = True
        stack = [start]
        while stack:
            fi = stack.pop()
            ii = faces[fi][0]
            for a, b in zip(ii, ii[1:] + ii[:1]):
                key = (a, b) if a < b else (b, a)
                (f0, r0), (f1, r1) = emap[key]
                nb, raw_nb = (f1, r1) if f0 == fi else (f0, r0)
                raw_fi = r0 if f0 == fi else r1
                target = (raw_nb == (raw_fi != flip[fi]))
                if not seen[nb]:
                    seen[nb] = True
                    flip[nb] = target
                    stack.append(nb)
                elif flip[nb] != target:
                    raise RuntimeError("%s: несогласованный обход у грани %d" % (solid.name, nb))

    out = []
    for fi, (ii, reg) in enumerate(faces):
        out.append((tuple(reversed(ii)) if flip[fi] else tuple(ii), reg))

    vol = 0.0
    for ii, _reg in out:
        for i in range(1, len(ii) - 1):
            p0, p1, p2 = pts[ii[0]], pts[ii[i]], pts[ii[i + 1]]
            vol += (p0[0] * (p1[1] * p2[2] - p2[1] * p1[2])
                    - p0[1] * (p1[0] * p2[2] - p2[0] * p1[2])
                    + p0[2] * (p1[0] * p2[1] - p2[0] * p1[1])) / 6.0
    if vol < 0:
        out = [(tuple(reversed(ii)), reg) for ii, reg in out]
        vol = -vol

    solid.f = out
    tris = sum(len(ii) - 2 for ii, _reg in out)
    return {"name": solid.name, "tris": tris, "volume": round(vol, 3)}


def mirror(solid: Solid) -> Solid:
    out = Solid(solid.name + "R")
    for p in solid.v:
        out.vert((-p[0], p[1], p[2]))
    out.f = [(tuple(reversed(idxs)), reg) for idxs, reg in solid.f]
    out.smooth = solid.smooth
    return out


# --------------------------------------------------------------------------
# тело
# --------------------------------------------------------------------------

SHOULDER_X = 4.8
HIP_X = 2.4
ARM_X = 3.92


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
    # --- таз/штаны (под курткой, виден ниже кромки) ---
    s = Solid("pelvis")
    loft(s, [
        ring(0, 12.75, 0.02, 1.55, 1.12, 8, 0.64, PH8),
        ring(0, 13.30, 0.02, 2.22, 1.44, 8, 0.64, PH8),
        ring(0, 14.05, 0.02, 2.48, 1.56, 8, 0.64, PH8),
        ring(0, 15.10, 0.02, 2.34, 1.47, 8, 0.64, PH8),
        ring(0, 15.90, 0.02, 2.14, 1.38, 8, 0.64, PH8),
    ], lambda k, j: "navy_dk" if (k <= 1 and j in (1, 2)) else "navy", cap_region="navy_dk")
    part.add(s)

    # --- куртка оболочкой: наружная поверхность + подвёрнутая кромка + ворот ---
    s = Solid("jacket")
    jacket_levels = [
        (14.78, 2.56, 1.62),   # внутренняя кромка низа
        (14.45, 2.86, 1.86),   # внешняя кромка (толщина ткани)
        (15.25, 2.70, 1.76),
        (16.40, 2.36, 1.54),
        (17.80, 2.22, 1.46),
        (19.20, 2.48, 1.60),
        (20.80, 2.76, 1.69),
        (22.15, 2.96, 1.67),
        (22.95, 2.99, 1.58),
        (23.40, 2.94, 1.50),
        (23.64, 2.30, 1.30),
        (23.78, 1.64, 1.08),   # кромка горловины
        (23.64, 1.50, 1.02),   # подвёрнутая кромка
    ]
    rings = [ring(0, y, 0.0, rx, rz, 12, 0.92, math.radians(15)) for y, rx, rz in jacket_levels]

    def jacket_reg(k, j):
        if k == 11:
            return "navy"                       # тёмная кромка горловины
        if k in (0, 1):
            return "navy_dk"                    # пояс-кромка
        return "orange"

    loft(s, rings, jacket_reg, cap_region="navy_dk")
    part.add(s)

    # --- тёмно-синие реглан-вставки от груди к плечу ---
    raglan_r = [
        (21.75, 58, 80, 2.88, 1.72, 0.0),
        (22.55, 50, 72, 3.03, 1.66, 0.0),
        (23.30, 42, 64, 2.99, 1.56, 0.0),
    ]
    for sign in (1, -1):
        lv = raglan_r if sign > 0 else [
            (y, 180 - a1, 180 - a0, rx, rz, cz)
            for (y, a0, a1, rx, rz, cz) in raglan_r
        ]
        s = Solid("raglan_%s" % ("r" if sign > 0 else "l"))
        band(s, lv, "navy", n=3, p=0.92, thick=0.03, rim="navy_dk")
        part.add(s)

    # --- воротник-стойка: тёмный снаружи, кремовый изнутри ---
    s = Solid("collar")
    loft(s, [
        ring(0, 23.34, 0.0, 1.58, 1.20, 8, 0.70, PH8),
        ring(0, 24.42, 0.0, 1.40, 1.07, 8, 0.70, PH8),
        ring(0, 24.82, 0.0, 1.31, 0.99, 8, 0.70, PH8),
        ring(0, 24.70, 0.0, 1.12, 0.86, 8, 0.70, PH8),
    ], lambda k, j: "cream" if k >= 2 else "navy", cap_region="cream")
    part.add(s)

    # --- шея ---
    s = Solid("neck")
    loft(s, [
        ring(0, 23.10, 0.04, 0.86, 0.82, 8, 0.9, PH8),
        ring(0, 24.10, 0.04, 0.80, 0.76, 8, 0.9, PH8),
        ring(0, 25.05, 0.04, 0.86, 0.82, 8, 0.9, PH8),
        ring(0, 25.55, 0.04, 0.92, 0.88, 8, 0.9, PH8),
    ], "skin", cap_region="skin")
    part.add(s)

    # --- кушак: широкий пояс поверх куртки ---
    s = Solid("sash")
    loft(s, [
        ring(0, 16.55, 0.0, 2.56, 1.66, 8, 0.68, PH8),
        ring(0, 16.95, 0.0, 2.62, 1.71, 8, 0.68, PH8),
        ring(0, 17.65, 0.0, 2.58, 1.68, 8, 0.68, PH8),
        ring(0, 18.05, 0.0, 2.50, 1.62, 8, 0.68, PH8),
    ], lambda k, j: "red" if k == 1 else "navy_dk", cap_region="navy_dk")
    part.add(s)

    s = Solid("sash_knot")
    rbox(s, 0.72, 1.44, 16.72, 17.78, 1.64, 2.04, "red", bevel=0.16, n=6)
    part.add(s)
    s = Solid("sash_tail_a")
    bar(s, (0.90, 16.95, 1.96), (0.82, 14.95, 2.06), 0.24, 0.12, "red")
    part.add(s)
    s = Solid("sash_tail_b")
    bar(s, (1.24, 16.90, 1.92), (1.38, 15.20, 2.00), 0.20, 0.11, "navy_dk")
    part.add(s)

    # --- планка/молния куртки повторяет изгиб груди ---
    s = Solid("placket")
    band(s, [
        (17.55, 88, 92, 2.28, 1.52, 0.0),
        (19.20, 88, 92, 2.52, 1.65, 0.0),
        (20.80, 88, 92, 2.80, 1.74, 0.0),
        (22.40, 88, 92, 2.86, 1.69, 0.0),
    ], "cream", n=2, p=0.92, thick=0.03, rim="cream")
    part.add(s, smooth=False)
    s = Solid("clasp")
    slab(s, -0.24, 0.24, 22.42, 22.80, 1.68, 1.77, "red", n=6)
    part.add(s, smooth=False)

    # --- сумка на поясе (сдвинута на бок, чтобы не дробить грудь) ---
    s = Solid("pouch_l")
    rbox(s, -2.62, -1.84, 13.60, 15.00, -0.86, 0.10, "leather", bevel=0.18, n=6)
    part.add(s, smooth=False)
    s = Solid("pouch_flap_l")
    bar(s, (-2.23, 14.95, 0.14), (-2.23, 14.10, 0.24), 0.74, 0.10, "navy_dk")
    part.add(s, smooth=False)


def build_head(part: "Part") -> None:
    # --- череп: 9 колец, плоский передний фасет под маску ---
    s = Solid("skull")
    loft(s, [
        ring(0, 25.08, 0.14, 0.70, 0.76, 10, 0.74, PH10),
        ring(0, 25.42, 0.14, 0.97, 1.01, 10, 0.74, PH10),
        ring(0, 25.92, 0.14, 1.16, 1.16, 10, 0.74, PH10),
        ring(0, 26.52, 0.14, 1.28, 1.22, 10, 0.74, PH10),
        ring(0, 27.12, 0.14, 1.32, 1.26, 10, 0.74, PH10),
        ring(0, 27.72, 0.14, 1.30, 1.24, 10, 0.74, PH10),
        ring(0, 28.22, 0.14, 1.14, 1.09, 10, 0.74, PH10),
        ring(0, 28.55, 0.14, 0.78, 0.74, 10, 0.74, PH10),
        ring(0, 28.70, 0.14, 0.30, 0.30, 10, 0.74, PH10),
    ], "skin", cap_region="skin")
    part.add(s)

    # --- лисья полумаска: единая пластина с настоящими прорезями для глаз ---
    s = Solid("mask")
    mask_cols = [12, 24, 36, 48, 60, 72, 84, 96, 108, 120, 132, 144, 156, 168]
    mask_rows = [
        (26.55, 1.300, 1.272),
        (26.88, 1.315, 1.292),
        (27.24, 1.330, 1.312),
        (27.50, 1.335, 1.318),
    ]
    mask_holes = [(1, 3), (1, 4), (1, 5), (1, 8), (1, 9), (1, 10)]

    face_plate(s, mask_cols, mask_rows, mask_holes, "mask", thick=0.12, cz=0.14,
               rim="mask", hole_rim="leather")
    part.add(s)

    # Тонкие красные отметины под глазами (лисья раскраска).
    for a0, a1 in ((52, 78), (102, 128)):
        s = Solid("mask_mark")
        band(s, [
            (26.665, a0, a1, 1.322, 1.299, 0.14),
            (26.755, a0, a1, 1.326, 1.302, 0.14),
        ], "mask_red", n=2, p=0.72, thick=0.02, rim="mask_red")
        part.add(s)

    # --- морда/нижняя часть маски ---
    s = Solid("mask_muzzle")
    loft(s, [
        ring(0, 25.28, 0.18, 0.72, 0.86, 10, 0.76, PH10),
        ring(0, 25.62, 0.20, 1.00, 1.08, 10, 0.76, PH10),
        ring(0, 26.10, 0.22, 1.15, 1.22, 10, 0.76, PH10),
        ring(0, 26.60, 0.20, 1.22, 1.19, 10, 0.76, PH10),
    ], "mask", cap_region="mask")
    part.add(s)

    # лисья мордочка: выступ + нос
    s = Solid("snout")
    loft(s, [
        ring(0, 25.95, 1.30, 0.28, 0.20, 6, 0.85, math.radians(30)),
        ring(0, 26.22, 1.52, 0.38, 0.26, 6, 0.85, math.radians(30)),
        ring(0, 26.48, 1.44, 0.30, 0.20, 6, 0.85, math.radians(30)),
    ], "mask", cap_region="mask")
    part.add(s)
    s = Solid("nose")
    rbox(s, -0.15, 0.15, 26.16, 26.40, 1.72, 1.88, "dark", bevel=0.07, n=5)
    part.add(s, smooth=False)
    s = Solid("mouth")
    bar(s, (-0.15, 25.94, 1.46), (0.15, 25.94, 1.46), 0.045, 0.035, "dark")
    part.add(s, smooth=False)

    # --- глаза: белок + янтарная радужка + зрачок в прорезях ---
    for sx in (-1.0, 1.0):
        s = Solid("eye_white_%s" % ("r" if sx > 0 else "l"))
        lens(s, 0.60 * sx, 27.06, 1.420, 0.31, 0.16, 0.06, "mask", n=6)
        part.add(s, smooth=False)
        s = Solid("iris_%s" % ("r" if sx > 0 else "l"))
        lens(s, 0.585 * sx, 27.05, 1.438, 0.20, 0.135, 0.022, "eye", n=6)
        part.add(s, smooth=False)
        s = Solid("pupil_%s" % ("r" if sx > 0 else "l"))
        lens(s, 0.575 * sx, 27.05, 1.452, 0.095, 0.112, 0.016, "dark", n=6)
        part.add(s, smooth=False)

    # --- брови поверх маски ---
    for sx in (-1.0, 1.0):
        s = Solid("brow_%s" % ("r" if sx > 0 else "l"))
        bar(s, (0.28 * sx, 27.35, 1.492), (0.98 * sx, 27.43, 1.468), 0.095, 0.050, "hair_dk")
        part.add(s, smooth=False)

    # --- лисьи усы-отметины на морде ---
    for sx in (-1.0, 1.0):
        for i, yy in enumerate((25.84, 26.12)):
            s = Solid("whisker_%s_%d" % ("r" if sx > 0 else "l", i))
            bar(s, (0.46 * sx, yy, 1.405 - i * 0.02),
                (0.92 * sx, yy + 0.09, 1.240 - i * 0.03), 0.045, 0.035, "orange_dk")
            part.add(s, smooth=False)

    # --- волосы: шапка, затылок, пряди ---
    s = Solid("hair_cap")
    loft(s, [
        ring(0, 27.70, 0.12, 1.40, 1.33, 10, 0.74, PH10),
        ring(0, 28.02, 0.12, 1.43, 1.36, 10, 0.74, PH10),
        ring(0, 28.34, 0.12, 1.31, 1.25, 10, 0.74, PH10),
        ring(0, 28.60, 0.12, 1.00, 0.96, 10, 0.74, PH10),
        ring(0, 28.80, 0.12, 0.48, 0.46, 10, 0.74, PH10),
        ring(0, 28.90, 0.12, 0.14, 0.14, 10, 0.74, PH10),
    ], lambda k, j: "hair_dk" if (k == 0 and j in (1, 2, 3)) else "blonde",
        cap_region="hair_dk")
    part.add(s)

    s = Solid("hair_back")
    loft(s, [
        ring(0, 26.12, -0.72, 0.92, 0.60, 8, 0.78, PH8),
        ring(0, 26.62, -0.82, 1.24, 0.80, 8, 0.78, PH8),
        ring(0, 27.35, -0.86, 1.32, 0.78, 8, 0.78, PH8),
        ring(0, 28.06, -0.78, 1.14, 0.66, 8, 0.78, PH8),
    ], lambda k, j: "hair_dk" if k == 0 else "blonde", cap_region="blonde")
    part.add(s)

    locks = [
        ((0.00, 28.52, 0.12), (0.04, 29.10, 0.30), (0.10, 29.48, 0.78), 0.52, 0.24, "blonde"),
        ((-0.34, 28.44, 0.18), (-0.55, 29.00, 0.36), (-0.88, 29.34, 0.82), 0.42, 0.21, "blonde"),
        ((0.36, 28.40, -0.08), (0.58, 28.96, -0.30), (0.92, 29.30, -0.70), 0.40, 0.20, "hair_dk"),
        ((-0.62, 28.36, 0.16), (-0.94, 28.86, 0.30), (-1.40, 29.08, 0.50), 0.44, 0.21, "blonde"),
        ((0.64, 28.34, 0.08), (0.98, 28.82, 0.14), (1.42, 29.04, 0.28), 0.44, 0.21, "blonde"),
        ((-0.72, 28.15, 0.98), (-0.98, 27.85, 1.30), (-1.18, 27.12, 1.42), 0.36, 0.17, "blonde"),
        ((0.72, 28.15, 0.94), (0.98, 27.85, 1.26), (1.18, 27.12, 1.36), 0.36, 0.17, "blonde"),
        ((0.04, 28.30, 1.14), (0.10, 28.00, 1.52), (0.02, 27.18, 1.66), 0.34, 0.17, "blonde"),
        ((-0.72, 28.00, -0.70), (-1.08, 28.34, -1.12), (-1.52, 28.44, -1.50), 0.42, 0.20, "blonde"),
        ((0.72, 28.00, -0.72), (1.08, 28.30, -1.14), (1.50, 28.40, -1.48), 0.42, 0.20, "hair_dk"),
        ((-1.18, 27.90, 0.10), (-1.56, 27.88, 0.38), (-1.88, 27.44, 0.58), 0.36, 0.18, "blonde"),
        ((1.18, 27.88, 0.06), (1.55, 27.84, 0.34), (1.86, 27.42, 0.52), 0.36, 0.18, "hair_dk"),
        ((-1.14, 27.50, 0.66), (-1.40, 27.02, 0.88), (-1.50, 26.68, 0.98), 0.32, 0.16, "blonde"),
        ((1.14, 27.48, 0.62), (1.40, 27.00, 0.84), (1.48, 26.66, 0.94), 0.32, 0.16, "blonde"),
    ]
    for i, (b, m, t, w, d, reg) in enumerate(locks):
        s = Solid("hair_lock_%02d" % i)
        lock(s, b, m, t, w, d, reg)
        part.add(s)


def arm_x(sx: float, y: float) -> float:
    """Небольшой A-пose: кисть чуть наружу от плеча."""
    return sx + max(0.0, 23.72 - y) * 0.045 * (1.0 if sx > 0 else -1.0)


def build_arm(upper: "Part", lower: "Part", right: bool) -> None:
    sx = ARM_X * (1 if right else -1)
    tag = "R" if right else "L"
    part = upper

    def R(y, rx, rz, n=8, p=0.88, ph=PH8):
        return ring(arm_x(sx, y), y, 0.02, rx, rz, n, p, ph)

    # Плечо-рукав: купол дельтовидной мышцы; рукав накрывает локоть.
    s = Solid("upper_arm_" + tag)
    loft(s, [
        R(23.98, 0.40, 0.44),
        R(23.76, 0.82, 0.86),
        R(23.42, 1.04, 1.06),
        R(22.90, 1.05, 1.07),
        R(22.20, 0.96, 0.98),
        R(21.10, 0.86, 0.88),
        R(20.00, 0.79, 0.81),
        R(19.30, 0.74, 0.76),
        R(18.55, 0.73, 0.75),
    ], "orange", cap_region="orange")
    part.add(s)

    part = lower

    # Предплечье: верх спрятан в рукаве, видимый стык — ниже локтя.
    s = Solid("forearm_" + tag)
    loft(s, [
        R(19.46, 0.64, 0.66, p=0.82),
        R(19.06, 0.72, 0.74, p=0.82),
        R(18.62, 0.73, 0.75, p=0.82),
        R(17.70, 0.69, 0.71, p=0.82),
        R(16.50, 0.63, 0.65, p=0.82),
        R(15.02, 0.52, 0.54, p=0.82),
    ], "orange", cap_region="orange")
    part.add(s)

    # Манжет рукава (толщина ткани) и обмотка запястья.
    s = Solid("sleeve_cuff_" + tag)
    loft(s, [
        R(15.22, 0.61, 0.63, p=0.84),
        R(14.96, 0.65, 0.67, p=0.84),
        R(14.74, 0.60, 0.62, p=0.84),
    ], "navy", cap_region="navy")
    part.add(s)

    s = Solid("wrist_wrap_" + tag)
    loft(s, [
        R(14.84, 0.57, 0.59, n=6, p=0.86, ph=math.radians(30)),
        R(14.58, 0.61, 0.63, n=6, p=0.86, ph=math.radians(30)),
        R(14.34, 0.56, 0.58, n=6, p=0.86, ph=math.radians(30)),
    ], lambda k, j: "cream" if k == 0 else "mask", cap_region="cream")
    part.add(s)

    # Кисть: ладонь + три пальца + большой палец.
    hx = arm_x(sx, 13.9)
    s = Solid("hand_" + tag)
    rbox(s, hx - 0.48, hx + 0.48, 13.36, 14.44, -0.16, 0.60, "skin", bevel=0.17, n=6)
    part.add(s)

    s = Solid("fingers_" + tag)
    for i, off in enumerate((-0.28, 0.0, 0.28)):
        tipz = 0.30 + (0.05 if i == 1 else 0.0)
        bar(s, (hx + off, 13.48, 0.24), (hx + off * 1.04, 12.84, tipz),
            0.20, 0.34, "skin")
    part.add(s)

    s = Solid("thumb_" + tag)
    thumb_x = hx - 0.56 if right else hx + 0.56
    bar(s, (thumb_x, 14.10, 0.34), (thumb_x - 0.06 * (1 if right else -1), 13.42, 0.72),
        0.20, 0.24, "skin")
    part.add(s)


def leg_x(sx: float, y: float) -> float:
    """Лёгкая постановка ног: стопы чуть шире бёдер."""
    return sx + max(0.0, 14.4 - y) * 0.018 * (1.0 if sx > 0 else -1.0)


def build_leg(thigh_part: "Part", shin_part: "Part", foot_part: "Part", right: bool) -> None:
    sx = HIP_X * (1 if right else -1)
    tag = "R" if right else "L"
    side_j = 7 if right else 4
    part = thigh_part

    def R(y, rx, rz, n=8, p=0.90, ph=PH8, z=0.02):
        return ring(leg_x(sx, y), y, z, rx, rz, n, p, ph)

    # Бедро: непрерывный объём, штанина с боковой оранжевой полосой.
    s = Solid("thigh_" + tag)
    loft(s, [
        R(15.20, 1.10, 1.14),
        R(14.30, 1.18, 1.22),
        R(13.10, 1.20, 1.24),
        R(11.75, 1.13, 1.17),
        R(10.40, 1.03, 1.07),
        R(9.20, 0.95, 0.99),
        R(8.30, 0.91, 0.95),
    ], lambda k, j: "orange" if j == side_j else "navy", cap_region="navy")
    part.add(s)

    # Мягкий наколенник-манжет: кольцо вокруг колена, а не наклейка.
    s = Solid("knee_cuff_" + tag)
    loft(s, [
        R(8.05, 1.00, 1.04),
        R(8.48, 1.02, 1.06),
        R(8.90, 0.97, 1.01),
    ], "orange", cap_region="orange")
    part.add(s)

    part = shin_part

    # Голень: верх прячется в бедре, икра и сужение к щиколотке.
    s = Solid("shin_" + tag)
    loft(s, [
        R(8.52, 0.84, 0.88),
        R(8.06, 0.94, 0.98),
        R(7.20, 0.99, 1.03),
        R(6.10, 0.98, 1.02),
        R(4.90, 0.87, 0.91),
        R(3.75, 0.74, 0.78),
        R(2.80, 0.65, 0.69),
        R(2.20, 0.59, 0.63),
    ], lambda k, j: "orange" if j == side_j else "navy", cap_region="navy")
    part.add(s)

    # Обмотки голени — светлая ткань полосами.
    s = Solid("leg_wrap_" + tag)
    loft(s, [
        R(5.10, 0.91, 0.95, n=6, p=0.82, ph=math.radians(30)),
        R(4.35, 0.84, 0.88, n=6, p=0.82, ph=math.radians(30)),
        R(3.55, 0.74, 0.78, n=6, p=0.82, ph=math.radians(30)),
        R(2.85, 0.67, 0.71, n=6, p=0.82, ph=math.radians(30)),
        R(2.28, 0.63, 0.67, n=6, p=0.82, ph=math.radians(30)),
    ], lambda k, j: "mask" if k in (1, 3) else "cream", cap_region="cream")
    part.add(s)

    part = foot_part

    fx = leg_x(sx, 1.2)
    # Сандалии: подошва, стопа, пальцы, ремни.
    s = Solid("sole_" + tag)
    rbox(s, fx - 0.86, fx + 0.86, 0.03, 0.33, -0.96, 2.12, "leather", bevel=0.18, n=6)
    part.add(s, smooth=False)

    s = Solid("foot_" + tag)
    loft(s, [
        R(0.20, 0.72, 0.90, p=0.86, z=0.52),
        R(0.60, 0.84, 1.10, p=0.86, z=0.48),
        R(1.05, 0.80, 1.26, p=0.86, z=0.38),
        R(1.48, 0.70, 1.12, p=0.86, z=0.28),
        R(1.74, 0.60, 0.86, p=0.86, z=0.18),
    ], "skin", cap_region="skin")
    part.add(s)

    s = Solid("toes_" + tag)
    for i, off in enumerate((-0.40, -0.02, 0.36)):
        bar(s, (fx + off, 0.36, 1.92), (fx + off, 0.60, 2.24), 0.26, 0.22, "skin")
    part.add(s)

    s = Solid("sandal_strap_" + tag)
    bar(s, (fx - 0.80, 1.24, 0.58), (fx + 0.80, 1.24, 0.58), 0.24, 0.08, "navy")
    bar(s, (fx - 0.74, 0.80, 1.42), (fx + 0.74, 0.80, 1.42), 0.20, 0.075, "navy")
    part.add(s, smooth=False)

    s = Solid("ankle_wrap_" + tag)
    loft(s, [
        R(1.98, 0.62, 0.66, p=0.84, z=0.18),
        R(2.34, 0.66, 0.70, p=0.84, z=0.18),
        R(2.72, 0.61, 0.65, p=0.84, z=0.18),
    ], lambda k, j: "cream" if k == 0 else "mask", cap_region="cream")
    part.add(s)


def build_cloak(part: "Part") -> None:
    # Короткая накидка/пола куртки только по спине: не закрывает грудь.
    s = Solid("cloak")
    band(s, [
        (23.00, 206, 334, 2.18, 0.52, -2.22),
        (21.20, 204, 336, 2.32, 0.56, -2.24),
        (18.40, 202, 338, 2.48, 0.60, -2.27),
        (15.05, 200, 340, 2.46, 0.58, -2.30),
    ], lambda k, j: "navy_dk" if j == 0 else "navy",
        n=8, p=0.78, thick=0.30, inner="orange_dk", rim="navy_dk")
    part.add(s)

    s = Solid("cloak_hem")
    band(s, [
        (15.12, 200, 340, 2.48, 0.59, -2.30),
        (15.62, 200, 340, 2.50, 0.60, -2.29),
    ], "cream", n=8, p=0.78, thick=0.32, rim="cream")
    part.add(s)

    s = Solid("cloak_tie")
    bar(s, (-0.56, 23.02, -1.70), (0.56, 23.02, -1.70), 0.16, 0.12, "red")
    part.add(s, smooth=False)


def build_kunai() -> Solid:
    s = Solid("kunai")
    torus(s, 0, 1.92, 0, 0.30, 0.11, "steel", seg=5, tube=3)
    loft(s, [
        ring(0, 1.52, 0, 0.15, 0.15, 5, 1.0),
        ring(0, 0.62, 0, 0.15, 0.15, 5, 1.0),
    ], "leather", cap_region="leather")
    loft(s, [
        ring(0, 0.56, 0, 0.15, 0.15, 5, 1.0),
        ring(0, 0.44, 0, 0.27, 0.13, 5, 1.0),
    ], "dark", cap_region="dark")
    loft(s, [
        ring(0, 0.46, 0, 0.16, 0.07, 4, 1.0, phase=math.pi / 4),
        ring(0, -0.10, 0, 0.30, 0.09, 4, 1.0, phase=math.pi / 4),
        ring(0, -0.95, 0, 0.17, 0.06, 4, 1.0, phase=math.pi / 4),
        ring(0, -1.45, 0, 0.02, 0.02, 4, 1.0, phase=math.pi / 4),
    ], "steel", cap_region="steel")
    s.smooth = False
    return s


def build_weapon(part: "Part", right: bool) -> None:
    sx = ARM_X * (1 if right else -1)
    if not right:
        return
    k = build_kunai()
    # рукоять в ладони, кольцо над кистью, клинок вниз и чуть вперёд
    part.add(k.place(rot=(-12, 0, 0),
                     trans=(arm_x(sx, 13.0) + 0.02, 12.98, 0.92), scale=1.05),
             smooth=False)


# --------------------------------------------------------------------------
# сборка .bbmodel
# --------------------------------------------------------------------------

class Part:
    def __init__(self, name: str):
        self.name = name
        self.soft: list[Solid] = []
        self.hard: list[Solid] = []
        self.stats: list[dict] = []

    def add(self, solid: Solid, smooth: bool = True) -> None:
        solid.smooth = smooth
        self.stats.append(finalize(solid))
        (self.soft if smooth else self.hard).append(solid)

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

    inset = 0.048 * CELL
    u0 = col * CELL + inset
    v0 = row * CELL + inset
    span = CELL - 2.0 * inset

    out = []
    for p in points:
        tu = (p[ua] - umin) / du
        tv = (vmax - p[va]) / dv
        out.append((round(u0 + tu * span, 2), round(v0 + tv * span, 2)))
    return out


def element_name(group: str, smooth: bool) -> str:
    return group.lower() + ("_mesh" if smooth else "_hard")


def part_element(name: str, solids: list[Solid], smooth: bool) -> dict:
    verts: dict[str, list[float]] = {}
    faces: dict[str, dict] = {}
    for solid in solids:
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
        "shading": smooth,
        "smooth": smooth,
        "locked": False,
        "render_order": 0,
        "allow_mirror_modeling": True,
    }


def build_model():
    body = Part("torso")
    build_torso(body)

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
    element_uuids: dict[str, list[str]] = {}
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
        element_uuids[name] = []
        if part is not None:
            for solids, smooth in ((part.soft, True), (part.hard, False)):
                if not solids:
                    continue
                ename = element_name(name, smooth)
                el = part_element(ename, solids, smooth)
                elements.append(el)
                element_uuids[name].append(el["uuid"])

    def outliner_node(name, origin, children):
        node = {
            "uuid": str(uuid.uuid5(uuid.NAMESPACE_OID, "lis-group-" + name)),
            "isOpen": name in ("BodyPivot", "Head"),
            "children": [],
        }
        node["children"].extend(element_uuids.get(name, []))
        for cname, corigin, cchildren in children:
            node["children"].append(outliner_node(cname, corigin, cchildren))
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
    print("TOTAL tris=%d  elements=%d  groups=%d  file=%.0f KB"
          % (total, len(data["elements"]), len(data["groups"]), size / 1024.0))
    print("OK", os.path.relpath(MODEL_PATH, ROOT), "+", os.path.relpath(ATLAS_PATH, ROOT))
    return 0


if __name__ == "__main__":
    sys.exit(main())
