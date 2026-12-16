#!/usr/bin/env python3
"""Generates the signature-moment placeholders (P1/P2, CC0).

Complements `tools/generate_audio_placeholders.py` without modifying the
original generator: reuses the WAV helpers and writes the new layers.

    python3 tools/generate_signature_audio.py
    godot --headless --path . --import

The layers are synthesized locally, with no third-party samples. PCM format:
mono, 22,050 Hz, 16-bit, matching the rest of the placeholders.

Layers: pressure (L1), distant door (L2), electrical failure (L3), second beat
(L5), confirmation pulse, and item pickup as evidence.
"""

from __future__ import annotations

import math
import random

from generate_audio_placeholders import (
    SAMPLE_RATE,
    TAU,
    apply_fade,
    normalize,
    write_wav,
)


def signature_pressure(duration: float = 2.8) -> list[float]:
    """Non-positional pressure: slow sub + harmonic + filtered air.

    Attack of 0.25 s, body up to 0.7 s, and a long tail. It has no strong
    transient, so it does not become a jumpscare; the ambience cutoff does the
    "hole" work.
    """
    count = int(duration * SAMPLE_RATE)
    rng = random.Random(901)
    phase = 0.0
    filtered_noise = 0.0
    samples: list[float] = []

    for index in range(count):
        time = index / SAMPLE_RATE
        attack = min(1.0, time / 0.25)

        if time < 0.7:
            body = 0.55 + 0.45 * (time / 0.7)
        else:
            body = math.exp(-(time - 0.7) * 1.15)

        frequency = 42.0 - 8.0 * min(1.0, time / duration)
        phase += TAU * frequency / SAMPLE_RATE
        sub = math.sin(phase) + 0.28 * math.sin(phase * 2.0 + 0.3)

        noise = rng.uniform(-1.0, 1.0)
        filtered_noise += 0.02 * (noise - filtered_noise)
        air = 0.10 * filtered_noise
        samples.append(attack * body * (0.80 * sub + air))

    return apply_fade(normalize(samples, 0.50), 0.02, 0.35)


def signature_second_beat(duration: float = 1.6) -> list[float]:
    """Metal settling: low body + resonances, with no strong transient."""
    count = int(duration * SAMPLE_RATE)
    rng = random.Random(911)
    filtered_noise = 0.0
    modes = [
        (92.0, 0.55, 2.4, 0.0),
        (117.0, 0.28, 2.0, 0.7),
        (317.0, 0.18, 4.0, 1.3),
        (523.0, 0.12, 5.5, 2.1),
        (761.0, 0.08, 7.0, 2.8),
    ]
    samples: list[float] = []

    for index in range(count):
        time = index / SAMPLE_RATE
        attack = min(1.0, time / 0.035)
        value = 0.0

        for frequency, amplitude, decay, phase in modes:
            envelope = math.exp(-time * decay)
            value += amplitude * envelope * math.sin(
                TAU * frequency * time + phase
            )

        noise = rng.uniform(-1.0, 1.0)
        filtered_noise += 0.08 * (noise - filtered_noise)
        value += 0.18 * filtered_noise * math.exp(-time * 3.0)
        value += 0.22 * math.sin(TAU * 74.0 * time) * math.exp(-time * 1.8)
        samples.append(attack * value)

    return apply_fade(normalize(samples, 0.40), 0.01, 0.30)


def signature_distant_door(duration: float = 2.6) -> list[float]:
    """L2 — heavy door moving in the distance.

    Filtered low end, slow attack, and long tail. No bright transient: the sound
    must feel distant even with the listener in the corridor. The slight
    amplitude modulation suggests the door dragging, without turning into a
    movie creak.
    """
    count = int(duration * SAMPLE_RATE)
    rng = random.Random(921)
    filtered_noise = 0.0
    modes = [
        (41.0, 0.50, 1.10, 0.2),
        (53.0, 0.30, 1.30, 1.1),
        (67.0, 0.18, 1.80, 2.0),
        (89.0, 0.10, 2.60, 0.7),
        # Subtle midrange: gives presence on laptops/TVs without a bright creak.
        (145.0, 0.14, 2.20, 0.4),
        (217.0, 0.09, 3.00, 1.6),
        (330.0, 0.05, 3.80, 2.4),
    ]
    samples: list[float] = []

    for index in range(count):
        time = index / SAMPLE_RATE
        attack = min(1.0, time / 0.45)
        swell = math.sin(math.pi * (time / duration) ** 0.7) ** 0.8
        creak = 0.86 + 0.14 * math.sin(TAU * 3.1 * time)
        value = 0.0

        for frequency, amplitude, decay, phase in modes:
            drop = 1.0 - 0.03 * min(1.0, time / duration)
            value += (
                amplitude
                * math.exp(-time * decay)
                * math.sin(TAU * frequency * drop * time + phase)
            )

        noise = rng.uniform(-1.0, 1.0)
        filtered_noise += 0.018 * (noise - filtered_noise)
        value += 0.35 * filtered_noise
        samples.append(attack * swell * creak * value)

    return apply_fade(normalize(samples, 0.55), 0.06, 0.50)


def signature_light_failure(duration: float = 1.5) -> list[float]:
    """L3 — electrical failure: 60 Hz hum, clicks, and a final pop.

    The irregular flicker avoids a constant synthetic buzz. The clicks and the
    pop give reading points for players who do not see the light flicker.
    """
    count = int(duration * SAMPLE_RATE)
    rng = random.Random(931)
    click_times = [0.02, 0.16, 0.37, 0.62, 0.94]
    pop_time = 1.08
    samples: list[float] = []

    for index in range(count):
        time = index / SAMPLE_RATE
        # Irregular gate in ~28 ms segments: the buzz fails like an old ballast.
        segment = int(time * 36.0)
        gate_rng = random.Random(931 + segment * 7)
        gate = 1.0 if gate_rng.random() > 0.35 else 0.15

        buzz = (
            math.sin(TAU * 60.0 * time)
            + 0.45 * math.sin(TAU * 120.0 * time + 0.4)
            + 0.20 * math.sin(TAU * 180.0 * time + 1.0)
        )
        envelope = 1.0 if time < pop_time else math.exp(-(time - pop_time) * 18.0)
        value = 0.35 * buzz * gate * envelope

        for click in click_times:
            delta = time - click

            if 0.0 <= delta < 0.06:
                value += 0.50 * math.exp(-delta * 90.0) * math.sin(
                    TAU * 2_100.0 * delta
                )
                value += 0.30 * math.exp(-delta * 120.0) * rng.uniform(-1.0, 1.0)

        delta = time - pop_time

        if 0.0 <= delta < 0.12:
            value += 0.70 * math.exp(-delta * 55.0) * math.sin(
                TAU * 140.0 * delta
            )
            value += 0.40 * math.exp(-delta * 80.0) * rng.uniform(-1.0, 1.0)

        samples.append(value)

    return apply_fade(normalize(samples, 0.55), 0.005, 0.20)


def item_evidence(duration: float = 0.95) -> list[float]:
    """Item pickup as evidence: paper/plastic and a tape click.

    Replaces the generic chime with a diegetic, subtle sound. Does not use
    musical notes, so it does not compete with the signature moment.
    """
    count = int(duration * SAMPLE_RATE)
    rng = random.Random(941)
    samples = [0.0] * count
    low = 0.0
    high = 0.0

    for index in range(count):
        time = index / SAMPLE_RATE
        noise = rng.uniform(-1.0, 1.0)
        high += 0.45 * (noise - high)
        low += 0.08 * (noise - low)
        envelope = 0.0

        for start, length, amplitude in [
            (0.00, 0.22, 0.55),
            (0.26, 0.30, 0.85),
            (0.62, 0.20, 0.45),
        ]:
            delta = time - start

            if 0.0 <= delta < length:
                envelope += (
                    amplitude
                    * math.sin(math.pi * delta / length) ** 1.5
                )

        samples[index] = envelope * (0.72 * (high - low) + 0.12 * low)

    # Dry tape-deck click, with no metallic shimmer.
    for start in (0.10, 0.55):
        start_index = int(start * SAMPLE_RATE)

        for index in range(start_index, min(count, start_index + int(0.05 * SAMPLE_RATE))):
            delta = index / SAMPLE_RATE - start
            samples[index] += 0.45 * math.exp(-delta * 120.0) * math.sin(
                TAU * 1_500.0 * delta
            )
            samples[index] += 0.22 * math.exp(-delta * 200.0) * rng.uniform(-1.0, 1.0)

    return apply_fade(normalize(samples, 0.35), 0.01, 0.08)


def signature_second_pulse(duration: float = 0.8) -> list[float]:
    """Short non-positional pulse that confirms the second off-screen beat."""
    count = int(duration * SAMPLE_RATE)
    phase = 0.0
    samples: list[float] = []

    for index in range(count):
        time = index / SAMPLE_RATE
        attack = min(1.0, time / 0.06)
        release = (1.0 - time / duration) ** 2.0
        phase += TAU * 38.0 / SAMPLE_RATE
        value = math.sin(phase) + 0.25 * math.sin(phase * 2.0)
        samples.append(attack * release * value)

    return apply_fade(normalize(samples, 0.28), 0.01, 0.15)


def main() -> None:
    write_wav(
        "assets/audio/sfx/sfx_signature_pressure_01.wav",
        signature_pressure(),
    )
    write_wav(
        "assets/audio/sfx/sfx_signature_distant_door_01.wav",
        signature_distant_door(),
    )
    write_wav(
        "assets/audio/sfx/sfx_signature_light_failure_01.wav",
        signature_light_failure(),
    )
    write_wav(
        "assets/audio/sfx/sfx_item_evidence_01.wav",
        item_evidence(),
    )
    write_wav(
        "assets/audio/sfx/sfx_signature_second_beat_01.wav",
        signature_second_beat(),
    )
    write_wav(
        "assets/audio/sfx/sfx_signature_second_pulse_01.wav",
        signature_second_pulse(),
    )


if __name__ == "__main__":
    main()
