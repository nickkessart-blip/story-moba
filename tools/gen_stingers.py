#!/usr/bin/env python3
"""Стингеры победы и поражения для Story MOBA.

Только Python 3 + numpy и стандартный wave: без ffmpeg и сторонних сэмплов.
Все ноты синтезируются аддитивно, результат детерминирован (без random).
Запуск из любой папки: python tools/gen_stingers.py
"""

from __future__ import annotations

import math
import wave
from pathlib import Path

import numpy as np

SAMPLE_RATE = 44100
CHANNELS = 2
TARGET_PEAK = 0.82
OUT_DIR = Path(__file__).resolve().parents[1] / "assets" / "audio" / "music"


def midi_to_hz(note: int) -> float:
    """Частота ноты MIDI (69 = A4 = 440 Гц)."""
    return 440.0 * (2.0 ** ((note - 69) / 12.0))


def _add_note(
    buffer: np.ndarray,
    freq: float,
    start: float,
    duration: float,
    amp: float,
    pan: float,
    decay: float,
    attack: float,
    harmonics: tuple[float, ...],
) -> None:
    """Добавляет затухающую ноту с равномощным панорамированием."""
    first = int(round(start * SAMPLE_RATE))
    count = min(int(round(duration * SAMPLE_RATE)), buffer.shape[1] - first)
    if count <= 0:
        return
    t = np.arange(count, dtype=np.float64) / SAMPLE_RATE
    attack_env = np.clip(t / max(attack, 1e-4), 0.0, 1.0)
    env = attack_env * np.exp(-t * decay)

    waveform = np.zeros(count, dtype=np.float64)
    for index, level in enumerate(harmonics, start=1):
        if level == 0.0:
            continue
        waveform += level * np.sin(2.0 * math.pi * freq * index * t)
    waveform *= amp * env

    # Равномощная панорама: -1 слева, 0 по центру, +1 справа.
    angle = (pan + 1.0) * math.pi / 4.0
    buffer[0, first:first + count] += waveform * math.cos(angle)
    buffer[1, first:first + count] += waveform * math.sin(angle)


def _add_chord(
    buffer: np.ndarray,
    notes: tuple[int, ...],
    start: float,
    duration: float,
    amp: float,
    decay: float,
    attack: float,
    harmonics: tuple[float, ...],
) -> None:
    """Мягкий аккорд с небольшим разведением голосов по стерео."""
    spread = (-0.35, 0.0, 0.35, -0.15, 0.2)
    for index, note in enumerate(notes):
        _add_note(
            buffer,
            midi_to_hz(note),
            start + index * 0.012,
            duration,
            amp,
            spread[index % len(spread)],
            decay,
            attack,
            harmonics,
        )


def _ping_pong_echo(buffer: np.ndarray, delay: float, gain: float, taps: int = 4) -> None:
    """Простое стерео-эхо: даёт хвост без внешних плагинов."""
    source = buffer.copy()
    shift = int(round(delay * SAMPLE_RATE))
    if shift <= 0:
        return
    for tap in range(1, taps + 1):
        offset = shift * tap
        if offset >= buffer.shape[1]:
            break
        level = gain ** tap
        buffer[0, offset:] += source[1, :-offset] * level
        buffer[1, offset:] += source[0, :-offset] * level


def _fade_edges(buffer: np.ndarray, fade_in: float = 0.012, fade_out: float = 0.45) -> None:
    """Убирает щелчки на старте и в конце."""
    length = buffer.shape[1]
    fade_in_count = min(int(round(fade_in * SAMPLE_RATE)), length)
    if fade_in_count > 0:
        buffer[:, :fade_in_count] *= np.linspace(0.0, 1.0, fade_in_count)[None, :]

    fade_out_count = min(int(round(fade_out * SAMPLE_RATE)), length)
    if fade_out_count > 0:
        curve = 0.5 * (1.0 + np.cos(np.linspace(0.0, math.pi, fade_out_count)))
        buffer[:, -fade_out_count:] *= curve[None, :]


def _normalize(buffer: np.ndarray) -> float:
    peak = float(np.max(np.abs(buffer)))
    if peak > 0.0:
        buffer *= TARGET_PEAK / peak
    return TARGET_PEAK


def _write_wav(path: Path, buffer: np.ndarray) -> None:
    pcm = np.clip(np.round(buffer.T * 32767.0), -32768.0, 32767.0).astype("<i2")
    path.parent.mkdir(parents=True, exist_ok=True)
    with wave.open(str(path), "wb") as handle:
        handle.setnchannels(CHANNELS)
        handle.setsampwidth(2)
        handle.setframerate(SAMPLE_RATE)
        handle.writeframes(pcm.tobytes())


def make_victory() -> np.ndarray:
    """Мажорное восходящее арпеджио C-dur с тёплой подложкой."""
    duration = 4.2
    buffer = np.zeros((CHANNELS, int(round(duration * SAMPLE_RATE))), dtype=np.float64)

    bell = (1.0, 0.5, 0.25, 0.12, 0.06)
    pad = (1.0, 0.3, 0.14, 0.05)

    # Восходящее арпеджио: C5 - E5 - G5 - C6.
    for index, note in enumerate((72, 76, 79, 84)):
        _add_note(
            buffer,
            midi_to_hz(note),
            0.02 + index * 0.15,
            duration - 0.02 - index * 0.15,
            0.23,
            (-0.4, 0.3, -0.2, 0.4)[index],
            1.35,
            0.006,
            bell,
        )

    # Тёплая гармоническая подложка и низ.
    _add_chord(buffer, (60, 64, 67, 72), 0.18, 3.85, 0.075, 0.75, 0.08, pad)
    _add_note(buffer, midi_to_hz(48), 0.05, 4.0, 0.13, 0.0, 0.55, 0.03, pad)

    # Верхние искры в конце фразы.
    _add_note(buffer, midi_to_hz(86), 0.72, 2.6, 0.10, 0.45, 1.6, 0.005, bell)
    _add_note(buffer, midi_to_hz(91), 0.96, 2.2, 0.075, -0.45, 1.8, 0.005, bell)

    _ping_pong_echo(buffer, 0.19, 0.34, 4)
    _fade_edges(buffer, fade_in=0.015, fade_out=0.5)
    _normalize(buffer)
    return buffer


def make_defeat() -> np.ndarray:
    """Минорное нисходящее арпеджио a-moll с низким дроном."""
    duration = 4.6
    buffer = np.zeros((CHANNELS, int(round(duration * SAMPLE_RATE))), dtype=np.float64)

    dark_bell = (1.0, 0.32, 0.18, 0.08, 0.035)
    pad = (1.0, 0.28, 0.12, 0.04)

    # Нисходящее арпеджио: A4 - E4 - C4 - A3.
    for index, note in enumerate((69, 64, 60, 57)):
        _add_note(
            buffer,
            midi_to_hz(note),
            0.02 + index * 0.23,
            duration - 0.02 - index * 0.23,
            0.22,
            (0.35, -0.3, 0.2, -0.4)[index],
            1.05,
            0.012,
            dark_bell,
        )

    # Минорная подложка a-moll и низкий дрон.
    _add_chord(buffer, (57, 60, 64, 69), 0.55, 3.9, 0.07, 0.62, 0.18, pad)
    _add_note(buffer, midi_to_hz(45), 0.02, 4.55, 0.15, 0.0, 0.42, 0.05, pad)
    _add_note(buffer, midi_to_hz(52), 0.18, 4.3, 0.095, -0.1, 0.5, 0.06, pad)

    # Глубокий финальный удар-выдох.
    _add_note(buffer, midi_to_hz(33), 0.92, 3.4, 0.14, 0.0, 0.9, 0.02, pad)

    _ping_pong_echo(buffer, 0.24, 0.3, 4)
    _fade_edges(buffer, fade_in=0.015, fade_out=0.55)
    _normalize(buffer)
    return buffer


def main() -> None:
    tracks = {
        "victory.wav": make_victory(),
        "defeat.wav": make_defeat(),
    }
    for name, data in tracks.items():
        path = OUT_DIR / name
        _write_wav(path, data)
        peak = float(np.max(np.abs(data)))
        seconds = data.shape[1] / SAMPLE_RATE
        print(
            f"{path.name}: {seconds:.2f} c, {SAMPLE_RATE} Hz, 16 bit, stereo, "
            f"peak {peak:.3f}, {path.stat().st_size} bytes"
        )


if __name__ == "__main__":
    main()
