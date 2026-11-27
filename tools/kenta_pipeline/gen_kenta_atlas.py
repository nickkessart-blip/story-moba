#!/usr/bin/env python3
"""Kenta painted atlas 512: cloth/skin/steel blocks from CC0 + brushwork.

Runtime texture is embedded in the .bbmodel. This script is the authoring source.
Run from the project root:
    python tools/gen_kenta_atlas.py assets_src/models/_tmp_kenta/kenta_atlas.png
"""
from __future__ import annotations

import os
import random
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

W = H = 512
random.seed(7)
rng = np.random.default_rng(7)

CC0 = os.path.join("assets_src", "textures", "cc0")


def load(name, size):
    img = Image.open(os.path.join(CC0, name)).convert("RGB")
    return img.resize((size, size), Image.LANCZOS)


def noise(size, amount=10.0, blur=0.0):
    a = rng.normal(0.0, amount, (size, size))
    if blur > 0:
        a = np.array(Image.fromarray(((a + 128).clip(0, 255)).astype(np.uint8)).filter(
            ImageFilter.GaussianBlur(blur)), dtype=np.float32) - 128.0
    return a


def tint(img, color, strength=0.75, keep=0.25):
    """Grade an RGB image to a palette colour, keeping some luminance detail."""
    arr = np.asarray(img, dtype=np.float32) / 255.0
    lum = arr @ np.array([0.299, 0.587, 0.114], dtype=np.float32)
    lum = (lum - lum.mean()) / (lum.std() + 1e-5) * 0.22 + 0.5
    base = np.array(color, dtype=np.float32) / 255.0
    out = base[None, None, :] * (0.55 + 0.9 * lum[:, :, None])
    out = out * strength + arr * keep
    return np.clip(out, 0, 1)


def painted_block(size, color, grain=8.0, streak=0.10, seed=0):
    """Flat painted colour with soft brush streaks and mottling."""
    r = np.random.default_rng(seed)
    h = w = size
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    base = np.array(color, dtype=np.float32) / 255.0
    a = np.zeros((h, w), dtype=np.float32)
    for _ in range(14):
        ang = r.uniform(0, np.pi)
        freq = r.uniform(0.02, 0.09)
        a += np.sin(xx * np.cos(ang) * freq + yy * np.sin(ang) * freq + r.uniform(0, 6.28)) * r.uniform(0.3, 1.0)
    a = a / 14.0 * streak
    vign = 0.92 + 0.12 * (1.0 - np.abs(yy / h - 0.5) * 2.0)
    patch = r.normal(0, grain / 255.0, (h, w)).astype(np.float32)
    patch += a
    out = base[None, None, :] * (1.0 + patch[:, :, None]) * vign[:, :, None]
    # broad mottling
    mot = Image.fromarray(((r.normal(0, 1, (h // 8, w // 8)) + 0.5) * 120).clip(0, 255).astype(np.uint8))
    mot = mot.resize((w, h), Image.BILINEAR).filter(ImageFilter.GaussianBlur(6))
    m = (np.asarray(mot, dtype=np.float32) / 255.0 - 0.5) * 0.10
    out = out * (1.0 + m[:, :, None])
    return np.clip(out, 0, 1)


def stitch(arr, x0, y0, x1, y1, color, step=9, dash=4):
    img = Image.fromarray((arr * 255).astype(np.uint8))
    d = ImageDraw.Draw(img)
    n = max(1, int(np.hypot(x1 - x0, y1 - y0) / step))
    for i in range(n):
        t0 = i / n
        t1 = min(1.0, t0 + dash / max(step * n, 1))
        xa = int(x0 + (x1 - x0) * t0)
        ya = int(y0 + (y1 - y0) * t0)
        xb = int(x0 + (x1 - x0) * t1)
        yb = int(y0 + (y1 - y0) * t1)
        d.line((xa, ya, xb, yb), fill=color, width=1)
    return np.asarray(img, dtype=np.float32) / 255.0


def paste(canvas, x, y, block, mask=None):
    h, w = block.shape[:2]
    canvas[y:y + h, x:x + w] = block if mask is None else block * mask + canvas[y:y + h, x:x + w] * (1 - mask)


canvas = np.zeros((H, W, 3), dtype=np.float32)
# Fallback: quietly woven dark cloth under every block, so unused UV space is
# never pure black if a face samples outside its intended rect.
canvas[:, :] = painted_block(512, (38, 40, 42), grain=4, streak=0.06, seed=99)

# --- layout (x, y, w, h, kind) -------------------------------------------
blocks = {
    "skin":   (0, 0, 96, 96),
    "mask":   (96, 0, 96, 96),
    "jacket": (192, 0, 128, 128),
    "shirt":  (320, 0, 96, 64),
    "hakama": (416, 0, 96, 96),
    "leather": (0, 96, 96, 96),
    "steel":  (96, 96, 96, 96),
    "hair":   (192, 128, 128, 96),
    "scarf":  (320, 64, 96, 96),
    "wrap":   (416, 96, 96, 96),
    "eye":    (0, 192, 96, 40),
    "dark":   (96, 192, 96, 64),
    "brass":  (192, 224, 64, 64),
    "handle": (256, 192, 96, 64),
    "trim":   (352, 192, 64, 64),
    "sole":   (416, 192, 96, 64),
    "blade":  (448, 256, 64, 256),
}

# skin: warm, darker at the edges
sk = painted_block(96, (198, 158, 124), grain=6, streak=0.06, seed=1)
yy, xx = np.mgrid[0:96, 0:96].astype(np.float32)
sk *= (0.94 + 0.10 * np.sin(xx / 96 * np.pi))[:, :, None]
paste(canvas, 0, 0, sk)

# mask: graphite with woven folds
mk = painted_block(96, (54, 60, 66), grain=9, streak=0.16, seed=2)
for i in range(5):
    y = 12 + i * 17
    mk = stitch(mk, 4, y, 92, y + 3, (78, 84, 90), step=10, dash=5)
paste(canvas, 96, 0, mk)

# jacket: dark graphite with worn edges, soft diagonal weave
jk = painted_block(128, (44, 48, 54), grain=8, streak=0.18, seed=3)
for k in range(9):
    x = -30 + k * 22
    jk = stitch(jk, x, 4, x + 70, 126, (58, 63, 71), step=14, dash=6)
# lighter worn shoulder streaks
for k in range(24):
    x = random.randint(4, 124)
    y = random.randint(4, 124)
    ln = random.randint(10, 34)
    jk = stitch(jk, x, y, min(127, x + ln), y + random.randint(-3, 3), (72, 77, 85), step=8, dash=3)
paste(canvas, 192, 0, jk)

# inner shirt: faded warm grey
sh = painted_block(96, (96, 88, 78), grain=7, streak=0.12, seed=4)
paste(canvas, 320, 0, sh)

# hakama: faded olive-khaki, strong vertical folds
hk = painted_block(96, (92, 88, 69), grain=9, streak=0.20, seed=5)
for i in range(6):
    x = 6 + i * 15
    hk[:, x:x + 2] *= 0.82
    hk[:, x + 2:x + 5] *= 1.10
paste(canvas, 416, 0, hk)

# leather: CC0 grain tinted brown
le = tint(load("leather_008.png", 96), (94, 66, 46), 0.62, 0.38)
le = np.clip(le * (0.92 + 0.16 * rng.random((96, 96, 1))), 0, 1)
for i in range(3):
    le = stitch(le, 0, 14 + i * 30, 96, 12 + i * 30, (60, 40, 27), step=7, dash=3)
paste(canvas, 0, 96, le)

# steel: painted cool grey with a hamon-like wave and fine scratches (not the
# CC0 diamond plate, which reads as industrial flooring at this scale)
st = painted_block(96, (142, 150, 158), grain=4, streak=0.10, seed=14)
yy, xx = np.mgrid[0:96, 0:96].astype(np.float32)
hamon = np.abs(yy - (30 + 6 * np.sin(xx / 12.0))) < 2.2
st[hamon] = st[hamon] * 0.55 + np.array((228, 232, 236)) / 255.0 * 0.45
for i in range(22):
    x0 = random.randint(0, 94)
    y0 = random.randint(0, 94)
    st = stitch(st, x0, y0, min(95, x0 + random.randint(10, 34)), min(95, y0 + random.randint(-3, 3)), (196, 202, 208), step=6, dash=2)
st[:6] *= 0.72
st[-6:] *= 0.80
paste(canvas, 96, 96, st)

# hair: near-black warm brown with strands
hr = painted_block(128, (37, 29, 24), grain=7, streak=0.22, seed=6)
for i in range(46):
    x = random.randint(2, 125)
    y = random.randint(2, 92)
    hr = stitch(hr, x, y, min(127, x + random.randint(6, 26)), min(95, y + random.randint(10, 34)), (67, 49, 36), step=7, dash=2)
paste(canvas, 192, 128, hr)

# scarf: weathered ash-ochre with frayed threads
sc = painted_block(96, (104, 96, 78), grain=10, streak=0.24, seed=8)
for i in range(7):
    y = 6 + i * 13
    sc = stitch(sc, 0, y, 96, y + random.randint(-4, 4), (128, 118, 96), step=9, dash=4)
for i in range(26):
    x = random.randint(0, 95)
    y = random.randint(0, 95)
    sc = stitch(sc, x, y, min(95, x + random.randint(3, 10)), min(95, y + random.randint(-2, 2)), (74, 68, 54), step=4, dash=2)
paste(canvas, 320, 64, sc)

# wraps: dirty linen with diagonal bandage seams
wr = painted_block(96, (138, 130, 112), grain=8, streak=0.14, seed=9)
for i in range(7):
    x = -20 + i * 18
    wr = stitch(wr, x, 96, x + 40, 0, (110, 102, 86), step=8, dash=4)
for i in range(10):
    x = random.randint(0, 90)
    y = random.randint(0, 80)
    wr = stitch(wr, x, y, x + random.randint(10, 30), y + random.randint(6, 16), (160, 150, 128), step=7, dash=2)
paste(canvas, 416, 96, wr)

# eye strip: two eyes side by side; each face maps to one 48x40 half
eye = np.zeros((40, 96, 3), dtype=np.float32)
eye[:, :] = np.array((62, 50, 40), dtype=np.float32) / 255.0
for k, cx in enumerate((24, 72)):
    yy, xx = np.mgrid[0:40, 0:96].astype(np.float32)
    dx = (xx - cx) / 21.0
    dy = (yy - 21) / 9.5
    almond = np.clip(1.0 - (dx ** 2 + dy ** 2), 0, 1) ** 0.30
    sclera = np.array((198, 190, 172), dtype=np.float32) / 255.0
    eye = eye * (1 - almond[:, :, None]) + sclera[None, None, :] * almond[:, :, None]
    ir = np.clip(1.0 - ((xx - cx) ** 2 + (yy - 22) ** 2) / 62.0, 0, 1) ** 0.35
    iris = np.array((78, 56, 37), dtype=np.float32) / 255.0
    eye = eye * (1 - ir[:, :, None]) + iris[None, None, :] * ir[:, :, None]
    pu = np.clip(1.0 - ((xx - cx) ** 2 + (yy - 22) ** 2) / 20.0, 0, 1) ** 0.4
    eye = eye * (1 - pu[:, :, None]) + np.array((16, 13, 11))[None, None, :] / 255.0 * pu[:, :, None]
    # weary upper lid: heavy line
    lid = np.clip(1.0 - np.abs(yy - 13) / 2.6, 0, 1) * np.clip(1.0 - np.abs(xx - cx) / 23.0, 0, 1)
    eye = eye * (1 - lid[:, :, None]) + np.array((30, 23, 18))[None, None, :] / 255.0 * lid[:, :, None]
    # lower lash hint
    low = np.clip(1.0 - np.abs(yy - 30) / 2.0, 0, 1) * np.clip(1.0 - np.abs(xx - cx) / 20.0, 0, 1)
    eye = eye * (1 - low[:, :, None] * 0.5) + np.array((70, 54, 42))[None, None, :] / 255.0 * low[:, :, None] * 0.5
eye[:1] *= 0.55
eye[-1:] *= 0.7
paste(canvas, 0, 192, eye)

# dark accent cloth
dk = painted_block(96, (28, 30, 34), grain=6, streak=0.10, seed=10)
paste(canvas, 96, 192, dk)

# brass buckle
br = painted_block(64, (122, 96, 52), grain=5, streak=0.10, seed=11)
br *= (0.8 + 0.3 * np.clip(1 - np.abs(np.mgrid[0:64, 0:64][1] - 32) / 32, 0, 1))[:, :, None]
paste(canvas, 192, 224, br)

# katana handle: dark wood + diamond wrap
hd = painted_block(96, (48, 35, 28), grain=6, streak=0.10, seed=12)
for i in range(8):
    x = -20 + i * 16
    hd = stitch(hd, x, 60, x + 34, 4, (28, 21, 18), step=7, dash=4)
for i in range(8):
    x = -20 + i * 16
    hd = stitch(hd, x, 4, x + 34, 60, (150, 138, 112), step=8, dash=3)
paste(canvas, 256, 192, hd)

# trim cloth: faded red-brown accent
tr = painted_block(64, (108, 72, 56), grain=7, streak=0.14, seed=13)
paste(canvas, 352, 192, tr)

# sandal sole: dark leather/wood
so = tint(load("wood_wood099.png", 96), (74, 54, 38), 0.50, 0.40)[:64]
paste(canvas, 416, 192, so)

# katana blade: 64 wide (across), 256 long. Bright cutting edge at u~0..10,
# darker spine, wavy hamon; v runs from habaki to kissaki.
blade = np.zeros((256, 64, 3), dtype=np.float32)
yy, xx = np.mgrid[0:256, 0:64].astype(np.float32)
body = np.array((128, 136, 145), dtype=np.float32) / 255.0
blade[:, :] = body
edge = np.clip(1.0 - xx / 13.0, 0, 1) ** 0.7
blade = blade * (1 - edge[:, :, None]) + np.array((226, 231, 236)) / 255.0 * edge[:, :, None]
spine = np.clip((xx - 50) / 14.0, 0, 1)
blade = blade * (1 - spine[:, :, None] * 0.45) + np.array((76, 82, 90)) / 255.0 * spine[:, :, None] * 0.45
hamon_y = 38 + 7 * np.sin(yy / 17.0) + 3 * np.sin(yy / 6.0)
hamon = (np.abs(xx - hamon_y) < 1.6) & (yy > 6) & (yy < 248)
blade[hamon] = blade[hamon] * 0.55 + np.array((238, 241, 244)) / 255.0 * 0.45
for i in range(30):
    y0 = random.randint(2, 252)
    blade = stitch(blade, 8, y0, random.randint(20, 46), y0 + random.randint(-2, 2), (170, 176, 184), step=6, dash=2)
blade[:5] *= 0.70
blade[-8:] *= 0.85
paste(canvas, 448, 256, blade)

# global paper grain + slight warm light from upper left
yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
light = 0.95 + 0.07 * (1.0 - (xx / W) * 0.6 - (yy / H) * 0.2)
canvas *= light[:, :, None]
canvas += rng.normal(0, 3.0 / 255.0, (H, W, 1))
canvas = np.clip(canvas, 0, 1)

out = Image.fromarray((canvas * 255).astype(np.uint8))
out = out.filter(ImageFilter.UnsharpMask(radius=1.2, percent=28, threshold=2))
path = sys.argv[1] if len(sys.argv) > 1 else "assets_src/models/_tmp_kenta/kenta_atlas.png"
os.makedirs(os.path.dirname(path), exist_ok=True)
out.save(path)
print("wrote", path, out.size)
