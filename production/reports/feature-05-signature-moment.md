# Feature 05 — Signature Moment (S1-21)

> **Date:** 2026-12-12
> **Owner:** Game Designer + Gameplay Programmer (execution in main agent)
> **Status:** Completed

## 1. Objective

Implement the signature moment described in `design/reference-brief.md`: when
collecting the second item, the environment responds without a popup — the
passage opens, the corridor light fails, the ambience changes, and a distant
sound marks the change. `SectorGate` remains interactive to preserve sector 02
and `ending_escape`.

## 2. Flow problem

The automatic ending for `lore_b` fires when closing the reader. If the reaction
ran only on collection, it would happen behind the reader and the ending screen
would cover the scene right afterward. Locking the gate also would not work:
sector 02 would become unreachable in the normal flow.

Solution (ADR-0011): the reaction is armed on collection, starts when the game
returns to `RUNNING`, and the automatic ending waits `ending_hold_seconds`
(3.2 s). Explicit endings via `EndingTrigger` do not wait.

## 3. Changes

| File | Change |
|---|---|
| `scripts/environment/signature_moment.gd` (**new**) | Reaction node via exports: item-count condition, door, light, ambience, 3D sound, and final-state reapplication. |
| `scripts/autoload/event_bus.gd` | New signal `ambience_requested(ambience_id)`. |
| `scripts/autoload/sound_manager.gd` | Consumes `ambience_requested` via `set_ambience()`; empty ID fades out. |
| `scripts/autoload/game_manager.gd` | `hold_next_ending()`, `_request_ending()`, and `_trigger_ending_after()`; hold zeroed on session/menu/death/ending. |
| `scenes/levels/sector_01.tscn` | `SignatureMoment`, `SignatureDistant` (AudioStreamPlayer3D), and default `ending_hold_seconds`. |
| `tests/content_smoke.gd` | Verifies panel open, light off, pressure, second beat, duck, absence of `ui_resume`, `RUNNING` state during the reaction, and ending after the hold. |
| `scenes/levels/sector_01.tscn` (P1) | `SignaturePressure`, `SignatureSecondBeat`, `SignatureSecondPulse`, and new exports. |
| `scenes/main/game.tscn` (listening) | Fixed `AudioListener3D` removed; the Player camera is the 3D listener. |
| `scripts/autoload/sound_manager.gd` (P1) | `duck_music()`, 0.2 s cut for empty ambience, and suppression of `ui_resume` on lore resume. |
| `tests/audio_smoke.gd` (listening) | Regression: `game.tscn` without a fixed `AudioListener3D` and Player camera `current`. |
| `tools/generate_signature_audio.py` (**new**) | CC0 placeholders for pressure, second beat, and pulse. |
| `tools/generate_signature_audio.py` (P2) | Now also generates distant door, electrical failure, and collection as evidence. |
| `scripts/autoload/event_bus.gd` (P2) | `caption_requested(caption_key, duration)` and `haptic_requested(weak, strong, duration)` signals. |
| `scripts/autoload/settings_manager.gd` (P2) | `sound_captions_enabled`, `haptics_enabled`, persistence, setters, and `_on_haptic_requested`. |
| `scripts/ui/hud.gd` / `scenes/ui/hud.tscn` (P2) | `%CaptionPanel`/`%CaptionLabel`/`%CaptionTimer` and caption queue. |
| `scripts/ui/options_menu.gd` (P2) | Checkboxes for sound captions and vibration. |
| `scripts/autoload/sound_manager.gd` (P2) | `item_pickup` points to `sfx_item_evidence_01.wav`. |
| `scenes/levels/sector_01.tscn` (P2) | `SignatureDistant` with its own asset; `SignatureLightFailure` and export `light_failure_player_path`. |
| `default_bus_layout.tres` (P2) | `Music -16` / `Ambience -14` (measured provisional). |
| `translations/strings.csv` (P2) | Options and signature captions in pt_BR/en/es. |
| `docs/guides/direcao-audio-graybox.md` (**new**) | Graybox audio direction and P0/P1 status. |
| `docs/architecture/adr-0011-momento-assinatura.md` (**new**) | Decision, alternatives, and consequences. |
| `production/reports/listening-signature-p1.md` (**new**) | P1 technical listening and spatialization findings. |
| `production/playtests/signature-p1/` (**new**) | Perceptual playtest kit with 5–8 players. |
| `docs/guides/itens-lore-endings.md` | Section 8 with signature moment reuse. |
| `README.md`, `tests/README.md`, sprint | Demo content, coverage, and S1-21. |

## 4. Behavior

1. The player collects the second item; the lore reader opens and pauses the
   tree.
2. On close, the game returns to `RUNNING`: the non-positional pressure and the
   distant sound play, the panel slides 2 m, `LightCold` flickers and goes out,
   the ambience cuts in 0.2 s, and the music ducks by 10 dB.
3. At 1.8 s, the second beat (metal in the passage + non-positional pulse) fills
   the window; the player has time to turn without an objective popup.
4. The game stays in `RUNNING` for 3.2 s; the automatic ending is emitted only
   after that.
5. A restart zeroes items and the hold; an in-flight hold is invalidated by
   generation, so restarting/dying during the window does not fire an ending in
   the new session. Reloaded sector 01 applies the final state without repeating
   sound/animation.

## 5. Performance and accessibility

- No new light, mesh, texture, or draw call: `SignatureMoment` reuses the existing
  door and `LightCold`.
- P1 adds three lightweight players (two non-positional and one 3D) and three
  mono WAVs; there is no convolution or per-frame processing. Playback remains
  suppressed in headless.
- Does the reaction respect motion reduction? The door tween is still world
  movement, not camera movement; the current accessibility option covers camera
  bob/shake. The open door is also the persistent final state, so it does not
  depend on perceiving the animation.

## 6. Evidence

- `tools/validate.sh`: **OK**, no `ERROR`/`WARNING`; runner with **108 checks**
  and all smoke tests (including `content_smoke`).
- `tests/content_smoke.gd`: `OK` on all checks, including
  `passage panel opened`, `corridor light failed`,
  `pressure fired on beat`, `second beat fired`,
  `music ducked during the beat`, and `A+B triggers the ending after the reaction`.
- `tests/audio_smoke.gd`: `OK`, including music ducking, return to original
  volume, and the 3D listener regression (Player camera `current`, no fixed
  `AudioListener3D`).
- `tools/export_release.sh`: **Export OK**, with menu + `sector_01` smoke.
- P1 technical listening (`production/reports/listening-signature-p1.md`):
  capture of the real Master with peak at −14.8 dBFS (14.8 dB headroom, no
  limiter), bed at ~−31.5 dBFS RMS, two distinct beats, and isolated door L/R
  difference of 0.8 dB. The fixed 3D listener was found and fixed; the pressure
  is almost entirely sub (16 dB difference from mid) and may vanish on
  laptop/TV.
- Perceptual playtest kit in `production/playtests/signature-p1/`: protocol,
  literal script, printable form, and spreadsheet for 5–8 players.
- `tools/perf_check.sh --headless`: **14/14** within budget.
- `tools/perf_check.sh --windowed`: **23/23** within budget; p95 of
  **0.937 ms** in sector 01 and **1.313 ms** in sector 02, 21 draw calls in
  sector 01 and 45 in sector 02, keeping sector 01's 3 shadowed lights.
- S1-21 playtest (`production/reports/playtest-signature-moment.md`): **S2
  QA-S1-21-01** finding fixed with `_ending_epoch`; `content_smoke.gd` covers
  restart during the hold without a ghost ending. The hold rose from 2.4 s to
  3.2 s to give time to turn toward the door.
- Graybox audio direction (`docs/guides/direcao-audio-graybox.md`) and P1
  implemented: two beats, non-positional pressure, fast cut, music duck, and
  `ui_resume` suppressed on lore close.

## 7. P2 — Dedicated assets, evidence, and accessibility

P2 closed P1's audio pending items without a new autoload and without changing
the flow:

| Item | Implementation |
|---|---|
| L2 distant door | `sfx_signature_distant_door_01.wav` (2.6 s) replaces `gate_transition`; `volume_db=1` and mid modes in the asset. |
| L3 electrical failure | `sfx_signature_light_failure_01.wav` (1.5 s) in `SignatureLightFailure`; fires with the light tween. |
| Collection as evidence | `sfx_item_evidence_01.wav` (0.95 s) under the same `item_pickup` ID and `SFX` bus. |
| Mix | `Music -16` / `Ambience -14`; bed ducked ~4 dB below and layers 12–13 dB above it. |
| Sound captions | `EventBus.caption_requested` + HUD queue; `sound_captions_enabled`; spoiler-free keys. |
| Vibration | `EventBus.haptic_requested` + `SettingsManager`; `haptics_enabled`; gamepad only. |

**Accessibility behavior:** the caption appears on the bottom line of the HUD
for ~2 s, describes the sound (“low hum; electrical crackles and a door far
away”), and does not reveal that the passage opened. Vibration gives two short
pulses on the beats; without a gamepad, it does nothing. Neither replaces the
visual reaction.

**Measurement:** P2 showed that the isolated door was at −40.5 dBFS RMS and the
second beat at −42.2 dBFS RMS, below the ducked bed. With the new assets and
corrected levels, they moved to −33.7 and −35.3 dBFS, 12–13 dB above the bed.
The event peak was −12.5 dBFS, without engaging the limiter. Details in
`production/reports/listening-signature-p2.md`.

**Coverage:** `content_smoke` verifies L2/L3, `_light_failure_fired`, both
captions, and the vibration count; `accessibility_smoke` covers persistence,
checkbox, caption queue, and the option turned off; `audio_smoke` covers the
evidence stream; `settings_smoke` expects 5 accessibility controls.

## 8. Pending items

- No implementation pending items for the demo scope.
- Perceptual validation will be done by itch.io devs/players in the closed
  validation build (no internal 5–8 person playtest as a gate). The kit in
  `production/playtests/signature-p1/` remains available for an internal round
  if needed.
- Sound captions and vibration are implemented and covered by headless test,
  but have not yet been validated with deaf people or with a real gamepad.
- The laptop/TV listening without sub was confirmed by the owner on 2026-12-14;
  the decision on `panning_strength` and the first beat's transient remains open
  until tester feedback.
- If the derivative game changes `lore_b` or `ending_truth`, adjust
  `required_item_count` and `ending_hold_seconds` to the new pacing.
