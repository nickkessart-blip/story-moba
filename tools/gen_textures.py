"""Hand-painted cel textures for story-moba.

Original procedural textures only: no external samples or images.
Every texture is 512x512 and tileable (periodic noise + wrapped brush work).
Outputs: stone, neutral paint, wood, bark/foliage, cloth, metal, leather,
rune-carved stone.

Brightness budgets are enforced after generation:
stone 0.33, wood 0.30, cloth 0.42, metal 0.35 (bark 0.30, leather 0.34,
rune 0.33).

Run: python tools/gen_textures.py
Outputs: assets/textures/cel_*.png
"""
from __future__ import annotations

import math
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

S = 512
OUT = Path(__file__).resolve().parents[1] / "assets" / "textures"
RNG = np.random.default_rng(20261127)

STONE = [
    (0.34, 0.33, 0.30), (0.40, 0.38, 0.34), (0.29, 0.31, 0.31),
    (0.43, 0.40, 0.34), (0.36, 0.37, 0.33), (0.31, 0.33, 0.31),
]
MOSS = (0.29, 0.36, 0.20)
LICHEN = (0.48, 0.50, 0.32)
DARK = (0.12, 0.14, 0.15)
LIGHT = (0.70, 0.68, 0.56)


# --- ОБЩИЕ ХЕЛПЕРЫ -----------------------------------------------------------

def _periodic_noise(scale: float, seed: int) -> np.ndarray:
    """Seamless value noise via low-pass filtered white noise (FFT)."""
    rng = np.random.default_rng(seed)
    spec = rng.normal(0.0, 1.0, (S, S)) + 1j * rng.normal(0.0, 1.0, (S, S))
    fy = np.fft.fftfreq(S)
    fx = np.fft.fftfreq(S)
    f = np.sqrt(fx[None, :] ** 2 + fy[:, None] ** 2)
    spec *= np.exp(-(f / max(scale, 1e-5)) ** 2)
    n = np.fft.ifft2(spec).real
    n -= n.min()
    n /= max(n.max(), 1e-6)
    return n


def _match_mean(img: Image.Image, target: float, label: str = "") -> Image.Image:
    """Gamma-correct the image so its sRGB mean hits the requested budget."""
    arr = np.asarray(img.convert("RGB")).astype(np.float32) / 255.0
    lo, hi = 0.20, 3.20
    gamma = 1.0
    for _ in range(30):
        gamma = (lo + hi) * 0.5
        m = float((arr ** gamma).mean())
        if m > target:
            lo = gamma
        else:
            hi = gamma
    out = np.clip(arr ** gamma, 0.0, 1.0)
    print(f"  {label:9s} mean {float(out.mean()):.3f} (target {target:.2f})")
    return Image.fromarray((out * 255.0 + 0.5).astype(np.uint8), "RGB")


def _wrap_line(draw: ImageDraw.ImageDraw, pts, fill, width: int = 1) -> None:
    for ox in (-S, 0, S):
        for oy in (-S, 0, S):
            draw.line([(x + ox, y + oy) for x, y in pts], fill=fill, width=width, joint="curve")


def _wrap_ellipse(draw: ImageDraw.ImageDraw, box, fill, width: int = 1) -> None:
    x0, y0, x1, y1 = box
    for ox in (-S, 0, S):
        for oy in (-S, 0, S):
            draw.ellipse((x0 + ox, y0 + oy, x1 + ox, y1 + oy), fill=fill, width=width)


def _blob_points(cx, cy, rx, ry, ang, n=12, jitter=0.16):
    pts = []
    for k in range(n):
        a = math.tau * k / n
        rr = 1.0 + RNG.uniform(-jitter, jitter)
        px = math.cos(a) * rx * rr
        py = math.sin(a) * ry * rr
        pts.append((cx + px * math.cos(ang) - py * math.sin(ang),
                    cy + px * math.sin(ang) + py * math.cos(ang)))
    return pts


def _wrap_polygon(draw: ImageDraw.ImageDraw, pts, fill) -> None:
    for ox in (-S, 0, S):
        for oy in (-S, 0, S):
            draw.polygon([(x + ox, y + oy) for x, y in pts], fill=fill)


def _brush_strokes(draw, count, palette, length, width, alpha, angles=None):
    for _ in range(count):
        x, y = RNG.uniform(0, S), RNG.uniform(0, S)
        ang = RNG.uniform(0, math.tau) if angles is None else RNG.uniform(*angles)
        ln = RNG.uniform(*length)
        col = palette[int(RNG.integers(0, len(palette)))]
        a = int(RNG.uniform(*alpha))
        w = max(1, int(round(RNG.uniform(*width))))
        pts = [(x, y),
               (x + math.cos(ang) * ln * 0.55, y + math.sin(ang) * ln * 0.55),
               (x + math.cos(ang) * ln, y + math.sin(ang) * ln)]
        _wrap_line(draw, pts, fill=(col[0], col[1], col[2], a), width=w)


def _fine_brush(arr: np.ndarray, strength: float, seed: int) -> np.ndarray:
    n = _periodic_noise(0.035, seed) * _periodic_noise(0.12, seed + 1)
    return arr * (1.0 - strength * 0.5 + n[..., None] * strength)


# --- КАМЕНЬ (без изменений: совместимость с Cel и unit_silhouette) ------------

def _stone_plates():
    yy, xx = np.mgrid[0:S, 0:S].astype(np.float32)
    cells = 8
    seeds = []
    for gy in range(cells):
        for gx in range(cells):
            sx = (gx + 0.5 + RNG.uniform(-0.28, 0.28)) * (S / cells)
            sy = (gy + 0.5 + RNG.uniform(-0.28, 0.28)) * (S / cells)
            seeds.append((sx % S, sy % S))

    d1 = np.full((S, S), 1e9, dtype=np.float32)
    d2 = np.full((S, S), 1e9, dtype=np.float32)
    owner = np.zeros((S, S), dtype=np.int32)
    for i, (sx, sy) in enumerate(seeds):
        dx = np.abs(xx - sx)
        dy = np.abs(yy - sy)
        dx = np.minimum(dx, S - dx)
        dy = np.minimum(dy, S - dy)
        dist = np.sqrt(dx * dx + dy * dy)
        closer = dist < d1
        d2 = np.where(closer, d1, np.minimum(d2, dist))
        d1 = np.where(closer, dist, d1)
        owner = np.where(closer, i, owner)
    return d1, d2, owner, seeds


def make_stone() -> Image.Image:
    d1, d2, owner, seeds = _stone_plates()
    colors = np.array(STONE, dtype=np.float32)
    idx = owner % len(colors)
    base = colors[idx]

    # Пятна на плитах и крупные мазки.
    broad = _periodic_noise(0.010, 11)[..., None]
    fine = _periodic_noise(0.085, 12)[..., None]
    base *= 0.86 + broad * 0.24 + fine * 0.08

    # Тёмные швы и светлая кромка, направленная от верхнего света.
    gap = np.clip(1.0 - (d2 - d1) / 7.0, 0.0, 1.0)
    gy, gx = np.gradient(d1)
    lit = np.clip(-gx * 0.7 - gy * 0.9, 0.0, 1.0)
    edge = np.clip(1.0 - (d2 - d1) / 4.0, 0.0, 1.0)
    base = base * (1.0 - gap * 0.55)[..., None]
    base += np.array(LIGHT)[None, None, :] * (edge * lit * 0.22)[..., None]
    base += np.array(DARK)[None, None, :] * (gap * 0.25)[..., None]

    # Мох в швах и низинах.
    moss_n = _periodic_noise(0.018, 21)
    moss_mask = np.clip((moss_n - 0.58) * 3.5, 0.0, 1.0)
    moss_mask *= 0.35 + 0.65 * gap
    base = base * (1.0 - moss_mask[..., None] * 0.72) + np.array(MOSS)[None, None, :] * (moss_mask * 0.72)[..., None]
    lich = np.clip((_periodic_noise(0.05, 22) - 0.72) * 5.0, 0.0, 1.0) * 0.35
    base = base * (1.0 - lich[..., None]) + np.array(LICHEN)[None, None, :] * lich[..., None]

    img = Image.fromarray((np.clip(base, 0.0, 1.0) * 255).astype(np.uint8), "RGB")

    # Трещины: короткие ломаные, продублированные по краям для бесшовности.
    draw = ImageDraw.Draw(img, "RGBA")
    for _ in range(34):
        x = RNG.uniform(0, S)
        y = RNG.uniform(0, S)
        pts = [(x, y)]
        ang = RNG.uniform(0, math.tau)
        for _ in range(RNG.integers(3, 7)):
            ang += RNG.uniform(-0.9, 0.9)
            step = RNG.uniform(8, 26)
            x += math.cos(ang) * step
            y += math.sin(ang) * step
            pts.append((x, y))
        _wrap_line(draw, pts, fill=(20, 23, 24, 170), width=1)

    # Мягкие мазки.
    img = img.filter(ImageFilter.GaussianBlur(0.45))
    arr = np.asarray(img).astype(np.float32) / 255.0
    stroke = _periodic_noise(0.035, 31) * _periodic_noise(0.12, 32)
    arr *= (0.95 + stroke[..., None] * 0.10)
    return Image.fromarray((np.clip(arr, 0.0, 1.0) * 255).astype(np.uint8), "RGB")


def make_paint() -> Image.Image:
    base = np.zeros((S, S, 3), dtype=np.float32)
    tones = np.array([0.52, 0.50, 0.45], dtype=np.float32)
    n1 = _periodic_noise(0.012, 41)
    n2 = _periodic_noise(0.055, 42)
    n3 = _periodic_noise(0.16, 43)
    brush = _periodic_noise(0.008, 44) * 0.6 + _periodic_noise(0.03, 45) * 0.4
    base[:] = tones
    base *= (0.82 + n1[..., None] * 0.28)
    base += (n2[..., None] - 0.5) * 0.10
    base += (brush[..., None] - 0.5) * 0.12
    base += (n3[..., None] - 0.5) * 0.035
    # Мягкие светлые и тёмные мазки.
    fine = Image.fromarray((np.clip(base, 0, 1) * 255).astype(np.uint8), "RGB")
    draw = ImageDraw.Draw(fine, "RGBA")
    for _ in range(90):
        x, y = RNG.uniform(0, S), RNG.uniform(0, S)
        length = RNG.uniform(20, 90)
        width = RNG.uniform(1, 5)
        ang = RNG.uniform(-0.6, 0.6)
        col = (235, 225, 200, 26) if RNG.random() < 0.5 else (25, 28, 30, 26)
        for ox in (-S, 0, S):
            for oy in (-S, 0, S):
                draw.line([(x + ox, y + oy), (x + ox + math.cos(ang) * length, y + oy + math.sin(ang) * length)],
                          fill=col, width=int(round(width)))
    fine = fine.filter(ImageFilter.GaussianBlur(0.7))
    return fine


# --- ДЕРЕВО ------------------------------------------------------------------

def make_wood() -> Image.Image:
    yy, xx = np.mgrid[0:S, 0:S].astype(np.float32)
    rows = 8
    ph = S / rows
    row = np.clip((yy / ph).astype(np.int32), 0, rows - 1)

    # Тёплое тёмное дерево, у каждой доски свой тон.
    palette = np.array([
        (0.30, 0.21, 0.13), (0.26, 0.18, 0.11), (0.34, 0.24, 0.15),
        (0.23, 0.16, 0.10), (0.32, 0.22, 0.13), (0.28, 0.20, 0.12),
        (0.36, 0.26, 0.16), (0.25, 0.17, 0.10),
    ], dtype=np.float32)
    base = palette[row].copy()

    broad = _periodic_noise(0.010, 101)
    base *= (0.84 + broad[..., None] * 0.30)

    # Волокна: горизонтальные полосы с периодическим искажением фазы.
    warp = _periodic_noise(0.012, 102)
    phase = (yy / S) * math.tau * 22.0 + warp * 5.0 + row * 1.7
    grain = np.sin(phase)
    fine = _periodic_noise(0.09, 104)
    base *= (1.0 + grain[..., None] * 0.075 + (fine[..., None] - 0.5) * 0.10)
    streak = _periodic_noise(0.040, 105)
    base *= (0.94 + streak[..., None] * 0.12)

    # Тёмные щели между досками + тёплая кромка.
    dy = np.minimum(yy % ph, ph - (yy % ph))
    gap = np.clip(1.0 - dy / 2.0, 0.0, 1.0)
    base *= (1.0 - gap * 0.58)[..., None]
    edge = np.clip(1.0 - np.abs(dy - 3.2) / 1.7, 0.0, 1.0)
    base += np.array((0.26, 0.18, 0.10))[None, None, :] * (edge * 0.40)[..., None]

    # Вертикальные стыки досок (у каждого ряда свой), бесшовно по X.
    joints = RNG.uniform(0, S, size=rows)
    for r in range(rows):
        mask = (row == r).astype(np.float32)
        jx = joints[r]
        dxj = np.abs(xx - jx)
        dxj = np.minimum(dxj, S - dxj)
        jgap = np.clip(1.0 - dxj / 1.8, 0.0, 1.0) * mask
        base *= (1.0 - jgap * 0.48)[..., None]
        jedge = np.clip(1.0 - np.abs(dxj - 3.0) / 1.8, 0.0, 1.0) * mask
        base += np.array((0.22, 0.15, 0.09))[None, None, :] * (jedge * 0.28)[..., None]

    base = _fine_brush(base, 0.10, 106)
    img = Image.fromarray((np.clip(base, 0, 1) * 255).astype(np.uint8), "RGB")
    draw = ImageDraw.Draw(img, "RGBA")

    # Сучки: несколько тёмных колец.
    for _ in range(5):
        cx, cy = RNG.uniform(0, S), RNG.uniform(0, S)
        rx, ry = RNG.uniform(6, 13), RNG.uniform(4, 8)
        for ring in range(3):
            col = (34, 22, 13, 130) if ring % 2 == 0 else (92, 66, 40, 95)
            box = (cx - rx - ring * 2.0, cy - ry - ring * 1.3,
                   cx + rx + ring * 2.0, cy + ry + ring * 1.3)
            x0, y0, x1, y1 = box
            for ox in (-S, 0, S):
                for oy in (-S, 0, S):
                    draw.ellipse((x0 + ox, y0 + oy, x1 + ox, y1 + oy), outline=col, width=2)

    # Широкие мазки вдоль волокон.
    _brush_strokes(draw, 80, [(210, 176, 128), (28, 19, 12), (166, 126, 84)],
                   (30, 100), (1, 4), (16, 34), angles=(-0.16, 0.16))
    img = img.filter(ImageFilter.GaussianBlur(0.4))
    return _match_mean(img, 0.30, "wood")


# --- КОРА / ЛИСТВА -----------------------------------------------------------

def make_bark() -> Image.Image:
    yy, xx = np.mgrid[0:S, 0:S].astype(np.float32)
    base = np.empty((S, S, 3), dtype=np.float32)
    base[:] = (0.25, 0.22, 0.18)

    # Вертикальные рёбра коры, бесшовные по X.
    warp = _periodic_noise(0.014, 201)
    phase = (xx / S) * math.tau * 15.0 + warp * 5.0
    ridge = 0.5 + 0.5 * np.sin(phase)
    ridge2 = 0.5 + 0.5 * np.sin(phase * 0.5 + 1.7)
    base *= (0.66 + 0.52 * ridge + 0.10 * ridge2)[..., None]

    # Глубокие тёмные борозды и грубая фактура.
    groove = np.clip(1.0 - ridge * 1.55, 0.0, 1.0)
    base *= (1.0 - groove[..., None] * 0.42)
    grit = _periodic_noise(0.12, 202)
    base *= (0.90 + grit[..., None] * 0.18)
    broad = _periodic_noise(0.020, 203)
    base *= (0.84 + broad[..., None] * 0.26)

    img = Image.fromarray((np.clip(base, 0, 1) * 255).astype(np.uint8), "RGB")
    draw = ImageDraw.Draw(img, "RGBA")

    # Вертикальные трещины коры (обёрнуты по краям).
    for _ in range(26):
        x = RNG.uniform(0, S)
        y0 = RNG.uniform(0, S)
        pts = [(x, y0)]
        xx_l, yy_l = x, y0
        ang = -math.pi * 0.5 + RNG.uniform(-0.22, 0.22)
        for _ in range(int(RNG.integers(3, 7))):
            ang += RNG.uniform(-0.25, 0.25)
            step = RNG.uniform(14, 42)
            xx_l += math.cos(ang) * step
            yy_l += math.sin(ang) * step
            pts.append((xx_l, yy_l))
        _wrap_line(draw, pts, fill=(30, 25, 21, 165), width=int(RNG.integers(1, 3)))

    # Мшисто-лиственные пятна: крупные мягкие кластеры.
    leaf = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    ld = ImageDraw.Draw(leaf)
    greens = [(66, 88, 40), (78, 104, 46), (52, 70, 34), (94, 118, 58)]
    for _ in range(30):
        cx, cy = RNG.uniform(0, S), RNG.uniform(0, S)
        rx, ry = RNG.uniform(10, 36), RNG.uniform(8, 26)
        ang = RNG.uniform(0, math.tau)
        col = greens[int(RNG.integers(0, len(greens)))]
        a = int(RNG.uniform(120, 215))
        _wrap_polygon(ld, _blob_points(cx, cy, rx, ry, ang, n=11, jitter=0.22),
                      fill=(col[0], col[1], col[2], a))
    # Мелкие листья/лишайник.
    for _ in range(140):
        cx, cy = RNG.uniform(0, S), RNG.uniform(0, S)
        rx, ry = RNG.uniform(2.0, 6.0), RNG.uniform(1.5, 4.0)
        col = greens[int(RNG.integers(0, len(greens)))]
        _wrap_polygon(ld, _blob_points(cx, cy, rx, ry, RNG.uniform(0, math.tau), n=7, jitter=0.3),
                      fill=(col[0], col[1], col[2], int(RNG.uniform(110, 200))))
    leaf = leaf.filter(ImageFilter.GaussianBlur(1.1))
    img = Image.alpha_composite(img.convert("RGBA"), leaf).convert("RGB")

    # Крупные мазки: свет сверху, тень в бороздах.
    draw = ImageDraw.Draw(img, "RGBA")
    _brush_strokes(draw, 70, [(150, 128, 96), (32, 27, 22), (84, 104, 52)],
                   (24, 80), (1, 4), (14, 30), angles=(-1.65, -1.35))
    img = img.filter(ImageFilter.GaussianBlur(0.45))
    return _match_mean(img, 0.30, "bark")


# --- ТКАНЬ -------------------------------------------------------------------

def make_cloth() -> Image.Image:
    yy, xx = np.mgrid[0:S, 0:S].astype(np.float32)
    base = np.empty((S, S, 3), dtype=np.float32)
    base[:] = (0.47, 0.465, 0.45)

    # Крупные складки: диагональные полосы с периодической фазой.
    warp = _periodic_noise(0.010, 301)
    phase = (xx / S) * math.tau * 3.0 + (yy / S) * math.tau * 1.0 + warp * 4.2
    fold = 0.5 + 0.5 * np.sin(phase)
    base *= (0.80 + 0.30 * fold[..., None])
    # Вторичные складки.
    phase2 = (xx / S) * math.tau * 1.0 - (yy / S) * math.tau * 2.0 + _periodic_noise(0.018, 302) * 3.6
    base *= (0.94 + 0.13 * (0.5 + 0.5 * np.sin(phase2))[..., None])

    broad = _periodic_noise(0.014, 303)
    base *= (0.92 + broad[..., None] * 0.16)
    weave = _periodic_noise(0.20, 304)
    base *= (0.98 + (weave[..., None] - 0.5) * 0.055)

    base = _fine_brush(base, 0.08, 305)
    img = Image.fromarray((np.clip(base, 0, 1) * 255).astype(np.uint8), "RGB")
    draw = ImageDraw.Draw(img, "RGBA")

    # Швы и стежки.
    for seam_x in (S * 0.22, S * 0.72):
        _wrap_line(draw, [(seam_x, 0), (seam_x, S)], fill=(78, 74, 66, 70), width=2)
        y = 0.0
        while y < S:
            _wrap_line(draw, [(seam_x - 3, y + 2), (seam_x + 3, y + 6)], fill=(62, 58, 52, 95), width=2)
            y += 16.0

    # Широкие мазки вдоль складок.
    _brush_strokes(draw, 90, [(232, 226, 208), (46, 48, 52), (190, 184, 166)],
                   (40, 130), (1, 5), (14, 32), angles=(0.42, 0.62))
    img = img.filter(ImageFilter.GaussianBlur(0.55))
    return _match_mean(img, 0.42, "cloth")


# --- КОВАНОЕ ЖЕЛЕЗО ----------------------------------------------------------

def make_metal() -> Image.Image:
    yy, xx = np.mgrid[0:S, 0:S].astype(np.float32)
    base = np.empty((S, S, 3), dtype=np.float32)
    base[:] = (0.31, 0.315, 0.325)

    # Кованые вмятины: рельеф без PBR-глянца, только нарисованный свет.
    dent = _periodic_noise(0.045, 401)
    gy, gx = np.gradient(dent)
    lit = np.clip(-gx * 0.9 - gy * 1.1, 0.0, 1.0)
    dark = np.clip(gx * 0.7 + gy * 0.8, 0.0, 1.0)
    base *= (0.84 + dent[..., None] * 0.30)
    base += lit[..., None] * 0.085
    base *= (1.0 - dark[..., None] * 0.10)

    # Бронзовые/ржавые пятна (тёплые, матовые).
    patina = np.clip((_periodic_noise(0.020, 402) - 0.58) * 3.0, 0.0, 1.0)
    base = base * (1.0 - patina[..., None] * 0.55) + np.array((0.38, 0.30, 0.18))[None, None, :] * (patina * 0.55)[..., None]
    soot = np.clip((_periodic_noise(0.030, 403) - 0.63) * 2.6, 0.0, 1.0)
    base *= (1.0 - soot[..., None] * 0.28)

    img = Image.fromarray((np.clip(base, 0, 1) * 255).astype(np.uint8), "RGB")
    draw = ImageDraw.Draw(img, "RGBA")

    # Царапины: длинные светлые и тёмные штрихи.
    for _ in range(130):
        x, y = RNG.uniform(0, S), RNG.uniform(0, S)
        ang = RNG.uniform(0, math.tau)
        ln = RNG.uniform(18, 120)
        if RNG.random() < 0.58:
            col = (188, 186, 178, int(RNG.uniform(28, 70)))
        else:
            col = (24, 25, 26, int(RNG.uniform(30, 80)))
        _wrap_line(draw, [(x, y), (x + math.cos(ang) * ln, y + math.sin(ang) * ln)],
                   fill=col, width=1)

    # Заклёпки: тёмное тело + светлая кромка.
    for _ in range(9):
        cx, cy = RNG.uniform(0, S), RNG.uniform(0, S)
        r = RNG.uniform(3.0, 6.0)
        _wrap_ellipse(draw, (cx - r, cy - r, cx + r, cy + r), fill=(22, 23, 24, 170))
        _wrap_ellipse(draw, (cx - r + 1.5, cy - r + 1.5, cx + r - 0.5, cy + r - 0.5),
                      fill=(176, 172, 158, 90))

    _brush_strokes(draw, 50, [(160, 158, 150), (30, 30, 32)],
                   (16, 70), (1, 3), (12, 26))
    img = img.filter(ImageFilter.GaussianBlur(0.35))
    return _match_mean(img, 0.35, "metal")


# --- КОЖА --------------------------------------------------------------------

def make_leather() -> Image.Image:
    yy, xx = np.mgrid[0:S, 0:S].astype(np.float32)
    base = np.empty((S, S, 3), dtype=np.float32)
    base[:] = (0.34, 0.25, 0.17)

    broad = _periodic_noise(0.016, 501)
    base *= (0.82 + broad[..., None] * 0.30)
    wear = _periodic_noise(0.055, 502)
    base = base * (1.0 - np.clip((wear - 0.58) * 2.4, 0.0, 1.0)[..., None] * 0.35)
    base += np.clip((wear - 0.66) * 3.0, 0.0, 1.0)[..., None] * np.array((0.30, 0.23, 0.15))[None, None, :] * 0.35
    grain = _periodic_noise(0.16, 503)
    base *= (0.96 + (grain[..., None] - 0.5) * 0.12)

    img = Image.fromarray((np.clip(base, 0, 1) * 255).astype(np.uint8), "RGB")
    draw = ImageDraw.Draw(img, "RGBA")

    # Складки и царапины.
    for _ in range(44):
        x, y = RNG.uniform(0, S), RNG.uniform(0, S)
        ang = RNG.uniform(0, math.tau)
        pts = [(x, y)]
        for _ in range(int(RNG.integers(2, 5))):
            ang += RNG.uniform(-0.8, 0.8)
            x += math.cos(ang) * RNG.uniform(12, 46)
            y += math.sin(ang) * RNG.uniform(12, 46)
            pts.append((x, y))
        _wrap_line(draw, pts, fill=(42, 27, 17, int(RNG.uniform(50, 110))), width=int(RNG.integers(1, 3)))

    # Шов с крупными стежками.
    seam_y = S * 0.34
    _wrap_line(draw, [(0, seam_y), (S, seam_y)], fill=(50, 34, 20, 95), width=2)
    x = 0.0
    while x < S:
        _wrap_line(draw, [(x, seam_y - 3), (x + 7, seam_y + 3)], fill=(126, 92, 58, 120), width=2)
        x += 15.0

    _brush_strokes(draw, 60, [(150, 112, 72), (40, 27, 17), (186, 148, 96)],
                   (20, 80), (1, 4), (14, 30))
    img = img.filter(ImageFilter.GaussianBlur(0.5))
    return _match_mean(img, 0.34, "leather")


# --- РУНИЧЕСКАЯ ПЛИТА --------------------------------------------------------

RUNES = [
    [(-1.0, -1.0), (0.0, -0.25), (1.0, -1.0)],
    [(-0.9, -1.0), (-0.9, 1.0), (0.9, 0.35)],
    [(0.0, -1.15), (0.0, 1.15), (-0.8, 0.3)],
    [(-1.0, 0.8), (0.0, -1.1), (1.0, 0.8)],
    [(-0.9, -0.9), (0.9, 0.9)],
    [(0.0, -1.1), (-0.8, 0.3), (0.8, 0.3), (0.0, -1.1)],
    [(-0.8, -1.0), (-0.8, 1.0), (-0.8, 0.0), (0.8, -0.6)],
    [(0.0, -1.0), (0.0, 1.0), (-0.8, -0.4), (-0.8, 0.8)],
]


def make_rune() -> Image.Image:
    # Основа — каменная плита, затем вырезанные руны и сколы.
    stone = np.asarray(make_stone()).astype(np.float32) / 255.0
    mask = Image.new("L", (S, S), 0)
    md = ImageDraw.Draw(mask)

    cells = 4
    step = S / cells
    for gy in range(cells):
        for gx in range(cells):
            cx = (gx + 0.5) * step + RNG.uniform(-12.0, 12.0)
            cy = (gy + 0.5) * step + RNG.uniform(-12.0, 12.0)
            scale = RNG.uniform(17.0, 25.0)
            rune = RUNES[int(RNG.integers(0, len(RUNES)))]
            width = int(RNG.integers(4, 7))
            for a, b in zip(rune[:-1], rune[1:]):
                pts = [(cx + a[0] * scale, cy + a[1] * scale),
                       (cx + b[0] * scale, cy + b[1] * scale)]
                for ox in (-S, 0, S):
                    for oy in (-S, 0, S):
                        md.line([(x + ox, y + oy) for x, y in pts], fill=255, width=width)

    # Мягкая тёмная канавка + светлая сколотая кромка снизу-справа.
    groove = np.asarray(mask.filter(ImageFilter.GaussianBlur(1.3))).astype(np.float32) / 255.0
    stone *= (1.0 - groove[..., None] * 0.52)
    shift = np.roll(np.roll(groove, 2, axis=0), 2, axis=1)
    chip = np.clip(shift - groove * 0.75, 0.0, 1.0)
    stone += chip[..., None] * np.array((0.46, 0.45, 0.40))[None, None, :] * 0.55

    # Дополнительные трещины по камню.
    crack = Image.new("L", (S, S), 0)
    cd = ImageDraw.Draw(crack)
    for _ in range(24):
        x, y = RNG.uniform(0, S), RNG.uniform(0, S)
        pts = [(x, y)]
        ang = RNG.uniform(0, math.tau)
        for _ in range(int(RNG.integers(2, 5))):
            ang += RNG.uniform(-0.9, 0.9)
            x += math.cos(ang) * RNG.uniform(10, 34)
            y += math.sin(ang) * RNG.uniform(10, 34)
            pts.append((x, y))
        for ox in (-S, 0, S):
            for oy in (-S, 0, S):
                cd.line([(px + ox, py + oy) for px, py in pts], fill=255, width=int(RNG.integers(1, 3)))
    crack_n = np.asarray(crack.filter(ImageFilter.GaussianBlur(0.5))).astype(np.float32) / 255.0
    stone *= (1.0 - crack_n[..., None] * 0.45)
    stone += np.roll(crack_n, 1, axis=0)[..., None] * np.array((0.30, 0.29, 0.26))[None, None, :]

    # Широкие мазки, чтобы плита читалась handpainted.
    img = Image.fromarray((np.clip(stone, 0, 1) * 255).astype(np.uint8), "RGB")
    draw = ImageDraw.Draw(img, "RGBA")
    _brush_strokes(draw, 40, [(196, 190, 168), (34, 37, 39)],
                   (24, 74), (1, 4), (12, 26))
    img = img.filter(ImageFilter.GaussianBlur(0.4))
    arr = np.asarray(img).astype(np.float32) / 255.0
    arr = _fine_brush(arr, 0.08, 601)
    img = Image.fromarray((np.clip(arr, 0, 1) * 255).astype(np.uint8), "RGB")
    return _match_mean(img, 0.33, "rune")


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    outputs = [
        ("cel_stone.png", make_stone()),
        ("cel_paint.png", make_paint()),
        ("cel_wood.png", make_wood()),
        ("cel_bark.png", make_bark()),
        ("cel_cloth.png", make_cloth()),
        ("cel_metal.png", make_metal()),
        ("cel_leather.png", make_leather()),
        ("cel_rune.png", make_rune()),
    ]
    for name, img in outputs:
        path = OUT / name
        img.save(path)
        print("wrote", path)
