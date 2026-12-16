# Perceptual playtest — signature moment P1

> **Status:** kit ready for sessions; no human data collected yet. The kit remains
> available, but human validation is now done by itch.io developers/players in a
> closed validation build, not as a mandatory internal 5–8 player gate. Small-speaker/TV
> listening was confirmed by the owner on 2026-12-14.
> **Date:** 2026-12-13
> **Owner:** QA Lead + Audio
> **Reference build:** `6cce34d` or the binary exported by
> `tools/export_release.sh`.
> **Objective:** validate with 5–8 players that the signature moment is perceived
> **from behind**, that the player **turns before the ending**, and that they understand **why**
> the ending appeared — with no objective popup and no jumpscare.
> **Technical report behind this kit:**
> `production/reports/listening-signature-p1.md`.

---

## 1. Validation Questions

1. In **3.2 s**, does the player notice that the place changed?
2. Do they notice **before 1.5 s**, with the door behind them?
3. Do they **turn** toward the door/light before the ending?
4. Do they understand the chain: **2 items → place responds → ending**?
5. Does the event feel like **pressure/door**, or does it feel like a **jumpscare**?
6. Is each channel sufficient on its own? Do **audio only** (eyes closed) and **video only** (muted)
   still convey the change?
7. On a **laptop/TV speaker**, is the lower pressure layer still audible?

---

## 2. Design

- **Within-participant**, 3 passes: **C = both**, **A = audio only**,
  **B = video only**.
- Pass **C is always first** and without warning about sound/image: it is the only
  clean measure of first exposure.
- A and B come afterward, in balanced order:
  - P01, P03, P05, P07: **C → A → B**
  - P02, P04, P06, P08: **C → B → A**
- Each pass requires a **new session** (the moment fires once per session).
- Sample: **5–8 participants**; ideal target **8** (4 per order). If there are only
  5, record and use counts (4/5), not percentages.
- Participants **new to the build**; anyone who has already played enters as “familiar” and is
  analyzed separately.
- **Do not** recruit the development team itself.

**Assumed limitation:** A and B are measures of **channel sufficiency**, not of
surprise. The participant has already seen the moment in C. This is acceptable for the graybox
and must be stated in the final report.

---

## 3. Materials

- [ ] Exported build from the commit (Linux) with the signature moment.
- [ ] Closed-back headphones (for A and C) and a laptop/TV speaker (for the
      device pass, if there is time).
- [ ] Phone stopwatch accurate to 0.1 s **or** OBS at 60 fps recording the screen.
- [ ] Printed session sheet (`ficha-sessao.md`) and a pen.
- [ ] Clock/spreadsheet for consolidation (`planilha.csv`).
- [ ] Short consent form (section 9).
- [ ] Water/break between participants.

**Initial game setup:**

- [ ] New session, default difficulty, clean save.
- [ ] Options → **Master 100%**, music/SFX/ambience 100%, subtitles **off**,
      reduce motion **off**, text scale **100%**.
- [ ] Default mouse sensitivity; confirm the mouse is captured.
- [ ] Confirm 60 FPS and that sector 01 has loaded.
- [ ] Note the build commit on the sheet.

> For “video only”, use **Options → Master 0%** (not the system mute), and
> restore 100% afterward. For “audio only”, **cover the monitor** or ask for eyes
> closed at the critical instant — never turn off the game video.

---

## 4. Route and Critical Moment

Fixed route (same for all passes):

1. Menu → **New Game**.
2. Go to item **A** (west, `−5, 1, 0`), interact, read Log I, and close it.
3. Go to item **B** (south, `6, 1, 4`) and **stop facing it**.
4. Before interacting, the facilitator asks: “what are you seeing and hearing
   right now?” (10 s, without leading).
5. Interact with B and read Log II to the end. The last line is
   “The corridor behind me went dark.”
6. **Close the reader.** This is **t = 0**.
7. Do not move the mouse and do not speak for 3.2 s. Observe.
8. The ending appears. Let them read. Only then ask the questions.

**Important:** the reaction starts when the lore closes, not when collected. The stopwatch
starts on the close click.

---

## 5. Conditions

### C — Both (first exposure)

- Instruction: “Explore and read the two logs. I'll watch and then ask
  a few questions.”
- **Do not** mention sound, door, light, or ending.
- Headphones at comfortable volume; quiet room.
- This is the main measure of perception, turning, and comprehension.

### A — Audio Only

- Instruction: “In this pass, when you close the second log, I will
  cover the screen. Keep listening and do not open your eyes until I tell you.”
- Cover the screen **on the close click** and uncover **after** the ending appears.
- The participant should not speak during the 3.2 s; the facilitator notes the first
  behavior (startle, head turn, “hm?”, taking off the headphones).
- **Do not** ask “did you hear the sound?” before the time is up.

### B — Video Only

- Options → Master **0%**; confirm silence with a UI test.
- Instruction: “In this pass the game is muted. Play normally.”
- Observe whether they notice the door opening and/or the light failing **before**
  the ending.
- Restore Master 100% at the end.

### D — Device (optional, if there is time)

- Repeat C on a **laptop/TV speaker**, without headphones.
- Objective: see whether the lower pressure layer disappears and whether the door/second knock
  still carry the event.
- If the session runs long, do it with only 2–3 participants and record it as
  qualitative.

---

## 6. Metrics and Coding

| Metric | Definition | How to measure |
|---|---|---|
| `t_perception_s` | First sign that something happened (verbal, startle, head turn) | Stopwatch/OBS; 0 = lore close; no reaction = 3.2 s (censoring) |
| `t_turn_s` | First instant the camera turns ≥30° toward the door | OBS/frame; no turn = 3.2 s |
| `source` | “Where did it come from?” | Code: door/corridor, behind, left, right, “everywhere”, “didn't hear” |
| `perceived_beats` | “How many events did you hear?” | 1, 2, uncertain |
| `comprehension_0_2` | “Why did the ending appear?” | 0 = doesn't know; 1 = partial (“I collected items”); 2 = full chain (2 items → place changed → ending) |
| `scare_1_5` | “Did that feel like a scare/jumpscare?” | 1 (not at all) to 5 (very much) |
| `clarity_1_5` | “Was the change clear?” | 1 (not at all) to 5 (very much) |
| `presence_1_5` | “Did you feel the place change?” | 1 (not at all) to 5 (very much) |
| `notes` | Settings used | Free text |
| `device` | Headphones, laptop, TV, soundbar | Code |

**Coding rules:**

- The first sign counts; do not wait for the participant to verbalize it.
- Do not ask “what was that sound?” during the window; only in the debrief.
- If the participant laughs/describes it as a “scare”, record it even if they score it low.
- If the ending does not appear, record it as a flow failure and end the pass.

---

## 7. Acceptance Criteria

| Criterion | Target | Condition |
|---|---|---|
| Perception from behind before 1.5 s | ≥4/5 (or ≥5/6, ≥7/8) | C |
| Turn before the ending | ≥4/5 | C |
| Chain comprehension | ≥4/5 with score 2 | C |
| Audio only describes change | ≥4/5 | A |
| Scare | ≤1/5 with score ≥4 | A and C |
| Video only notices door **or** light | ≥4/5 before the ending | B |
| Ending only after reaction | 100% ≥3.2 s | all |
| No hang/error | 100% | all |
| Small speaker | ≥3/4 describe change | D (optional) |

If a criterion fails, **do not** adjust the game during the session. Note it, finish
the collection, and decide later with the technical report.

---

## 8. Analysis

1. Consolidate in `planilha.csv` (one row per participant × condition).
2. For each condition: count, median of `t_perception_s` and `t_turn_s`, and
   distribution of `comprehension_0_2`.
3. Separate **C (first exposure)** from **A/B (repetition)**; do not sum the three
   as if they were independent.
4. Compare A vs B by order (A→B vs B→A) to detect order effects.
5. Read the free-form answers and quote 2–3 verbatim statements in the report.
6. Cross-check with the technical findings: if perception fails only in A, look at the low end;
   if it fails only in B, look at door/light; if it fails in C, look at timing/mix.

---

## 9. Consent and Data

- Voluntary participation; can stop at any time.
- Anonymous IDs (`P01`…`P08`); **do not** record names, faces, or voice audio
  without specific consent.
- If recording screen/video, store it in a restricted local folder, use it only to code
  times, and delete it after the report unless otherwise authorized.
- Do not publish videos; the report uses only aggregate times and anonymous statements.
- Ask about sensitivity to light/flicker and ringing; if necessary, skip
  pass B or reduce the volume.

---

## 10. Schedule

| Block | Duration |
|---|---|
| Consent + setup | 3 min |
| Pass C (route + ending + short debrief) | 6 min |
| Reset + pass A | 6 min |
| Reset + pass B | 6 min |
| Final debrief | 4 min |
| **Total per participant** | **~25 min** |
| 8 participants | 2 blocks of ~2 h |

Leave 5 min between participants to reset the game and take a breath.

---

## 11. Limitations

- Small (5–8) and non-probability sample; serves for graybox decisions,
  not for generalization.
- C is the only first exposure; A/B measure channel, not surprise.
- The facilitator can induce a reaction; use the literal script.
- No hearing screening; record whether the participant uses a hearing aid/headphones.
- Godot panning does not encode front/back; do not promise fine direction.
- CC0 placeholders, not final assets; conclusions about timbre are limited.
- The music bed varies with the loop point; perception may vary between
  sessions.

---

## 12. Files

| File | Use |
|---|---|
| `README.md` | this protocol |
| `roteiro-facilitador.md` | literal lines and step by step |
| `ficha-sessao.md` | printable sheet per participant |
| `planilha.csv` | data consolidation |
| `../../reports/listening-signature-p1.md` | technical evidence and findings |
| `../../reports/playtest-signature-moment.md` | previous playtest (QA) |

After the session, write
`production/reports/playtest-signature-p1.md` with a **PASS/CONCERNS/FAIL** verdict
and the adjustment decisions.
