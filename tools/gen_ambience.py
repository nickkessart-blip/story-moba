"""Зацикленный эмбиент для story-moba: ветер и костёр.

Только numpy + stdlib wave, без сэмплов и ffmpeg.
Запуск: python tools/gen_ambience.py
"""
from __future__ import annotations

import math
import wave
from pathlib import Path

import numpy as np

SR = 22050
DUR = 12.0
FADE = 0.35
OUT = Path(__file__).resolve().parents[1] / "assets" / "audio" / "ambience"


def _loopify(x: np.ndarray, fade: int) -> np.ndarray:
    """Сшивает хвост с началом, чтобы петля не щёлкала."""
    n = x.shape[0] - fade
    for i in range(fade):
        a = i / float(fade)
        x[i] = x[i] * a + x[n + i] * (1.0 - a)
    return x[:n]


def _wind(seed: int, cutoff: float, gain: float) -> np.ndarray:
    rng = np.random.default_rng(seed)
    n = int(SR * (DUR + FADE))
    noise = rng.normal(0.0, 1.0, n)
    spec = np.fft.rfft(noise)
    freqs = np.fft.rfftfreq(n, 1.0 / SR)
    spec *= 1.0 / (1.0 + (freqs / cutoff) ** 2)
    x = np.fft.irfft(spec, n)
    x /= max(float(np.max(np.abs(x))), 1e-9)
    t = np.arange(n) / SR
    mod = 0.62 + 0.24 * np.sin(2.0 * math.pi * 0.07 * t + 0.4)
    mod += 0.14 * np.sin(2.0 * math.pi * 0.13 * t + 1.3)
    x = x * mod * gain
    return _loopify(x, int(SR * FADE))


def _fire(seed: int, gain: float) -> np.ndarray:
    rng = np.random.default_rng(seed)
    n = int(SR * (DUR + FADE))
    t = np.arange(n) / SR
    base = rng.normal(0.0, 1.0, n)
    spec = np.fft.rfft(base)
    freqs = np.fft.rfftfreq(n, 1.0 / SR)
    spec *= 1.0 / (1.0 + (freqs / 900.0) ** 2)
    x = np.fft.irfft(spec, n)
    x /= max(float(np.max(np.abs(x))), 1e-9)
    x *= 0.22

    # Треск: короткие шумовые всплески с быстрым затуханием.
    crackle = np.zeros(n)
    count = int(DUR * 7)
    for _ in range(count):
        start = int(rng.uniform(0.0, DUR) * SR)
        length = int(rng.uniform(0.012, 0.05) * SR)
        if start + length >= n:
            continue
        env = np.exp(-np.arange(length) / (length * 0.22))
        crackle[start:start + length] += rng.normal(0.0, 1.0, length) * env * rng.uniform(0.15, 0.5)
    x += crackle * 0.5
    x *= 0.7 + 0.3 * np.sin(2.0 * math.pi * 0.05 * t)
    x *= gain
    return _loopify(x, int(SR * FADE))


def _write(name: str, data: np.ndarray) -> None:
    peak = float(np.max(np.abs(data)))
    if peak > 0.0:
        data = data * (0.5 / peak)
    pcm = np.clip(np.round(data * 32767.0), -32768.0, 32767.0).astype("<i2")
    OUT.mkdir(parents=True, exist_ok=True)
    path = OUT / f"{name}.wav"
    with wave.open(str(path), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(pcm.tobytes())
    print(path, f"{len(data) / SR:.2f} s, peak 0.5")


if __name__ == "__main__":
    _write("wind", _wind(101, 320.0, 0.8))
    _write("fire", _fire(202, 0.8))
