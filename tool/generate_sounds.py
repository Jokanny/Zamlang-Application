"""Synthesise the "correct answer" chime into assets/sounds/correct.wav.

It is generated here rather than downloaded so there is no licence to track.
(The wrong-answer buzzer, assets/sounds/wrong.mp3, is a supplied recording.)
Standard library only. Run from client/:

    python tool/generate_sounds.py
"""

from __future__ import annotations

import math
import struct
import wave
from pathlib import Path

RATE = 44100
OUT = Path(__file__).resolve().parent.parent / "assets" / "sounds"


def chime(freq: float, start: float, length: float, decay: float) -> list[tuple[float, float]]:
    """A bell-like note: a sine plus soft overtones, fast attack, exponential fade."""
    samples = []
    for i in range(int(length * RATE)):
        t = i / RATE
        attack = min(1.0, t / 0.004)
        env = attack * math.exp(-t / decay)
        tone = (math.sin(2 * math.pi * freq * t)
                + 0.35 * math.sin(2 * math.pi * freq * 2 * t)
                + 0.12 * math.sin(2 * math.pi * freq * 3.01 * t))
        samples.append((start + t, env * tone))
    return samples


def render(parts: list[list[tuple[float, float]]], length: float, peak: float) -> list[float]:
    out = [0.0] * int(length * RATE)
    for part in parts:
        for t, v in part:
            i = int(t * RATE)
            if i < len(out):
                out[i] += v
    top = max(abs(v) for v in out) or 1.0
    return [v / top * peak for v in out]


def ding() -> list[float]:
    # E6 then A6: a rising fourth sounds like "well done".
    return render([chime(1318.5, 0.0, 0.6, 0.16), chime(1760.0, 0.09, 0.7, 0.22)], length=0.8, peak=0.9)


def write(name: str, samples: list[float]) -> None:
    path = OUT / name
    with wave.open(str(path), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes(b"".join(struct.pack("<h", int(max(-1.0, min(1.0, v)) * 32767)) for v in samples))
    print(f"wrote {path} ({len(samples) / RATE:.2f}s)")


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    write("correct.wav", ding())
