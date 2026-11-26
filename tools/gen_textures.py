"""Hand-painted cel textures for story-moba.

Original procedural textures: stone plates with cracks/moss and a neutral
painted surface for units. No external samples or images.
Run: python tools/gen_textures.py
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


def _periodic_noise(scale: float, seed: int) -> np.ndarray:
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


def _stone_plates() -> np.ndarray:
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
        for ox in (-S, 0, S):
            for oy in (-S, 0, S):
                draw.line([(px + ox, py + oy) for px, py in pts], fill=(20, 23, 24, 170), width=1)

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


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    make_stone().save(OUT / "cel_stone.png")
    make_paint().save(OUT / "cel_paint.png")
    print("wrote", OUT / "cel_stone.png")
    print("wrote", OUT / "cel_paint.png")
