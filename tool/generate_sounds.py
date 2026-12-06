#!/usr/bin/env python3
"""Generates NEON TOWER's sound effects into assets/sounds/.

Every effect is synthesized here from sine / triangle waves (standard
library only), so the sounds are original and free of third-party licences.
Deterministic: running it again produces identical files.

    python3 tool/generate_sounds.py
"""

import math
import os
import random
import struct
import wave

RATE = 44100
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "sounds")

# C major pentatonic, rising: the perfect-combo chime climbs these notes.
PERFECT_NOTES = [523.25, 587.33, 659.25, 783.99, 880.00]


def env(t, attack, decay):
    """Fast attack, exponential decay."""
    if t < attack:
        return t / attack
    return math.exp(-(t - attack) / decay)


def tone(freq, t):
    return math.sin(2 * math.pi * freq * t)


def triangle(phase):
    return 2 * abs(2 * (phase % 1) - 1) - 1


def render(duration, sample):
    return [sample(i / RATE) for i in range(int(duration * RATE))]


def finish(samples, peak=0.7):
    """Normalise to [peak] and fade the last 5 ms (no click)."""
    top = max(abs(s) for s in samples) or 1
    out = [s / top * peak for s in samples]
    fade = int(0.005 * RATE)
    for i in range(fade):
        out[-1 - i] *= i / fade
    return out


def write(name, samples):
    path = os.path.join(OUT, name)
    with wave.open(path, "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes(
            b"".join(struct.pack("<h", int(max(-1, min(1, s)) * 32767)) for s in samples)
        )
    print(f"{name}: {len(samples) / RATE * 1000:.0f} ms")


def tap():
    return render(0.07, lambda t: tone(1320, t) * env(t, 0.002, 0.018))


def drop():
    rng = random.Random(7)

    def sample(t):
        # Pitch falls from 180 Hz to 80 Hz: a soft "thunk", plus a little air.
        freq = 80 + 100 * math.exp(-t / 0.03)
        body = math.sin(2 * math.pi * freq * t)
        click = (rng.random() * 2 - 1) * math.exp(-t / 0.004) * 0.3
        return (body + click) * env(t, 0.002, 0.045)

    return render(0.14, sample)


def perfect(note):
    def sample(t):
        bell = tone(note, t) + 0.35 * tone(note * 2, t) + 0.15 * tone(note * 3, t)
        shimmer = 0.2 * tone(note * 1.5, t) * env(t, 0.01, 0.06)
        return (bell + shimmer) * env(t, 0.004, 0.09)

    return render(0.28, sample)


def regrow():
    phase = [0.0]

    def sample(t):
        freq = 400 * (3 ** (t / 0.3))  # 400 → 1200 Hz
        phase[0] += freq / RATE
        return triangle(phase[0]) * env(t, 0.01, 0.12)

    return render(0.32, sample)


def game_over():
    phase = [0.0]

    def sample(t):
        freq = 440 * (0.25 ** (t / 0.7))  # 440 → 110 Hz
        phase[0] += freq / RATE
        p = 2 * math.pi * phase[0]
        voice = math.sin(p) + 0.3 * math.sin(3 * p) + 0.15 * math.sin(5 * p)
        return voice * env(t, 0.01, 0.35)

    return render(0.75, sample)


def level_complete():
    notes = [523.25, 659.25, 783.99, 1046.50]  # C5 E5 G5 C6

    def sample(t):
        total = 0.0
        for i, note in enumerate(notes):
            start = i * 0.11
            if t >= start:
                local = t - start
                decay = 0.35 if i == len(notes) - 1 else 0.12
                total += (tone(note, local) + 0.3 * tone(note * 2, local)) * env(
                    local, 0.005, decay
                )
        return total

    return render(1.0, sample)


def main():
    os.makedirs(OUT, exist_ok=True)
    write("tap.wav", finish(tap(), 0.45))
    write("drop.wav", finish(drop(), 0.7))
    for i, note in enumerate(PERFECT_NOTES, start=1):
        write(f"perfect_{i}.wav", finish(perfect(note), 0.6))
    write("regrow.wav", finish(regrow(), 0.5))
    write("game_over.wav", finish(game_over(), 0.65))
    write("level_complete.wav", finish(level_complete(), 0.6))


if __name__ == "__main__":
    main()
