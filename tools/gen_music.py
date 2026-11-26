"""Генератор боевого музыкального лупа. Оригинальный, без лицензий.
Запуск: python tools/gen_music.py
"""
import math
import os
import random
import struct
import wave

SR = 22050
DUR = 8.0
OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "audio", "music")


def main():
    n = int(SR * DUR)
    buf = [0.0] * n

    def add(t, value):
        idx = int(t * SR)
        if 0 <= idx < n:
            buf[idx] += value

    random.seed(11)

    # Kick каждые 0.5 с
    for beat in range(16):
        t0 = beat * 0.5
        for i in range(int(SR * 0.12)):
            t = i / SR
            add(t0 + t, 0.45 * math.sin(2 * math.pi * (70 - 30 * t) * t) * math.exp(-18 * t))

    # Hat каждые 0.25 с
    for step in range(32):
        t0 = step * 0.25
        if step % 2 == 0:
            continue
        for i in range(int(SR * 0.04)):
            add(t0 + i / SR, random.uniform(-1, 1) * 0.08 * math.exp(-60 * i / SR))

    # Басовая линия
    notes = [55.0, 55.0, 65.41, 49.0]
    for bar in range(4):
        f = notes[bar]
        t0 = bar * 2.0
        for i in range(int(SR * 1.8)):
            t = i / SR
            env = min(1.0, t * 8) * max(0.0, 1.0 - t / 1.8)
            add(t0 + t, 0.18 * math.sin(2 * math.pi * f * t) * env)

    # Пад-аккорд
    chords = [(220.0, 261.63, 329.63), (196.0, 246.94, 293.66)]
    for bar in range(2):
        t0 = bar * 4.0
        for f in chords[bar]:
            for i in range(int(SR * 3.8)):
                t = i / SR
                env = min(1.0, t * 2) * max(0.0, 1.0 - t / 3.8)
                add(t0 + t, 0.05 * math.sin(2 * math.pi * f * t) * env)

    peak = max(abs(x) for x in buf) or 1.0
    scale = 0.7 / peak
    os.makedirs(OUT, exist_ok=True)
    path = os.path.join(OUT, "battle.wav")
    with wave.open(path, "w") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        frames = bytearray()
        for x in buf:
            v = max(-1.0, min(1.0, x * scale))
            frames += struct.pack("<h", int(v * 32767))
        w.writeframes(bytes(frames))
    print(path)


if __name__ == "__main__":
    main()
