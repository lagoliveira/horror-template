# ADR-0011: Signature moment and ending delay

## Status
Accepted (extended in P2: own assets, collection as evidence, captions and
haptics)

## Date
2026-12-12 (P2 on 2026-12-14)

## Context

### Problem Statement

The reference brief defines the **signature moment**: upon collecting the second item,
the ambience changes, the corridor light fails, and the passage opens with a
distant sound, without an objective popup. The demo did not implement this reaction.

The implementation runs into a flow conflict: `lore_b` declares
`ending_id = &"ending_truth"` and `GameManager` fires the ending as soon as the
lore reader closes (ADR-0006). If the moment ran only on collection, it
would happen behind the reader and the ending screen would cover the scene right after —
the player would never see the door open.

Locking `SectorGate` until the second item also does not work: sector 02 and the
`EndingTrigger` for `ending_escape` would become unreachable in the normal flow.

### Constraints

- Godot 4.8; `tools/validate.sh` without `ERROR`/`WARNING`.
- Gate remains interactive; sector 02 and `ending_escape` preserved.
- No combat, no objective popup, no isolated jump scare (anti-pillars).
- No new global state, no coupling `SignatureMoment` to `LevelManager`.
- 60 FPS @1080p budget and Linux export unchanged.
- Audio and animation cost restricted to one sector at a time.

### Requirements

- Single reaction per session, reapplied without audio when reloading the sector.
- Door, light, ambience, and distant sound synchronized.
- Automatic ending visible after the reaction; explicit endings do not wait.
- Deterministic behavior in the headless gate.

## Decision

### 1. Content node, without blocking the gate

`scripts/environment/signature_moment.gd` (`SignatureMoment`) is a scene node
configured via exports. It listens to `EventBus.item_collected`, compares
`ItemManager.get_collected_item_count()` with `required_item_count` and, the first
time the condition is met:

- slides the `DoorPanel` by `door_open_offset` over `door_open_seconds`;
- flickers and turns off the `LightCold` (turning off `LightFlicker`, if present; lights without
  the script only get the power tween);
- requests the ambience change (empty turns off the layer);
- plays an `AudioStreamPlayer3D` positioned at the passage.

`SectorGate` is not changed: it remains interactive and independent of the item
count. Thus sector 02 and `ending_escape` remain reachable, and the open
passage is a visual reading of the world state, not a lock.

### 2. Start on resume, not during pause

Collecting the second item also opens the lore reader and pauses the tree in the same
frame. Therefore `SignatureMoment`:

- arms the reaction on collection and defers the check with `call_deferred`;
- starts the animation only when `GameManager.get_state() == &"RUNNING"`,
  listening to `EventBus.game_state_changed`.

If collection occurs without the lore reader (`auto_open_on_unlock = false`), the reaction
starts on the next frame, without pause. If the player returns to the sector with the condition
already met, the final state (door open, light off) is reapplied without animation
or audio.

Since the tree is paused during reading, both the door and light tweens use
`TWEEN_PAUSE_PROCESS` and the node uses `PROCESS_MODE_ALWAYS`.

### 3. Ending delay in GameManager

`GameManager.hold_next_ending(seconds)` records the maximum delay requested by an
environmental reaction. The automatic ending goes through `_request_ending()`:

- without a delay, it fires immediately (previous behavior);
- with a delay, it schedules `_trigger_ending_after()` and only then calls
  `trigger_ending()`;
- explicit endings (`EndingTrigger`) remain immediate.

The delay is consumed once and zeroed in `start_new_game()`,
`enter_menu_state()`, `trigger_game_over()`, and `trigger_ending()`. If the player
pauses during the delay, the ending becomes pending again and is fired on the next
`resume_game()`. `SignatureMoment` uses `ending_hold_seconds = 3.2`, above the
1.4 s light failure, so the reaction is perceived before the outcome.

### 4. Invalidation of in-flight delay

`_trigger_ending_after()` is a coroutine that awaits a `SceneTreeTimer`. Zeroing
`_pending_ending_id` and `_ending_hold_seconds` does not cancel the already scheduled timer:
without a generation, restarting/dying during the delay would cause the ending to fire in the
new session (QA-S1-21-01). Therefore `GameManager` keeps `_ending_epoch`:

- `_request_ending()` increments the generation when scheduling;
- `_reset_ending_hold()` increments the generation when starting a session, returning to the menu,
  dying, or ending;
- `_trigger_ending_after()` captures the generation and aborts if it changed.

This covers restart and game over during the delay without changing pause/resume
behavior (the paused ending remains pending and returns on resume).

### 5. Ambience through EventBus

`EventBus.ambience_requested(ambience_id)` is a new intent, consumed by
`SoundManager` with `set_ambience()`. An empty ID fades out the layer, which
turns the ambience cut into part of the reaction without creating a parallel
audio path. The existing connection via `sector_changed` remains valid for sector
changes.

### 6. Beat reinforcement and behind-the-back legibility (P1)

The playtest showed that the visual reaction begins behind the player (the passage is at
~157° from B's collection pose) and that positional sound alone does not guarantee
legibility. The graybox audio direction
(`docs/guides/direcao-audio-graybox.md`) proposed two beats; the implementation
kept the `EventBus`/`SoundManager`/`AudioComponent` contract:

- **L1 — non-positional pressure:** `SignaturePressure` plays at `t=0`, on the `SFX`
  bus, so the body perceives the change even from behind.
- **L5 — second beat:** `SignatureSecondBeat` (3D, at the passage) and
  `SignatureSecondPulse` (non-positional) play at `1.8 s`, between the end of the
  visual reaction and the ending.
- **Fast cut:** `set_ambience(&"")` uses `0.2 s`; sector crossfade
  remains `0.8 s`.
- **Music duck:** `SoundManager.duck_music(-10 dB, 2.8 s)` makes room for
  the sub and the cut, without stopping/restarting the track.
- **No menu blip:** `ui_resume` does not play when the previous pause was
  `lore`; resuming the menu keeps the sound.

`SignatureMoment` cancels the second beat and the duck when leaving the tree, so they
do not leak into a new sector/session. In headless, playback remains suppressed;
tests verify wiring and diagnostic flags.

### 7. 3D listener on the Player camera

The technical listening session for P1 (2026-12-13) found a fixed `AudioListener3D` at
`(0, 1.6, 0)`, with `current = true`, inherited from the baseline in `game.tscn`. With
it, all 3D sound was heard from the map origin: the door was at a fixed 11.85 m,
did not follow the player, and did not rotate with the camera. The Master capture had identical L/R
in 100% of frames.

Decision: remove the node and leave the Player's `Camera3D` as the listener, the Godot 4
default. The door distance returns to the 17.0 m predicted in P0.1 and panning
now exists (3 m control to the right: +6 dB). Amplitude panning still does not distinguish
front/back; fine direction is visual. The regression in `tests/audio_smoke.gd` fails if a fixed
`AudioListener3D` returns to `game.tscn` or if the Player camera stops being `current`.

### 8. P2: own assets, evidence, and channel redundancy

The technical listening session for P1 showed that the door was still using the reused
`gate_transition` and that there was no audible electrical failure; the P2 capture showed that
the door and second beat were below the ducked bed in the beat window. P2 closed these gaps
without a new autoload and without touching the flow:

- **L2 — distant door:** `sfx_signature_distant_door_01.wav` replaces
  `gate_transition` in `SignatureDistant`; `+1 dB` in the scene and mid-range modes
  (145–330 Hz) in the asset, so it does not depend on sub.
- **L3 — electrical failure:** `sfx_signature_light_failure_01.wav` in an
  `AudioStreamPlayer` in `SignatureMoment`, triggered at the same point as
  `_fail_light()`; export `light_failure_player_path`.
- **Collection as evidence:** the `item_pickup` ID and the `SFX` bus remain the same;
  only the default stream changes to `sfx_item_evidence_01.wav` (paper/tape, no reward
  chime).
- **Mix:** `Music -16` / `Ambience -14` applied as a measured provisional setting; the ducked bed
  dropped ~4 dB and the event layers were 12–13 dB above it.
- **Captions:** `EventBus.caption_requested(caption_key, duration)` feeds a
  queued panel in the HUD, optional via `sound_captions_enabled`. Keys
  describe sound, not meaning.
- **Haptics:** `EventBus.haptic_requested(weak, strong, duration)` is consumed
  by `SettingsManager`, which calls `Input.start_joy_vibration` only with
  `haptics_enabled` and a connected gamepad. Both beats request pulses; headless
  has no gamepad, so tests verify the count.

`content_smoke` covers the signals, `_light_failure_fired`, and the L2 stream;
`accessibility_smoke` covers persistence, checkbox, caption queue, and vibration
count; `audio_smoke` covers the evidence stream.

## Consequences

### Positive

- The signature moment is visible, with a clear order: collection → reading → reaction
  → ending.
- The gate and both endings remain demonstrable on the same path.
- No new global state: the delay is an internal field of `GameManager`.
- The reaction is optional per scene; sectors without `SignatureMoment` do not change.
- `content_smoke.gd` covers door open, light off, delay, two beats,
  music duck, `ui_resume` suppression, and ending.
- Behind-the-back legibility improves without UI: non-positional pressure + ambience cut
  + second beat.
- P2 gives L2/L3 their own assets and a diegetic collection; the moment no longer
  depends on a reused door sound.
- Sound captions and vibration cover the beat without an objective popup and can be
  turned off in the options.

### Negative

- The automatic ending is delayed ~3.2 s; tests that awaited it on the next frame
  need to wait for the reaction.
- The delay is invalidated by generation; a restart/death during the window leaves no
  ghost ending in the new session (regression covered by `content_smoke.gd`).
- A second automatic ending during the delay is ignored if one is already
  pending (behavior already existing for multiple lore in the same frame).
- The player can keep crossing the gate before collecting the second item;
  the open passage is feedback, not blocking progression.
- The template gains three players and three signature WAVs; they remain
  CC0 placeholders and can be replaced without changing the contract.
- P2 adds three more WAVs (door, electrical failure, evidence) and two new
  preferences in `settings.cfg`; runtime cost remains one player per layer and no
  per-frame processing.
- The `Music -16` / `Ambience -14` rebalance is provisional until human listening;
  numbers in `production/reports/listening-signature-p2.md`.
- The music duck and fast cut are perceptible and need listening validation;
  the audio guide records the production targets.

### Neutral

- `SignatureMoment` is demo content, not a template contract; anyone deriving
  can remove the node or change the exports.
- `SoundManager` does not decide when the ambience changes; it only executes the
  published intent.

## Validation

- `content_smoke.gd` covers door open, light off, delay, ending, and restart
  during the delay without a ghost ending (QA-S1-21-01).
- The S1-21 playtest (2026-12-12) confirmed the main path and flagged two
  risks: the 2.4 s window was short to turn ~157° and the visual reaction could
  start outside the field of view. The delay was raised to 3.2 s.
- The graybox audio direction (2026-12-13) defined two beats and non-positional
  layers. P1 was implemented: `content_smoke.gd` verifies pressure,
  second beat, duck, and absence of `ui_resume` when closing lore; audio-only
  and video-only still need a playtest with 5–8 players.
- The P1 technical listening session (2026-12-13) measured the actual Master, fixed the fixed
  3D listener, and added a regression in `audio_smoke.gd`; the numbers and pending items
  are in `production/reports/listening-signature-p1.md`.
- P2 (2026-12-14) measured the mix with two bus presets and each layer in isolation.
  The door and second beat were masked; they rose ~6.4 and ~6.9 dB and the ducked bed
  dropped ~4 dB. The numbers are in
  `production/reports/listening-signature-p2.md`. Human listening is still
  pending.

## Alternatives Considered

1. **Lock the gate until the second item.** Rejected: makes sector 02 and
   `ending_escape` unreachable in the normal flow, because the automatic ending
   appears before the crossing.
2. **Move the automatic ending to sector 02.** Rejected: would change the content
   contract of ADR-0006 and the explicit trigger already existing in sector 02.
3. **Leave the reaction behind the lore reader, with no delay.** Rejected: the
   door/light change would not be perceived and the signature moment would remain only
   as background state.
4. **Popup or objective text announcing the change.** Rejected by the brief:
   the reaction must be read in the environment, without UI.
5. **Store the `SceneTreeTimer` and cancel it on restart.** Possible, but the timer
   exposes no direct cancellation and the coroutine would remain alive; the generation
   (`_ending_epoch`) is simpler and covers restart, menu, death, and ending.
6. **One continuous beat (extended door) instead of two.** Simpler, but
   loses the separation “first I perceive, then I turn”; the second beat
   makes better use of the 3.2 s window and was the chosen direction.
