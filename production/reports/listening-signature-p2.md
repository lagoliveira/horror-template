# Technical listening of the signature moment — P2

> **Date:** 2026-12-14
> **Owner:** Audio (execution in main agent)
> **Reference build/commit:** `e244b97` + P2 in the working tree
> **Scope:** validate the dedicated assets for L2 (distant door) and L3
> (electrical failure), collection as evidence, the `Music -16` / `Ambience -14`
> rebalance, and the captions/haptics wiring. **Does not replace** human
> listening with 5–8 players.
> **Verdict:** **CONCERNS resolved in the measurable** — L2 and the second beat
> were masked by the bed; the timbre and levels were corrected and measured
> again. Ear confirmation is still missing, especially on a small speaker.

---

## 1. What changed since P1

| Item | P1 | P2 |
|---|---|---|
| L2 distant door | `gate_transition` reused at `-3 dB` | Dedicated `sfx_signature_distant_door_01.wav`, `+1 dB` in the scene |
| L3 electrical failure | No sound; only the light tween | `sfx_signature_light_failure_01.wav` + export `light_failure_player_path` |
| Collection | Two-note chime (`item_pickup.wav`) | `sfx_item_evidence_01.wav` (paper/tape), same ID and bus |
| Buses | `Music -12` / `Ambience -18` | `Music -16` / `Ambience -14` (provisional) |
| Accessibility | Narration captions | Sound captions (`caption_requested`) and vibration (`haptic_requested`) |

The goal of this pass was to answer an objective question: **do the new layers
survive the ducked bed at the player's position?** In P1 the door and the second
beat ended up below the bed in the window where they were supposed to appear.

---

## 2. Method

| Step | How |
|---|---|
| Load | Real `game.tscn`, sector 01, `RUNNING` |
| Pose | Player at `(6, 1, 5.5)`, next to item B; door at ~17 m |
| Capture A | Master with the full mix: bed (3.6 s), collection (1.2 s), and event (3.6 s) |
| Capture B | Same scene with `SFX` muted, to isolate the bed **after** the duck |
| Capture C | Each layer alone, with `Music`/`Ambience` muted (`solo`) |
| Presets | `old` (`Music -12` / `Ambience -18`) and `new` (`Music -16` / `Ambience -14`) |
| Analysis | RMS/peak, 100 ms envelope, bands 20–120 / 120–500 / 500–2k / 2–8k, L/R |
| Probes | `/tmp/opencode/p2-audio/capture_mix.gd` and `capture_layers.gd` (not versioned) |

The Master's `AudioEffectHardLimiter` did not engage in any capture.

---

## 3. Results

### 3.1 Bus rebalancing

| Preset | Bed before the event | Ducked bed | Ducked bed peak |
|---|---:|---:|---:|
| `old` | −31.2 dBFS RMS | −37.4 dBFS RMS | −25.9 dBFS |
| `new` | −32.2 dBFS RMS | −41.3 dBFS RMS | −27.9 dBFS |

The bed dropped 1.0 dB before the beat and **3.9 dB during the duck**. That is
the gain that gives the event layers room. The cost is 1 dB of level in the
exploration floor; acceptable because the ambience rose from `-18` to `-14` in
the same move (the measured bed is dominated by the music).

### 3.2 Isolated layers (new mix, music/ambience muted)

| Layer | RMS | Peak | Peak instant | L/R |
|---|---:|---:|---:|---:|
| L1 pressure | −27.8 dBFS | −18.0 dBFS | 706 ms | 0.0 dB |
| L2 door | −33.7 dBFS | −20.6 dBFS | 435 ms | 0.8 dB |
| L3 electrical failure | −31.3 dBFS | −17.5 dBFS | 25 ms | 0.0 dB |
| L5 second beat | −35.3 dBFS | −19.4 dBFS | 66 ms | 0.8 dB |
| Collection (evidence) | −33.6 dBFS | −12.8 dBFS | 104 ms | 0.0 dB |

**Correction made in this session:** the door went from peak −27.0 / RMS −40.5
to peak −20.6 / RMS −33.7 (**+6.4 dB**), and the second beat from peak −26.3 /
RMS −42.2 to peak −19.4 / RMS −35.3 (**+6.9 dB**). The ducked bed in the event
window is ~−46 dBFS; the two layers are now **12–13 dB above** it.

### 3.3 Envelope against the ducked bed

100 ms windows; delta = event − ducked bed:

```
0.2 s  +23.0 dB   pressure attack
0.4 s  +27.2 dB   1st beat body
0.9 s  +25.3 dB   pressure peak / door
1.4 s  +19.0 dB   dip
1.8 s  +20.4 dB   2nd beat
2.1 s  +19.2 dB   2nd beat tail
2.5 s   +6.3 dB   tail fade
2.7 s   −1.1 dB   tail already below the returning bed
```

The second beat is clearly a second event, not a tail of the first. The tail
stays low and the bed dominates again before the ending — desired behavior so it
does not compete with the stinger.

### 3.4 Spectrum and small-speaker readability

Content of the generated WAVs (22.05 kHz, mono, RMS per band):

| Asset | 20–120 Hz | 120–500 Hz | 500–2k Hz | 2k–8k Hz |
|---|---:|---:|---:|---:|
| `sfx_signature_distant_door_01` | **−17.8** | −36.2 | −45.8 | −51.3 |
| `sfx_signature_light_failure_01` | **−18.1** | −25.7 | −41.7 | −31.1 |
| `sfx_item_evidence_01` | −50.9 | −38.1 | **−29.5** | **−29.4** |

- The door is still led by bass (18 dB), but it is the **only beat layer with
  relevant mid**: at the player's position, 120–500 Hz of the door is ~22 dB
  above the pressure in the same band. On a laptop/TV, that is what remains.
- The electrical failure has mid and high (crackle + hum), so it cuts through
  small speakers.
- Collection as evidence is predominantly 500 Hz–8 kHz: paper/tape, with no
  musical note. It does not sound like a reward.
- `AudioStreamPlayer3D` applies the default distance filter, which reduces the
  door's mid even more at 17 m; hence the +4 dB gain in the scene and the
  145–330 Hz modes in the asset.

### 3.5 Accessibility

- `EventBus.caption_requested` and `EventBus.haptic_requested` exist and are
  covered by headless tests (caption queue, option off, pulse count).
- Captions do not reveal the meaning: they describe sound (“low hum; electrical
  crackles and a door in the distance”), not “the passage opened”.
- Headless has no gamepad; tests verify the preference and pulse count, not the
  vibration motor.

---

## 4. Actionable conclusions

### Applied in this session

1. **L2** with a dedicated asset, plus 4 dB and mid modes (145–330 Hz).
2. **L5** +7 dB in the scene so it does not vanish behind the ducked bed.
3. **L3** with a dedicated asset, synchronized with the light failure.
4. **Collection** as evidence (paper/tape) under the same `item_pickup` ID.
5. **Mix** `Music -16` / `Ambience -14` applied as a measured provisional.

### Before the human session

6. Run the `production/playtests/signature-p1/` kit (script C/A/B).
7. **Done:** the door listening on a laptop/TV without sub was confirmed by the
   owner on 2026-12-14; no numeric measurement is recorded in this report. If a
   new test shows that the mid vanishes, raise only its mid, not its bass.
8. Check whether the paper/tape collection is read as “evidence” and not as “I
   picked up an item” in the open question.

### After the session, if the data calls for it

9. **Door:** if it still feels stuck, test `panning_strength` 0.75–1.0; panning
   does not resolve front/back.
10. **Mix:** decide the template's loudness target; the graybox remains ~10 LU
    below the guide's −20 to −18 LUFS-I.
11. **Second beat:** if it sounds like a second door, shorten the decay or
    reduce the 300–800 Hz resonance.

---

## 5. What this listening does not prove

- It does not prove perception, scare, understanding of the ending, or turn
  timing.
- It does not validate captions/haptics with deaf people or with a real gamepad.
- It does not reproduce a speaker's frequency response; the channel test remains
  in the kit.
- The capture uses a specific stretch of the music loop; the bed varies over
  10 s.
- The rebalancing is provisional until human listening.

---

## 6. Evidence and files

- Temporary captures: `/tmp/opencode/p2-audio/*.wav` (not versioned).
- Probes: `capture_mix.gd`, `capture_layers.gd` in `/tmp/opencode/p2-audio/`.
- Assets: `assets/audio/sfx/sfx_signature_distant_door_01.wav`,
  `sfx_signature_light_failure_01.wav`, `sfx_item_evidence_01.wav`.
- Generator: `tools/generate_signature_audio.py`.
- Mix: `default_bus_layout.tres`.
- Direction: `docs/guides/direcao-audio-graybox.md` §3.9, §5.6, §8.
- Human kit: `production/playtests/signature-p1/`.
