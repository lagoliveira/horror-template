# Audio credits and licenses

All files in `assets/audio/` are **CC0 placeholders** synthesized locally by the
scripts `tools/generate_audio_placeholders.py` (base) and
`tools/generate_signature_audio.py` (signature moment). There are no third-party
samples, recordings, or excerpts.

- **License:** CC0 1.0 Universal (public domain). Use, modify, and redistribute
  freely, including in commercial projects, with no attribution requirement.
- **License text:** https://creativecommons.org/publicdomain/zero/1.0/
- **Generated on:** 2026-12-08; signature moment layers on 2026-12-13;
  distant door, electrical failure, and collection as evidence on 2026-12-14.
- **Format:** Mono PCM WAV, 22,050 Hz, 16-bit.
- **Loops:** music and ambience use `edit/loop_mode=2` (Forward) in `.wav.import`
  and are synthesized with whole cycles over the period so they seam without a click.
  Ambience has no compression (`compress/mode=0`); one-shots use QOA
  (`compress/mode=2`).

## Music

| File | Role | Duration | Loop | Notes |
|---|---|---|---|---|
| `music/menu_loop.wav` | Menu track | 8.00 s | Yes | Synthesized low pad; loop closed on a whole cycle. |
| `music/gameplay_loop.wav` | Gameplay track | 10.00 s | Yes | Denser pad for exploration. |
| `music/game_over.wav` | Game over music | 3.00 s | No | Descending tone with decay. |
| `music/ending.wav` | Ending music | 4.00 s | No | Sustained chord with attack and release. |

## UI

| File | Role | Duration | Loop | Notes |
|---|---|---|---|---|
| `ui/ui_confirm.wav` | UI confirmation | 0.13 s | No | Two short ascending tones. |
| `ui/ui_cancel.wav` | Cancel/back | 0.16 s | No | Short descending tone. |
| `ui/ui_pause.wav` | Menu pause | 0.20 s | No | Descending sweep; fired on RUNNING→PAUSED (`menu` reason). |
| `ui/ui_resume.wav` | Resume | 0.20 s | No | Ascending sweep; fired on PAUSED→RUNNING. |

## SFX

| File | Role | Duration | Loop | Notes |
|---|---|---|---|---|
| `sfx/footstep.wav` | Base footstep (walking) | 0.14 s | No | Filtered noise + low thump; first round-robin variant. |
| `sfx/footstep_walk_02.wav` | Walking footstep, variant 2 | 0.14 s | No | Different seed and pitch from the base. |
| `sfx/footstep_walk_03.wav` | Walking footstep, variant 3 | 0.14 s | No | More noise, lower thump. |
| `sfx/footstep_run_01.wav` | Running footstep, variant 1 | 0.11 s | No | Shorter, louder thump; used above 4 u/s. |
| `sfx/footstep_run_02.wav` | Running footstep, variant 2 | 0.11 s | No | Alternate seed for running. |
| `sfx/interaction_focus.wav` | Interaction focus | 0.07 s | No | Short tick; SoundManager applies a 120 ms debounce. |
| `sfx/item_pickup.wav` | Item collection (legacy) | 0.60 s | No | Two-note chime with noise shimmer. Kept on disk, but out of the default map since P2. |
| `sfx/sfx_item_evidence_01.wav` | Collection as evidence (P2) | 0.95 s | No | Paper/tape: short rustle + tape click. Replaces the chime in `item_pickup`. |
| `sfx/gate_transition.wav` | Door/sector transition | 1.25 s | No | Metallic slide + closing thud; fired on `sector_changed` (after the first load). |
| `sfx/sfx_signature_distant_door_01.wav` | Distant door of the signature moment (L2) | 2.60 s | No | Wood under strain: modes 41–89 Hz + mids 145–330 Hz for presence on laptops/TVs. |
| `sfx/sfx_signature_light_failure_01.wav` | Electrical failure of the signature moment (L3) | 1.50 s | No | Crackle + short hum + power drop; synchronized with the corridor light. |
| `sfx/sfx_signature_pressure_01.wav` | Non-positional pressure of the signature moment | 2.80 s | No | Slow sub + harmonic + air; attack 0.25 s, peak 0.7 s, long tail. |
| `sfx/sfx_signature_second_beat_01.wav` | Positional second beat | 1.60 s | No | Metal settling: 70–110 Hz + resonances 317–761 Hz, no strong transient. |
| `sfx/sfx_signature_second_pulse_01.wav` | Non-positional pulse of the second beat | 0.80 s | No | Short 38 Hz sub to confirm the beat from behind. |
| `sfx/death_stinger.wav` | Game over | 1.80 s | No | Low drop, dissonant cluster, and noise burst. |
| `sfx/ending_stinger.wav` | Ending | 2.40 s | No | Ascending chord with shimmer and long release. |

## Ambience

| File | Role | Duration | Loop | Notes |
|---|---|---|---|---|
| `ambience/menu_ambience.wav` | Menu ambience | 8.00 s | Yes | Low drone + filtered noise; 0.8 s crossfade. |
| `ambience/sector_01_ambience.wav` | Sector 01 ambience | 12.00 s | Yes | Tonal layer + mid noise band. |
| `ambience/sector_02_ambience.wav` | Sector 02 ambience | 12.00 s | Yes | Lower and darker than sector 01. |

## Mix

Defined in `default_bus_layout.tres`:

| Bus | Volume | Destination | Use |
|---|---|---|---|
| `Master` | 0 dB | output | Final sum + `AudioEffectHardLimiter` (ceiling -0.3 dB). |
| `Music` | -16 dB | `Master` | Menu, gameplay, game over, and ending tracks. |
| `SFX` | -4 dB | `Master` | 3D footsteps, focus, collection, door, and stingers. |
| `UI` | -8 dB | `Master` | Confirmation, cancel, pause, and resume. |
| `Ambience` | -14 dB | `Master` | Non-positional loops per sector/menu. |

The P2 rebalance (`Music -16` / `Ambience -14`) was measured on the real Master
(see `production/reports/listening-signature-p2.md`): the bed dropped from ~−31.2 to
~−32.2 dBFS RMS and the music duck went from ~−37.4 to ~−41.3 dBFS RMS,
opening ~4 dB for the event layers. It remains **provisional** until the
human listening session of the kit.

The limiter on Master protects against the sum of stinger + door + collection, which
can exceed 0 dBFS with the normalized placeholders. The balance is provisional
and must be confirmed by the audio director when replacing the placeholders.

## Footstep variations

The Player's `AudioComponent` loads the CC0 variants by default (exported arrays
can override them), cycles in round-robin, and applies ±4% pitch jitter. Above
`run_speed_threshold` (4 u/s) it uses the running variants; below it, the walking
ones. The player remains an `AudioStreamPlayer3D` on the `SFX` bus.

## How to replace

1. Swap the WAVs while keeping the names and paths, or register other streams in
   `SoundManager.ui_sounds`, `music_tracks`, `sfx_sounds`, and `ambience_tracks`
   (or in the `AudioComponent` arrays).
2. If the loop changes, adjust `edit/loop_mode` in the corresponding `.wav.import`
   (`2` = Forward) and reimport.
3. Update this table with the new source, license, and authorship.
4. Run `godot --headless --path . --script res://tests/audio_smoke.gd` to
   validate streams, loops, buses, and routing.

## How to regenerate the placeholders

```bash
python3 tools/generate_audio_placeholders.py
python3 tools/generate_signature_audio.py
godot --headless --path . --import
```
