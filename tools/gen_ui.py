"""Procedural UI/HUD textures for story-moba.

Everything is generated from numpy noise and PIL drawing: no external images or
fonts. The look follows docs/STYLE.md: basalt plates, dark seams, moss, warm
gold rivets, parchment and cold shadows.

Run:
    python tools/gen_ui.py

Outputs 9-slice textures into assets/ui/.  Every texture is tileable along the
edges so StyleBoxTexture may stretch or tile the border strips safely.
"""
from __future__ import annotations

import math
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "assets" / "ui"
OUT.mkdir(parents=True, exist_ok=True)

# Palette (linear-ish sRGB, matching docs/STYLE.md).
BASALT = [
    (0.34, 0.33, 0.30),
    (0.39, 0.37, 0.32),
    (0.30, 0.33, 0.33),
    (0.42, 0.39, 0.33),
    (0.35, 0.37, 0.33),
    (0.31, 0.34, 0.32),
]
MOSS = np.array((0.27, 0.34, 0.17), dtype=np.float32)
LICHEN = np.array((0.49, 0.51, 0.31), dtype=np.float32)
PARCHMENT = np.array((0.80, 0.70, 0.51), dtype=np.float32)
PARCHMENT_STAIN = np.array((0.55, 0.42, 0.25), dtype=np.float32)
GOLD = (196, 153, 72)
GOLD_HI = (245, 211, 134)
GOLD_DARK = (92, 66, 28)
DARK_EDGE = (18, 17, 14)
INK = (37, 28, 19)


# ---------------------------------------------------------------------------
# Noise helpers
# ---------------------------------------------------------------------------

def periodic_noise(size: int, freq: float, seed: int) -> np.ndarray:
    """Seamless FFT value noise in [0, 1]."""
    rng = np.random.default_rng(seed)
    spec = rng.normal(size=(size, size)) + 1j * rng.normal(size=(size, size))
    fy = np.fft.fftfreq(size)[:, None]
    fx = np.fft.fftfreq(size)[None, :]
    f = np.sqrt(fx * fx + fy * fy)
    spec *= np.exp(-(f / max(freq, 1e-5)) ** 2)
    n = np.fft.ifft2(spec).real.astype(np.float32)
    lo = float(n.min())
    hi = float(n.max())
    return (n - lo) / max(hi - lo, 1e-6)


def voronoi(size: int, cells: int, seed: int, jitter: float = 0.34):
    """Seamless stone plates: nearest/second-nearest distances and owner id."""
    rng = np.random.default_rng(seed)
    yy, xx = np.mgrid[0:size, 0:size].astype(np.float32)
    d1 = np.full((size, size), 1e9, dtype=np.float32)
    d2 = np.full((size, size), 1e9, dtype=np.float32)
    owner = np.zeros((size, size), dtype=np.int32)
    step = size / cells
    idx = 0
    for gy in range(cells):
        for gx in range(cells):
            cx = (gx + 0.5 + rng.uniform(-jitter, jitter)) * step
            cy = (gy + 0.5 + rng.uniform(-jitter, jitter)) * step
            dx = np.abs(xx - cx)
            dy = np.abs(yy - cy)
            dx = np.minimum(dx, size - dx)
            dy = np.minimum(dy, size - dy)
            dist = np.sqrt(dx * dx + dy * dy)
            closer = dist < d1
            d2 = np.where(closer, d1, np.minimum(d2, dist))
            d1 = np.where(closer, dist, d1)
            owner = np.where(closer, idx, owner)
            idx += 1
    return d1, d2, owner


def _mix(base: np.ndarray, color: np.ndarray, amount: np.ndarray) -> np.ndarray:
    return base * (1.0 - amount[..., None]) + color * amount[..., None]


def stone_rgb(size: int, cells: int, seed: int, darken: float = 1.0) -> np.ndarray:
    """Hand-painted basalt: plates, seams, moss, lichen and painted light."""
    d1, d2, owner = voronoi(size, cells, seed)
    palette = np.array(BASALT, dtype=np.float32)
    base = palette[owner % len(palette)].copy()

    broad = periodic_noise(size, 0.012, seed + 11)[..., None]
    fine = periodic_noise(size, 0.17, seed + 12)[..., None]
    base *= 0.84 + 0.24 * broad + 0.09 * (fine - 0.5)

    # Dark joints between plates, with moss and lichen only in the cracks.
    seam = np.clip(1.0 - (d2 - d1) / 2.3, 0.0, 1.0)
    base *= (1.0 - 0.52 * seam[..., None])
    moss = np.clip((periodic_noise(size, 0.055, seed + 13) - 0.54) * 2.4, 0.0, 1.0)
    moss *= seam * 0.85
    base = _mix(base, MOSS, moss * 0.6)
    lichen = np.clip((periodic_noise(size, 0.23, seed + 14) - 0.76) * 3.2, 0.0, 1.0)
    lichen *= (0.18 + seam * 0.55)
    base = _mix(base, LICHEN, lichen * 0.28)

    # Broad painted light from the upper-left and a plate-edge bevel.
    yy, xx = np.mgrid[0:size, 0:size].astype(np.float32)
    light = 1.0 + 0.085 * (1.0 - (xx + yy) / (2.0 * size))
    base *= light[..., None]
    rim = np.clip(1.0 - (d2 - d1) / 4.2, 0.0, 1.0) - seam
    base += np.clip(rim, 0.0, 1.0)[..., None] * 0.035

    base *= darken
    return np.clip(base, 0.0, 1.0)


def _to_image(rgb: np.ndarray) -> Image.Image:
    arr = np.clip(rgb * 255.0, 0, 255).astype(np.uint8)
    return Image.fromarray(arr, "RGB").convert("RGBA")


def _add_cracks(img: Image.Image, seed: int, count: int = 2) -> None:
    """Short amber/cyan hairline cracks well inside the 9-slice centre."""
    rng = np.random.default_rng(seed)
    w, h = img.size
    layer = Image.new("RGBA", img.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    for i in range(count):
        x = rng.uniform(w * 0.35, w * 0.65)
        y = rng.uniform(h * 0.35, h * 0.65)
        pts = []
        ang = rng.uniform(0.0, math.tau)
        for _ in range(rng.integers(3, 6)):
            pts.append((x, y))
            ang += rng.uniform(-0.9, 0.9)
            step = rng.uniform(2.5, 6.0)
            x = min(max(x + math.cos(ang) * step, w * 0.25), w * 0.75)
            y = min(max(y + math.sin(ang) * step, h * 0.25), h * 0.75)
        if len(pts) < 2:
            continue
        d.line(pts, fill=(20, 18, 14, 100), width=2)
        warm = i % 2 == 0
        col = (238, 178, 86, 110) if warm else (122, 214, 208, 95)
        d.line(pts, fill=col, width=1)
    img.alpha_composite(layer)


def _rivet(d: ImageDraw.ImageDraw, x: float, y: float, r: float) -> None:
    x, y, r = float(x), float(y), float(r)
    d.ellipse([x - r - 1.5, y - r - 1.5, x + r + 1.5, y + r + 1.5],
              fill=(14, 12, 9, 205))
    d.ellipse([x - r, y - r, x + r, y + r], fill=(111, 79, 33, 255))
    d.ellipse([x - r + 1, y - r + 1, x + r - 1, y + r - 1], fill=GOLD + (255,))
    d.ellipse([x - r + 1, y - r + 1, x + r * 0.15, y - r * 0.1],
              fill=GOLD_HI + (255,))
    d.ellipse([x - 1, y - 1, x + 1, y + 1], fill=GOLD_DARK + (230,))


def _corner_bracket(d: ImageDraw.ImageDraw, x: int, y: int, sx: int, sy: int,
                    length: int, color, width: int = 2) -> None:
    d.line([(x, y), (x + sx * length, y)], fill=color, width=width)
    d.line([(x, y), (x, y + sy * length)], fill=color, width=width)
    d.line([(x + sx, y + sy), (x + sx * (length - 4), y + sy)],
           fill=(GOLD_DARK[0], GOLD_DARK[1], GOLD_DARK[2], 180), width=1)
    d.line([(x + sx, y + sy), (x + sx, y + sy * (length - 4))],
           fill=(GOLD_DARK[0], GOLD_DARK[1], GOLD_DARK[2], 180), width=1)


def _panel_border(img: Image.Image, inset: int = 9, rivet_r: float = 4.0) -> None:
    """Dark bevel + thin gold pinstripe + rivets; continuous across 9-slices."""
    d = ImageDraw.Draw(img, "RGBA")
    w, h = img.size
    for i, col in enumerate(((16, 15, 12, 190), (38, 36, 29, 150),
                             (66, 62, 49, 85))):
        d.rectangle([i, i, w - 1 - i, h - 1 - i], outline=col)
    d.rectangle([inset, inset, w - 1 - inset, h - 1 - inset],
                outline=(57, 43, 20, 190))
    d.rectangle([inset + 1, inset + 1, w - 2 - inset, h - 2 - inset],
                outline=GOLD + (205,))
    d.rectangle([inset + 2, inset + 2, w - 3 - inset, h - 3 - inset],
                outline=(226, 189, 110, 95))
    # Rivets sit only in the fixed corners: edge strips may be stretched.
    mx, my = inset + 4, inset + 4
    for x, y in ((mx, my), (w - mx, my), (mx, h - my), (w - mx, h - my)):
        _rivet(d, x, y, rivet_r + 1.0)


# ---------------------------------------------------------------------------
# Textures
# ---------------------------------------------------------------------------

def make_panel_stone(size: int = 160) -> Image.Image:
    img = _to_image(stone_rgb(size, 4, 1101))
    _add_cracks(img, 1102, 1)
    _panel_border(img, inset=11, rivet_r=3.6)
    return img


def make_parchment(size: int = 160) -> Image.Image:
    fiber_h = periodic_noise(size, 0.26, 2101)
    fiber_v = periodic_noise(size, 0.09, 2102)
    blotch = periodic_noise(size, 0.024, 2103)
    grain = periodic_noise(size, 0.42, 2104)
    base = np.array(PARCHMENT, dtype=np.float32)[None, None, :].repeat(size, 0).repeat(size, 1)
    shade = 0.91 + 0.10 * fiber_h + 0.05 * fiber_v + 0.06 * (grain - 0.5)
    base *= shade[..., None]
    stains = np.clip((blotch - 0.50) * 2.6, 0.0, 1.0)
    base = _mix(base, PARCHMENT_STAIN, stains * 0.22)

    yy, xx = np.mgrid[0:size, 0:size].astype(np.float32)
    edge = np.minimum(np.minimum(xx, size - 1 - xx), np.minimum(yy, size - 1 - yy))
    edge_t = np.clip(1.0 - edge / 15.0, 0.0, 1.0)
    base = _mix(base, np.array((0.40, 0.29, 0.16), np.float32), edge_t * 0.48)
    img = _to_image(base)

    d = ImageDraw.Draw(img, "RGBA")
    for i, col in enumerate(((58, 38, 18, 200), (91, 62, 29, 160),
                             (151, 112, 55, 90))):
        d.rectangle([i, i, size - 1 - i, size - 1 - i], outline=col)
    d.rectangle([7, 7, size - 8, size - 8], outline=(92, 63, 29, 200))
    d.rectangle([8, 8, size - 9, size - 9], outline=(198, 158, 88, 130))
    # Corner seals, kept inside the fixed 9-slice corners.
    for x, y, sx, sy in ((13, 13, 1, 1), (size - 14, 13, -1, 1),
                         (13, size - 14, 1, -1), (size - 14, size - 14, -1, -1)):
        d.line([(x, y), (x + sx * 9, y)], fill=(143, 101, 46, 170), width=2)
        d.line([(x, y), (x, y + sy * 9)], fill=(143, 101, 46, 170), width=2)
        d.ellipse([x - 2, y - 2, x + 2, y + 2], fill=(112, 75, 31, 210))
        d.ellipse([x - 1, y - 1, x + 1, y + 1], fill=(204, 165, 94, 230))
    return img


def make_border_gold(size: int = 128, band: int = 20) -> Image.Image:
    w = h = size
    yy, xx = np.mgrid[0:size, 0:size].astype(np.float32)
    edge = np.minimum(np.minimum(xx, size - 1 - xx), np.minimum(yy, size - 1 - yy))
    inner = 3.0
    alpha = np.clip((edge - inner) / 2.0, 0.0, 1.0)
    alpha *= np.clip((band + 2.0 - edge) / 3.0, 0.0, 1.0)
    alpha = np.clip(alpha, 0.0, 1.0)

    n = periodic_noise(size, 0.16, 3101)
    k = 0.82 + 0.22 * n
    rgb = np.zeros((size, size, 3), dtype=np.float32)
    rgb[..., 0] = 0.74 * k
    rgb[..., 1] = 0.56 * k
    rgb[..., 2] = 0.25 * k
    # Engraved dark line through the middle of the band and a warm top bevel.
    mid = np.exp(-((edge - (inner + band) * 0.52) ** 2) / 3.4)
    rgb *= (1.0 - 0.55 * mid[..., None])
    top = np.clip((edge - inner) / 3.0, 0.0, 1.0) * np.clip(1.0 - (edge - inner) / 5.0, 0.0, 1.0)
    rgb += top[..., None] * np.array((0.22, 0.18, 0.08), np.float32)
    rgba = np.concatenate([np.clip(rgb, 0, 1), alpha[..., None] * 0.98], axis=2)
    img = Image.fromarray((rgba * 255).astype(np.uint8), "RGBA")

    d = ImageDraw.Draw(img, "RGBA")
    d.rectangle([1, 1, w - 2, h - 2], outline=(14, 11, 7, 170))
    d.rectangle([4, 4, w - 5, h - 5], outline=(232, 193, 109, 150))
    d.rectangle([band - 2, band - 2, w - band + 1, h - band + 1],
                outline=(66, 48, 22, 150))
    # Corner knots and side studs (fixed corners / tiled edge strips).
    for x, y in ((9, 9), (w - 9, 9), (9, h - 9), (w - 9, h - 9)):
        d.ellipse([x - 5, y - 5, x + 5, y + 5], fill=(68, 48, 20, 190))
        d.ellipse([x - 4, y - 4, x + 4, y + 4], fill=GOLD + (235,))
        d.ellipse([x - 3, y - 3, x + 2, y + 1], fill=GOLD_HI + (255,))
        d.ellipse([x - 1, y - 1, x + 1, y + 1], fill=GOLD_DARK + (220,))
    return img


def _button_base(size: tuple[int, int], seed: int) -> Image.Image:
    w, h = size
    stone = stone_rgb(max(w, h), 3, seed)
    stone = stone[:h, :w]
    img = _to_image(stone)
    # Painted vertical light: warm top, cold bottom.
    arr = np.asarray(img).astype(np.float32)
    grad = np.linspace(1.06, 0.80, h, dtype=np.float32)[:, None, None]
    arr[..., :3] *= grad
    return Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), "RGBA")


def make_button(state: str) -> Image.Image:
    img = _button_base((128, 64), {"normal": 4101, "hover": 4102, "pressed": 4103}[state])
    d = ImageDraw.Draw(img, "RGBA")
    w, h = img.size
    if state == "hover":
        # Warm inner glow along the top and gold corners.
        glow = Image.new("RGBA", img.size, (0, 0, 0, 0))
        gd = ImageDraw.Draw(glow)
        gd.rectangle([3, 3, w - 4, h - 4], outline=(255, 194, 96, 75), width=3)
        glow = glow.filter(ImageFilter.GaussianBlur(2.4))
        img.alpha_composite(glow)
        d = ImageDraw.Draw(img, "RGBA")
    if state == "pressed":
        # Inset shadow from the top and a quieter surface.
        arr = np.asarray(img).astype(np.float32)
        shadow = np.linspace(0.52, 1.0, 12, dtype=np.float32)[:, None, None]
        arr[:12, :, :3] *= shadow
        arr[-3:, :, :3] *= 1.08
        img = Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), "RGBA")
        d = ImageDraw.Draw(img, "RGBA")
    trim = GOLD_HI if state == "hover" else (GOLD if state == "normal" else (146, 110, 50))
    for i, col in enumerate(((12, 11, 9, 220), (34, 31, 25, 190),
                             (63, 57, 42, 110))):
        d.rectangle([i, i, w - 1 - i, h - 1 - i], outline=col)
    d.rectangle([4, 4, w - 5, h - 5], outline=(56, 41, 18, 220))
    d.rectangle([5, 5, w - 6, h - 6], outline=trim + (225,))
    d.rectangle([6, 6, w - 7, h - 7], outline=(230, 194, 118, 70))
    # Small fixed corner marks only: the edge strips must stretch cleanly.
    length = 7
    for x, y, sx, sy in ((5, 5, 1, 1), (w - 6, 5, -1, 1),
                         (5, h - 6, 1, -1), (w - 6, h - 6, -1, -1)):
        _corner_bracket(d, x, y, sx, sy, length, trim + (240,), 2)
    return img


def make_slot(size: int = 96) -> Image.Image:
    img = _to_image(stone_rgb(size, 3, 5101, darken=0.82))
    d = ImageDraw.Draw(img, "RGBA")
    for i, col in enumerate(((11, 10, 8, 220), (32, 30, 24, 190),
                             (58, 53, 40, 100))):
        d.rectangle([i, i, size - 1 - i, size - 1 - i], outline=col)
    d.rectangle([5, 5, size - 6, size - 6], outline=GOLD + (220,))
    d.rectangle([6, 6, size - 7, size - 7], outline=(235, 201, 127, 90))
    # Recessed centre: darker, with a soft top shadow.
    d.rectangle([10, 10, size - 11, size - 11], fill=(18, 18, 16, 96))
    arr = np.asarray(img).astype(np.float32)
    yy = np.arange(size)[:, None, None]
    arr[..., :3] *= np.clip(0.78 + yy / size * 0.16, 0.0, 1.0)
    arr[:13, :, :3] *= 0.72
    img = Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), "RGBA")
    d = ImageDraw.Draw(img, "RGBA")
    length = 12
    for x, y, sx, sy in ((6, 6, 1, 1), (size - 7, 6, -1, 1),
                         (6, size - 7, 1, -1), (size - 7, size - 7, -1, -1)):
        _corner_bracket(d, x, y, sx, sy, length, GOLD_HI + (230,), 2)
    _rivet(d, 8, 8, 1.8)
    _rivet(d, size - 9, 8, 1.8)
    _rivet(d, 8, size - 9, 1.8)
    _rivet(d, size - 9, size - 9, 1.8)
    return img


def make_panel_dark(size: int = 160) -> Image.Image:
    """Minimal graphite panel: subtle stone grain, rounded 1px neutral rim.

    The rim is neutral (not gold) so StyleBoxTexture.modulate_color can make it
    cold by default and warm gold for selected/important states.
    """
    d1, d2, _owner = voronoi(size, 5, 9201)
    base = np.array((0.155, 0.165, 0.175), dtype=np.float32)[None, None, :].repeat(size, 0).repeat(size, 1)
    broad = periodic_noise(size, 0.013, 9202)[..., None]
    fine = periodic_noise(size, 0.28, 9203)[..., None]
    base *= 0.90 + 0.12 * broad + 0.045 * (fine - 0.5)
    seam = np.clip(1.0 - (d2 - d1) / 2.0, 0.0, 1.0)
    base *= (1.0 - seam[..., None] * 0.055)
    yy, xx = np.mgrid[0:size, 0:size].astype(np.float32)
    base *= (1.0 + 0.035 * (1.0 - (xx + yy) / (2.0 * size)))[..., None]

    rgba = np.concatenate([np.clip(base, 0, 1), np.ones((size, size, 1))], axis=2)
    img = Image.fromarray((rgba * 255).astype(np.uint8), "RGBA")

    # Rounded graphite slab with a 1px light-neutral rim. Draw at 4x for AA.
    scale = 4
    big = size * scale
    mask_big = Image.new("L", (big, big), 0)
    ImageDraw.Draw(mask_big).rounded_rectangle(
        [0, 0, big - 1, big - 1], radius=6 * scale, fill=255)
    img.putalpha(mask_big.resize((size, size), Image.Resampling.LANCZOS))
    rim_big = Image.new("RGBA", (big, big), (0, 0, 0, 0))
    ImageDraw.Draw(rim_big).rounded_rectangle(
        [0, 0, big - 1, big - 1], radius=6 * scale,
        outline=(210, 220, 228, 255), width=scale)
    img.alpha_composite(rim_big.resize((size, size), Image.Resampling.LANCZOS))
    return img


def make_panel_hud(size: int = 160) -> Image.Image:
    """Thin-rim HUD plate with a quiet centre: stretches without smearing."""
    d1, d2, owner = voronoi(size, 5, 6501)
    base = np.array((0.135, 0.145, 0.138), dtype=np.float32)[None, None, :].repeat(size, 0).repeat(size, 1)
    broad = periodic_noise(size, 0.014, 6502)[..., None]
    fine = periodic_noise(size, 0.24, 6503)[..., None]
    base *= 0.86 + 0.18 * broad + 0.07 * (fine - 0.5)
    seam = np.clip(1.0 - (d2 - d1) / 2.0, 0.0, 1.0)
    base *= (1.0 - seam[..., None] * 0.18)
    yy, xx = np.mgrid[0:size, 0:size].astype(np.float32)
    base *= (1.0 + 0.05 * (1.0 - (xx + yy) / (2.0 * size)))[..., None]
    img = _to_image(np.clip(base, 0, 1))
    d = ImageDraw.Draw(img, "RGBA")
    d.rectangle([0, 0, size - 1, size - 1], outline=(9, 9, 8, 235))
    d.rectangle([1, 1, size - 2, size - 2], outline=(47, 43, 32, 220))
    d.rectangle([2, 2, size - 3, size - 3], outline=GOLD + (210,))
    d.rectangle([3, 3, size - 4, size - 4], outline=(232, 198, 124, 95))
    d.rectangle([5, 5, size - 6, size - 6], outline=(8, 9, 9, 190))
    for x, y in ((4, 4), (size - 5, 4), (4, size - 5), (size - 5, size - 5)):
        _rivet(d, x, y, 1.6)
    return img


def make_bar_bg(size: tuple[int, int] = (64, 24)) -> Image.Image:
    w, h = size
    img = _to_image(stone_rgb(max(w, h), 2, 6101, darken=0.55)).crop((0, 0, w, h))
    arr = np.asarray(img).astype(np.float32)
    yy = np.arange(h, dtype=np.float32)[:, None, None]
    arr[..., :3] *= 0.72 + 0.22 * np.sin(yy / max(h - 1, 1) * math.pi)
    img = Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), "RGBA")
    d = ImageDraw.Draw(img, "RGBA")
    d.rectangle([0, 0, w - 1, h - 1], outline=(9, 9, 8, 235))
    d.rectangle([1, 1, w - 2, h - 2], outline=(62, 58, 45, 210))
    d.rectangle([2, 2, w - 3, h - 3], fill=(16, 18, 18, 230))
    d.line([(2, 3), (w - 3, 3)], fill=(84, 78, 61, 150), width=1)
    d.line([(2, h - 3), (w - 3, h - 3)], fill=(7, 8, 8, 210), width=1)
    for x in (3, w - 4):
        d.rectangle([x - 1, 2, x + 1, h - 3], fill=(125, 93, 41, 180))
    return img


def make_bar_fill(size: tuple[int, int] = (64, 24)) -> Image.Image:
    w, h = size
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    v = 1.0 - yy / max(h - 1, 1)
    # White base only: ProgressBar tints it with modulate.
    val = 0.70 + 0.30 * np.clip(v * 1.15, 0.0, 1.0)
    streak = periodic_noise(max(w, h), 0.20, 6201)[:h, :w]
    val *= 0.97 + 0.04 * streak
    rgb = np.stack([val, val, val], axis=2)
    rgb[1:3, :, :] = np.clip(rgb[1:3, :, :] * 1.10 + 0.03, 0, 1)
    rgb[-3:, :, :] *= 0.86
    rgba = np.concatenate([np.clip(rgb, 0, 1), np.ones((h, w, 1))], axis=2)
    img = Image.fromarray((rgba * 255).astype(np.uint8), "RGBA")
    d = ImageDraw.Draw(img, "RGBA")
    d.line([(1, 2), (w - 2, 2)], fill=(255, 255, 255, 190), width=1)
    d.line([(1, h - 2), (w - 2, h - 2)], fill=(145, 145, 145, 90), width=1)
    return img


def make_minimap_frame(size: tuple[int, int] = (160, 128)) -> Image.Image:
    w, h = size
    stone = stone_rgb(max(w, h), 3, 7101, darken=0.72)[:h, :w].copy()
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    edge = np.minimum(np.minimum(xx, w - 1 - xx), np.minimum(yy, h - 1 - yy))
    alpha = np.clip((12.0 - edge) / 2.0, 0.0, 1.0)
    rgb = stone
    rgba = np.concatenate([rgb, alpha[..., None]], axis=2)
    img = Image.fromarray((np.clip(rgba, 0, 1) * 255).astype(np.uint8), "RGBA")
    d = ImageDraw.Draw(img, "RGBA")
    d.rectangle([0, 0, w - 1, h - 1], outline=(9, 8, 7, 230))
    d.rectangle([2, 2, w - 3, h - 3], outline=(68, 57, 38, 220))
    d.rectangle([3, 3, w - 4, h - 4], outline=GOLD + (215,))
    d.rectangle([5, 5, w - 6, h - 6], outline=(232, 198, 124, 95))
    d.rectangle([9, 9, w - 10, h - 10], outline=(8, 9, 9, 210))
    for x, y in ((7, 7), (w - 8, 7), (7, h - 8), (w - 8, h - 8)):
        _rivet(d, x, y, 2.2)
    return img


def make_banner(size: tuple[int, int] = (256, 64)) -> Image.Image:
    w, h = size
    stone = stone_rgb(max(w, h), 4, 8101, darken=0.52)[:h, :w]
    arr = stone.copy()
    yy = np.arange(h, dtype=np.float32)[:, None, None]
    arr *= 0.82 + 0.20 * np.sin(yy / max(h - 1, 1) * math.pi)
    img = _to_image(arr)
    d = ImageDraw.Draw(img, "RGBA")
    for i, col in enumerate(((10, 9, 7, 230), (44, 36, 22, 200),
                             (84, 65, 33, 130))):
        d.rectangle([i, i, w - 1 - i, h - 1 - i], outline=col)
    d.rectangle([5, 5, w - 6, h - 6], outline=(61, 43, 17, 220))
    d.rectangle([6, 6, w - 7, h - 7], outline=GOLD + (230,))
    d.line([(8, 11), (w - 9, 11)], fill=(238, 202, 127, 110), width=1)
    d.line([(8, h - 12), (w - 9, h - 12)], fill=(238, 202, 127, 90), width=1)
    # Hanging end tabs, kept in the fixed corners.
    for x0, sx in ((2, 1), (w - 11, -1)):
        d.rectangle([x0, 7, x0 + 8, h - 8], fill=(21, 17, 12, 210))
        d.rectangle([x0 + 1, 8, x0 + 7, h - 9], fill=(70, 51, 24, 230))
        d.line([(x0 + 4, 9), (x0 + 4, h - 10)], fill=(194, 151, 73, 220), width=1)
    for x, y in ((15, 13), (w - 16, 13), (15, h - 14), (w - 16, h - 14)):
        _rivet(d, x, y, 2.6)
    # Small gold lozenges at the centre of the fixed ends.
    for x in (14, w - 15):
        cx, cy = x, h * 0.5
        d.polygon([(cx, cy - 6), (cx + 4, cy), (cx, cy + 6), (cx - 4, cy)],
                  fill=(120, 88, 39, 230))
        d.polygon([(cx, cy - 4), (cx + 2, cy), (cx, cy + 4), (cx - 2, cy)],
                  fill=(224, 184, 100, 240))
    return img


def make_grabber(size: tuple[int, int] = (24, 28)) -> Image.Image:
    w, h = size
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(img, "RGBA")
    cx, cy = w * 0.5, h * 0.5
    outer = [(cx, 1), (w - 2, cy), (cx, h - 2), (1, cy)]
    inner = [(cx, 4), (w - 5, cy), (cx, h - 5), (4, cy)]
    d.polygon(outer, fill=(18, 15, 11, 245))
    d.polygon(inner, fill=(123, 91, 38, 255))
    d.polygon([(cx, 5), (w - 7, cy), (cx, cy), (7, cy)],
              fill=GOLD + (255,))
    d.polygon([(cx, 6), (w - 9, cy - 1), (cx, cy - 1), (9, cy - 1)],
              fill=GOLD_HI + (230,))
    d.polygon([(cx, cy + 2), (w - 9, cy + 1), (cx, h - 7), (9, cy + 1)],
              fill=(89, 63, 27, 220))
    return img


# ---------------------------------------------------------------------------
# Write + optional contact sheet for manual review
# ---------------------------------------------------------------------------

def main() -> None:
    files = {
        "panel_stone.png": make_panel_stone(),
        "panel_hud.png": make_panel_hud(),
        "panel_dark.png": make_panel_dark(),
        "panel_parchment.png": make_parchment(),
        "border_gold.png": make_border_gold(),
        "button_normal.png": make_button("normal"),
        "button_hover.png": make_button("hover"),
        "button_pressed.png": make_button("pressed"),
        "slot.png": make_slot(),
        "bar_bg.png": make_bar_bg(),
        "bar_fill.png": make_bar_fill(),
        "minimap_frame.png": make_minimap_frame(),
        "banner.png": make_banner(),
        "slider_grabber.png": make_grabber(),
    }
    for name, img in files.items():
        img.save(OUT / name)
        print(f"wrote {name} {img.size[0]}x{img.size[1]}")

    # Contact sheet lives in the temp dir; it is not a game asset.
    rows = (len(files) + 3) // 4
    sheet = Image.new("RGBA", (4 * 180, rows * 150), (24, 26, 28, 255))
    for i, (name, img) in enumerate(files.items()):
        thumb = img.copy()
        thumb.thumbnail((168, 132), Image.Resampling.LANCZOS)
        x = (i % 4) * 180 + (180 - thumb.width) // 2
        y = (i // 4) * 150 + (132 - thumb.height) // 2
        sheet.alpha_composite(thumb, (x, y))
    tmp = Path(__import__("tempfile").gettempdir()) / "story_moba_ui_contact.png"
    sheet.save(tmp)
    print(f"contact sheet: {tmp}")


if __name__ == "__main__":
    main()
