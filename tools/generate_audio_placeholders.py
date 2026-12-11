#!/usr/bin/env python3
"""Gera os WAVs placeholder do template de horror (CC0).

Os arquivos são sintetizados localmente, sem samples de terceiros. Rode com:

    python3 tools/generate_audio_placeholders.py

A saída fica em assets/audio/. Os loops de música e ambiente usam frequências
com ciclos inteiros no período (ou crossfade circular) para emendar sem clique;
o loop em si é configurado no arquivo .import do Godot.

Formato: PCM mono, 22.050 Hz, 16 bits.
"""

from __future__ import annotations

import math
import random
import struct
import wave
from pathlib import Path

SAMPLE_RATE = 22_050
ROOT = Path(__file__).resolve().parents[1]
TAU = 2.0 * math.pi


def write_wav(relative_path: str, samples: list[float]) -> None:
    """Grava uma lista de amostras em WAV PCM 16 bits mono e imprime a duração."""
    path = ROOT / relative_path
    path.parent.mkdir(parents=True, exist_ok=True)

    pcm = bytearray()
    for sample in samples:
        clamped = max(-1.0, min(1.0, sample))
        pcm += struct.pack("<h", int(round(clamped * 32_767)))

    with wave.open(str(path), "wb") as wav_file:
        wav_file.setnchannels(1)
        wav_file.setsampwidth(2)
        wav_file.setframerate(SAMPLE_RATE)
        wav_file.writeframes(bytes(pcm))

    duration = len(samples) / SAMPLE_RATE
    print(f"{path.relative_to(ROOT)}: {duration:.2f}s")


def normalize(samples: list[float], peak: float) -> list[float]:
    """Escala o sinal para o pico desejado, evitando clipping e mantendo timbre."""
    max_abs = max((abs(sample) for sample in samples), default=0.0)

    if max_abs <= 1e-9:
        return samples

    scale = peak / max_abs
    return [sample * scale for sample in samples]


def apply_fade(
    samples: list[float],
    fade_in: float = 0.01,
    fade_out: float = 0.02,
) -> list[float]:
    """Aplica fades suaves para one-shots não começarem/terminarem com degrau."""
    count = len(samples)
    fade_in_samples = min(count, max(1, int(fade_in * SAMPLE_RATE)))
    fade_out_samples = min(count, max(1, int(fade_out * SAMPLE_RATE)))

    for index in range(fade_in_samples):
        curve = math.sin(0.5 * math.pi * index / fade_in_samples)
        samples[index] *= curve

    for index in range(1, fade_out_samples + 1):
        curve = math.sin(0.5 * math.pi * index / fade_out_samples)
        samples[-index] *= curve

    return samples


def loop_pad(
    duration: float,
    frequencies: list[float],
    amplitude: float,
    lfo_hz: float,
) -> list[float]:
    """Pad contínuo; todas as frequências e o LFO fecham ciclos no período."""
    samples: list[float] = []
    count = int(duration * SAMPLE_RATE)

    for index in range(count):
        time = index / SAMPLE_RATE
        lfo = 0.68 + 0.32 * math.sin(TAU * lfo_hz * time)
        value = 0.0

        for order, frequency in enumerate(frequencies):
            phase = order * 0.7
            value += math.sin(TAU * frequency * time + phase)

        samples.append(amplitude * lfo * value / len(frequencies))

    return samples


def swept_tone(
    duration: float,
    start_hz: float,
    end_hz: float,
    amplitude: float,
    decay_power: float = 1.4,
) -> list[float]:
    samples: list[float] = []
    count = int(duration * SAMPLE_RATE)
    phase = 0.0

    for index in range(count):
        time = index / SAMPLE_RATE
        ratio = time / duration
        frequency = start_hz * ((end_hz / start_hz) ** ratio)
        phase += TAU * frequency / SAMPLE_RATE
        envelope = (1.0 - ratio) ** decay_power
        attack = min(1.0, time / 0.01)
        samples.append(amplitude * envelope * attack * math.sin(phase))

    return samples


def ending_chord(duration: float) -> list[float]:
    frequencies = [130.81, 164.81, 196.00, 261.63]
    samples: list[float] = []
    count = int(duration * SAMPLE_RATE)

    for index in range(count):
        time = index / SAMPLE_RATE
        ratio = time / duration
        attack = min(1.0, time / 0.6)
        release = (1.0 - ratio) ** 1.2
        value = 0.0

        for order, frequency in enumerate(frequencies):
            drift = 1.0 + 0.002 * math.sin(TAU * 0.15 * time + order)
            value += math.sin(TAU * frequency * drift * time + order * 0.4)

        samples.append(0.22 * attack * release * value / len(frequencies))

    return samples


def ui_confirm() -> list[float]:
    first = swept_tone(0.045, 880.0, 880.0, 0.36, decay_power=1.2)
    second = swept_tone(0.085, 1_320.0, 1_320.0, 0.32, decay_power=1.6)

    return first + second


def ui_cancel() -> list[float]:
    return swept_tone(0.16, 440.0, 300.0, 0.34, decay_power=1.3)


def footstep() -> list[float]:
    """Batida curta: ruído filtrado + thump grave, com decaimento rápido."""
    return footstep_variant(seed=7, duration=0.14, thump_hz=72.0, decay=34.0)


def footstep_variant(
    seed: int,
    duration: float,
    thump_hz: float,
    decay: float,
    amplitude: float = 0.9,
    lowpass: float = 0.18,
    noise_mix: float = 0.55,
) -> list[float]:
    """Variação de passo para round-robin; seeds diferentes evitam repetição."""
    count = int(duration * SAMPLE_RATE)
    rng = random.Random(seed)
    filtered_noise = 0.0
    samples: list[float] = []

    for index in range(count):
        time = index / SAMPLE_RATE
        noise = rng.uniform(-1.0, 1.0)
        filtered_noise += lowpass * (noise - filtered_noise)
        thump = math.sin(TAU * thump_hz * time)
        envelope = math.exp(-time * decay)
        attack = min(1.0, time / 0.004)
        value = (noise_mix * filtered_noise + (1.0 - noise_mix) * thump)
        samples.append(amplitude * value * envelope * attack)

    return apply_fade(samples, 0.003, 0.02)


def interaction_focus() -> list[float]:
    """Tick curtíssimo e discreto para mudança de foco de interação."""
    duration = 0.075
    count = int(duration * SAMPLE_RATE)
    rng = random.Random(21)
    filtered_noise = 0.0
    samples: list[float] = []

    for index in range(count):
        time = index / SAMPLE_RATE
        noise = rng.uniform(-1.0, 1.0)
        filtered_noise += 0.35 * (noise - filtered_noise)
        envelope = math.exp(-time * 70.0)
        attack = min(1.0, time / 0.002)
        blip = math.sin(TAU * 1_180.0 * time)
        samples.append(0.55 * (0.65 * filtered_noise + 0.35 * blip) * envelope * attack)

    return apply_fade(samples, 0.002, 0.01)


def item_pickup() -> list[float]:
    """Chime curto de coleta com duas notas ascendentes e brilho de ruído."""
    duration = 0.6
    count = int(duration * SAMPLE_RATE)
    rng = random.Random(33)
    notes = [(0.0, 880.0, 0.55), (0.12, 1_318.51, 0.45)]
    samples = [0.0] * count

    for start, frequency, amplitude in notes:
        start_index = int(start * SAMPLE_RATE)

        for index in range(start_index, count):
            time = (index - start_index) / SAMPLE_RATE
            attack = min(1.0, time / 0.006)
            envelope = math.exp(-time * 7.0) * attack

            if envelope < 1e-4:
                continue

            value = math.sin(TAU * frequency * time)
            value += 0.35 * math.sin(TAU * frequency * 2.01 * time)
            value += 0.18 * math.sin(TAU * frequency * 3.03 * time)
            samples[index] += amplitude * envelope * value / 1.53

    # Pequeno "sparkle" de ruído no ataque para dar textura de vidro/metal.
    for index in range(min(count, int(0.12 * SAMPLE_RATE))):
        time = index / SAMPLE_RATE
        sparkle = rng.uniform(-1.0, 1.0) * math.exp(-time * 55.0) * 0.08
        samples[index] += sparkle

    return apply_fade(normalize(samples, 0.82), 0.004, 0.05)


def gate_transition() -> list[float]:
    """Porta pesada: deslize metálico que abre e baque curto que fecha atrás."""
    duration = 1.25
    count = int(duration * SAMPLE_RATE)
    rng = random.Random(51)
    filtered_noise = 0.0
    phase = 0.0
    samples: list[float] = []

    for index in range(count):
        time = index / SAMPLE_RATE
        noise = rng.uniform(-1.0, 1.0)
        cutoff = 0.05 + 0.30 * min(1.0, time / 0.55)
        filtered_noise += cutoff * (noise - filtered_noise)

        # Deslize: ruído filtrado com envelope que abre e fecha.
        slide_env = math.sin(math.pi * min(1.0, time / 0.8)) ** 1.4
        value = 0.55 * filtered_noise * slide_env

        # Corpo mecânico grave com leve queda de altura.
        frequency = 96.0 - 28.0 * min(1.0, time / 0.8)
        phase += TAU * frequency / SAMPLE_RATE
        value += 0.28 * slide_env * math.sin(phase)
        value += 0.10 * slide_env * math.sin(phase * 2.0)

        # Baque de fechamento a partir de 0,86 s.
        if time > 0.86:
            thump_time = time - 0.86
            thump_env = math.exp(-thump_time * 18.0)
            value += 0.65 * thump_env * math.sin(TAU * 68.0 * thump_time)
            value += 0.35 * thump_env * filtered_noise

        samples.append(value)

    return apply_fade(normalize(samples, 0.9), 0.01, 0.08)


def death_stinger() -> list[float]:
    """Stinger de morte: queda grave, cluster dissonante e sopro de ruído."""
    duration = 1.8
    count = int(duration * SAMPLE_RATE)
    rng = random.Random(77)
    sweep = swept_tone(duration, 220.0, 38.0, 0.7, decay_power=1.0)
    samples = [0.0] * count
    filtered_noise = 0.0

    for index in range(count):
        time = index / SAMPLE_RATE
        ratio = time / duration
        release = (1.0 - ratio) ** 1.1
        cluster = (
            math.sin(TAU * 110.0 * time)
            + 0.7 * math.sin(TAU * 116.5 * time + 0.4)
            + 0.5 * math.sin(TAU * 155.5 * time + 1.1)
        )
        tremolo = 0.65 + 0.35 * math.sin(TAU * 5.5 * time)
        noise = rng.uniform(-1.0, 1.0)
        filtered_noise += 0.12 * (noise - filtered_noise)
        noise_env = math.exp(-time * 2.2) * min(1.0, time / 0.02)
        samples[index] = (
            sweep[index]
            + 0.22 * cluster * release * tremolo
            + 0.18 * filtered_noise * noise_env
        )

    return apply_fade(normalize(samples, 0.92), 0.01, 0.15)


def ending_stinger() -> list[float]:
    """Stinger de ending: acorde que sobe com brilho alto e release longo."""
    duration = 2.4
    count = int(duration * SAMPLE_RATE)
    chord = ending_chord(duration)
    samples = [0.0] * count
    shimmer_freqs = [523.25, 783.99, 1_046.5, 1_318.51]

    for index in range(count):
        time = index / SAMPLE_RATE
        ratio = time / duration
        attack = min(1.0, time / 0.9)
        release = (1.0 - ratio) ** 1.4
        shimmer = 0.0

        for order, frequency in enumerate(shimmer_freqs):
            shimmer += math.sin(TAU * frequency * time + order * 0.5)

        samples[index] = chord[index] + 0.10 * attack * release * shimmer / len(
            shimmer_freqs
        )

    return apply_fade(normalize(samples, 0.85), 0.02, 0.2)


def ui_pause() -> list[float]:
    return swept_tone(0.2, 660.0, 440.0, 0.3, decay_power=1.5)


def ui_resume() -> list[float]:
    return swept_tone(0.2, 440.0, 660.0, 0.28, decay_power=0.9)


def ambient_loop(
    duration: float,
    tonal_freqs: list[float],
    noise_band: tuple[float, float],
    amplitude: float,
    seed: int,
    partials: int = 56,
    lfo_cycles: tuple[int, int] = (1, 3),
) -> list[float]:
    """Ambiente periódico: parciais em ciclos inteiros => loop sem clique."""
    rng = random.Random(seed)
    count = int(duration * SAMPLE_RATE)
    components: list[tuple[float, float, float]] = []

    for frequency in tonal_freqs:
        cycles = max(1, round(frequency * duration))
        components.append((cycles / duration, 0.16, rng.uniform(0.0, TAU)))

    low, high = noise_band

    for index in range(partials):
        ratio = index / max(1, partials - 1)
        frequency = low * ((high / low) ** ratio)
        cycles = max(1, round(frequency * duration))
        amplitude_partial = 0.09 / math.sqrt(partials)
        components.append(
            (cycles / duration, amplitude_partial, rng.uniform(0.0, TAU))
        )

    lfo1 = lfo_cycles[0] / duration
    lfo2 = lfo_cycles[1] / duration
    samples: list[float] = []

    for index in range(count):
        time = index / SAMPLE_RATE
        lfo = (
            0.72
            + 0.18 * math.sin(TAU * lfo1 * time + 0.3)
            + 0.10 * math.sin(TAU * lfo2 * time + 1.7)
        )
        value = 0.0

        for frequency, part_amp, phase in components:
            value += part_amp * math.sin(TAU * frequency * time + phase)

        samples.append(lfo * value)

    return normalize(samples, amplitude)


def main() -> None:
    write_wav(
        "assets/audio/music/menu_loop.wav",
        loop_pad(8.0, [55.0, 82.5, 110.0, 165.0], 0.30, 0.125),
    )
    write_wav(
        "assets/audio/music/gameplay_loop.wav",
        loop_pad(10.0, [40.0, 60.0, 80.0, 120.0, 220.0], 0.32, 0.1),
    )
    write_wav(
        "assets/audio/music/game_over.wav",
        swept_tone(3.0, 220.0, 55.0, 0.42, decay_power=1.1),
    )
    write_wav("assets/audio/music/ending.wav", ending_chord(4.0))
    write_wav("assets/audio/ui/ui_confirm.wav", ui_confirm())
    write_wav("assets/audio/ui/ui_cancel.wav", ui_cancel())
    write_wav("assets/audio/ui/ui_pause.wav", ui_pause())
    write_wav("assets/audio/ui/ui_resume.wav", ui_resume())

    write_wav("assets/audio/sfx/footstep.wav", footstep())
    write_wav(
        "assets/audio/sfx/footstep_walk_02.wav",
        footstep_variant(seed=17, duration=0.14, thump_hz=78.0, decay=32.0),
    )
    write_wav(
        "assets/audio/sfx/footstep_walk_03.wav",
        footstep_variant(
            seed=29,
            duration=0.14,
            thump_hz=66.0,
            decay=37.0,
            lowpass=0.15,
            noise_mix=0.60,
        ),
    )
    write_wav(
        "assets/audio/sfx/footstep_run_01.wav",
        footstep_variant(
            seed=41,
            duration=0.11,
            thump_hz=96.0,
            decay=30.0,
            amplitude=1.0,
            lowpass=0.24,
            noise_mix=0.62,
        ),
    )
    write_wav(
        "assets/audio/sfx/footstep_run_02.wav",
        footstep_variant(
            seed=53,
            duration=0.11,
            thump_hz=88.0,
            decay=33.0,
            amplitude=1.0,
            lowpass=0.22,
            noise_mix=0.58,
        ),
    )

    write_wav("assets/audio/sfx/interaction_focus.wav", interaction_focus())
    write_wav("assets/audio/sfx/item_pickup.wav", item_pickup())
    write_wav("assets/audio/sfx/gate_transition.wav", gate_transition())
    write_wav("assets/audio/sfx/death_stinger.wav", death_stinger())
    write_wav("assets/audio/sfx/ending_stinger.wav", ending_stinger())

    write_wav(
        "assets/audio/ambience/menu_ambience.wav",
        ambient_loop(
            duration=8.0,
            tonal_freqs=[40.0, 60.0, 80.0],
            noise_band=(180.0, 2_800.0),
            amplitude=0.26,
            seed=101,
            lfo_cycles=(1, 2),
        ),
    )
    write_wav(
        "assets/audio/ambience/sector_01_ambience.wav",
        ambient_loop(
            duration=12.0,
            tonal_freqs=[36.0, 54.0, 72.0, 120.0, 180.0],
            noise_band=(400.0, 5_200.0),
            amplitude=0.30,
            seed=202,
            lfo_cycles=(1, 3),
        ),
    )
    write_wav(
        "assets/audio/ambience/sector_02_ambience.wav",
        ambient_loop(
            duration=12.0,
            tonal_freqs=[30.0, 45.0, 60.0, 90.0],
            noise_band=(220.0, 4_000.0),
            amplitude=0.30,
            seed=303,
            lfo_cycles=(1, 4),
        ),
    )


if __name__ == "__main__":
    main()
