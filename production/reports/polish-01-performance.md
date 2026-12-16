# Performance Report — Horror Template (Playable Loop)

> **Phase:** team-polish / PHASE 1 (Assessment)
> **Date:** 2026-12-08
> **Owner:** Performance Analyst
> **Scope:** main menu, sector 01 and 02 gameplay, pause, game over, and ending
> screens, load/startup times, and memory stability.
> **Project nature:** template/graybox — art and audio are placeholders (CC0).
> **The absence of final art is not a performance problem**; it is the main
> **future risk** and is treated as such in this report.

> **Revalidation in Godot 4.8 (2026-12-12):** the budget was re-executed on the
> same host with `tools/perf_check.sh --headless` (14 checks) and `--windowed`
> (23 checks), both with `RESULT: OK`. There was no change to gameplay,
> layout, or performance configuration; the scenes only received the 4.8 format
> migration (UIDs/`unique_id`), and the engine was updated from 4.7.2 to 4.8
> (ADR-0010).
>
> | Scenario (windowed) | frame p95 | draw calls | primitives | RAM | VRAM |
> |---|---|---|---|---|---|
> | Menu | 0.626 ms | 11 | 586 | 109.12 MB | 39.32 MB |
> | Sector 01 active | 1.141 ms | 16 | 232 | 132.27 MB | 120.32 MB |
> | Sector 02 active | 1.521 ms | 45 | 620 | 132.75 MB | 120.58 MB |
>
> Startup: `sector_from_request_ms=198.1`. Leak over 20 transitions:
> `delta_objects=6`, `delta_mem_mb=0.13`, `peak_orphans=0`, `final_orphans=0`.
> In headless mode, `frame_ms_p95` was between 6.951 ms and 7.956 ms; the
> difference from windowed is expected due to the dummy renderer and the
> measurement method. Section 2.1 below keeps the original environment from the
> 2026-12-08 measurement.

---

## 1. Executive summary

The playable loop **runs with extreme margin** on the measurement hardware. At
1080p (nominal), CPU + submission cost was between **0.40 ms and 0.78 ms per
frame** (mean), with p95 ≤ **1.21 ms** and a peak of **2.77 ms** — all **well
below the 16.67 ms budget** for 60 FPS. The presentation-bound frame (compositor
with vsync) sits at **~5 ms (~200 FPS)**. Draw call counts (11–27) and primitives
(≤ 1,040) are trivial, as expected from a graybox scene.

There is no **budget violation** today and no detected **leak**: 20 round-trip
sector transitions kept objects, nodes, orphans, resources, and memory stable.
The 5 risks/bottlenecks below are **anticipatory** (final art, shadows,
presentation on a weak GPU, LimboAI boot cost, and a benign audio teardown leak),
prioritized by potential impact.

**Deliverable created:** reusable tool `tools/perf_probe.gd` (commented in
pt-BR), which does not change game scenes/scripts and is not part of the
`tools/validate.sh` gate.

---

## 2. Methodology and environment

### 2.1 Measurement environment

| Item | Value |
|------|-------|
| Engine | Godot 4.7.2 stable (`ed1daf0bf`), Forward+, Jolt Physics |
| OS | CachyOS, Linux 7.3.7-2 |
| CPU | Intel Xeon E5-2697A v4 @ 2.60 GHz (16C/32T) |
| RAM | 31 GiB |
| GPU | AMD Radeon RX 6600M (RADV NAVI23), Vulkan 1.4 |
| Video driver | X11 via **Smithay X WM** compositor |
| Monitors | 3440×1440 (host); game window fixed at **1205×1388** by the WM |

### 2.2 Tool: `tools/perf_probe.gd`

Reusable `SceneTree` probe (runs as main loop via `--script`), in the same style
as `tests/runner.gd`. It changes scenes on its own and **does not** modify
scenes, game scripts, `project.godot`, or the export pipeline.

Scenarios:

| Scenario | What it measures |
|--------|-----------|
| `menu` | Main menu idle |
| `sector01` | `game.tscn` with sector 01 at spawn |
| `sector01_active` | Sector 01 with movement + running + flashlight + camera turn |
| `sector02` | Real sector_01 → sector_02 transition |
| `sector02_active` | Sector 02 in active mode |
| `pause` | Sector 01 with tree paused (pause overlay) |
| `game_over` | Sector 01 in `GAME_OVER` |
| `ending` | Sector 01 in `ENDING` |
| `startup` | Time to menu and to playable sector |
| `leak_cycles` | 20 sector transitions observing growth |

Output in stable lines `PERF_WINDOW` / `PERF_SUMMARY` / `PERF_LOAD` /
`PERF_LEAK` / `PERF_ERROR` for parsing. Does not use `push_warning`/`push_error`.

Example (real window, GPU):

```bash
GODOT_BIN=/caminho/godot
$GODOT_BIN --path . --resolution 1920x1080 --windowed \
  --script res://tools/perf_probe.gd -- --scenario=sector01 --warmup=60 --frames=300
```

Headless (CPU/memory/leak — **does not** measure render):

```bash
$GODOT_BIN --headless --path . \
  --script res://tools/perf_probe.gd -- --scenario=leak_cycles
```

### 2.3 Explicit limitations (honesty of the numbers)

1. **Window resolution:** the Smithay X WM compositor **ignores** size requests
   (`window_set_size` / `--resolution`). The effective window was
   **1205×1388 ≈ 1.67 MP**, ~19% fewer pixels than 1080p (2.07 MP). GPU numbers
   are therefore **slightly optimistic**; CPU/submission cost **does not** depend
   on it.
2. **`--headless` = dummy renderer:** draw calls, primitives, and VRAM return 0.
   Headless was used only for startup and leaks/object counts.
3. **`TIME_PROCESS`, `TIME_PHYSICS_PROCESS`, `TIME_FPS`, and `PHYSICS_3D_*`
   monitors return 0 (or 1.0) under a `--script` main loop** in this build. They
   were **not** used as a CPU signal. CPU cost was derived from **wall-clock
   delta** and **differential scenarios** (menu vs. sector vs. active sector).
4. **The release binary does not accept path overrides** (compiled without
   `disable_path_overrides`); therefore the probe **does not run on the exported
   binary**. The debug×release comparison was made via **process time difference**
   (`--quit-after`) and not via `--script`.
5. **Sub-frame allocations in GDScript** (`RefCounted` churn) are not directly
   observable; we use **object/node/resource counts** as a proxy (stable).
6. **`PERF_SUMMARY` in a window prints an `ERROR: 1 resources still in use` from
   audio teardown** (see §7) — a shutdown artifact with a real audio driver,
   **absent in headless**. It does not affect the gate.

---

## 3. Measured metrics — frame, render, and memory

Real window, vsync off, warmup 60 / measurement 300 frames. `frame_ms` is
CPU+submission (uncapped). "present ~5 ms" is the compositor-limited frame.

| Scenario | frame mean (ms) | p95 (ms) | max (ms) | draw calls (mean/max) | primitives (mean/max) | Static RAM (MB) | VRAM (MB) | nodes | objects |
|---------|-----------------|----------|----------|-----------------------|-----------------------|-------------------|-----------|-----|---------|
| menu | 0.396 | 0.589 | 0.861 | 11 / 11 | 586 / 586 | 82.78 | 36.72 | 27 | 1731 |
| sector01 | 0.739 | 1.004 | 1.604 | 17 / 17 | 268 / 268 | 92.37 | 114.34 | 150 | 2015 |
| sector01_active | 0.730 | 0.995 | 1.541 | 9.7 / 16 | 146 / 232 | 92.37 | 114.34 | 150 | 2015 |
| sector02 | 0.773 | 1.210 | 1.546 | 11 / 11 | 168 / 168 | 92.43 | 114.34 | 143 | 2008 |
| sector02_active | 0.782 | 1.212 | 2.774 | 14.1 / 18 | 204 / 260 | 92.70 | 114.59 | 143 | 2012 |
| pause | 0.741 | 1.068 | 1.251 | 27 / 27 | 1040 / 1040 | 92.80 | 114.74 | 150 | 2021 |
| game_over | 0.749 | 1.098 | 1.528 | 24 / 24 | 926 / 926 | 92.79 | 114.74 | 150 | 2021 |
| ending | 0.762 | 1.033 | 1.711 | 24 / 24 | 912 / 912 | 92.80 | 114.74 | 150 | 2021 |

Scene context (`_count_scene_nodes`):

- **sector_01:** 140 nodes, 17 `MeshInstance3D`, **7 lights** (includes the
  player's flashlight), 4 `Area3D`, 10 `StaticBody3D`, 1 `CharacterBody3D`.
- **sector_02:** 133 nodes, 18 `MeshInstance3D`, **4 lights**, 2 `Area3D`,
  10 `StaticBody3D`, 1 `CharacterBody3D`.
- Player: 1 `SpotLight3D` (flashlight, `shadow_enabled`, hidden by default).

Reading:

- **UI menus/overlays** have more draw calls/primitives than the sectors (e.g.,
  `pause` = 27 draw calls / 1,040 primitives) because the HUD uses `Control` with
  `draw` on canvas; still a negligible cost.
- **Active mode reduces** average draw calls (17 → 9.7 in sector 01) due to
  frustum culling when the camera turns — not a regression.
- **VRAM** rises from ~37 MB (menu) to ~114 MB (gameplay): textures (72 MB),
  buffers (26 MB), scene lump. Static RAM delta on entering gameplay ≈ **+9.6 MB**
  (sector meshes/lights/textures).

---

## 4. CPU cost per system (differential analysis)

Because the engine's time monitors do not work under `--script` (§2.3), per-system
cost was inferred from **differences between scenarios** + code reading. All
numbers below are **orders of magnitude**, not per-function instrumentation (we
did not modify gameplay scripts to measure).

| System | Where (file:line) | Observed cost | Notes |
|--------|----------------------|-----------------|-------|
| Player pipeline (input→HSM→`move_and_slide`→interaction→audio→light→hooks) | `scripts/characters/character_base.gd:59`, `:66`; `scripts/components/component.gd:81`,`:87` | ~0.33 ms (sector01 − menu) | A single `CharacterBody3D`; `_process` iterates camera + `_process_component` of 6 components |
| LevelManager (async sector load) | `scripts/main/level_manager.gd:182`,`:190`,`:192` | One-off peak on transition, ~0 steady-state | `load_threaded_request`; `queue_free` of old sector; persistent player repositioned |
| HUD | `scenes/ui/hud.tscn` | Included in UI total | No heavy `_process` |
| EventBus (signals) | `scripts/autoload/event_bus.gd` | Negligible | Signals connected/disconnected in pairs (§6) |
| Audio | `scripts/autoload/sound_manager.gd` | Negligible steady-state | 2 `AudioStreamPlayer`; `play_ui`/`set_music_context` |
| Physics (Jolt) | — | Not isolable (monitors=0) | 10 static bodies + 1 character per sector; frame delta ~0.3–0.4 ms |
| AI / LimboAI | `scenes/player/player.tscn` (only `LimboHSM`) | Included in player pipeline | **No AI agents in the sectors** — only the player HSM |

Key differences: `sector01` (0.739) − `menu` (0.396) ≈ **0.34 ms** = cost of
sector 01 world + player + physics. `sector01_active` ≈ `sector01` confirms that
movement/running/flashlight rotate within the same budget (culling offsets the
rest). `sector02_active` has the highest peak (2.77 ms) but the mean is 0.78 ms —
it is compositor noise, not sustained load.

---

## 5. Startup and load

`PERF_LOAD` (time from the script's first frame; **does not** include engine
boot):

| Metric | Real window | Headless |
|--------|-------------|----------|
| Menu ready | **37.1 ms** | 27.1 ms |
| Playable sector after request (`start_new_game`) | **184.8 ms** | 131.4 ms |
| Playable sector from script start | **226.2 ms** | 186.0 ms |

Sector load cost (~185 ms windowed) is dominated by `load_threaded_request` +
texture/mesh upload to the GPU (headless is ~53 ms faster for not uploading
VRAM). Comfortable order of magnitude; there is no blocking loading screen.

**Process boot (wall-clock, `--quit-after`):** debug ≈ **712 ms**; release ≈
**583 ms**. Release starts **~130 ms (~18%) faster** for not loading godot_ai's
`_mcp_game_helper` autoload and for packing an embedded `.pck`.

---

## 6. Allocations, node recreation, and leaks

**Leak test (`leak_cycles`, 20 round-trip transitions):**

| Metric | Base | Final | Δ | Peak |
|--------|------|-------|---|------|
| Objects | 2013 | 2012 | **−1** | — |
| Nodes | 150 | 150 | **0** | 150 |
| Orphans | 0 | 0 | **0** | 0 |
| Resources | 121 | 121 | **0** | — |
| Static RAM | 91.80 MB | 91.90 MB | **+0.10 MB** | — |

Headless: Δ objects 0, Δ memory +0.04 MB. **Conclusion: sector transition neither
recreates nor leaks nodes/resources.** Code evidence:

- `level_manager.gd:190` calls `queue_free()` on the previous sector before
  instantiating the new one (`:192`); the `Player` is persistent and only
  repositioned.
- `item_component.gd:64-67` calls `queue_free()` and clears the visual reference.
- Signals: 32 `connect` calls in code vs 24 lines of `is_connected`/`disconnect`
  — pairs in `pause_menu`, `game_over`, `ending`, and HUD (all disconnect in
  `_exit_tree`). No dangling connections.
- The `LoreReader` queue (`lore_reader.gd:24`,`:68`,`:104-105`) uses `Array` +
  `pop_front`; it is short and drained by `await`, with no unbounded growth.
- There is no `Timer.new()` or `instantiate()` inside `_process`/`_physics_process`
  anywhere (the two `instantiate` calls are on sector load and equipped item).

**Only memory finding (benign, shutdown only):** with a **real audio driver**, on
exit the engine reports:

```
WARNING: 2 ObjectDB instances were leaked at exit
ERROR: 1 resources still in use
  Leaked instance: AudioStreamWAV / AudioStreamPlaybackWAV
  Resource still in use: res://assets/audio/music/menu_loop.wav
```

`SoundManager` **cleans up** correctly in `_exit_tree`
(`sound_manager.gd:94-107`, `:143-145`), but the soundtrack's *playback* still
holds the `AudioStreamWAV` at the instant of `ObjectDB` teardown. **In headless
(Dummy driver) it does not occur** — `--headless --quit-after 3` generates
**0 ERROR/WARNING** — which is why the `tools/validate.sh` gate passes. It is
**teardown-only**, does not leak during gameplay, and does **not** accumulate.
Still, it is worth silencing (§9) to keep logs clean and avoid false alarms in CI
with real audio.

---

## 7. LimboAI with and without loading

LimboAI is a **native GDExtension** (4–6 MB per platform) and is the project
HSM's **base class**: `CharacterStateMachine extends LimboHSM` and states
`extends LimboState`. **Removing the addon breaks script parsing** — so the "without
LimboAI" comparison **is not viable without rewriting the HSM architecture**.

What was measured in a **non-destructive** way (throwaway micro-project in
`/tmp`, without touching the main project):

- **Isolated init cost:** minimal project without addon = **517 ms** (min of 8
  boots); with the same `.gdextension`/`.so` = **780 ms** → **≈ +263 ms one-time
  boot** (debug/editor lib, 6 MB; release uses the smaller 4 MB `.so`, so the
  real release cost tends to be lower). Validation: `ClassDB.class_exists` for
  `LimboHSM`/`LimboState` = `true` only with the addon present.
- **Steady-state cost:** only materializes when HSM nodes exist. The template
  creates **exactly 1** HSM (the player) and **there are no AI agents / behavior
  trees in the sectors** (grep in `scenes/` only finds `player.tscn`). Therefore
  LimboAI's ongoing cost is **inside** the player pipeline's ~0.33 ms.

Conclusion: LimboAI is **acceptable** — a one-time boot cost on the order of
**0.26 s** and per-frame cost limited to one HSM. Reassess only if NPCs with
behavior trees/navigation are added.

---

## 8. Debug (editor) × Release

Process-time comparison (`--quit-after 2` vs `--quit-after 3002`, vsync off), best
of 3 runs:

| Binary | Boot (ms) | Menu frame (ms) | FPS (menu, uncapped) |
|--------|-----------|--------------------|----------------------|
| Debug (editor 4.7.2) | ~712 | ~0.38 | ~2500–2700 |
| Release (`build/linux/HorrorTemplate.x86_64`) | ~583 | ~0.38 | ~2500–2700 |

- **Release boots ~130 ms faster** (without the `_mcp_game_helper` autoload;
  confirmed by `game.gd` declining release if the helper exists).
- **Steady-state frame is identical** (graybox menu, presentation-limited). There
  is no measurable FPS gain from release *in this template* because CPU cost is
  minimal; the gain is in **boot time and absence of tooling**.
- It was not possible to run the probe on release (path overrides disabled) and
  release always opens the initial scene (menu) — there is no way to switch to
  `game.tscn` via CLI. Sectors are identical in both binaries.

---

## 9. Budget — 60 FPS @ 1080p (APPROVED on 2026-12-08)

> **Status: APPROVED by the user/Technical Director on 2026-12-08.** The values
> below are the current production budget and are checked automatically by
> `tools/perf_check.sh` (see §13). The Phase 1 numbers were preserved.

Target: **16.67 ms/frame**, 1080p. Budget **per category**:

### Frame time (16.67 ms)

| Category | Budget | Actual measured | Status |
|-----------|-----------|-------------|--------|
| Gameplay logic (input/HSM/components/EventBus/HUD) | 3.00 ms | included in total | OK (total < 1 ms) |
| Physics (Jolt) | 2.00 ms | included in total | OK |
| Rendering (Forward+ submission + shadows) | 8.00 ms | included in total | OK |
| Audio | 0.50 ms | ~0 | OK |
| AI (LimboAI HSM/agents) | 1.00 ms | 1 HSM on the player | OK |
| UI/Presentation (menus/overlays) | 1.00 ms | ≤ UI overlay | OK |
| Reserve / jitter | 1.17 ms | — | — |
| **Total** | **16.67 ms** | **0.40–0.78 ms (p95 ≤ 1.21; max 2.77)** | **OK** |

### Render and memory

| Resource | APPROVED budget | Measured (graybox) | Headroom |
|--------|--------------------|------------------|----------|
| Draw calls / frame | **≤ 500** | 11–27 | ~18–45× |
| Triangles / frame | **≤ 1,000,000** | ~0.6–1.0 thousand (primitives) | ~1,000× |
| Static RAM | **≤ 300 MB** | 82.8–92.8 MB | ~3× |
| VRAM | **≤ 512 MB** | 36.7–114.7 MB | ~4.5× |
| Shadowed lights per sector | **≤ 3** (sector lights only; player flashlight is separate) | sector_01 = 3, sector_02 = 2 | at the limit in sector_01 — watch |
| Time to playable sector | **≤ 1,000 ms** (from load request) | ~185 ms | ~5× |

> **Calibration note:** the render/memory budgets reserve margin for **final
> art**. Today they are loose because the scene is graybox; the budget exists
> precisely to **contain final art** before it arrives.

---

## 10. Top 5 prioritized bottlenecks and risks

No current violations; the table is **anticipatory**, ordered by impact ×
probability. Effort/risk on a Low/Medium/High scale.

| # | Risk | Evidence | Potential impact | Effort | Risk | Suggested owner |
|---|-------|-----------|-------------------|---------|-------|----------------|
| 1 | **Final art still missing** — draw calls, triangles, and VRAM will multiply | Graybox: 11–27 draw calls, ~1k primitives, 115 MB VRAM | **High** (it is what can most blow the 16.67 ms) | Medium | Low | art-director + technical-artist |
| 2 | **Omni light shadows in Forward+** — each shadowed light adds passes | sector_01 ~3 omni `shadow_enabled` + flashlight `shadow_enabled` | **Medium** (scales with final art/lights) | Low | Low | technical-artist |
| 3 | **Presentation/compositor on a weak GPU** — trivial scene is already present-bound ~5 ms here; integrated GPUs/Steam Deck differ | menu: CPU 0.4 ms but ~5 ms presentation | **Medium** (validate on minimum target) | Low | Medium (we do not have the target) | engine-programmer + performance-analyst |
| 4 | **LimboAI boot cost (~0.26 s) + native dependency** | isolated init 517→780 ms | **Low–Medium** (one-time; affects boot only) | High to remove (rewrite HSM) | High | technical-director (keep) |
| 5 | **Benign audio leak on teardown** (real driver only) | `menu_loop.wav`/`AudioStreamPlaybackWAV` retained on exit | **Low** (dirty log / possible false alarm in CI) | Low | Low | sound-designer + engine-programmer |

---

## 11. Regressions since the last report

**None** — this is the project's **first** performance report (there is no prior
baseline). From here on, each merge to `main` should compare against this table
(§3) and/or run the probe to detect regression (see §12, item 1).

---

## 12. Phase 2 recommendations (low risk)

> This analyst **recommends and assigns**; does not implement directly.

1. **Store the baseline and automate the check** (devops-engineer +
   performance-analyst): store this report's `PERF_SUMMARY` lines and create a
   perf job **separate** from the gate (do not change `tools/validate.sh`) that
   runs `perf_probe` on CI hardware and fails if `frame_ms_p95` or `draw_calls`
   exceed the §9 budget.
2. **Vsync/fps policy for the shipping build** (engine-programmer): today the
   game does not cap FPS; in menus this burns GPU for nothing. Define vsync on
   (or `Engine.max_fps = 60`) as the production default — the probe uses uncapped
   only to measure.
3. **Per-sector shadow budget** (technical-artist): fix ≤ 3 shadowed lights per
   sector (2 omni + flashlight) and mark small props as `shadow_enabled = false`.
   Revisit when bringing in final art.
4. **Audio sanity on exit** (sound-designer + engine-programmer): explicitly
   release the soundtrack playback before quit (or document it as teardown-only)
   to keep logs clean in CI with real audio.
5. **Validation on minimum target** (performance-analyst): repeat the probe on an
   integrated GPU / Steam Deck and record the present-bound frame; today we only
   have the RX 6600M.
6. **When integrating final art:** run `perf_probe` for every asset batch and use
   LOD/occlusion if draw calls/triangles approach the budget.

---

## 13. Phase 2 — Hardening (2026-12-08)

Goal: make the base **ready for final art and for CI**, with no hotspot to fix (no
scenario violates the budget). Lean scope, executed in parallel with other
agents — **no gameplay/audio/scene file was touched**.

### 13.1 Changes

| File | Change | Nature |
|--------|---------|----------|
| `project.godot` | `display/window/vsync/vsync_mode=1` and `application/run/max_fps=0` (with pt-BR comments) | Production policy |
| `tools/perf_check.sh` | **New** perf job separate from the gate; validates the approved budget | Performance CI |
| `tools/perf_probe.gd` | (a) forces `Engine.max_fps=0` **always** (guarantees uncapped even in headless); (b) counts `scene_shadow_lights` and `scene_shadow_lights_sector` | Probe |
| `production/reports/polish-01-performance.md` | This report (approved budget + this section) | Documentation |

**Vsync/FPS policy rationale:**

- **vsync enabled (`vsync_mode=1`)** as the production default: avoids tearing and
  ties presentation to the monitor refresh. (It is Godot's default; now it is
  **explicit and documented**.)
- **`run/max_fps=0` (no global cap):** 60 FPS is the budget's **minimum** target,
  **not** a limit. Capping globally at 60 would (a) throttle the headless tests of
  the `tools/validate.sh` gate (which runs `--script` without the probe), making
  them slow, and (b) reduce smoothness on >60 Hz monitors. Vsync already limits
  presentation; CPU/submission has >20× margin.
- **The probe always measures uncapped**, regardless of policy:
  `_configure_window()` now sets `Engine.max_fps = 0` **before** any headless
  return and turns vsync off when there is a real window.

> **Recorded trade-off:** with vsync on and `max_fps=0`, a 144 Hz monitor runs the
> game at 144 FPS (above the 60 target). This is intentional (60 is a floor, not a
> ceiling). If the team wants to save GPU, the change point is `run/max_fps` (see
> §13.4, risk R2).

### 13.2 Performance job — `tools/perf_check.sh`

- **Separate from the gate**: not called by `tools/validate.sh`.
- **Modes**: `--headless` (default) and `--windowed`; accepts `GODOT_BIN` and
  `PERF_WARMUP`/`PERF_FRAMES`.
- **Scenarios**: `menu`, `sector01_active`, `sector02_active` (frame/render/RAM/
  shadows), `startup` (load), and `leak_cycles` (20 transitions).
- **Headless**: validates `frame_ms_p95`, RAM, load, leak, and shadowed light count
  per sector; **explicitly ignores** draw calls/primitives/VRAM ("dummy
  renderer").
- **Windowed**: validates **also** draw calls, primitives, and VRAM (real render).
- `set -euo pipefail`, pt-BR messages, robust parsing of `PERF_SUMMARY` /
  `PERF_LOAD` / `PERF_LEAK` / `PERF_ERROR`, exit **0/1**.

Commands:

```bash
# CPU/memory/startup/leak (no display)
tools/perf_check.sh --headless

# Full real render (requires display)
tools/perf_check.sh --windowed

# Alternative binary
GODOT_BIN=/caminho/godot tools/perf_check.sh --windowed
```

### 13.3 Results (before → after)

| Item | Before (Phase 1) | After (Phase 2) |
|------|----------------|-----------------|
| Vsync/FPS policy | Implicit vsync (default), unlimited FPS undocumented | **Explicit vsync = 1**, `max_fps=0` documented |
| Probe in headless | Could inherit an FPS cap if the project had one | **Always uncapped** (`max_fps=0` forced) |
| Shadowed lights/sector | Manual observation (§3) | Machine-checked `scene_shadow_lights_sector` metric |
| Budget check | Manual | **`tools/perf_check.sh`** (headless + windowed) |

Actual `perf_check` output:

- **Headless:** `RESULT: OK — 14 checks within the approved budget.`
  (exit 0). E.g., `frame_ms_p95` 6.95–8.01 ms; RAM 63.9–69.7 MB; startup
  `sector_from_request_ms=130.9 ms`; leak `delta_objects=0`, `delta_mem_mb=0.04`,
  orphans 0; `scene_shadow_lights_sector` = 3 (sector01) / 2 (sector02).
- **Windowed:** `RESULT: OK — 23 checks within the approved budget.`
  (exit 0). E.g., `draw_calls_max` 11–21; `primitives_max` 272–586;
  `video_mem_mb` 27.9–86.3; `frame_ms_p95` 0.47–0.85 ms; startup 181.5 ms.
- **Direct boot** `--headless --quit-after 3`: exit 0, **0** ERROR/WARNING.
- **Negative test** (temporary copy with `frame_ms_p95<=1.0`): returned
  `RESULT: FAILED — 3 of 11` and **exit 1**, proving the failure path.

> **Honest measurement note:** in headless there is a **floor of ~6.9 ms/frame**
> inherent to the main loop (even with `max_fps=0`), so headless `frame_ms_p95` is
> a CPU/stability proxy, not a fine GPU measurement. In windowed mode, the
> effective size varies with the WM (e.g., 1001×672 to 1205×1388 on this host);
> render counts and VRAM remain valid.

### 13.4 Residual risks

| # | Risk | Mitigation / observation |
|---|-------|------------------------|
| R1 | **sector_01 is exactly at the limit** of 3 shadowed lights | Any 4th shadowed light in the sector **fails `perf_check`** (intentional guard). Scene editing belongs to the technical-artist; the probe only measures. |
| R2 | **`max_fps=0` + vsync** lets >60 Hz screens run above 60 FPS (GPU spend) | Intentional (60 = floor). To save GPU, change `application/run/max_fps` (e.g., 60) — **technical-director decision**; a global cap affects headless tests. |
| R3 | **Benign audio leak on teardown** (real driver only) | **Not fixed** — `scripts/autoload/sound_manager.gd` belongs to the sound-designer (parallel). Recorded in §6 and §12.4. Absent in headless; does not affect headless `perf_check`. |
| R4 | **Shadow budget counts sector lights only**, excluding the player flashlight | Documented interpretation; the flashlight is the player's dynamic `SpotLight`, not a sector light. If the team wants to count it, adjust the rule in `perf_check.sh`. |
| R5 | **Single reference GPU** (RX 6600M) | Validate on minimum target (iGPU/Steam Deck) before release — §12.5. |
| R6 | Final art missing | Budgets already reserve margin; re-run `perf_check` for every asset batch. |

### 13.5 Recorded needs (files owned by others)

No forbidden file was edited. To close the pending items above in the future:

- **`scripts/autoload/sound_manager.gd` (sound-designer):** release the soundtrack
  playback before quit to eliminate the teardown ERROR with real audio.
- **`scenes/levels/sector_01.tscn` (technical-artist):** keep ≤ 3 shadowed lights
  in the sector; mark small props as `shadow_enabled=false`.

---

## Appendix A — How to reproduce

```bash
GODOT_BIN=/mnt/Xray256/Godot_v4.7.2-stable_linux.x86_64/Godot_v4.7.2-stable_linux.x86_64

# Frame + render + memory (real window => measures GPU)
for sc in menu sector01 sector01_active sector02 sector02_active pause game_over ending; do
  $GODOT_BIN --path . --resolution 1920x1080 --windowed \
    --script res://tools/perf_probe.gd -- --scenario=$sc --warmup=60 --frames=300 \
    | grep -E "PERF_SUMMARY|PERF_ERROR"
done

# Startup
$GODOT_BIN --path . --windowed --script res://tools/perf_probe.gd -- --scenario=startup | grep PERF_LOAD

# Leak / node recreation (20 sector transitions)
$GODOT_BIN --headless --path . --script res://tools/perf_probe.gd -- --scenario=leak_cycles | grep PERF_LEAK

# Official gate (unchanged)
tools/validate.sh
```

## Appendix B — Files touched

**Phase 1:**
- **Created:** `tools/perf_probe.gd` (reusable probe, pt-BR, outside the gate).
- **Created:** `production/reports/polish-01-performance.md` (this report).

**Phase 2 (Hardening, 2026-12-08):**
- **Modified:** `project.godot` — **only** `display/window/vsync/vsync_mode=1`
  and `application/run/max_fps=0` (+ pt-BR comments). No other key changed.
- **Created:** `tools/perf_check.sh` — perf job separate from the gate (headless/windowed).
- **Modified:** `tools/perf_probe.gd` — `max_fps=0` always + sector shadowed light
  count (`scene_shadow_lights_sector`).

- **Not modified:** scenes, gameplay/audio scripts, balance,
  `addons/godot_ai`, `addons/**`, export pipeline, `tools/validate.sh`,
  `tests/**`, `README.md`.
- **Needs for other owners:** see §13.5 (sound_manager, sector_01).
