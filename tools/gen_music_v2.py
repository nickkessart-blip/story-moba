"""Процедурный саундтрек v2 для story-moba.

Атмосферный тёмный хип-хоп/трэп по мотивам настроения ATL (2014+): глубокий 808,
полутарный бит, разреженные колокола и пэды, винил и дождь. Мелодии оригинальные,
чужие треки не используются и не цитируются.
Запуск: python tools/gen_music_v2.py
"""
from __future__ import annotations

import math
import wave
from pathlib import Path

import numpy as np

SR = 22050
OUT = Path(__file__).resolve().parents[1] / "assets" / "audio" / "music_v2"


def midi(n: int) -> float:
    return 440.0 * 2.0 ** ((n - 69) / 12.0)


def _add(buf: np.ndarray, t0: float, sig: np.ndarray, gain: float = 1.0) -> None:
    i = int(t0 * SR)
    if i >= buf.shape[0]:
        return
    n = min(sig.shape[0], buf.shape[0] - i)
    buf[i:i + n] += sig[:n] * gain


def _env(n: int, a: float, r: float, curve: float = 2.0) -> np.ndarray:
    e = np.ones(n, dtype=np.float32)
    a_n = min(max(int(a * SR), 1), n)
    e[:a_n] *= np.linspace(0.0, 1.0, a_n, dtype=np.float32)
    r_n = min(max(int(r * SR), 1), n)
    e[n - r_n:] *= np.linspace(1.0, 0.0, r_n, dtype=np.float32) ** curve
    return e


def sub808(f: float, dur: float, amp: float, slide: float = 0.35) -> np.ndarray:
    n = max(int(dur * SR), 1)
    t = np.arange(n, dtype=np.float32) / SR
    freq = f * (1.0 + slide * np.exp(-9.0 * t))
    y = np.sin(2 * math.pi * np.cumsum(freq) / SR)
    y = np.tanh(y * 2.1)
    y *= _env(n, 0.004, 0.10, 1.8)
    return (y * amp).astype(np.float32)


def kick(amp: float) -> np.ndarray:
    n = int(0.20 * SR)
    t = np.arange(n, dtype=np.float32) / SR
    y = np.sin(2 * math.pi * (95.0 * np.exp(-24.0 * t) + 42.0) * t) * np.exp(-20.0 * t)
    click = np.random.default_rng(3).normal(0.0, 1.0, n) * np.exp(-90.0 * t) * 0.10
    return ((y + click) * amp).astype(np.float32)


def snare(amp: float) -> np.ndarray:
    n = int(0.24 * SR)
    t = np.arange(n, dtype=np.float32) / SR
    noise = np.random.default_rng(5).normal(0.0, 1.0, n)
    noise = np.diff(noise, prepend=0.0)
    body = np.sin(2 * math.pi * 185.0 * t) * 0.35
    return ((noise * 0.8 + body) * np.exp(-14.0 * t) * amp).astype(np.float32)


def hat(amp: float, decay: float = 55.0) -> np.ndarray:
    n = int(0.07 * SR)
    t = np.arange(n, dtype=np.float32) / SR
    noise = np.random.default_rng(9).normal(0.0, 1.0, n)
    noise = np.diff(noise, prepend=0.0)
    return (noise * np.exp(-decay * t) * amp).astype(np.float32)


def bell(f: float, dur: float, amp: float) -> np.ndarray:
    n = max(int(dur * SR), 1)
    t = np.arange(n, dtype=np.float32) / SR
    y = np.zeros(n, dtype=np.float32)
    for ratio, w, dec in ((1.0, 1.0, 1.5), (2.01, 0.4, 2.4), (3.98, 0.18, 3.6),
                          (6.8, 0.08, 5.0)):
        y += np.sin(2 * math.pi * f * ratio * t) * w * np.exp(-dec * t)
    return (y * amp).astype(np.float32)


def pluck(f: float, dur: float, amp: float) -> np.ndarray:
    n = max(int(dur * SR), 1)
    t = np.arange(n, dtype=np.float32) / SR
    y = np.zeros(n, dtype=np.float32)
    for k in range(1, 7):
        y += np.sin(2 * math.pi * f * k * t) / (k ** 1.7)
    return (y * np.exp(-6.5 * t) * amp).astype(np.float32)


def pad(f: float, dur: float, amp: float) -> np.ndarray:
    n = max(int(dur * SR), 1)
    t = np.arange(n, dtype=np.float32) / SR
    y = np.sin(2 * math.pi * f * t) + 0.7 * np.sin(2 * math.pi * f * 1.005 * t)
    y += 0.45 * np.sin(2 * math.pi * f * 0.997 * t)
    y += 0.22 * np.sin(2 * math.pi * f * 2.0 * t)
    return (y * _env(n, 0.9, 1.4, 1.6) * amp).astype(np.float32)


def build(cfg: dict) -> np.ndarray:
    rng = np.random.default_rng(cfg["seed"])
    spb = 60.0 / cfg["bpm"]
    bar = spb * 4.0
    bars = cfg["bars"]
    total = bar * bars
    buf = np.zeros(int(total * SR) + int(2.0 * SR), dtype=np.float32)

    prog = cfg["prog"]          # аккорды по 1 такту
    scale = cfg["scale"]        # midi-ноты для мелодии
    for b in range(bars):
        chord = prog[b % len(prog)]
        t0 = b * bar
        root = chord[0]

        # пэд на весь такт
        for note in chord[1:]:
            _add(buf, t0, pad(midi(note), bar * 1.02, cfg["pad_gain"]))
        _add(buf, t0, pad(midi(root + 12), bar, cfg["pad_gain"] * 0.5))

        # 808 + кик: полутарный рисунок
        _add(buf, t0, sub808(midi(root - 24), spb * 1.4, 0.34))
        if b % 4 == 3:
            _add(buf, t0 + spb * 2.5, sub808(midi(root - 17), spb * 0.9, 0.22, 0.15))
        _add(buf, t0, kick(0.34))
        if cfg["double_kick"] and b % 2 == 0:
            _add(buf, t0 + spb * 2.5, kick(0.18))

        # снейр на третью долю (half-time)
        _add(buf, t0 + spb * 2.0, snare(cfg["snare_gain"]))

        # хэты: восьмые + роллы
        for k in range(8):
            if cfg["hat_skip"] and k % 2 == 1:
                continue
            _add(buf, t0 + k * spb * 0.5, hat(0.060 if k % 2 == 0 else 0.038))
        if b % 4 == 1:
            for k in range(4):
                _add(buf, t0 + spb * 2.5 + k * spb * 0.125, hat(0.030, 70.0))

        # редкая мелодия: колокол/щипок через такт
        if b % cfg["melody_every"] == 0:
            note = scale[(b // cfg["melody_every"]) % len(scale)]
            _add(buf, t0 + spb * cfg["melody_offset"], bell(midi(note), 2.2, cfg["bell_gain"]))
        if cfg["pluck"] and b % 2 == 1:
            note = scale[(b + 2) % len(scale)]
            _add(buf, t0 + spb * 2.75, pluck(midi(note - 12), 0.8, 0.05))

    # атмосфера: винил + дождь/воздух
    n = buf.shape[0]
    vinyl = rng.normal(0.0, 1.0, n).astype(np.float32)
    vinyl = np.convolve(vinyl, np.ones(12, dtype=np.float32) / 12.0, mode="same")
    for _ in range(int(total * 2.2)):
        i = rng.integers(0, n)
        vinyl[i] += rng.uniform(-0.5, 0.5)
    buf += vinyl * cfg["vinyl"]

    rain = rng.normal(0.0, 1.0, n).astype(np.float32)
    rain = np.convolve(rain, np.ones(48, dtype=np.float32) / 48.0, mode="same")
    buf += rain * cfg["air"]

    # лёгкое эхо
    delay = int(SR * (0.32 if cfg["bpm"] < 130 else 0.25))
    buf[delay:] += buf[:-delay] * 0.16

    # сшивка лупа
    n_loop = int(total * SR)
    fade = int(SR * 0.75)
    out = buf[:n_loop].copy()
    tail = buf[n_loop:n_loop + fade]
    a = np.linspace(0.0, 1.0, fade, dtype=np.float32)
    out[:fade] = out[:fade] * a + tail[:fade] * (1.0 - a)

    # нормализация
    rms = float(np.sqrt(np.mean(out ** 2))) or 1.0
    out *= min(0.30 / rms, 1.5)
    peak = float(np.max(np.abs(out))) or 1.0
    if peak > 0.90:
        out *= 0.90 / peak
    return out


TRACKS = {
    # меню: медленно, меланхолично, без спешки
    "menu": dict(bpm=128, bars=12, seed=1, double_kick=False, snare_gain=0.20, hat_skip=False,
                 melody_every=3, melody_offset=1.0, bell_gain=0.11, pad_gain=0.032, pluck=False,
                 vinyl=0.010, air=0.010,
                 prog=[[45, 57, 60, 64], [41, 53, 57, 60], [38, 50, 53, 57], [40, 52, 55, 59]],
                 scale=[69, 72, 74, 76, 79, 76, 72]),
    "camp": dict(bpm=120, bars=12, seed=2, double_kick=False, snare_gain=0.16, hat_skip=False,
                 melody_every=4, melody_offset=2.0, bell_gain=0.09, pad_gain=0.036, pluck=True,
                 vinyl=0.012, air=0.014,
                 prog=[[48, 60, 63, 67], [43, 55, 59, 62], [45, 57, 60, 64], [41, 53, 56, 60]],
                 scale=[72, 75, 77, 79, 82, 79, 75]),
    "ruins": dict(bpm=108, bars=12, seed=3, double_kick=False, snare_gain=0.18, hat_skip=True,
                  melody_every=3, melody_offset=1.5, bell_gain=0.12, pad_gain=0.034, pluck=False,
                  vinyl=0.012, air=0.018,
                  prog=[[38, 50, 53, 57], [34, 46, 50, 53], [36, 48, 51, 55], [33, 45, 49, 52]],
                  scale=[74, 77, 79, 81, 84, 81, 79]),
    "battle_forest": dict(bpm=144, bars=12, seed=4, double_kick=True, snare_gain=0.24, hat_skip=False,
                          melody_every=3, melody_offset=0.5, bell_gain=0.09, pad_gain=0.028, pluck=True,
                          vinyl=0.008, air=0.009,
                          prog=[[38, 50, 53, 57], [34, 46, 50, 53], [41, 53, 57, 60], [36, 48, 52, 55]],
                          scale=[74, 77, 79, 81, 86, 81, 79]),
    "battle_stone": dict(bpm=138, bars=12, seed=5, double_kick=True, snare_gain=0.26, hat_skip=False,
                         melody_every=4, melody_offset=1.0, bell_gain=0.07, pad_gain=0.030, pluck=False,
                         vinyl=0.007, air=0.008,
                         prog=[[40, 52, 55, 59], [36, 48, 52, 55], [43, 55, 59, 62], [38, 50, 53, 57]],
                         scale=[71, 74, 76, 79, 83, 79, 76]),
    "battle_swamp": dict(bpm=132, bars=12, seed=6, double_kick=False, snare_gain=0.22, hat_skip=False,
                         melody_every=3, melody_offset=2.0, bell_gain=0.10, pad_gain=0.032, pluck=True,
                         vinyl=0.011, air=0.016,
                         prog=[[36, 48, 51, 55], [32, 44, 48, 51], [39, 51, 54, 58], [34, 46, 50, 53]],
                         scale=[72, 75, 77, 80, 84, 80, 77]),
    "battle_ice": dict(bpm=146, bars=12, seed=7, double_kick=True, snare_gain=0.22, hat_skip=False,
                       melody_every=2, melody_offset=1.5, bell_gain=0.11, pad_gain=0.028, pluck=False,
                       vinyl=0.008, air=0.010,
                       prog=[[42, 54, 57, 61], [38, 50, 54, 57], [45, 57, 61, 64], [40, 52, 56, 59]],
                       scale=[78, 81, 83, 85, 88, 85, 83]),
    "boss": dict(bpm=150, bars=12, seed=8, double_kick=True, snare_gain=0.30, hat_skip=False,
                 melody_every=2, melody_offset=0.5, bell_gain=0.08, pad_gain=0.030, pluck=False,
                 vinyl=0.006, air=0.007,
                 prog=[[38, 50, 53, 57], [38, 50, 53, 57], [34, 46, 50, 53], [36, 48, 52, 55]],
                 scale=[74, 77, 80, 82, 86, 82, 80]),
    "ritual": dict(bpm=118, bars=12, seed=9, double_kick=False, snare_gain=0.14, hat_skip=True,
                   melody_every=4, melody_offset=2.5, bell_gain=0.13, pad_gain=0.038, pluck=False,
                   vinyl=0.014, air=0.020,
                   prog=[[33, 45, 48, 52], [33, 45, 48, 52], [31, 43, 46, 50], [34, 46, 50, 53]],
                   scale=[69, 72, 74, 76, 81, 76, 74]),
}


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    for name, cfg in TRACKS.items():
        data = build(cfg)
        path = OUT / f"{name}.wav"
        pcm = np.clip(data, -1.0, 1.0)
        with wave.open(str(path), "w") as w:
            w.setnchannels(1)
            w.setsampwidth(2)
            w.setframerate(SR)
            w.writeframes((pcm * 32767.0).astype("<i2").tobytes())
        print(f"wrote {path}  {data.shape[0] / SR:.1f}s  bpm={cfg['bpm']}")


if __name__ == "__main__":
    main()
