# ADR-0008: Player preferences and options panel

## Status
Accepted

## Date
2026-12-09

## Context

The template had an options panel only as a placeholder in the main menu.
It lacked per-bus volume, sensitivity, Y-axis inversion, FOV, and persistence
across sessions (S1-08). ADR-0003 fixed four game autoloads and asked to
avoid proliferating singletons, so adding preferences needs an explicit
decision.

### Constraints

- Godot 4.7.2, no external dependency.
- The panel must work in the menu and in pause (paused tree).
- Preferences cannot change gameplay state or duplicate `GameManager` state.
- The `tools/validate.sh` gate must not emit `ERROR`/`WARNING`.
- Volumes must respect `default_bus_layout.tres`; changing the layout must not
  erase the player's adjustment.

## Decision

Create the **`SettingsManager`** autoload (`scripts/autoload/settings_manager.gd`),
with the single responsibility of persistent preferences:

- Linear volume per bus (`Master`, `Music`, `SFX`, `UI`, `Ambience`), applied
  as a multiplier over the layout's base volume; 0% uses real mute.
- Look sensitivity, Y-axis inversion, and base FOV.
- Persistence in `user://settings.cfg` via `ConfigFile`, loaded in `_ready`.
- `changed` signal for interested consumers.
- No reference to `GameManager`, `ItemManager`, or `SoundManager`.

The camera resolves the autoload once in `on_initialized()` and reads sensitivity,
inversion, and FOV per frame. The `scenes/ui/options_menu.tscn` panel is reused
by the main menu and pause; it builds controls at runtime, saves on
close/exit, and exposes “Restore Defaults”.

## Alternatives

### Alternative 1: Store preferences in `GameManager`

- **Pros:** no new autoload.
- **Cons:** mixes session state with player configuration; `GameManager`
  would depend on `AudioServer` and persistence.
- **Rejection Reason:** violates the responsibility boundary of ADR-0003.

### Alternative 2: In-memory configuration only

- **Pros:** simple and no disk writes.
- **Cons:** the player loses everything when closing the game.
- **Rejection Reason:** the acceptance criterion requires persistence.

### Alternative 3: One autoload per area (audio, input, camera)

- **Pros:** maximum separation.
- **Cons:** three singletons for a small, cohesive set of preferences.
- **Rejection Reason:** proliferation of autoloads with no real gain.

## Consequences

### Positive

- Preferences are isolated in a single owner, testable without loading gameplay.
- `default_bus_layout.tres` remains the mix reference; the player adjusts
  a multiplier on top.
- The same panel serves menu and pause, without duplicating scene/script.

### Negative

- There is now a fifth game autoload (in addition to the four in ADR-0003).
- FOV and sensitivity are read per frame by the camera; negligible cost,
  but it is a direct dependency of the camera on the autoload (resolved once).

### Risks

- **Corrupted preferences file:** `load_settings()` keeps defaults and
  does not crash the game.
- **Missing bus:** `_apply_bus_volume()` ignores the bus without error.
- **Test contaminating the real session:** `settings_smoke.gd` saves and restores the
  original snapshot.

## Implementation Notes

- `project.godot [autoload]`: `SettingsManager` after `SoundManager`.
- `scripts/autoload/settings_manager.gd`: state, persistence, and application.
- `scripts/ui/options_menu.gd` + `scenes/ui/options_menu.tscn`: reusable UI.
- `scripts/components/camera/camera_component.gd`: consumes the preferences.
- `tests/settings_smoke.gd`: bounds, bus application, persistence, reset, and
  options scene.

## Amendment 2026-12-10 — Base accessibility (S1-10)

The same preferences boundary was extended to cover accessibility, without
creating another autoload or duplicating state.

### Decision

- **Text scale 100%–150%** applied by `scripts/ui/ui_scale.gd`, which
  multiplies the base font size via theme override and stores the original
  value in metadata to avoid accumulating on reapplication. The global font
  fallback is also adjusted.
- **Remapping keyboard keys and gamepad buttons** for forward, backward, left,
  right, run, interact, flashlight, and status. The manager replaces only
  keyboard and button events in `InputMap`, preserving analog axes,
  mouse, `pause`, `zoom`, and menu navigation (`ui_accept`/`ui_cancel`).
- **Input conflict** swaps the inputs between the two remappable actions, on
  the same device, without leaving an action without a key or button.
- **Reduce motion** turns off camera bob, sway, and roll and zeroes pending
  shake; speed and gameplay do not change.
- **Narration captions** control only the visibility of the transcript for
  entries with `LoreEntry.audio`. Narration plays on the `UI` bus; text-only lore
  remains always visible.
- **Persistence** of scale, reduce motion, captions, keys, and buttons in the
  same `user://settings.cfg`, with “Restore Defaults” including the new
  settings.

### Consequences

- The panel now has Audio, Controls, and Accessibility tabs; the Controls tab
  shows separate keyboard and gamepad columns and each tab uses vertical scrolling
  with `follow_focus`, so it works at 720p even with text at 150%.
- `SettingsManager` still does not reference other autoloads: the camera queries
  `reduce_motion` per frame and `LoreReader` reacts to the `changed` signal.
- `tests/accessibility_smoke.gd` covers bounds, application without accumulation,
  persistence, keyboard/gamepad remapping with conflict and reset, gamepad A
  button zero index, and captions with narration.

## Related

- ADR-0003 (autoload boundaries) — this ADR adds a justified exception
  and should be read together with it.
- S1-08 (options menu and persistence).
- S1-10 (base accessibility).
