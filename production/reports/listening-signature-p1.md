# Technical listening of the signature moment — P1

> **Date:** 2026-12-13
> **Owner:** Audio (execution in main agent)
> **Reference build/commit:** `6cce34d` (3D listener fix included)
> **Scope:** measure the engine's real mix at the point where the player closes
> item B's lore, check the two P1 beats, door attenuation, ambience cut, music
> duck, and spatialization. **Does not replace** human listening with 5–8
> players; it prepares and qualifies that session.
> **Verdict:** **CONCERNS** — P1 is audible and without clipping, but listening
> revealed a **spatialization bug** (fixed 3D listener at the origin, fixed in
> this session), a **first beat without a transient**, and a **sub dependency**
> that may vanish on laptop/TV speakers. Human perceptual validation is still
> missing.

---

## 1. Why technical listening

The headless gate suppresses playback; smoke tests verify wiring, streams, and
flags, not the sound coming out of the Master. To avoid spending the 5–8 player
session on problems that can be measured beforehand, this pass captured the
**engine's real Master** during the moment, with the Player in item B's
collection pose.

What was measured:

1. Event level and headroom against the music/ambience bed.
2. Envelope of the two beats (attack, dip, second beat, tail).
3. Actual door attenuation at 17 m and the resulting panning.
4. Spectral content of the layers (sub vs mid), to predict readability on
   small speakers.
5. Effect of the ambience cut and music duck on the bed.

What was **not** measured: preference, scare, the feeling of “inhabited
silence,” and understanding of the ending. That belongs to the human session.

---

## 2. Method

| Step | How |
|---|---|
| Load | Real `game.tscn`, sector 01, `RUNNING` state |
| Pose | Player at `(6, 1, 5.5)`, next to item B, facing +Z (door behind) and −Z (door ahead) |
| Trigger | `SignatureMoment._start()` directly, without lore reader and without ending, to isolate the reaction |
| Capture | `AudioEffectCapture` on the Master bus, 16-bit PCM, 44.1 kHz, 3.6 s |
| Control | Same capture without triggering (bed) and a test 3D player 3 m to the right of the camera |
| Analysis | `ffmpeg` (`astats`, `ebur128`, bands), 100 ms RMS envelope, and L/R comparison |
| Probes | Temporary scripts in `/tmp/opencode/signature-p1/`; none of this is versioned |

The Master has an `AudioEffectHardLimiter`; the event peak was **14.8 dB below
0 dBFS**, so the limiter did not engage.

---

## 3. Results

### 3.1 Levels at the player's position

| Signal | RMS | Peak | Reading |
|---|---:|---:|---|
| Bed without event (3.6 s) | −31.5 dBFS | −21.9 dBFS | music + ambience before the beat |
| Event, facing away (3.6 s) | −27.3 dBFS | −14.8 dBFS | +4.2 dB RMS over the bed |
| Event, facing front (3.6 s) | −27.2 dBFS | −15.3 dBFS | practically the same |
| Integrated loudness (back) | −29.0 LUFS | — | short sample, with lots of bed |

The event has **14.8 dB of headroom** to 0 dBFS. There is no clipping or limiter
compression. The measured bed is the initial stretch of the gameplay loop (the
loudest); at other points in the loop the contrast tends to be greater.

### 3.2 Envelope of the two beats

100 ms RMS windows, back-facing capture:

```
0.0–0.1 s  −36.1 dBFS   bed
0.1–0.2 s  −30.1        pressure attack
0.2–0.3 s  −24.4
0.3–0.7 s  −23.0 to −21.9   1st beat body
0.8–1.7 s  −23.3 to −33.1   dip
1.8–2.1 s  −27.9 to −26.8   2nd beat
2.2–2.8 s  −34.0 to −36.8   tail
2.8–3.6 s  −32.1 to −32.6   bed + low tail
```

Readings:

- The **first beat is a swell**, not a transient: the pressure WAV peak is at
  ~703 ms. The 250 ms attack was intentional so it would not become a jumpscare,
  but it means “beat 1” arrives late relative to the ambience cut.
- The **second beat is distinct**: it rises ~6 dB above the bed and has mid
  content (120–500 Hz) that the pressure lacks.
- The dip between beats is ~11 dB, not silence. “Inhabited silence” is relative;
  the ducked music bed remains audible.
- The second beat's tail (1.6 s from 1.8 s) reaches ~3.4 s and **overlaps the
  ending by ~0.2 s**. At that point it is already in its final fade and drops
  to ~−38 dBFS, so the ending stinger should mask it; validate in the session
  whether the cut feels abrupt. If it is bothersome, shorten the WAV to ~1.4 s
  or move the second beat earlier to 1.7 s.

### 3.3 Spectrum: the pressure is almost entirely sub

RMS per band in the original WAVs:

| Layer | 20–120 Hz | 120–500 Hz | 500–2k Hz | 2k–8k Hz |
|---|---:|---:|---:|---:|
| `sfx_signature_pressure_01` | **−15.9** | −32.0 | −56.1 | −72.5 |
| `sfx_signature_second_beat_01` | −24.4 | **−27.9** | −40.8 | −58.6 |
| `sfx_signature_second_pulse_01` | −21.5 | −38.6 | −63.3 | −90.9 |
| `gate_transition` (door) | −17.0 | −22.0 | −26.2 | −27.4 |

The pressure has a **16 dB difference** between sub and mid. On a laptop, TV, or
soundbar without a subwoofer, the layer that should guarantee the “behind you”
perception may simply vanish. The door and the second beat are safer on those
devices because they have mid.

This is not a reason to redo the asset before listening: it is a session
criterion. The kit includes a pass on a laptop/TV speaker.

### 3.4 Door at 17 m and panning

- Actual distance from the listening point to the door: **17.0 m**.
- Inverse attenuation at `unit_size=11`: **−8.1 dB**.
- The isolated door (music/ambience stopped) was at **−34.9 dBFS** (L) and
  **−34.1 dBFS** (R): **0.8 dB** L/R difference.
- In the full mix, the door window's L/R difference is **0.1 dB**.

Amplitude panning does not encode front/back; turning 180° keeps the source on
the same side (mono correlation between “back” and “front” was 0.91, with the
difference mostly from loop phase). **Fine direction is visual**; audio is the
lure. This needs to go into the script: asking “where did it come from?” may
produce “from the left” or “from behind” answers, but not “from the north door”.

### 3.5 Bug found and fixed: fixed 3D listener

`scenes/main/game.tscn` had an `AudioListener3D` at `(0, 1.6, 0)`, with
`current = true`, inherited from the baseline. With it, **every 3D sound was
heard from the map origin**, not from the camera: the door stayed at a fixed
11.85 m, did not rotate with the player, and did not pan. The capture before
the fix had **identical** L/R in 100% of frames.

Fix: the node was removed; the Player's `Camera3D` becomes the listener, as is
standard in Godot 4. After the fix:

| Test | Before | After |
|---|---|---|
| Identical L/R on the event | 100% | 55% of active frames differ |
| Control 3 m to the right | not measured | R +6.0 dB (panning works) |
| Isolated door L/R | 0.0 dB | 0.8 dB |
| Door distance | fixed 11.85 m | 17.0 m from the player |

The regression is in `tests/audio_smoke.gd` (`game.tscn` cannot have a fixed
`AudioListener3D` again; the Player camera must be `current`).

### 3.6 Ambience cut and duck

- `set_ambience(&"")` cuts in 0.2 s, as designed; there was no audible click in
  the capture.
- The −10 dB duck for 2.8 s works; the music returns to its original volume.
- The ducked bed still sits at ~−32 dBFS in the measured stretch. The perceived
  “hole” comes more from the duck than from the ambience, because the ambience
  was already ~8 dB below the music. If the intent is a more dramatic cut, the
  `Music −16` / `Ambience −14` rebalance (P0.3) remains a candidate — but it
  should be judged by ear, not only by number.

---

## 4. Actionable conclusions

### Fixed in this session

1. **Fixed 3D listener removed** from `game.tscn`; Player camera is the listener.
2. **Regression** in `audio_smoke.gd` to prevent reintroduction.

### Before the human session

3. Run the `production/playtests/signature-p1/` kit with 5–8 players.
4. Include a pass on a **laptop/TV speaker** to test the pressure's sub
   dependency.
5. Do not promise “door direction” in the questions; measure **willingness to
   turn** and **visual reading** of the door/light.

### After the session, if the data calls for it

6. **First beat**: if most do not perceive it as a “beat,” consider a short dry
   transient at t=0 (without raising the level) or moving the pressure body
   earlier. Do not do it before listening; the swell is part of the
   anti-jumpscare.
7. **Pressure on small speakers**: if it vanishes, add a discreet mid component
   (e.g., 180–300 Hz) or accept that the door/second beat carry the event on
   those devices.
8. **Panning**: if the player cannot locate the door, test `panning_strength`
   0.75–1.0 on the 3D players; remember that front/back is not resolved by
   panning.
9. **Mix**: decide whether the template should aim for the guide's LUFS −20 to
   −18 or assume a lower graybox; the current headroom allows raising it without
   clipping.

---

## 5. What this listening does not prove

- It does not prove that the player **feels** the moment, nor that they
  understand the ending.
- It does not validate the 3.2 s timing with real people.
- It does not validate captions, haptics, TV mono, or headphones; the channel
  test is still pending.
- The capture was made with the music loop at a specific stretch; the bed varies
  over the loop's 10 s.
- The capture is from the engine Master, but does not reproduce a real
  speaker's frequency response. The kit's laptop/TV pass covers that gap.

---

## 6. Evidence and files

- Temporary captures: `/tmp/opencode/signature-p1/capture_*.wav` (not
  versioned).
- Probes: `capture_moment.gd`, `pan_game_probe.gd`, `door_pan_probe.gd`,
  `render_mix.sh` in `/tmp/opencode/signature-p1/`.
- Human kit: `production/playtests/signature-p1/`.
- Regression: `tests/audio_smoke.gd`.
- Direction: `docs/guides/direcao-audio-graybox.md` §3.9, §5.4, §8.
