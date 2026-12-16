# Sign-off — First Polish of the Horror Template (PHASE 6 / team-polish)

> **Date:** 2026-12-09
> **Pipeline:** `team-polish` (performance + visual + audio + QA)
> **Verdict:** **APPROVED** for closing the first polish pass.
> **Gate:** `tools/validate.sh` exit 0, no `ERROR`/`WARNING`.
> **Release:** `build/linux/HorrorTemplate.x86_64` re-exported and validated.

---

## 1. Deliverables by phase

| Phase | Deliverable | Evidence |
|---|---|---|
| 1 — Assessment | Performance baseline and reusable probe | `production/reports/polish-01-performance.md`, `tools/perf_probe.gd` |
| 2 — Hardening | Vsync/FPS policy, separate performance job, shadow count | `project.godot`, `tools/perf_check.sh`, performance report |
| 3 — Visual | Atmosphere, flicker, focus highlight, camera bob/shake, shadow budget | `production/reports/polish-01-visual.md` |
| 4 — Audio | 21 CC0 WAVs, `Ambience` bus, limiter mix, crossfade, SFX, footstep variations, teardown | `production/reports/polish-01-audio.md`, `assets/audio/CREDITS.md` |
| 5 — QA/Hardening | Regression, edge cases, soak, stress, and release | `production/reports/polish-01-qa.md` |
| 6 — Sign-off | This document | — |

---

## 2. Final result

### 2.1 Gate and tests

| Step | Result |
|---|---|
| `editor_import` | OK |
| `boot` | OK |
| `runner` | 99 passed, 0 failed |
| `audio_smoke` | 89 checks OK |
| `ui_smoke` | 35 checks OK |
| `content_smoke` | 43 checks OK |
| **Functional total** | **266 checks** |

### 2.2 Performance

| Metric | Worst measurement | Budget | Situation |
|---|---:|---:|---|
| Frame p95 | 1.13 ms | 16.67 ms | OK |
| Draw calls | 46 | 500 | OK |
| Primitives | 644 | 1,000,000 | OK |
| Static RAM | 94.99 MB | 300 MB | OK |
| VRAM | 88.46 MB | 512 MB | OK |
| Sector load | 204 ms | 1,000 ms | OK |
| Shadowed lights/sector | 3 | 3 | OK |

- `perf_check.sh --headless`: 14 checks OK.
- `perf_check.sh --windowed`: 23 checks OK.
- Soak: 900 frames without error/warning; 20 sector cycles with 0 orphans and
  stable memory.

### 2.3 Release

- Export in clean staging, without `godot_ai`, `_mcp_game_helper`, `tests/`,
  `tools/`, or `.godot/`.
- Binary boot without `ERROR`/`WARNING`.
- `-- --release-smoke` validated menu + `sector_01` load.
- No reference to dev tools in the binary.

---

## 3. Definition of done

- [x] Playable loop: menu → exploration → item/lore → gate → death/ending → restart.
- [x] HUD with crosshair, contextual prompt, and status panel.
- [x] Placeholder audio in Music, SFX, UI, and Ambience, with positional footsteps.
- [x] Headless suite and gate without `ERROR`/`WARNING`.
- [x] Performance within the approved budget (60 FPS @1080p with margin).
- [x] Clean and validated Linux export.
- [x] Explicit user sign-off on the polish result (approved on 2026-12-09).

---

## 4. Regression fix found in QA

Polishing exposed a `get_meta` error in `interaction_highlight.gd` when the
target did not have the `highlight_mesh` metadata. The fix uses `has_meta()`
before reading, preserves gate highlighting, and keeps the official gate clean.

---

## 5. Known limitation

`--quit-after` (forced engine shutdown) may report live audio playbacks with a
real driver, because it bypasses the graceful quit hook. The real player flow and
the headless gate are not affected. Details in `polish-01-qa.md` §5 and the
`scripts/autoload/sound_manager.gd` header.

---

## 6. Files modified/created in this round

**Performance/hardening:**
- `project.godot` (vsync/FPS documented)
- `tools/perf_probe.gd`, `tools/perf_check.sh`

**Visual:**
- `scenes/main/game.tscn` (`WorldEnvironment`)
- `scenes/levels/sector_01.tscn`, `scenes/levels/sector_02.tscn`
- `scenes/player/player.tscn`
- `scripts/components/camera/camera_component.gd`
- `scripts/components/light/light_flicker.gd`
- `scripts/vfx/interaction_highlight.gd`
- `assets/shaders/interaction_highlight.gdshader`

**Audio:**
- `assets/audio/**` (21 WAVs + imports, `CREDITS.md`)
- `scripts/autoload/sound_manager.gd`
- `scripts/components/audio/audio_component.gd`
- `default_bus_layout.tres`
- `tools/generate_audio_placeholders.py`

**Tests/documentation:**
- `tests/audio_smoke.gd`
- `production/reports/polish-01-performance.md`
- `production/reports/polish-01-visual.md`
- `production/reports/polish-01-audio.md`
- `production/reports/polish-01-qa.md`
- `production/reports/polish-01-signoff.md` (this file)
- `production/sprints/sprint-01.md`

**Release:**
- `build/linux/HorrorTemplate.x86_64` (+ `liblimboai...so`) re-exported.

---

## 7. Suggested next steps

1. Manual listening to the mix on headphones and speakers to calibrate final
   volumes.
2. Replace placeholders with final art/audio while keeping the budget and running
   `tools/perf_check.sh`.
3. Decide on the options menu (S1-08) and remote CI (S1-18), which depend on user
   choices.
4. Keep `tools/validate.sh` as a mandatory gate on every change.
