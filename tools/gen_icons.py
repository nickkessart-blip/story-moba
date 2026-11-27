"""Handpainted иконки способностей для story-moba.

64 уникальные иконки (16 героев × 4 слота): тип способности задаёт форму,
хэш героя/слота — наклон, насечки и брызги. Белый символ + тёмный контур,
тонируется в HUD цветом способности.

Запуск: python tools/gen_icons.py
"""
from __future__ import annotations

import hashlib
import math
import re
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[1]
CATALOG = ROOT / "scripts" / "data" / "catalog.gd"
OUT = ROOT / "assets" / "ui" / "icons"
S = 512           # рисуем крупно, потом уменьшаем
FINAL = 256

HEROES = [
    "atlas", "kenta", "rin", "mira", "grom", "ten", "varg",
    "tkach", "bagram", "zvezdny", "assassin", "lis",
    "zhalo", "milost", "pepel", "klinok",
]


def types_from_catalog() -> dict[str, list[str]]:
    src = CATALOG.read_text(encoding="utf-8")
    out: dict[str, list[str]] = {}
    for hero in HEROES:
        m = re.search(r"static func %s_kit\(\).*?return out" % hero, src, re.S)
        block = m.group(0) if m else ""
        found = re.findall(
            r'_ability\(&"(q|w|e|r)",\s*"[^"]+",\s*"[^"]+",\s*AbilityDef\.CastType\.(\w+)',
            block,
        )
        types = {}
        for slot, kind in found:
            types[slot] = kind
        out[hero] = [types.get(s, "SELF") for s in ("q", "w", "e", "r")]
    return out


def seed(hero: str, slot: str) -> int:
    h = hashlib.md5(f"{hero}:{slot}".encode()).hexdigest()
    return int(h[:8], 16)


class Rand:
    def __init__(self, s: int):
        self.s = s or 1

    def next(self) -> float:
        self.s = (self.s * 1664525 + 1013904223) & 0xFFFFFFFF
        return self.s / 4294967296.0

    def range(self, a: float, b: float) -> float:
        return a + (b - a) * self.next()


def stroke(draw: ImageDraw.ImageDraw, pts, width, color, rng: Rand, jitter=1.2):
    """Широкий мазок: несколько слегка смещённых линий + круглые стыки."""
    for k in range(3):
        off = (rng.range(-jitter, jitter), rng.range(-jitter, jitter))
        p = [(x + off[0], y + off[1]) for x, y in pts]
        w = max(1, int(width * (0.75 + 0.25 * k)))
        draw.line(p, fill=color, width=w, joint="curve")
        for x, y in p:
            r = w * 0.5
            draw.ellipse([x - r, y - r, x + r, y + r], fill=color)


def splatter(draw, rng: Rand, cx, cy, radius, color, n=6):
    for _ in range(n):
        a = rng.range(0, math.tau)
        d = rng.range(radius * 0.55, radius * 1.25)
        r = rng.range(1.5, 5.0)
        x = cx + math.cos(a) * d
        y = cy + math.sin(a) * d
        draw.ellipse([x - r, y - r, x + r, y + r], fill=color)


def glyph(draw, kind: str, rng: Rand, angle: float):
    def rot(x, y):
        c, s = math.cos(angle), math.sin(angle)
        return 256 + x * c - y * s, 256 + x * s + y * c

    dark = (0, 0, 0, 145)
    white = (245, 242, 232, 255)
    mid = (190, 188, 178, 220)

    if kind == "PROJECTILE":
        p = [rot(-95, 90), rot(50, -55)]
        stroke(draw, p, 34, dark, rng, 3)
        stroke(draw, p, 22, white, rng, 2)
        head = [rot(20, -85), rot(95, -40), rot(40, -30), rot(55, -95)]
        draw.polygon(head, fill=dark)
        draw.polygon([(x + 2, y + 2) for x, y in head], fill=white)
        for off in (-40, 0, 40):
            stroke(draw, [rot(-150, 115 + off), rot(-75, 95 + off)], 10, mid, rng, 2)
        splatter(draw, rng, 256, 256, 115, white, 4)
    elif kind == "GROUND_AOE":
        for idx, rr in enumerate((160, 118, 78)):
            steps = 18
            start = rng.range(0, math.tau)
            for seg in range(3):
                a0 = start + seg * math.tau / 3 + 0.25
                a1 = a0 + math.tau / 3 - 0.55
                pts = []
                for k in range(steps):
                    a = a0 + (a1 - a0) * k / (steps - 1)
                    pts.append((256 + math.cos(a) * rr, 256 + math.sin(a) * rr))
                stroke(draw, pts, 24 - idx * 5, dark, rng, 2)
                stroke(draw, pts, 14 - idx * 3, white if idx < 2 else mid, rng, 1.5)
        draw.ellipse([256 - 20, 256 - 20, 256 + 20, 256 + 20], fill=dark)
        draw.ellipse([256 - 14, 256 - 14, 256 + 14, 256 + 14], fill=white)
        splatter(draw, rng, 256, 256, 150, white, 5)
    elif kind == "DASH":
        for i in range(3):
            off = (i - 1) * 42
            pts = [rot(-120 + off, 85), rot(-10 + off, 20), rot(-70 + off, -40)]
            stroke(draw, pts, 26, dark, rng, 2)
            stroke(draw, pts, 16, white if i == 1 else mid, rng, 1.5)
        stroke(draw, [rot(-150, 110), rot(110, 40)], 10, mid, rng, 2)
        splatter(draw, rng, 256, 256, 120, white, 4)
    elif kind == "TEAM_HEAL":
        # Солнце-лист: круг, лучи и лепестки.
        for i in range(8):
            a = i * math.tau / 8 + 0.2
            p0 = (256 + math.cos(a) * 60, 256 + math.sin(a) * 60)
            p1 = (256 + math.cos(a) * 145, 256 + math.sin(a) * 145)
            stroke(draw, [p0, p1], 14, dark, rng, 1.5)
            stroke(draw, [p0, p1], 8, white if i % 2 == 0 else mid, rng, 1)
        draw.ellipse([256 - 62, 256 - 62, 256 + 62, 256 + 62], fill=dark)
        draw.ellipse([256 - 52, 256 - 52, 256 + 52, 256 + 52], fill=(235, 232, 220, 255))
        # сердце/лист внутри
        stroke(draw, [(256, 292), (226, 250), (246, 224), (256, 242)], 12, dark, rng, 1)
        stroke(draw, [(256, 292), (286, 250), (266, 224), (256, 242)], 8, (120, 150, 110, 255), rng, 1)
        splatter(draw, rng, 256, 256, 135, white, 4)
    else:  # SELF
        # Щит-руна: шестиугольник и внутренняя руна.
        pts = []
        for i in range(6):
            a = -math.pi / 2 + i * math.tau / 6
            pts.append((256 + math.cos(a) * 132, 256 + math.sin(a) * 150))
        stroke(draw, pts + [pts[0]], 26, dark, rng, 2)
        stroke(draw, pts + [pts[0]], 16, white, rng, 1.5)
        stroke(draw, [(256, 170), (256, 310)], 16, dark, rng, 1)
        stroke(draw, [(256, 170), (256, 310)], 9, mid, rng, 1)
        stroke(draw, [(210, 235), (256, 300), (302, 235)], 12, white, rng, 1.2)
        splatter(draw, rng, 256, 256, 120, white, 3)

    # Уникальные насечки по краю.
    for i in range(8):
        a = i * math.tau / 8 + rng.range(-0.08, 0.08)
        r0 = rng.range(186, 200)
        r1 = rng.range(214, 226)
        p0 = (256 + math.cos(a) * r0, 256 + math.sin(a) * r0)
        p1 = (256 + math.cos(a) * r1, 256 + math.sin(a) * r1)
        stroke(draw, [p0, p1], 7, (120, 118, 110, 190), rng, 1)


def make_icon(hero: str, slot: str, kind: str) -> Image.Image:
    rng = Rand(seed(hero, slot))
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)
    angle = rng.range(-0.18, 0.18)
    glyph(draw, kind, rng, angle)
    return img.resize((FINAL, FINAL), Image.LANCZOS)


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    types = types_from_catalog()
    fallback = {}
    for hero in HEROES:
        for i, slot in enumerate(("q", "w", "e", "r")):
            kind = types[hero][i]
            icon = make_icon(hero, slot, kind)
            path = OUT / f"{hero}_{slot}.png"
            icon.save(path)
            fallback.setdefault(kind, icon)
    for kind, icon in fallback.items():
        icon.save(OUT / f"_type_{kind.lower()}.png")
    print(f"wrote {len(HEROES) * 4 + len(fallback)} icons to {OUT}")


if __name__ == "__main__":
    main()
