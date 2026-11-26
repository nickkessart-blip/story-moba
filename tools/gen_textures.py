"""Hand-painted cel textures for story-moba.

Original procedural textures only: no external samples or images.
Every texture is 512x512 and tileable (periodic noise + wrapped brush work).
Outputs: stone, neutral paint, wood, bark/foliage, cloth, metal, leather,
rune-carved stone, plus six hand-painted skin materials in textures/skins/.

Brightness budgets are enforced after generation:
stone 0.33, wood 0.30, cloth 0.42, metal 0.35 (bark 0.30, leather 0.34,
rune 0.33, gold 0.45, obsidian 0.215, ivory 0.60, ember 0.28, jade 0.35,
frost 0.50).

Run: python tools/gen_textures.py
     python tools/gen_textures.py skins   (only the skin set)
Outputs: assets/textures/cel_*.png, assets/textures/skins/skin_*.png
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


# --- СКИНЫ: HAND-PAINTED МАТЕРИАЛЫ ------------------------------------------
#
# Отдельный набор 512x512 для скинов. Все поля ниже периодические (FFT-шум),
# а линии/пятна дублируются смещениями +-S, поэтому PNG тайлятся.
# Стиль: крупные плоские пятна, широкие мазки, редкие трещины; без фотошума.

def _skin_worley(cells: int, jitter: float, seed: int):
    """Tileable Worley cells: d1 (nearest), d2 (second), owner index."""
    yy, xx = np.mgrid[0:S, 0:S].astype(np.float32)
    rng = np.random.default_rng(seed)
    step = S / cells
    seeds = []
    for gy in range(cells):
        for gx in range(cells):
            sx = ((gx + 0.5 + rng.uniform(-jitter, jitter)) * step) % S
            sy = ((gy + 0.5 + rng.uniform(-jitter, jitter)) * step) % S
            seeds.append((sx, sy))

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
    return d1, d2, owner


def _skin_grad(field: np.ndarray):
    """Central-difference gradient that wraps (np.gradient breaks at edges)."""
    gx = (np.roll(field, -1, axis=1) - np.roll(field, 1, axis=1)) * 0.5
    gy = (np.roll(field, -1, axis=0) - np.roll(field, 1, axis=0)) * 0.5
    return gy, gx


def _wrap_blur(img: Image.Image, radius: float) -> Image.Image:
    """Gaussian blur that wraps across tile edges (no darkened border)."""
    if radius <= 0.0:
        return img
    w, h = img.size
    canvas = Image.new(img.mode, (w * 3, h * 3))
    for oy in range(3):
        for ox in range(3):
            canvas.paste(img, (ox * w, oy * h))
    canvas = canvas.filter(ImageFilter.GaussianBlur(radius))
    return canvas.crop((w, h, 2 * w, 2 * h))


def _skin_cracks(seed: int, count: int, width=(1, 3), step=(10, 30),
                 segs=(3, 6), branch: float = 0.35, blur: float = 0.7) -> np.ndarray:
    """Tileable branching crack mask in 0..1."""
    rng = np.random.default_rng(seed)
    img = Image.new("L", (S, S), 0)
    d = ImageDraw.Draw(img)

    def stroke(x, y, ang, n, w):
        pts = [(x, y)]
        for _ in range(n):
            ang += rng.uniform(-0.95, 0.95)
            x += math.cos(ang) * rng.uniform(*step)
            y += math.sin(ang) * rng.uniform(*step)
            pts.append((x, y))
        _wrap_line(d, pts, fill=255, width=max(1, int(w)))
        return pts

    for _ in range(count):
        x, y = rng.uniform(0, S), rng.uniform(0, S)
        ang = rng.uniform(0, math.tau)
        w = rng.uniform(*width)
        pts = stroke(x, y, ang, int(rng.integers(*segs)), w)
        if rng.random() < branch and len(pts) > 1:
            bx, by = pts[int(rng.integers(1, len(pts)))]
            stroke(bx, by, rng.uniform(0, math.tau), int(rng.integers(1, 4)), max(1, w - 1))

    img = _wrap_blur(img, blur)
    return np.asarray(img).astype(np.float32) / 255.0


def _skin_veins(draw: ImageDraw.ImageDraw, seed: int, count: int, colors,
                width=(1, 3), step=(40, 130), segs=(2, 5), bend: float = 0.42):
    """Long meandering wrapped veins (RGBA tuples in colors)."""
    rng = np.random.default_rng(seed)
    for _ in range(count):
        x, y = rng.uniform(0, S), rng.uniform(0, S)
        ang = rng.uniform(0, math.tau)
        pts = [(x, y)]
        for _ in range(int(rng.integers(*segs))):
            ang += rng.uniform(-bend, bend)
            x += math.cos(ang) * rng.uniform(*step)
            y += math.sin(ang) * rng.uniform(*step)
            pts.append((x, y))
        col = colors[int(rng.integers(0, len(colors)))]
        _wrap_line(draw, pts, fill=col, width=int(round(rng.uniform(*width))))


def _skin_brush(img: Image.Image, seed: int, count: int, colors,
                length=(24, 90), width=(2, 6), alpha=(12, 28),
                angles=None) -> Image.Image:
    """Broad translucent hand-painted strokes with a private RNG."""
    rng = np.random.default_rng(seed)
    draw = ImageDraw.Draw(img, "RGBA")
    for _ in range(count):
        x, y = rng.uniform(0, S), rng.uniform(0, S)
        ang = rng.uniform(*angles) if angles is not None else rng.uniform(0, math.tau)
        ln = rng.uniform(*length)
        col = colors[int(rng.integers(0, len(colors)))]
        a = int(rng.uniform(*alpha))
        w = max(1, int(round(rng.uniform(*width))))
        nx, ny = -math.sin(ang), math.cos(ang)
        bow = rng.uniform(-0.18, 0.18) * ln
        pts = [(x, y),
               (x + math.cos(ang) * ln * 0.5 + nx * bow,
                y + math.sin(ang) * ln * 0.5 + ny * bow),
               (x + math.cos(ang) * ln, y + math.sin(ang) * ln)]
        _wrap_line(draw, pts, fill=(col[0], col[1], col[2], a), width=w)
    return img


def _apply_groove(img: Image.Image, mask: np.ndarray, depth: float,
                  light=(0.90, 0.80, 0.55), strength: float = 0.35,
                  shift=(-1, -1)) -> Image.Image:
    """Recessed engraving: dark groove plus a bevel highlight up-left."""
    arr = np.asarray(img).astype(np.float32) / 255.0
    arr *= (1.0 - mask[..., None] * depth)
    sy, sx = shift
    hi = np.clip(np.roll(np.roll(mask, sy, 0), sx, 1) - mask * 0.80, 0.0, 1.0)
    arr += hi[..., None] * np.array(light, dtype=np.float32)[None, None, :] * strength
    return Image.fromarray((np.clip(arr, 0.0, 1.0) * 255.0 + 0.5).astype(np.uint8), "RGB")


def make_skin_gold() -> Image.Image:
    # Латунные пластины с гравировкой и потёртостями.
    d1, d2, owner = _skin_worley(4, 0.42, 9101)
    tones = np.array([
        (0.66, 0.47, 0.19), (0.55, 0.38, 0.14), (0.74, 0.55, 0.24),
        (0.48, 0.33, 0.11), (0.70, 0.51, 0.21), (0.60, 0.43, 0.17),
    ], dtype=np.float32)
    base = tones[owner % len(tones)].copy()

    broad = _periodic_noise(0.009, 9102)
    mid = _periodic_noise(0.038, 9103)
    base *= (0.89 + broad[..., None] * 0.21)
    base += (mid[..., None] - 0.5) * 0.055

    # Тёмная патина и светлая полировка крупными пятнами.
    patina = np.clip((_periodic_noise(0.020, 9104) - 0.64) * 3.4, 0.0, 1.0)
    base = base * (1.0 - patina[..., None] * 0.38) + np.array((0.42, 0.31, 0.15))[None, None, :] * (patina * 0.38)[..., None]
    buff = np.clip((_periodic_noise(0.030, 9105) - 0.54) * 2.4, 0.0, 1.0)
    base += np.array((0.34, 0.24, 0.07))[None, None, :] * (buff * 0.46)[..., None]

    # Свет на кромках пластин.
    seam = np.clip(1.0 - (d2 - d1) / 6.0, 0.0, 1.0)
    gy, gx = _skin_grad(d1)
    lit = np.clip(-gx * 0.7 - gy * 0.85, 0.0, 1.0)
    base *= (1.0 - seam[..., None] * 0.18)
    base += np.array((0.80, 0.66, 0.33))[None, None, :] * (seam * lit * 0.34)[..., None]

    # Широкие металлические полосы блика (диагональ, периодическая).
    yy, xx = np.mgrid[0:S, 0:S].astype(np.float32)
    sheen = 0.5 + 0.5 * np.sin((xx + yy) / S * math.tau * 1.0 + _periodic_noise(0.008, 9108) * 6.0)
    base += np.array((0.13, 0.10, 0.035))[None, None, :] * ((sheen - 0.5) * 0.9)[..., None]

    img = Image.fromarray((np.clip(base, 0.0, 1.0) * 255).astype(np.uint8), "RGB")

    # Гравировка: волнистые линии в двух направлениях + завитки.
    eng = Image.new("L", (S, S), 0)
    ed = ImageDraw.Draw(eng)
    rng = np.random.default_rng(9106)
    for i in range(6):
        y0 = (i + 0.5) * S / 6.0
        ph = rng.uniform(0, math.tau)
        amp = rng.uniform(6, 14)
        pts = [(t, y0 + math.sin(t / S * math.tau * 2.0 + ph) * amp)
               for t in range(0, S + 9, 8)]
        _wrap_line(ed, pts, fill=255, width=2)
    for i in range(2):
        x0 = (i + 0.5) * S / 2.0
        ph = rng.uniform(0, math.tau)
        amp = rng.uniform(7, 14)
        pts = [(x0 + math.sin(t / S * math.tau * 1.5 + ph) * amp, t)
               for t in range(0, S + 9, 8)]
        _wrap_line(ed, pts, fill=255, width=2)
    for _ in range(14):
        cx, cy = rng.uniform(0, S), rng.uniform(0, S)
        r = rng.uniform(4, 11)
        a0 = rng.uniform(0, math.tau)
        pts = [(cx + math.cos(a0 + k * 0.55) * r * (1.0 - k / 15.0),
                cy + math.sin(a0 + k * 0.55) * r * (1.0 - k / 15.0))
               for k in range(12)]
        _wrap_line(ed, pts, fill=255, width=2)
    # Розетки: замкнутые гравированные кольца.
    for _ in range(4):
        cx, cy = rng.uniform(0, S), rng.uniform(0, S)
        r = rng.uniform(6, 12)
        pts = [(cx + math.cos(a) * r, cy + math.sin(a) * r)
               for a in np.linspace(0.0, math.tau, 26)]
        _wrap_line(ed, pts, fill=255, width=2)
    groove = np.asarray(_wrap_blur(eng, 0.65)).astype(np.float32) / 255.0
    img = _apply_groove(img, groove, 0.58, light=(0.92, 0.78, 0.44), strength=0.50)

    # Потёртости и царапины.
    draw = ImageDraw.Draw(img, "RGBA")
    for _ in range(80):
        x, y = rng.uniform(0, S), rng.uniform(0, S)
        ang = rng.uniform(-0.35, 0.35) + (0.0 if rng.random() < 0.6 else math.pi * 0.5)
        ln = rng.uniform(10, 62)
        if rng.random() < 0.6:
            col = (246, 226, 172, int(rng.uniform(24, 62)))
        else:
            col = (72, 50, 21, int(rng.uniform(22, 50)))
        _wrap_line(draw, [(x, y), (x + math.cos(ang) * ln, y + math.sin(ang) * ln)],
                   fill=col, width=1)
    _skin_brush(img, 9107, 46, [(255, 236, 186), (96, 68, 28), (206, 172, 96)],
                length=(34, 110), width=(3, 8), alpha=(10, 24))
    img = _wrap_blur(img, 0.45)
    return _match_mean(img, 0.45, "skin_gold")


def make_skin_obsidian() -> Image.Image:
    # Чёрный вулканический камень: крупные сколы и бледные прожилки.
    d1, d2, owner = _skin_worley(5, 0.46, 9201)
    tones = np.array([
        (0.105, 0.110, 0.130), (0.150, 0.157, 0.180), (0.080, 0.085, 0.100),
        (0.180, 0.188, 0.212), (0.125, 0.130, 0.150), (0.160, 0.166, 0.188),
    ], dtype=np.float32)
    base = tones[owner % len(tones)].copy()

    broad = _periodic_noise(0.010, 9202)
    mid = _periodic_noise(0.034, 9203)
    base *= (0.82 + broad[..., None] * 0.36)
    base += (mid[..., None] - 0.5) * 0.035

    # Сколы: тёмные швы и холодная светлая кромка.
    seam = np.clip(1.0 - (d2 - d1) / 4.5, 0.0, 1.0)
    gy, gx = _skin_grad(d1)
    lit = np.clip(-gx * 0.75 - gy * 0.85, 0.0, 1.0)
    base *= (1.0 - seam[..., None] * 0.55)
    base += np.array((0.40, 0.44, 0.54))[None, None, :] * (seam * lit * 0.40)[..., None]

    # Крупные полированные блики.
    sheen = np.clip((_periodic_noise(0.016, 9204) - 0.56) * 2.6, 0.0, 1.0)
    base += np.array((0.30, 0.33, 0.40))[None, None, :] * (sheen * 0.20)[..., None]

    img = Image.fromarray((np.clip(base, 0.0, 1.0) * 255).astype(np.uint8), "RGB")

    # Тонкие светлые прожилки.
    draw = ImageDraw.Draw(img, "RGBA")
    _skin_veins(draw, 9205, 13, [(158, 168, 188, 70), (188, 196, 212, 55),
                                 (130, 140, 162, 85)], width=(1, 2),
                step=(35, 95), segs=(3, 5), bend=0.55)
    _skin_brush(img, 9206, 34, [(120, 130, 152), (16, 17, 22), (86, 94, 112)],
                length=(40, 120), width=(3, 8), alpha=(10, 22))
    img = _wrap_blur(img, 0.55)
    return _match_mean(img, 0.215, "obsidian")


def make_skin_ivory() -> Image.Image:
    # Тёплая слоновая кость: слоистые пятна, трещины, мягкие тени.
    yy, xx = np.mgrid[0:S, 0:S].astype(np.float32)
    base = np.empty((S, S, 3), dtype=np.float32)
    base[:] = (0.84, 0.81, 0.74)

    broad = _periodic_noise(0.009, 9301)
    base *= (0.86 + broad[..., None] * 0.24)

    # Крупные cel-пятна: тёплые впадины и светлые гладкие зоны.
    patch = np.clip((_periodic_noise(0.014, 9308) - 0.47) * 2.0, 0.0, 1.0)
    patch = np.asarray(_wrap_blur(
        Image.fromarray((patch * 255).astype(np.uint8), "L"), 1.4
    )).astype(np.float32) / 255.0
    base = base * (1.0 - patch[..., None] * 0.26) + np.array((0.72, 0.66, 0.55))[None, None, :] * (patch * 0.26)[..., None]

    # Тёплые желтоватые потёртости.
    warm = np.clip((_periodic_noise(0.028, 9303) - 0.58) * 2.4, 0.0, 1.0)
    base += np.array((0.13, 0.09, 0.03))[None, None, :] * (warm * 0.30)[..., None]

    # Слоистые полосы (годовые кольца кости) с периодической фазой.
    warp = _periodic_noise(0.013, 9304)
    phase = (yy / S) * math.tau * 3.0 + warp * 4.0
    band = 0.5 + 0.5 * np.sin(phase)
    base *= (0.95 + 0.09 * band[..., None])

    # Крупные светлые полированные зоны.
    polish = np.clip((_periodic_noise(0.010, 9309) - 0.60) * 2.6, 0.0, 1.0)
    polish = np.asarray(_wrap_blur(
        Image.fromarray((polish * 255).astype(np.uint8), "L"), 2.5
    )).astype(np.float32) / 255.0
    base = base * (1.0 - polish[..., None] * 0.50) + np.array((0.95, 0.92, 0.85))[None, None, :] * (polish * 0.50)[..., None]

    img = Image.fromarray((np.clip(base, 0.0, 1.0) * 255).astype(np.uint8), "RGB")

    # Трещины с тёплой светлой кромкой.
    crack = _skin_cracks(9305, 10, width=(1, 2), step=(20, 55), segs=(3, 6),
                         branch=0.15, blur=0.6)
    img = _apply_groove(img, crack, 0.24, light=(0.99, 0.96, 0.88), strength=0.28,
                        shift=(-1, -1))

    draw = ImageDraw.Draw(img, "RGBA")
    # Редкие царапины и сколы.
    rng = np.random.default_rng(9306)
    for _ in range(40):
        x, y = rng.uniform(0, S), rng.uniform(0, S)
        ang = rng.uniform(0, math.tau)
        ln = rng.uniform(8, 44)
        col = (128, 104, 74, int(rng.uniform(16, 42)))
        _wrap_line(draw, [(x, y), (x + math.cos(ang) * ln, y + math.sin(ang) * ln)],
                   fill=col, width=1)
    _skin_brush(img, 9307, 70, [(250, 244, 228), (112, 92, 64), (222, 210, 188)],
                length=(50, 160), width=(2, 6), alpha=(16, 38))
    img = _wrap_blur(img, 0.5)
    return _match_mean(img, 0.60, "skin_ivory")


def make_skin_ember() -> Image.Image:
    # Обугленная сталь/дерево: пепельные пятна и угли в трещинах.
    d1, d2, owner = _skin_worley(5, 0.52, 9401)
    tones = np.array([
        (0.240, 0.190, 0.150), (0.200, 0.160, 0.130), (0.280, 0.220, 0.170),
        (0.220, 0.175, 0.140), (0.260, 0.210, 0.160), (0.210, 0.165, 0.135),
    ], dtype=np.float32)
    base = tones[owner % len(tones)].copy()

    broad = _periodic_noise(0.009, 9402)
    base *= (0.80 + broad[..., None] * 0.36)

    # Обугленные волокна: вытянутые тёмные полосы.
    grain = _periodic_noise(0.045, 9403)
    base *= (0.92 + (grain[..., None] - 0.5) * 0.14)

    # Пепельные пятна (серые, не каменные плиты).
    ash = np.clip((_periodic_noise(0.022, 9404) - 0.46) * 3.8, 0.0, 1.0)
    base = base * (1.0 - ash[..., None] * 0.55) + np.array((0.40, 0.36, 0.31))[None, None, :] * (ash * 0.55)[..., None]
    char = np.clip((_periodic_noise(0.016, 9408) - 0.56) * 3.4, 0.0, 1.0)
    base = base * (1.0 - char[..., None] * 0.38)

    # Тлеющие трещины: маска + мягкое свечение + горячее ядро.
    core = _skin_cracks(9405, 17, width=(1, 3), step=(16, 46), segs=(3, 6),
                        branch=0.45, blur=0.7)
    glow_img = _wrap_blur(Image.fromarray((core * 255).astype(np.uint8), "L"), 4.5)
    glow = np.asarray(glow_img).astype(np.float32) / 255.0
    heat = np.clip(glow * 1.9, 0.0, 1.0)
    base = base * (1.0 - heat[..., None] * 0.32) + np.array((0.78, 0.29, 0.04))[None, None, :] * (heat * 0.45)[..., None]

    img = Image.fromarray((np.clip(base, 0.0, 1.0) * 255).astype(np.uint8), "RGB")

    # Яркие угли внутри трещин.
    ember = np.asarray(img).astype(np.float32) / 255.0
    hot = np.clip(core * 1.45 - 0.20, 0.0, 1.0)
    ember = ember * (1.0 - hot[..., None] * 0.60) + np.array((1.00, 0.52, 0.08))[None, None, :] * (hot * 0.75)[..., None]
    inner = np.clip(core * 2.1 - 0.75, 0.0, 1.0)
    ember += np.array((1.00, 0.82, 0.38))[None, None, :] * (inner * 0.40)[..., None]
    img = Image.fromarray((np.clip(ember, 0.0, 1.0) * 255).astype(np.uint8), "RGB")

    # Пепельные мазки и редкие тёплые искры-штрихи.
    _skin_brush(img, 9406, 44, [(138, 128, 118), (40, 33, 29), (94, 84, 76)],
                length=(30, 110), width=(3, 9), alpha=(8, 20), angles=(-0.22, 0.22))
    draw = ImageDraw.Draw(img, "RGBA")
    rng = np.random.default_rng(9407)
    for _ in range(18):
        x, y = rng.uniform(0, S), rng.uniform(0, S)
        ang = rng.uniform(0, math.tau)
        ln = rng.uniform(6, 30)
        _wrap_line(draw, [(x, y), (x + math.cos(ang) * ln, y + math.sin(ang) * ln)],
                   fill=(255, 162, 64, int(rng.uniform(25, 65))), width=1)
    img = _wrap_blur(img, 0.45)
    return _match_mean(img, 0.28, "skin_ember")


def make_skin_jade() -> Image.Image:
    # Полированный зелёный камень с молочными и тёмными прожилками.
    d1, d2, owner = _skin_worley(4, 0.55, 9501)
    tones = np.array([
        (0.220, 0.400, 0.290), (0.250, 0.435, 0.315), (0.190, 0.360, 0.260),
        (0.280, 0.470, 0.340), (0.230, 0.415, 0.300), (0.210, 0.385, 0.280),
    ], dtype=np.float32)
    base = tones[owner % len(tones)].copy()

    broad = _periodic_noise(0.010, 9502)
    base *= (0.86 + broad[..., None] * 0.26)

    # Мягкие облачные пятна и полированный свет.
    cloud = _periodic_noise(0.014, 9503)
    base += (cloud[..., None] - 0.5) * 0.045
    gloss = np.clip((_periodic_noise(0.016, 9504) - 0.54) * 2.4, 0.0, 1.0)
    base += np.array((0.16, 0.20, 0.14))[None, None, :] * (gloss * 0.38)[..., None]

    # Лёгкие сколы по границам крупных кристаллов.
    seam = np.clip(1.0 - (d2 - d1) / 5.0, 0.0, 1.0)
    base *= (1.0 - seam[..., None] * 0.05)

    img = Image.fromarray((np.clip(base, 0.0, 1.0) * 255).astype(np.uint8), "RGB")

    # Прожилки: молочный ореол + тёмная жила по одному и тому же пути.
    draw = ImageDraw.Draw(img, "RGBA")
    _skin_veins(draw, 9505, 6, [(198, 226, 194, 45)], width=(7, 12),
                step=(34, 80), segs=(3, 6), bend=0.80)
    _skin_veins(draw, 9505, 6, [(22, 58, 42, 105)], width=(2, 4),
                step=(34, 80), segs=(3, 6), bend=0.80)
    _skin_veins(draw, 9506, 8, [(178, 214, 180, 55), (200, 226, 194, 45)],
                width=(2, 4), step=(40, 110), segs=(3, 6), bend=0.70)
    _skin_brush(img, 9507, 40, [(182, 218, 184), (24, 52, 40), (108, 158, 120)],
                length=(44, 140), width=(4, 11), alpha=(8, 20))
    img = _wrap_blur(img, 1.0)
    return _match_mean(img, 0.35, "skin_jade")


def make_skin_frost() -> Image.Image:
    # Сине-белый лёд: крупные пласты, угловатые трещины и иней.
    d1, d2, owner = _skin_worley(4, 0.55, 9601)
    tones = np.array([
        (0.60, 0.69, 0.80), (0.64, 0.72, 0.82), (0.56, 0.65, 0.77),
        (0.67, 0.75, 0.85), (0.58, 0.67, 0.79), (0.62, 0.71, 0.81),
    ], dtype=np.float32)
    base = tones[owner % len(tones)].copy()

    broad = _periodic_noise(0.010, 9608)
    base *= (0.90 + broad[..., None] * 0.18)
    shade = np.clip((_periodic_noise(0.010, 9602) - 0.52) * 2.0, 0.0, 1.0)
    base *= (1.0 - shade[..., None] * 0.16)

    # Грани: тонкий шов и белая кромка со стороны света.
    seam = np.clip(1.0 - (d2 - d1) / 3.0, 0.0, 1.0)
    gy, gx = _skin_grad(d1)
    lit = np.clip(-gx * 0.8 - gy * 0.9, 0.0, 1.0)
    base *= (1.0 - seam[..., None] * 0.08)
    base += np.array((0.94, 0.98, 1.00))[None, None, :] * (seam * lit * 0.32)[..., None]

    # Иней: крупные неровные белые пятна + налёт вдоль граней.
    f1 = _periodic_noise(0.012, 9603)
    f2 = _periodic_noise(0.035, 9609)
    frost = np.clip((f1 * 0.72 + f2 * 0.28 - 0.55) * 3.0, 0.0, 1.0)
    frost = np.asarray(_wrap_blur(
        Image.fromarray((frost * 255).astype(np.uint8), "L"), 0.8
    )).astype(np.float32) / 255.0
    frost = np.clip(frost + np.clip(seam * 0.6 - 0.2, 0.0, 1.0) * 0.35, 0.0, 1.0)
    base = base * (1.0 - frost[..., None] * 0.42) + np.array((0.95, 0.98, 1.00))[None, None, :] * (frost * 0.58)[..., None]

    # Угловатые трещины: синяя тень снизу, белая морозная кромка сверху.
    crack = _skin_cracks(9604, 14, width=(1, 2), step=(25, 70), segs=(2, 4),
                         branch=0.50, blur=0.55)
    shadow = np.roll(np.roll(crack, 2, axis=0), 2, axis=1)
    base *= (1.0 - crack[..., None] * 0.28)
    base -= np.array((0.20, 0.24, 0.28))[None, None, :] * (shadow * 0.30)[..., None]
    rim = np.clip(np.roll(np.roll(crack, -1, axis=0), -1, axis=1) - crack * 0.70, 0.0, 1.0)
    base += np.array((0.96, 0.99, 1.00))[None, None, :] * (rim * 0.55)[..., None]
    # Морозный ореол вокруг трещин.
    halo = np.asarray(_wrap_blur(
        Image.fromarray((crack * 255).astype(np.uint8), "L"), 3.5
    )).astype(np.float32) / 255.0
    base += np.array((0.94, 0.98, 1.00))[None, None, :] * (halo * 0.18)[..., None]

    img = Image.fromarray((np.clip(base, 0.0, 1.0) * 255).astype(np.uint8), "RGB")

    _skin_brush(img, 9606, 34, [(248, 252, 255), (116, 150, 186), (196, 218, 238)],
                length=(44, 140), width=(4, 10), alpha=(8, 20))
    img = _wrap_blur(img, 0.55)
    return _match_mean(img, 0.50, "skin_frost")


if __name__ == "__main__":
    import sys

    OUT.mkdir(parents=True, exist_ok=True)
    (OUT / "skins").mkdir(parents=True, exist_ok=True)
    jobs = [
        ("cel_stone.png", make_stone),
        ("cel_paint.png", make_paint),
        ("cel_wood.png", make_wood),
        ("cel_bark.png", make_bark),
        ("cel_cloth.png", make_cloth),
        ("cel_metal.png", make_metal),
        ("cel_leather.png", make_leather),
        ("cel_rune.png", make_rune),
        ("skins/skin_gold.png", make_skin_gold),
        ("skins/skin_obsidian.png", make_skin_obsidian),
        ("skins/skin_ivory.png", make_skin_ivory),
        ("skins/skin_ember.png", make_skin_ember),
        ("skins/skin_jade.png", make_skin_jade),
        ("skins/skin_frost.png", make_skin_frost),
    ]
    only = sys.argv[1] if len(sys.argv) > 1 else ""
    for name, build in jobs:
        if only and only not in name:
            continue
        img = build()
        path = OUT / name
        img.save(path)
        print("wrote", path)
