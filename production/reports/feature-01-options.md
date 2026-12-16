# Feature 01 — Options Menu and Preferences (S1-08)

> **Date:** 2026-12-09
> **Owner:** UI Programmer + Godot Specialist (execution in main agent)
> **Status:** Completed and validated

## 1. Objective

Replace the options placeholder with a functional panel, with preferences
persistent across sessions and applied immediately to audio and camera.

## 2. Delivered scope

| Preference | Range | Where it is applied |
|---|---|---|
| Overall volume (`Master`) | 0–100% | `AudioServer` |
| Music | 0–100% | `Music` bus |
| Effects | 0–100% | `SFX` bus |
| Interface | 0–100% | `UI` bus |
| Ambience | 0–100% | `Ambience` bus |
| Look sensitivity | 25–300% | camera (mouse and analog) |
| Invert Y axis | on/off | camera |
| Field of view | 60–100° | camera |

Extras: **Restore defaults** button, automatic saving on close/exit, and the
same panel in the main menu and pause menu.

## 3. Architecture

- **`SettingsManager`** (autoload): state + `ConfigFile` in
  `user://settings.cfg`; volumes are linear multipliers over the layout;
  0% uses a real mute.
- **`scenes/ui/options_menu.tscn` + `scripts/ui/options_menu.gd`**: reusable
  panel; controls built at runtime; `open()`/`close()` and `closed` signal;
  `process_mode = ALWAYS`.
- **`camera_component.gd`**: resolves the manager once in `on_initialized()` and
  reads sensitivity, inversion, and FOV per frame. Zoom follows the base FOV.
- **`main_menu.gd` / `pause_menu.gd`**: publish the intent to open and restore
  focus on close.
- **ADR-0008** records the decision and the justified exception to ADR-0003.

## 4. Persistence and safety

- A missing/corrupt file keeps the defaults.
- Values are clamped to their limits on load and on set.
- A nonexistent bus is ignored without error.
- The test saves and restores the player snapshot so it does not contaminate
  sessions.

## 5. Tests

New `tests/settings_smoke.gd`, integrated into `tools/validate.sh`:

- Sensitivity and FOV limits; `changed` signal.
- 50% volume = -6 dB over the layout; 0% = mute; restoring reactivates the bus.
- Persistence: saves, changes memory, and reloads from file.
- Reset to defaults.
- Options scene: 8 controls, opens/closes and emits `closed`.

`tests/ui_smoke.gd` also opens/closes the panel in the menu and pause menu before
continuing the flow, ensuring the integration does not lock up the game.

## 6. Results

| Check | Result |
|---|---|
| `tools/validate.sh` | OK — 7 steps, no `ERROR`/`WARNING` |
| `settings_smoke.gd` | OK |
| `ui_smoke.gd` (menu/pause + options) | OK |
| `runner.gd` | 99 passed, 0 failed |
| `perf_check.sh --headless` | 14 OK |
| `perf_check.sh --windowed` | 23 OK |
| `tools/export_release.sh` | OK — boot + release smoke |

## 7. Files

**New:**
- `scripts/autoload/settings_manager.gd`
- `scripts/ui/options_menu.gd`
- `scenes/ui/options_menu.tscn`
- `tests/settings_smoke.gd`
- `docs/architecture/adr-0008-preferencias-e-opcoes.md`
- `production/reports/feature-01-options.md` (this file)

**Modified:**
- `project.godot` (`SettingsManager` autoload)
- `scenes/ui/main_menu.tscn`, `scenes/ui/pause_menu.tscn`
- `scripts/ui/main_menu.gd`, `scripts/ui/pause_menu.gd`
- `scripts/components/camera/camera_component.gd`
- `tests/ui_smoke.gd`, `tests/README.md`, `tools/validate.sh`
- `README.md`, `docs/architecture/adr-0003-fronteiras-dos-autoloads.md`
- `production/sprints/sprint-01.md`
