#!/usr/bin/env python3
"""Gera os placeholders do momento assinatura (P1, CC0).

Complementa `tools/generate_audio_placeholders.py` sem alterar o gerador
original: reaproveita os helpers de WAV e grava apenas as três camadas novas.

    python3 tools/generate_signature_audio.py
    godot --headless --path . --import

As camadas são sintetizadas localmente, sem samples de terceiros. Formato PCM
mono, 22.050 Hz, 16 bits, igual ao restante dos placeholders.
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
    """Pressão não posicional: sub lento + harmônico + ar filtrado.

    Ataque de 0,25 s, corpo até 0,7 s e cauda longa. Não tem transiente forte,
    para não virar jumpscare; o corte de ambiência faz o trabalho de "buraco".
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
    """Metal se acomodando: corpo grave + ressonâncias, sem transiente forte."""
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


def signature_second_pulse(duration: float = 0.8) -> list[float]:
    """Pulso não posicional curto que confirma a segunda batida de costas."""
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
        "assets/audio/sfx/sfx_signature_second_beat_01.wav",
        signature_second_beat(),
    )
    write_wav(
        "assets/audio/sfx/sfx_signature_second_pulse_01.wav",
        signature_second_pulse(),
    )


if __name__ == "__main__":
    main()
