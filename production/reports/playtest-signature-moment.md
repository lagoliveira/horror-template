# Playtest — Signature Moment (S1-21)

> **Date:** 2026-12-12
> **Owner:** QA Lead
> **Build/commit:** `96b1f0e` — *Implements signature moment in sector 01*
> **Scope:** validate the sector 01 signature moment in-game — audiovisual
> reaction on collecting the second item, 2.4 s hold before the automatic ending,
> spatial legibility, understanding of the outcome, accessibility, and
> pause/restart flow regressions.
> **Verdict:** **CONCERNS** — the main path works and the gate is green, but there
> is **1 S2 bug** (ghost ending after restarting during the hold) and **2 P1
> legibility risks** that need to be addressed before the milestone.

---

> **Follow-up (2026-12-13):** this playtest was done before P1 and before the
> technical listening session. P1 added non-positional pressure, a second beat, a
> 0.2 s cut, ducking, and suppression of `ui_resume`. Technical listening found
> and fixed a fixed `AudioListener3D` that pinned all 3D sound to the origin;
> this report's conclusions about sound “direction” should be reread with
> `production/reports/listening-signature-p1.md`. The updated human script is in
> `production/playtests/signature-p1/`.

---

## 1. Objective

Validate, with reproducible evidence, that the player perceives that **their
exploration changed the place** when collecting the second item, without an
objective popup, per the signature moment contract in `design/reference-brief.md`:

> "When collecting the second item, the environment responds: the ambience
> changes, the corridor light fails, and the passage opens with a distant sound.
> The player perceives that their exploration changed the place, without an
> objective popup."

Validation questions:

1. Does the reaction start **after** closing the `lore_b` reader, in the player's
   view?
2. Is the **2.4 s** hold enough for the reaction to be read before the ending?
3. Does the gate remain interactive **without the two items** and still deliver
   `ending_escape`?
4. Is the spatial relationship **item_b (6, 1, 4) → door (z ≈ -11.9)** and
   `LightCold` legible from the position where the player closes the lore?
5. Does the player understand **why** the ending appeared (pillar 3)?
6. Does the reaction have redundant channels for accessibility
   (audio/visual/text), and does the motion reduction mode not break the reading?
7. Regressions: does the hold leak into explicit endings? Does pausing during the
   hold return the ending on resume? Does restarting zero items and hold?

---

## 2. Method

| Track | Technique | Objective |
|---|---|---|
| Static review | Reading `signature_moment.gd`, `game_manager.gd`, `item_manager.gd`, `sector_01.tscn`, `content_smoke.gd`, ADR-0011 | Confirm contract, states, and edge paths |
| Official gate | `tools/validate.sh` | Full project regression |
| Automated tests | `tests/runner.gd`, `tests/content_smoke.gd` | Functional and content coverage |
| Runtime probes | Temporary `SceneTree` scripts in `/tmp/opencode/` (without modifying the project) | Measure timings, states, audio, and hold leaks |
| Windowed capture | Godot Vulkan + screenshots at time marks + luminance metrics (ImageMagick) | Quantitative evidence of light failure/door opening |
| Exported build | `build/linux/HorrorTemplate.x86_64` headless and windowed | Confirm the feature is in the distributable binary |
| Human playtest | 5–10 min script (section 5) | Validate perception and understanding with a real player |

**No code, scenes, or balance were changed.** All probes are temporary files
outside the repository (`/tmp/opencode/`). The only new file in the repository
is this report.

---

## 3. Environment

| Item | Value |
|---|---|
| Engine | Godot **4.8.stable** (`/mnt/Xray256/Godot v4.8 stable/Godot v4.8 stable`) |
| Renderer | Vulkan Forward+ |
| GPU | AMD Radeon RX 6600M |
| OS | Linux |
| Capture resolution | 1280×720 requested (reported texture 776×1388 in full-screen captures) |
| Commit | `96b1f0e` (clean tree before probes) |
| Exported build | `build/linux/HorrorTemplate.x86_64` (timestamp 10:21, commit 10:22) |
| Audio | `SoundManager` + `AudioStreamPlayer3D` `SignatureDistant` (headless does not play audio, by design) |

---

## 4. Human playtest script (5–10 min)

Run **two passes**: (A) default and (B) accessibility — text at 150%, subtitles
on, and motion reduction on.

### Preparation

- [ ] Start a new session from the menu (clean save).
- [ ] Confirm stable 60 FPS and mouse captured.
- [ ] Note the accessibility settings used.

### Main route (pass A)

1. **0:00–1:30** — Walk to item A (west, `-5, 1, 0`). Interact, read Record I,
   and close it. Confirm the game returns to RUNNING.
2. **1:30–3:00** — Go to item B (south, `6, 1, 4`). **Before interacting**, look
   around and note: door direction, cold light position, and what is behind the
   player.
3. **3:00–3:30** — Interact with item B and read Record II to the end. The last
   line is "The corridor behind me went dark." **Close the reader.**
4. **3:30–3:33 (critical window)** — Without moving the mouse for 1 s, observe:
   - does the ambience cut?
   - is there a distant sound? from which direction?
   - does the door open?
   - does the corridor light flicker/go out?
   - did you feel like turning? Did you turn?
5. **3:33–3:36** — If you turned, observe the open door and the dark corridor.
   The ending "The Truth" should appear ~2.4 s after closing the lore.
6. **Post-ending** — Answer: *Why did the ending appear?* and *What changed in
   the scene?* without rereading texts.

### Required variations

7. **Reversed order** — Restart and collect **B first**, then A. The reaction
   should occur when closing the lore of the **second** item, regardless of order.
8. **Gate without items** — Restart and go directly to the gate (north). It should
   open and take you to sector 02; in the final area, `ending_escape` should fire.
9. **Pause during the hold** — In the 2.4 s window, open the menu (Esc), wait 3 s,
   and resume. The ending should appear **immediately after resume**.
10. **Restart during the hold (bug repro)** — In the 2.4 s window, open the menu
    and click **Restart**. Observe the new session for 4 s: **no ending should**
    appear (see QA-S1-21-01).

### Post-session questions (1–5 scale + free response)

- Did you notice any change in the environment when closing the second record? What?
- Did the change happen before or after the ending?
- Did you understand why the ending was triggered?
- Did the darkened light and open door make sense with the text you read?
- Did anything feel missed, too dark, or too fast?
- With subtitles/audio off (pass B), did the scene remain understandable?

---

## 5. Observation checklist and criteria

| # | Item | PASS criterion |
|---|---|---|
| 1 | Reaction after closing `lore_b` | Door/light/ambience/sound start **after** the reader closes, not behind it |
| 2 | 2.4 s hold | Ending does not appear before the reaction finishes; player has time to turn and read |
| 3 | Gate without items | Gate interactive with 0 items; `ending_escape` fires in sector 02 |
| 4 | Spatial legibility | From B's collection position, door and light are locatable without prior knowledge |
| 5 | Understanding of the ending | Player explains the ending by linking exploration → reaction → outcome |
| 6 | Accessibility | Reaction understandable with audio only, video only, and with motion reduction |
| 7 | Regressions | No hold leak; pause/resume returns the ending; restart zeroes items and hold |

---

## 6. Evidence executed

### 6.1 Gate and suites

| Command | Result |
|---|---|
| `tools/validate.sh` | **Validation OK** — editor/import, boot, runner, audio, settings, localization, accessibility, UI, and content; 0 `ERROR`/`WARNING` |
| `tests/runner.gd` | **108 passed, 0 failed** |
| `tests/content_smoke.gd` | **50 checks OK** (includes door, light, hold, restart, gate without items, and `ending_escape`) |
| `tools/perf_check.sh --headless` | **OK** — sector01 `frame_ms_p95=7.93 ms`, RAM 108.34 MB, 3 shadowed lights |
| `build/linux/HorrorTemplate.x86_64 --headless --quit-after 3` | **exit 0**, no `ERROR`/`WARNING` |
| `strings build/.../HorrorTemplate.x86_64` | Contains `signature_moment.gd` and `SignatureMoment` — build includes the feature |

### 6.2 Reaction timings (headless probes)

| Milestone | Measurement |
|---|---|
| Door (`DoorPanel.position.x`) | `0.0 → 2.0` between ~1.2 s and ~1.6 s after closing the lore |
| Light (`LightCold.light_energy`) | `1.1 → 0.0` by ~1.6 s (3 flickers + blackout) |
| `EventBus.ending_requested` | `ending_truth` at **2.371 / 2.378 / 2.398 ms** after closing the lore |
| State at the end of the reaction | `RUNNING` at 1.2 s and 1.6 s; `ENDING` at ~2.4 s |
| Reaction start | 1 frame after `LoreReader` `close()` (door already moving in `AFTER_A`) |

### 6.3 Luminance (windowed captures, central crop 280×360 toward the door)

| Time | Mean | Reading |
|---|---|---|
| t0 | 0.0154 | illuminated scene |
| t250 | 0.0087 | first drop |
| t600 | 0.0050 | flickering |
| t1100 | 0.0241 | flicker peak |
| t1600 | 0.00248 | light off |
| t2100 | 0.00248 | dark corridor |
| t2400 | 0.0183 | ending overlay |

The luminance sequence confirms the visible light failure (drop + flicker peak +
blackout). Captures at the natural B collection position (looking down/south)
show frame means `0.00495 → 0.00214 → 0.00115 → 0.00174` up to 2.2 s, that is,
**the visual reaction happens outside the field of view** in that pose.

### 6.4 Audio

| Measurement | Value |
|---|---|
| Ambience before the reaction | `sector_01` |
| Ambience at the start of the reaction | empty (layer off) |
| `SignatureDistant.playing` | `true` |
| Sound distance to the player | 15.33 m |
| State at 1.2 s | `RUNNING` (sound progressing, ending not yet) |

### 6.5 Pause, resume, and restart

| Scenario | Result |
|---|---|
| Pause at 350 ms into the hold | `PAUSED`, `pending=""`, `hold=0.0` |
| 3.55 s still paused | `PAUSED`, `pending=ending_truth` |
| Resume | `ENDING` in **15 ms** — ending correctly returned |
| Restart | `RUNNING`, items `0`, lore `0`, `hold=0.0`, `pending=""` |
| Explicit ending with pending hold | `ENDING` in **4 ms** — hold does not block explicit endings |
| **Restart during the hold** | **`ENDING`/`ending_truth` in the new session ~1.9 s after restart, with 0 items** |
| **Game over → restart during the hold** | **`ENDING`/`ending_truth` ~2.4 s after closing the lore, in the new session** |

---

## 7. Results by item

### 7.1 Reaction visible after closing `lore_b` — **PASS**

Collection arms the reaction in a deferred way (`_start_if_running.call_deferred()`),
and the actual start occurs in `_on_game_state_changed` when the state returns to
`RUNNING`. Probes confirm the door moving 1 frame after `close()` and
`ending_truth` only at ~2.4 s. The reaction is not hidden behind the reader.

**Caveat:** the reaction is triggered correctly, but in B's natural collection
pose it occurs **behind** the player (see 7.4).

### 7.2 2.4 s hold legible — **CONCERNS**

The hold is respected: the full reaction (door + light) finishes at ~1.6 s and the
ending enters at ~2.37–2.40 s, leaving ~0.8 s of "dark silence". The value is
functional, but **short** for a player still processing the text and needing to
turn ~157° to see the door. There is no UI indication (correct per the briefing),
so the reading depends entirely on audio + lore text.

**Risk:** in human playtest, players who do not turn in time report "the game
just ended". P1 recommendation below.

### 7.3 Gate without items and `ending_escape` — **PASS**

`content_smoke.gd` confirms: after restart with 0 items, `SectorGate` opens,
loads `sector_02`, repositions the player at the spawn, and on entering the final
area, `EndingTrigger` emits `ending_escape`. The signature moment hold does not
interfere with the gate or with the explicit ending (see 7.7).

### 7.4 Spatial legibility item_b → door/`LightCold` — **CONCERNS**

Geometry confirmed in `sector_01.tscn`:

- `ItemB` at `(6, 1, 4)`; the player closes the lore facing south (+Z), toward
  the item itself.
- `DoorPanel` at `(0, 1.35, -11.92)` and `LightCold` at `(0, 3.2, -9.5)` with
  `range = 8.5 m`.
- Distance item_b → door ≈ **16 m**; the cold light is ≈ **14.8 m** from B,
  **outside the range** of 8.5 m.

In other words: when closing the lore, the door and the light are **behind** the
player (~157°), and the light does not illuminate the collection area. The only
cues to turn are:

1. abrupt ambience cut;
2. positional sound at 15.3 m, behind the player;
3. the last line of Record II: "The corridor behind me went dark."

It is a **narrative and sonic** cue, not a visual one. It works for those who read
and use audio; it is fragile for those with divided attention or no audio. The P1
recommendation is to reinforce the "beat" without depending on turning (e.g., a
short ambient light pulse, a more evident door sound at the start, or a slight
increase in `LightCold` range/energy during the reaction).

### 7.5 Understanding why the ending happens (pillar 3) — **CONCERNS**

The chain is: second item → Record II ("the corridor behind me went dark") →
ambience cuts + distant sound + door opens + light goes out → ending "The Truth".
The ending screen shows the title, but **does not explain the causality**. For an
attentive player, the reading works; for a player who did not turn or did not
connect the dots, the ending may feel gratuitous. A light (non-UI) confirmation
that the world changed is missing — which is exactly the risk of 7.2/7.4.

**Action:** validate in human playtest with the question "why did the ending
appear?" and consider a second visual/sound "beat" after the first, still within
the hold.

### 7.6 Accessibility, audio-only, and motion reduction — **PASS (with notes)**

- **Motion reduction:** affects only camera bob/sway/shake
  (`camera_component.gd`); the door and light are intentional world state and
  remain visible. There is no risk of the mode hiding the reaction.
- **Video only:** door opening + light flickering/going out + Record II text
  deliver the scene; audio is not mandatory.
- **Audio only:** ambience cut + positional sound + lore text deliver the scene;
  the door/light are not mandatory.
- **Subtitles:** `SettingsManager.subtitles_enabled` covers `LoreReader`
  narration, but **does not** caption the distant sound (there is no speech).
  This is acceptable, but a P2 is worth considering (ambience/vibration caption
  or equivalent sound cue).

No blocking accessibility barrier found.

### 7.7 Regressions — **partial FAIL (1 S2)**

| Sub-item | Result |
|---|---|
| Hold leaks into explicit ending | **PASS** — `trigger_ending` ignores the hold (4 ms) |
| Pause during the hold | **PASS** — ending stays pending and fires on resume (15 ms) |
| Restart zeroes items/lore | **PASS** — `0/0` |
| Restart zeroes the *scalar* hold | **PASS** — `hold=0.0`, `pending=""` |
| **Restart cancels the *in-flight* hold** | **FAIL** — the `_trigger_ending_after` coroutine survives restart and fires `ending_truth` in the new session |

**Bug QA-S1-21-01 (S2):** see section 8.

---

## 8. Recorded bugs

### QA-S1-21-01 — Ghost automatic ending after restarting during the 2.4 s hold — **S2 / P1**

**Severity:** S2 (Major) — breaks the new session's progression by ending it
without the player having collected anything.
**Priority:** P1 — must be fixed before the milestone.
**Component:** `scripts/autoload/game_manager.gd` (`_request_ending`,
`_trigger_ending_after`, `start_new_game`, `enter_menu_state`,
`trigger_game_over`).

**Description:** `_trigger_ending_after()` is a coroutine in the `GameManager`
autoload that awaits `get_tree().create_timer(seconds)`. `start_new_game()`
zeroes `_ending_hold_seconds` and `_pending_ending_id`, but **does not invalidate
the already scheduled hold**. When the timer expires, the coroutine sees
`_state == RUNNING` (the new session) and calls `trigger_ending("ending_truth")`.

**Reproduction steps (headless, deterministic):**

1. Start `game.tscn`, collect A and B, close both lore readers.
2. At ~0.4 s after closing the second lore (inside the 2.4 s hold), pause
   (`GameManager.pause_game(&"menu")`).
3. Restart (`GameManager.start_new_game()`).
4. Wait ~2.4 s.

**Expected:** new session in `RUNNING`, 0 items, no ending.
**Actual:** `RUNNING` at `t=468 ms` (items `0`), then
`EventBus.ending_requested(ending_truth)` at `t=2371 ms`, state `ENDING` at
`t=3427 ms` — ending with 0 items. The same occurs on the
`trigger_game_over` → restart path: `GAME_OVER` at 400 ms, restart at 461 ms,
`ending_truth` at 2.378 ms.

**Player impact:** anyone who closes the lore and immediately restarts (or dies
and restarts) sees the ending "The Truth" ~2 s after starting the new game, and
may think the game froze or the restart is broken.

**Root cause:** absence of a session token/generation or explicit cancellation of
the hold in `start_new_game`, `enter_menu_state`, and `trigger_game_over`.

**Suggested fix (not applied):** keep a `_session_epoch: int` and capture it in
`_trigger_ending_after`, aborting if it changed; or store the `SceneTreeTimer`
and invalidate it/drop the reference on restart. Alternative: check
`_ending_hold_seconds`/`_pending_ending_id` and a `_hold_token` before firing.

**Recommended test coverage:** add to `content_smoke.gd` a case "restart inside
the hold does not fire an ending in the new session" (the probe above is
reusable).

### QA-S1-21-02 — Visual reaction originates outside the field of view in B's natural collection pose — **S3 / P1 (design)**

**Severity:** S3 (Minor) — does not break the flow, but undermines the signature
moment's objective.
**Description:** when closing Record II, the player faces +Z (item B); the door
and `LightCold` are behind (~157°). `LightCold` (range 8.5 m) does not reach B
(~14.8 m). The visual reaction is only seen if the player turns, guided by audio
and the text.
**Repro:** pass A of the script (section 4), without turning the camera after
closing the lore.
**Recommendation:** see P1 in 10.2.

---

## 9. Risks

| Risk | Probability | Impact | Mitigation |
|---|---|---|---|
| Player does not notice the reaction and the signature moment is lost | Medium/High | High (identity pillar) | P1: reinforce visual/sound beat and/or extend the hold |
| Ghost ending after restart during the hold | Medium (2.4 s window, but restart is common) | High (progression) | P1: fix QA-S1-21-01 + regression test |
| Template derivatives using `Light3D` without `LightFlicker` | Medium | Medium (procedural flicker fights the tween) | Document in ADR-0011 that `_fail_light` depends on `enabled` |
| Record II text being the only "turn around" clue | High | Medium | P1/P2: redundant non-textual cue |
| Distant sound having no caption | Low | Low | P2: caption/vibration option |

---

## 10. Prioritized recommendations

### P0 — release blocker

- None. No crash, data loss, or main path block was found (`A+B`, gate, and
  `ending_escape` work).

### P1 — before the milestone

1. **Fix QA-S1-21-01 (S2):** cancel/invalidate the in-flight hold in
   `start_new_game()`, `enter_menu_state()`, and `trigger_game_over()`; add an
   automated test in `content_smoke.gd` covering restart and game over during the
   hold.
2. **Reinforce signature moment legibility:** ensure a "beat" that does not
   require turning — for example, a short pulse in the corridor's ambient light,
   a more evident door-opening start sound, or a temporary increase in
   `LightCold` range/energy; evaluate extending the hold to **3.0–3.5 s**.
3. **Validate understanding in human playtest** (5–8 players) with the section 4
   questions; goal: ≥ 4/5 explain the ending and report noticing the change.

### P2 — polish

4. Add an optional caption/vibration for the distant sound, keeping channel
   redundancy.
5. Document in ADR-0011 the dependency on `LightFlicker.enabled` in
   `_fail_light()` and the expected behavior for lights without flicker.
6. Consider a "re-trigger" test of `SignatureMoment` after restart (new node) to
   ensure the already-met condition reapplies the final state without repeating
   audio (already covered by code and `_apply_final_state`, but without a
   dedicated test).

---

## 11. Final verdict

**CONCERNS.** The signature moment is implemented and the golden path works: the
reaction starts after the lore, the door opens, the light fails, the ambience
cuts, the distant sound plays, the ending waits ~2.4 s, the gate without items
delivers `ending_escape`, pause/resume returns the ending, and explicit endings
ignore the hold. Gate, runner (108), content_smoke (50), headless performance,
and exported build are green.

However, **I do not approve for the milestone** while:

- **QA-S1-21-01 (S2)** is not fixed — restarting/dying inside the 2.4 s window
  makes the automatic ending leak into the new session;
- **P1 legibility** is not reinforced — in B's natural collection pose, the
  visual reaction originates behind the player and depends on audio + one line of
  text for them to turn.

With the S2 fixed and the legibility beat adjusted, the verdict should rise to
**PASS**.
