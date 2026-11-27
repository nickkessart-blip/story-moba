#!/usr/bin/env python3
"""Kenta painted atlas 512: cloth/skin/steel blocks from CC0 + brushwork.

Beauty-pass revision: the blocks are no longer flat colour swatches. Every
material gets a soft light-to-dark gradient, woven streaks, seam/stitch lines
and worn edges, so a planar or cylindrical UV projection reads as fabric
instead of a grid of coloured quads.

Runtime texture is embedded in the .bbmodel. This script is the authoring source.
Run from the project root:
    python tools/kenta_pipeline/gen_kenta_atlas.py assets_src/models/_tmp_kenta/kenta_atlas.png
"""
from __future__ import annotations

import os
import random
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

W = H = 512
random.seed(11)
rng = np.random.default_rng(11)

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


def smooth_gradient(h, w, top, bottom, power=1.0):
    """Vertical light gradient; top/bottom are RGB tuples."""
    t = np.linspace(0.0, 1.0, h, dtype=np.float32)[:, None, None] ** power
    a = np.array(top, dtype=np.float32) / 255.0
    b = np.array(bottom, dtype=np.float32) / 255.0
    return a[None, None, :] * (1.0 - t) + b[None, None, :] * t


def painted_block(size, color, grain=8.0, streak=0.10, seed=0,
                  top=None, bottom=None, folds=0, seam=None):
    """Painted colour with soft brush streaks, mottling and optional folds."""
    r = np.random.default_rng(seed)
    h = w = size
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    if top is not None or bottom is not None:
        base = smooth_gradient(h, w, top or color, bottom or color)
    else:
        base = np.array(color, dtype=np.float32)[None, None, :] / 255.0
    a = np.zeros((h, w), dtype=np.float32)
    for _ in range(14):
        ang = r.uniform(0, np.pi)
        freq = r.uniform(0.02, 0.09)
        a += np.sin(xx * np.cos(ang) * freq + yy * np.sin(ang) * freq + r.uniform(0, 6.28)) * r.uniform(0.3, 1.0)
    a = a / 14.0 * streak
    # side light: upper-left is brighter
    side = 0.94 + 0.10 * (1.0 - xx / w) + 0.04 * (1.0 - yy / h)
    patch = r.normal(0, grain / 255.0, (h, w)).astype(np.float32)
    patch += a
    out = base * (1.0 + patch[:, :, None]) * side[:, :, None]
    # broad mottling
    mot = Image.fromarray(((r.normal(0, 1, (h // 8, w // 8)) + 0.5) * 120).clip(0, 255).astype(np.uint8))
    mot = mot.resize((w, h), Image.BILINEAR).filter(ImageFilter.GaussianBlur(6))
    m = (np.asarray(mot, dtype=np.float32) / 255.0 - 0.5) * 0.10
    out = out * (1.0 + m[:, :, None])
    if folds:
        for i in range(folds):
            x = int((i + 0.5) * w / folds + r.uniform(-2, 2))
            width = max(2, w // (folds * 2))
            s = np.clip(1.0 - np.abs(xx - x) / width, 0, 1) ** 1.4
            out *= (1.0 - 0.16 * s[:, :, None])
            out *= (1.0 + 0.07 * np.clip(1.0 - np.abs(xx - x - width) / (width * 0.7), 0, 1)[:, :, None])
    if seam:
        img = Image.fromarray((np.clip(out, 0, 1) * 255).astype(np.uint8))
        d = ImageDraw.Draw(img)
        d.line(seam, fill=(int(seam[2]), int(seam[3]), int(seam[4])) if len(seam) > 4 else (60, 60, 60), width=1)
        out = np.asarray(img, dtype=np.float32) / 255.0
    return np.clip(out, 0, 1)


def stitch(arr, x0, y0, x1, y1, color, step=9, dash=4, width=1):
    img = Image.fromarray((np.clip(arr, 0, 1) * 255).astype(np.uint8))
    d = ImageDraw.Draw(img)
    n = max(1, int(np.hypot(x1 - x0, y1 - y0) / step))
    for i in range(n):
        t0 = i / n
        t1 = min(1.0, t0 + dash / max(step * n, 1))
        xa = int(x0 + (x1 - x0) * t0)
        ya = int(y0 + (y1 - y0) * t0)
        xb = int(x0 + (x1 - x0) * t1)
        yb = int(y0 + (y1 - y0) * t1)
        d.line((xa, ya, xb, yb), fill=color, width=width)
    return np.asarray(img, dtype=np.float32) / 255.0


def paste(canvas, x, y, block, mask=None):
    h, w = block.shape[:2]
    canvas[y:y + h, x:x + w] = block if mask is None else block * mask + canvas[y:y + h, x:x + w] * (1 - mask)


canvas = np.zeros((H, W, 3), dtype=np.float32)
# Quiet woven dark cloth under every block, so unused UV space is never black.
canvas[:, :] = painted_block(512, (38, 40, 42), grain=4, streak=0.06, seed=99)

# --- layout (x, y, w, h) ---------------------------------------------------
REGIONS = {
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
    # beauty-pass additions (previously unused atlas space)
    "face":   (0, 240, 96, 96),
    "navy":   (0, 344, 96, 72),
    "rust":   (96, 256, 96, 80),
    "shadow": (96, 344, 96, 64),
}

# skin: warm, softly lit from the left, darker at the edges
sk = painted_block(96, (199, 158, 123), grain=5.5, streak=0.05, seed=1,
                   top=(211, 171, 136), bottom=(160, 118, 90))
yy, xx = np.mgrid[0:96, 0:96].astype(np.float32)
sk *= (0.95 + 0.07 * np.sin(xx / 96 * np.pi))[:, :, None]
paste(canvas, 0, 0, sk)

# face: same warm skin plus soft eye sockets, brow shade and cheek warmth.
fc = painted_block(96, (190, 146, 108), grain=4.5, streak=0.04, seed=21,
                   top=(202, 158, 120), bottom=(144, 101, 76))
# broad brow/eye socket band (reads at gameplay distance, not just up close)
band = np.clip(1.0 - ((yy - 55.0) / 15.0) ** 2, 0, 1) ** 0.8 * 0.16
fc *= (1.0 - band[:, :, None])
for cx, cy, rx, ry, amt in ((36, 57, 16, 9, 0.44), (60, 57, 16, 9, 0.44),
                            (48, 40, 12, 52, 0.14), (30, 73, 12, 9, 0.18),
                            (66, 73, 12, 9, 0.18)):
    dd = ((xx - cx) / rx) ** 2 + ((yy - cy) / ry) ** 2
    m = np.clip(1.0 - dd, 0, 1) ** 0.65 * amt
    fc = fc * (1 - m[:, :, None]) + np.array((112, 77, 61))[None, None, :] / 255.0 * m[:, :, None]
# warm cheeks and cool forehead highlight
for cx, amt in ((29, 0.10), (67, 0.10)):
    dd = ((xx - cx) / 14.0) ** 2 + ((yy - 77) / 12.0) ** 2
    m = np.clip(1.0 - dd, 0, 1) ** 0.8 * amt
    fc = fc * (1 - m[:, :, None]) + np.array((184, 111, 91))[None, None, :] / 255.0 * m[:, :, None]
paste(canvas, 0, 240, fc)

# mask: graphite-blue woven cloth with soft vertical folds and one top seam
mk = painted_block(96, (80, 86, 92), grain=9, streak=0.14, seed=2,
                   top=(92, 98, 104), bottom=(60, 66, 72), folds=6)
for i in range(3):
    y = 22 + i * 26
    mk = stitch(mk, 4, y, 92, y + 1, (46, 52, 58), step=11, dash=4)
mk = stitch(mk, 5, 8, 91, 8, (79, 87, 96), step=9, dash=5)
paste(canvas, 96, 0, mk)

# jacket: deep graphite-teal, lighter at the shoulders, navy seam accents
jk = painted_block(128, (58, 65, 72), grain=7.5, streak=0.16, seed=3,
                   top=(76, 85, 92), bottom=(40, 45, 51), folds=7)
for k in range(8):
    x = -18 + k * 23
    jk = stitch(jk, x, 4, x + 74, 126, (57, 65, 73), step=14, dash=6)
for k in range(20):
    x = random.randint(4, 124)
    y = random.randint(4, 124)
    jk = stitch(jk, x, y, min(127, x + random.randint(10, 34)),
                y + random.randint(-3, 3), (74, 82, 90), step=8, dash=3)
jk = stitch(jk, 6, 6, 122, 6, (31, 37, 45), step=9, dash=5)
paste(canvas, 192, 0, jk)

# Painted V-neck on the jacket front (the torso's cylindrical UV has its seam
# at the centre of the chest, u=0.5). This replaces the old floating chest
# panel/lapel strips: a rust under-layer with navy lapel seams.
vx0, vx1 = 246, 266
vy0, vy1 = 14, 62
# Warm rust lining gradient. The shirt block is painted later in this script,
# so build the fill directly instead of sampling the jacket canvas here.
vv = np.linspace(0.0, 1.0, vy1 - vy0, dtype=np.float32)[:, None]
rr = np.zeros((vy1 - vy0, vx1 - vx0, 3), dtype=np.float32)
rr[:, :, 0] = 0.36 - 0.12 * vv
rr[:, :, 1] = 0.24 - 0.08 * vv
rr[:, :, 2] = 0.17 - 0.05 * vv
rr = np.clip(rr + rng.normal(0, 0.010, rr.shape), 0, 1)
mask_img = Image.new("L", (vx1 - vx0, vy1 - vy0), 0)
md = ImageDraw.Draw(mask_img)
md.polygon([(1, 0), (19, 0), (11, 54), (9, 54)], fill=255)
mask_img = mask_img.filter(ImageFilter.GaussianBlur(0.8))
canvas[vy0:vy1, vx0:vx1] = (
    rr * (np.asarray(mask_img, dtype=np.float32) / 255.0)[:, :, None]
    + canvas[vy0:vy1, vx0:vx1] * (1.0 - (np.asarray(mask_img, dtype=np.float32) / 255.0)[:, :, None])
)
jacket_img = Image.fromarray((canvas[0:128, 192:320] * 255).astype(np.uint8))
jd = ImageDraw.Draw(jacket_img)
jd.line([(55, 14), (60, 58)], fill=(34, 44, 60), width=3)
jd.line([(73, 14), (68, 58)], fill=(34, 44, 60), width=3)
jd.line([(55, 14), (73, 14)], fill=(30, 39, 53), width=3)
jd.line([(57, 16), (60, 54)], fill=(92, 105, 124), width=1)
jd.line([(71, 16), (68, 54)], fill=(92, 105, 124), width=1)
canvas[0:128, 192:320] = np.asarray(jacket_img, dtype=np.float32) / 255.0

jk2 = painted_block(96, (58, 65, 72), grain=7.5, streak=0.15, seed=31,
                    top=(74, 82, 89), bottom=(42, 47, 53), folds=5)
for k in range(6):
    x = -16 + k * 20
    jk2 = stitch(jk2, x, 4, x + 52, 94, (60, 68, 76), step=11, dash=5)
jk2 = stitch(jk2, 5, 8, 91, 8, (33, 39, 47), step=9, dash=5)
paste(canvas, 0, 416, jk2)

# inner shirt: rust-brown accent (not another grey slab)
sh = painted_block(96, (111, 78, 58), grain=6, streak=0.12, seed=4,
                   top=(128, 94, 70), bottom=(84, 57, 43), folds=4)
sh = stitch(sh, 8, 10, 88, 10, (72, 47, 36), step=8, dash=4)
paste(canvas, 320, 0, sh)

# hakama: faded olive-khaki with strong vertical folds and a worn hem
hk = painted_block(96, (102, 98, 75), grain=8, streak=0.18, seed=5,
                   top=(118, 113, 88), bottom=(76, 73, 56), folds=6)
for i in range(6):
    x = 6 + i * 15
    hk[:, x:x + 2] *= 0.82
    hk[:, x + 2:x + 5] *= 1.10
hk = stitch(hk, 5, 88, 91, 88, (64, 60, 45), step=8, dash=4)
paste(canvas, 416, 0, hk)

# leather: CC0 grain tinted warm brown, with seams and a light top edge
le = tint(load("leather_008.png", 96), (100, 69, 48), 0.62, 0.38)
le = np.clip(le * (0.92 + 0.16 * rng.random((96, 96, 1))), 0, 1)
le = np.clip(le * (0.90 + 0.18 * (1.0 - np.mgrid[0:96, 0:96][0] / 96.0))[:, :, None], 0, 1)
for i in range(3):
    le = stitch(le, 0, 14 + i * 30, 96, 12 + i * 30, (61, 41, 28), step=7, dash=3)
paste(canvas, 0, 96, np.clip(le, 0, 1))

# steel: cool painted grey, subtle vertical gradient and scratches
st = painted_block(96, (146, 153, 161), grain=3.5, streak=0.08, seed=14,
                   top=(168, 174, 181), bottom=(116, 124, 133))
for i in range(22):
    x0 = random.randint(0, 94)
    y0 = random.randint(0, 94)
    st = stitch(st, x0, y0, min(95, x0 + random.randint(10, 34)),
                min(95, y0 + random.randint(-3, 3)), (198, 203, 209), step=6, dash=2)
st[:6] *= 0.72
st[-6:] *= 0.80
paste(canvas, 96, 96, st)

# hair: near-black warm brown with long strand highlights
hr = painted_block(128, (38, 30, 25), grain=6, streak=0.20, seed=6,
                   top=(52, 42, 34), bottom=(24, 19, 16))
for i in range(46):
    x = random.randint(2, 125)
    y = random.randint(2, 92)
    hr = stitch(hr, x, y, min(127, x + random.randint(6, 26)),
                min(95, y + random.randint(10, 34)), (76, 55, 40), step=7, dash=2)
for i in range(18):
    x = random.randint(2, 124)
    y = random.randint(2, 90)
    hr = stitch(hr, x, y, min(127, x + random.randint(4, 12)),
                min(95, y + random.randint(24, 54)), (99, 74, 53), step=10, dash=2)
paste(canvas, 192, 128, hr)

# scarf: warm ochre-tan with dark woven bands (a readable accent against the
# graphite jacket rather than another grey-blue mass)
sc = painted_block(96, (120, 104, 80), grain=9, streak=0.18, seed=8,
                   top=(138, 121, 94), bottom=(88, 76, 58), folds=4)
for i in range(5):
    y = 10 + i * 18
    sc = stitch(sc, 0, y, 96, y + random.randint(-4, 4), (152, 133, 100), step=9, dash=4)
for i in range(26):
    x = random.randint(0, 95)
    y = random.randint(0, 95)
    sc = stitch(sc, x, y, min(95, x + random.randint(3, 10)),
                min(95, y + random.randint(-2, 2)), (55, 64, 60), step=4, dash=2)
sc = stitch(sc, 2, 90, 94, 90, (48, 55, 52), step=6, dash=3)
paste(canvas, 320, 64, sc)

# wraps: dirty linen with diagonal bandage seams
wr = painted_block(96, (108, 99, 84), grain=7.5, streak=0.13, seed=9,
                   top=(121, 111, 95), bottom=(88, 79, 67))
for i in range(7):
    x = -20 + i * 18
    wr = stitch(wr, x, 96, x + 40, 0, (110, 101, 85), step=8, dash=4)
for i in range(10):
    x = random.randint(0, 90)
    y = random.randint(0, 80)
    wr = stitch(wr, x, y, x + random.randint(10, 30), y + random.randint(6, 16),
                (169, 157, 134), step=7, dash=2)
paste(canvas, 416, 96, wr)

# eye strip: two eyes side by side; each face maps to one 48x40 half
eye = np.zeros((40, 96, 3), dtype=np.float32)
# skin-coloured backing: the rectangular eye plate then blends into the face
eye[:, :] = np.array((190, 150, 118), dtype=np.float32) / 255.0
yy, xx = np.mgrid[0:40, 0:96].astype(np.float32)
for k, cx in enumerate((24, 72)):
    dx = (xx - cx) / 20.0
    dy = (yy - 21) / 9.5
    almond = np.clip(1.0 - (dx ** 2 + dy ** 2), 0, 1) ** 0.30
    sclera = np.array((184, 173, 154), dtype=np.float32) / 255.0
    eye = eye * (1 - almond[:, :, None]) + sclera[None, None, :] * almond[:, :, None]
    ir = np.clip(1.0 - ((xx - cx) ** 2 + (yy - 22) ** 2) / 78.0, 0, 1) ** 0.35
    iris = np.array((84, 58, 36), dtype=np.float32) / 255.0
    eye = eye * (1 - ir[:, :, None]) + iris[None, None, :] * ir[:, :, None]
    pu = np.clip(1.0 - ((xx - cx) ** 2 + (yy - 22) ** 2) / 26.0, 0, 1) ** 0.4
    eye = eye * (1 - pu[:, :, None]) + np.array((12, 10, 9))[None, None, :] / 255.0 * pu[:, :, None]
    hi = np.clip(1.0 - ((xx - cx + 3) ** 2 + (yy - 19) ** 2) / 6.0, 0, 1) ** 0.4
    eye = eye * (1 - hi[:, :, None]) + np.array((236, 230, 212))[None, None, :] / 255.0 * hi[:, :, None]
    lid = np.clip(1.0 - np.abs(yy - 13) / 2.6, 0, 1) * np.clip(1.0 - np.abs(xx - cx) / 23.0, 0, 1)
    eye = eye * (1 - lid[:, :, None]) + np.array((28, 21, 17))[None, None, :] / 255.0 * lid[:, :, None]
    low = np.clip(1.0 - np.abs(yy - 30) / 2.0, 0, 1) * np.clip(1.0 - np.abs(xx - cx) / 20.0, 0, 1)
    eye = eye * (1 - low[:, :, None] * 0.5) + np.array((72, 55, 43))[None, None, :] / 255.0 * low[:, :, None] * 0.5
eye[:1] *= 0.45
eye[-1:] *= 0.6
paste(canvas, 0, 192, eye)

# dark accent cloth (hood lining / cords)
dk = painted_block(96, (28, 31, 36), grain=5, streak=0.10, seed=10,
                   top=(38, 42, 49), bottom=(18, 20, 24))
paste(canvas, 96, 192, dk)

# navy accent cloth (lapels, sash, scarf edge)
nv = painted_block(96, (52, 64, 86), grain=6, streak=0.12, seed=15,
                   top=(68, 82, 108), bottom=(36, 45, 62), folds=3)
nv = stitch(nv, 4, 8, 92, 8, (33, 43, 60), step=8, dash=4)
paste(canvas, 0, 344, nv)

# rust accent cloth (inner shirt / cords)
# rust accent cloth (inner shirt / cords): soft gradient, no strong folds so
# narrow panels do not read as stripes
ru = painted_block(96, (110, 76, 56), grain=5.5, streak=0.10, seed=16,
                   top=(126, 90, 67), bottom=(86, 57, 42))
paste(canvas, 96, 256, ru)

# shadow / skin shadow for eye sockets and cloth undersides
sd = painted_block(96, (92, 68, 56), grain=5, streak=0.08, seed=17,
                   top=(110, 82, 68), bottom=(66, 47, 38))
paste(canvas, 96, 344, sd)

# brass buckle: soft radial highlight
br = painted_block(64, (128, 101, 56), grain=4, streak=0.08, seed=11,
                   top=(151, 122, 70), bottom=(94, 71, 38))
br *= (0.82 + 0.28 * np.clip(1 - np.abs(np.mgrid[0:64, 0:64][1] - 32) / 32, 0, 1))[:, :, None]
paste(canvas, 192, 224, br)

# katana handle: dark wood + diamond wrap
hd = painted_block(96, (50, 37, 30), grain=5.5, streak=0.10, seed=12,
                   top=(63, 47, 38), bottom=(33, 24, 20))
for i in range(8):
    x = -20 + i * 16
    hd = stitch(hd, x, 60, x + 34, 4, (27, 20, 17), step=7, dash=4)
for i in range(8):
    x = -20 + i * 16
    hd = stitch(hd, x, 4, x + 34, 60, (157, 144, 117), step=8, dash=3)
paste(canvas, 256, 192, hd)

# trim cloth: faded navy-blue accent with a stitched edge
tr = painted_block(64, (52, 65, 89), grain=6, streak=0.12, seed=13,
                   top=(67, 82, 110), bottom=(36, 46, 65))
tr = stitch(tr, 3, 8, 61, 8, (33, 42, 58), step=6, dash=3)
paste(canvas, 352, 192, tr)

# sandal sole: dark wood
so = tint(load("wood_wood099.png", 96), (78, 56, 39), 0.50, 0.40)
so = np.clip(so * (0.90 + 0.16 * (1.0 - np.mgrid[0:96, 0:96][1] / 96.0))[:, :, None], 0, 1)[:64]
paste(canvas, 416, 192, so)

# katana blade: 64 wide (across), 256 long. Bright cutting edge, dark spine,
# wavy hamon; v runs from habaki to kissaki.
blade = np.zeros((256, 64, 3), dtype=np.float32)
yy, xx = np.mgrid[0:256, 0:64].astype(np.float32)
body = np.array((132, 140, 149), dtype=np.float32) / 255.0
blade[:, :] = body
body_grad = 0.90 + 0.14 * (yy / 256.0)
blade *= body_grad[:, :, None]
edge = np.clip(1.0 - xx / 13.0, 0, 1) ** 0.7
blade = blade * (1 - edge[:, :, None]) + np.array((228, 233, 238)) / 255.0 * edge[:, :, None]
spine = np.clip((xx - 50) / 14.0, 0, 1)
blade = blade * (1 - spine[:, :, None] * 0.45) + np.array((76, 83, 92)) / 255.0 * spine[:, :, None] * 0.45
hamon_y = 38 + 7 * np.sin(yy / 17.0) + 3 * np.sin(yy / 6.0)
hamon = (np.abs(xx - hamon_y) < 1.6) & (yy > 6) & (yy < 248)
blade[hamon] = blade[hamon] * 0.55 + np.array((240, 243, 246)) / 255.0 * 0.45
for i in range(30):
    y0 = random.randint(2, 252)
    blade = stitch(blade, 8, y0, random.randint(20, 46), y0 + random.randint(-2, 2),
                   (174, 180, 188), step=6, dash=2)
blade[:5] *= 0.70
blade[-8:] *= 0.85
paste(canvas, 448, 256, blade)

# global paper grain + slight warm light from upper left
yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
light = 0.95 + 0.07 * (1.0 - (xx / W) * 0.6 - (yy / H) * 0.2)
canvas *= light[:, :, None]
canvas += rng.normal(0, 2.5 / 255.0, (H, W, 1))
canvas = np.clip(canvas, 0, 1)

out = Image.fromarray((canvas * 255).astype(np.uint8))
out = out.filter(ImageFilter.UnsharpMask(radius=1.2, percent=24, threshold=2))
path = sys.argv[1] if len(sys.argv) > 1 else "assets_src/models/_tmp_kenta/kenta_atlas.png"
os.makedirs(os.path.dirname(path), exist_ok=True)
out.save(path)
print("wrote", path, out.size)
