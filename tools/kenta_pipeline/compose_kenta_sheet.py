#!/usr/bin/env python3
"""Compose Kenta beauty-pass contact sheets from hero_parts_check frames.

Run from the project root after the Godot test:
    python tools/kenta_pipeline/compose_kenta_sheet.py <frame_dir> docs/models
"""
from __future__ import annotations

import os
import shutil
import sys

from PIL import Image, ImageDraw, ImageFont

BG = (18, 21, 26)
PANEL = (26, 30, 36)
FG = (230, 232, 236)
DIM = (148, 156, 166)
ACCENT = (214, 158, 96)
HEADER_H = 76
LABEL_H = 34


def font(size: int):
    for name in ("C:/Windows/Fonts/segoeui.ttf", "C:/Windows/Fonts/arial.ttf"):
        if os.path.exists(name):
            return ImageFont.truetype(name, size)
    return ImageFont.load_default()


def fit(img: Image.Image, size: tuple[int, int]) -> Image.Image:
    scale = min(size[0] / img.width, size[1] / img.height)
    return img.resize((max(1, int(img.width * scale)), max(1, int(img.height * scale))), Image.LANCZOS)


def cell(canvas: Image.Image, img: Image.Image, x: int, y: int, w: int, h: int, label: str):
    d = ImageDraw.Draw(canvas)
    d.rectangle([x, y, x + w, y + h], fill=PANEL)
    pic = fit(img, (w - 12, h - LABEL_H - 8))
    canvas.paste(pic, (x + (w - pic.width) // 2, y + (h - LABEL_H - pic.height) // 2))
    d.text((x + 10, y + h - LABEL_H + 6), label, font=font(20), fill=DIM)


def sheet(frame_dir: str, out_path: str, tris: int):
    names = ["kenta_front.png", "kenta_right.png", "kenta_back.png",
             "kenta_left.png", "kenta_3q.png", "kenta_top.png"]
    labels = ["ФРОНТ  +Z", "СПРАВА  +X", "СПИНА  −Z", "СЛЕВА  −X", "3/4", "СВЕРХУ"]
    cw, ch, gap, margin = 430, 560, 12, 18
    w = margin * 2 + cw * 3 + gap * 2
    h = HEADER_H + margin + (ch + gap) * 2
    canvas = Image.new("RGB", (w, h), BG)
    d = ImageDraw.Draw(canvas)
    d.text((margin, 18), "КЭНТА · KENTA", font=font(34), fill=FG)
    d.text((margin + 246, 27), "parts beauty-pass · %d tris · 14 draw · 1×512 painted atlas" % tris,
           font=font(20), fill=ACCENT)
    for i, (nm, label) in enumerate(zip(names, labels)):
        img = Image.open(os.path.join(frame_dir, nm)).convert("RGB")
        col, row = i % 3, i // 3
        cell(canvas, img, margin + col * (cw + gap), HEADER_H + row * (ch + gap), cw, ch, label)
    canvas.save(out_path)


def poses(frame_dir: str, out_path: str):
    names = ["kenta_pose_a.png", "kenta_pose_b.png", "kenta_pose_c.png"]
    labels = ["A-POSE", "ЗАМАХ", "ШАГ"]
    cw, ch, gap, margin = 500, 600, 12, 18
    w = margin * 2 + cw * 3 + gap * 2
    h = HEADER_H + margin + ch
    canvas = Image.new("RGB", (w, h), BG)
    d = ImageDraw.Draw(canvas)
    d.text((margin, 18), "КЭНТА · ПОЗЫ РИГА", font=font(34), fill=FG)
    d.text((margin + 360, 27), "A-pose / замах / шаг · hand_in_weapon=true", font=font(20), fill=ACCENT)
    for i, (nm, label) in enumerate(zip(names, labels)):
        img = Image.open(os.path.join(frame_dir, nm)).convert("RGB")
        cell(canvas, img, margin + i * (cw + gap), HEADER_H, cw, ch, label)
    canvas.save(out_path)


def main():
    frame_dir = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.environ.get("TEMP", "."), "kenta_final3")
    out_dir = sys.argv[2] if len(sys.argv) > 2 else os.path.join("docs", "models")
    os.makedirs(out_dir, exist_ok=True)
    tris = 4398
    sheet(frame_dir, os.path.join(out_dir, "kenta_parts_sheet.png"), tris)
    poses(frame_dir, os.path.join(out_dir, "kenta_parts_pose.png"))
    for src, dst in (("kenta_hero.png", "kenta_parts_hero.png"),
                     ("kenta_detail.png", "kenta_parts_detail.png"),
                     ("kenta_feet.png", "kenta_parts_feet.png")):
        shutil.copyfile(os.path.join(frame_dir, src), os.path.join(out_dir, dst))
    print("wrote", os.path.join(out_dir, "kenta_parts_sheet.png"))
    print("wrote", os.path.join(out_dir, "kenta_parts_pose.png"))
    print("wrote", os.path.join(out_dir, "kenta_parts_hero.png"))
    print("wrote", os.path.join(out_dir, "kenta_parts_detail.png"))


if __name__ == "__main__":
    main()
