# Visual Polish Report — Horror Template (PHASE 3 / team-polish)

> **Date:** 2026-12-08  
> **Owner:** Technical Artist  
> **Scope:** first pass of visual atmosphere/feedback (graybox) in sectors 01/02, player, and interaction HUD.  
> **Constraints respected:** no external assets of uncertain license; no edits to `project.godot`, `tools/**`, audio/bus/sound_manager, EventBus, LevelManager, Game, interaction_component, tests, README, sprints, addons. No `tools/validate.sh`, `--editor --quit`, or `tools/export_release.sh` executed.

## 1. Visual direction (restrained, coherent with graybox)

Goal: reinforce industrial/liminal horror reading without redoing art.

- **Tone:** cold, low color contrast, heavy shadows, short fog to "erase" the background.
- **Light guide:** warm amber = area of interest/collection; blue cold = exit; red = danger (void). The player's flashlight remains the reading tool.
- **Legibility:** "EXIT"/"DO NOT STEP" signs more visible; subtle highlight on the focused item.
- **Comfort:** bob/sway and shake are small and can be disabled via exports; no shake on the ending.

## 2. Changes by file/scene

| File | Change | Reason / cost |
|---|---|---|
| `scenes/main/game.tscn` (only `WorldEnvironment`) | Adjusted environment: `ambient_light_energy` 0.35→0.28, colder ambient color, `tonemap_exposure` 1.05, `adjustment` on (brightness 0.98, contrast 1.12, saturation 0.85), light `fog_enabled` (`density` 0.012, dark color, `volumetric_fog_enabled=false`, `ssao_enabled=false`, `glow_enabled=false`). | More oppressive atmosphere at low cost. Non-volumetric fog and no SSAO/glow avoids heavy post-processing cost. |
| `scenes/levels/sector_01.tscn` | `LightCold` (exit) slightly colder/brighter (0.9→1.1, range 8.0→8.5) to guide the exit; `LightVoid` got subtle flicker via script; `ExitSign`/`VoidWarning` plates with more legible modulate. Flicker ExtResource added. | Reading guide + localized tension at the danger. No new lights. |
| `scenes/levels/sector_02.tscn` | `LightExit` reinforced (1.6→1.8, range 8.0→8.5) with very light flicker; `ExitSign` more legible. Flicker ExtResource added. | Reinforces the escape objective; keeps budget. |
| `scenes/player/player.tscn` | Added `InteractionHighlight` node (Node) with highlight script. No change to physics/input/collision/camera/audio. | Visual interaction feedback without touching `interaction_component.gd`. |
| `scripts/components/camera/camera_component.gd` | Subtle bob/sway based on the body's actual horizontal velocity (not input) + short shake on `EventBus.player_died`; both disableable via exports (`bob_enabled`, `shake_enabled`). Smooth return to rest; no bob when gameplay is disabled. Preserves existing pitch/yaw. | Restrained juice; no motion sickness due to low default; no gameplay change. |
| `scripts/components/light/light_flicker.gd` (**new**) | Deterministic flicker (sines) modulating `light_energy` around the base value; exports to enable/adjust. No per-frame allocation, no Timer/Random per tick. | Negligible cost (1 calculation/frame per scripted light). |
| `scripts/vfx/interaction_highlight.gd` (**new**) | Listens to `EventBus.interaction_focus_changed`; applies shared additive Fresnel `material_overlay` to the focused target's `MeshInstance3D`; accepts `highlight_mesh` metadata for targets without their own mesh (gates); clears on focus loss/exit. Does not allocate material per focus. | S1-13: focus feedback. 1 extra draw only on the focused target. |
| `assets/shaders/interaction_highlight.gdshader` (**new**) | Spatial `unshaded`, `blend_add`, `depth_draw_never`, `cull_disabled` shader; fresnel + soft pulse. | Cheap and legible over graybox. |
| `scripts/ui/hud.gd` | **Not modified** (per ownership). | — |
| `scripts/components/interaction/interaction_component.gd` | **Not modified** (per constraint). | — |

## 3. Light and shadow count (per sector)

### Sector 01 (`sector_01.tscn`)
| Light | Type | Shadow | Observation |
|---|---:|---:|---|
| LightWarm | OmniLight3D | **YES** | Warm/item zone |
| LightCold | OmniLight3D | **YES** | Exit guide |
| LightVoid | OmniLight3D | **YES** | Danger (subtle flicker) |
| LightFill | OmniLight3D | no | Cheap fill |
| PickupItem Glow (x2 instances) | OmniLight3D | no | Already existing, shadow off |

**Sector 01 total:** 4 Omni lights in the scene, **3 with shadows**.

### Sector 02 (`sector_02.tscn`)
| Light | Type | Shadow | Observation |
|---|---:|---:|---|
| LightWarm | OmniLight3D | **YES** | Center |
| LightExit | OmniLight3D | **YES** | Exit guide (light flicker) |
| LightFill | OmniLight3D | no | Fill |

**Sector 02 total:** 3 Omni lights in the scene, **2 with shadows**.

### Player (`player.tscn`)
| Light | Type | Shadow | Observation |
|---|---:|---:|---|
| Flashlight | SpotLight3D | **YES** | Off by default (`visible=false`); controlled by LightComponent. |

**Budget:** ≤3 shadowed lights per sector — **MET** (3 in sector 01, 2 in sector 02; player flashlight is single and under player control). No shadows on small props.

## 4. Estimated cost

- **Non-volumetric fog + adjustment:** low fixed screen post-processing cost (1 environment fog/adjustment pass). No SSAO, no glow, no volumetric fog.
- **Flicker:** 2 scripted lights (1 per sector), ~a few trigonometric operations/frame per light. Negligible.
- **Interaction highlight:** 1 shared `ShaderMaterial` + 1 extra draw only while a target with `MeshInstance3D` is focused. Zero allocation per frame.
- **Bob/sway/shake:** simple arithmetic in camera `_process`; no extra nodes.
- **Draw calls/primitives:** no new meshes; overlay adds at most 1 draw when active.
- **VRAM:** no new textures.

Estimate: expected impact well below the baseline margin (`polish-01-performance.md`: 0.40–0.78 ms frame; 16.67 ms budget). Needs confirmation from the performance-analyst in the next measurement pass.

## 5. Disable flags/parameters (graceful degradation)

| Effect | Where | Flag/parameter | Default |
|---|---|---|---|
| Camera bob/sway | `CameraComponent` (CameraComponent on player) | `bob_enabled` | `true` |
| Death shake | `CameraComponent` | `shake_enabled` | `true` |
| Bob intensity/frequency | `CameraComponent` | `bob_amplitude`, `bob_sway`, `bob_frequency`, `bob_run_multiplier`, `bob_return_speed` | restrained values |
| Shake intensity/duration | `CameraComponent` | `shake_intensity`, `shake_duration` | 0.03 / 0.22s |
| Interaction highlight | `InteractionHighlight` (player.tscn) | `enabled`, `highlight_color` | `true` |
| Per-light flicker | `LightVoid`/`LightExit` node | `enabled`, `flicker_amount`, `flicker_speed`, `dip_strength` | `true` (light) |
| Fog/adjustment/tonemap | `WorldEnvironment` in `game.tscn` | `Environment` properties (`fog_enabled`, `adjustment_enabled`, etc.) | fog+adjustment on, SSAO/glow/volumetric off |

There is no options menu yet; the exports are ready for future wiring.

## 6. Verification commands executed

```bash
# Quick boot/headless (does not touch .godot invasively beyond normal)
GODOT=/mnt/Xray256/Godot_v4.7.2-stable_linux.x86_64/Godot_v4.7.2-stable_linux.x86_64
$GODOT --headless --path . --quit-after 3

# UI smoke (existing)
/usr/bin/timeout 120 $GODOT --headless --path . --script res://tests/ui_smoke.gd

# Content smoke (existing)
/usr/bin/timeout 180 $GODOT --headless --path . --script res://tests/content_smoke.gd
```

**Results:** `--quit-after 3` OK (clean boot). `tests/ui_smoke.gd` **PASS** (all checks OK). `tests/content_smoke.gd` **PASS** ("OK: content S1-04 validated").

I did not run `tools/validate.sh`, `--editor --quit`, or `tools/export_release.sh` (conflict with parallel work in the same `.godot`).

## 7. Risks / pending items

1. **Highlight on gate/door (resolved)**: `SectorGate` is an `Area3D` without a child `MeshInstance3D`. `InteractionHighlight` now accepts `highlight_mesh` metadata (NodePath relative to the target), and gates point to the sibling mesh: `GateToSector02` → `../DoorPanel` and `ReturnGate` → `../ReturnPanel`. No change to interaction/gameplay.
2. **Global fog in `WorldEnvironment`**: affects both sectors (loaded under the same `game.tscn`), which is coherent here; if there are external/daytime sectors in the future, move Environment to per-sector.
3. **Camera bob uses actual horizontal velocity**: avoids swaying while standing against a wall; the "running" heuristic uses a speed threshold (>3.6). If `MovementData` changes a lot, the threshold may become slightly misaligned (visual only).
4. **Did not measure performance with perf_probe**: the tool belongs to the performance-analyst and `.godot` is in parallel use. Theoretical cost is low (see section 4).
5. **Potential merge conflict**: `game.tscn` (WorldEnvironment) was edited by me; the performance-analyst reported they would work on `project.godot` and `tools/perf_check.sh` — no file overlap. Sound-designer works on audio/bus/sound_manager — no overlap.
6. **Audio leak warning on exit** (pre-existing, documented in the performance report): unrelated to visual changes.

## 8. New files

- `assets/shaders/interaction_highlight.gdshader`
- `scripts/vfx/interaction_highlight.gd`
- `scripts/components/light/light_flicker.gd`
- `production/reports/polish-01-visual.md` (this report)
