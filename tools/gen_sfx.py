"""Генератор коротких SFX для story-moba. Оригинальные, без лицензий.
Запуск: python tools/gen_sfx.py
"""
import math
import os
import random
import struct
import wave

SR = 22050
OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "audio", "sfx")


def write_wav(name, samples):
    os.makedirs(OUT, exist_ok=True)
    path = os.path.join(OUT, name + ".wav")
    with wave.open(path, "w") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        frames = bytearray()
        for s in samples:
            v = max(-1.0, min(1.0, s))
            frames += struct.pack("<h", int(v * 32767))
        w.writeframes(bytes(frames))
    print(path)


def env(t, dur, power=2.0):
    return max(0.0, 1.0 - t / dur) ** power


def tone(freq, t):
    return math.sin(2.0 * math.pi * freq * t)


def click():
    dur = 0.05
    n = int(SR * dur)
    return [0.35 * tone(1500, i / SR) * env(i / SR, dur, 3.0) for i in range(n)]


def hit():
    dur = 0.12
    n = int(SR * dur)
    random.seed(3)
    out = []
    for i in range(n):
        t = i / SR
        noise = random.uniform(-1.0, 1.0) * 0.45 * env(t, dur, 2.0)
        thump = 0.6 * tone(150, t) * env(t, dur, 3.0)
        out.append(noise + thump)
    return out


def cast():
    dur = 0.22
    n = int(SR * dur)
    out = []
    phase = 0.0
    for i in range(n):
        t = i / SR
        freq = 320.0 + 1600.0 * (t / dur)
        phase += 2.0 * math.pi * freq / SR
        out.append(0.3 * math.sin(phase) * env(t, dur, 1.4))
    return out


def death():
    dur = 0.45
    n = int(SR * dur)
    random.seed(7)
    out = []
    phase = 0.0
    for i in range(n):
        t = i / SR
        freq = 380.0 * math.exp(-2.2 * t) + 70.0
        phase += 2.0 * math.pi * freq / SR
        noise = random.uniform(-1.0, 1.0) * 0.12 * env(t, dur, 2.0)
        out.append(0.4 * math.sin(phase) * env(t, dur, 1.2) + noise)
    return out


def level():
    dur = 0.28
    n = int(SR * dur)
    out = []
    for i in range(n):
        t = i / SR
        freq = 660.0 if t < dur * 0.45 else 990.0
        out.append(0.28 * tone(freq, t) * env(t, dur, 1.1))
    return out


def heal():
    dur = 0.3
    n = int(SR * dur)
    out = []
    phase = 0.0
    for i in range(n):
        t = i / SR
        freq = 480.0 + 260.0 * (t / dur)
        phase += 2.0 * math.pi * freq / SR
        out.append(0.25 * math.sin(phase) * env(t, dur, 1.3))
    return out


write_wav("click", click())
write_wav("hit", hit())
write_wav("cast", cast())
write_wav("death", death())
write_wav("level", level())
write_wav("heal", heal())
