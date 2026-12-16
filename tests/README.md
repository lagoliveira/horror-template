# Headless Tests

The project uses `SceneTree` tests run by Godot itself, with no external
framework. The main gate is `tools/validate.sh`; smoke tests remain
available for focused debugging.

## Requirements

- Godot 4.8 with `--headless` support.
- Default binary:
  `/mnt/Xray256/Godot v4.8 stable/Godot v4.8 stable`
- To use another binary:

```bash
GODOT_BIN=/path/to/godot tools/validate.sh
```

## Validation Gate

```bash
tools/validate.sh
```

The script runs, in this order:

1. `--headless --editor --quit` — imports and compiles the project.
2. `--headless --quit-after 3` — starts the main scene for a few frames.
3. `tests/runner.gd` — unit and integration cases.
4. `tests/audio_smoke.gd` — audio streams, loops, buses, routing, and ducking.
5. `tests/settings_smoke.gd` — persistent preferences and options panel.
6. `tests/localization_smoke.gd` — translations, locale, fallback, and coverage.
7. `tests/accessibility_smoke.gd` — text scaling, remapping, and subtitles.
8. `tests/ui_smoke.gd` — focused UI flow.
9. `tests/content_smoke.gd` — focused content, sectors, and triggers.

The gate fails if any stage returns a non-zero exit code **or** if the
log contains `ERROR` or `WARNING`. For this reason, tests must not exercise paths
that emit an expected error/warning; use test APIs that do not log (for example,
`LevelManager.try_register_sector()`).

## Continuous Integration

The workflow [`.github/workflows/ci.yml`](../.github/workflows/ci.yml) runs on
push to `main`, pull requests, and manual runs:

- **Gate headless:** installs dependencies, downloads the pinned Godot 4.8, and runs
  `tools/validate.sh`.
- **Export Linux:** downloads the official templates, runs `tools/export_release.sh`,
  and publishes `build/linux/` as an artifact.

The Godot binary is not versioned; CI fetches it from the official release. Locally,
use `GODOT_BIN=/path/to/godot tools/validate.sh`.

## Main Runner

```bash
godot --headless --path . --script res://tests/runner.gd
```

The runner prints `PASS`/`FAIL` per check and a final summary. It exits with `0`
when everything passes and `1` if any check fails. Current coverage:

| Case | Coverage |
|---|---|
| Unit — `ItemManager` | Item/lore registration, idempotent collection, signals emitted once, lore completion, ending readiness, session reset. |
| Unit — `LevelManager` | Valid sector registration, rejection of null/invalid sectors and of duplicates without overwriting. |
| Integration — menu | Boot into `MENU`, `interact` mirrored to `ui_accept`, starting a game with physical E. |
| Integration — content | Loading `game.tscn`/`sector_01`, HUD, lore queue with two unlocks in the same frame, automatic ending, and restart. |
| Integration — pause/death | `pause_requested`, gamepad resume, `trigger_game_over`, visible screens, and return to the menu. |
| Integration — sectors/triggers | `SectorGate` to `sector_02`, repositioning at the spawn, `EndingTrigger`, and `DeathTrigger`. |

## Focused Smoke Tests

Useful when one area fails and you want a smaller log:

```bash
godot --headless --path . --script res://tests/ui_smoke.gd
godot --headless --path . --script res://tests/content_smoke.gd
godot --headless --path . --script res://tests/audio_smoke.gd
godot --headless --path . --script res://tests/settings_smoke.gd
godot --headless --path . --script res://tests/localization_smoke.gd
godot --headless --path . --script res://tests/accessibility_smoke.gd
```

`content_smoke.gd` also validates the signature moment: after closing the
`lore_b` reader, the game remains in `RUNNING`, the non-positional pressure fires, the
passage panel opens, the corridor light goes out, the music is ducked, the second
knock plays at 1.8 s, and only then is the automatic ending emitted (ADR-0011). The
test also verifies that closing the lore does not play `ui_resume`, that L2 uses
`sfx_signature_distant_door_01.wav`, that `_light_failure_fired` and the L3 stream
are active, and that subtitles and vibration are requested.

`audio_smoke.gd` also ensures that `game.tscn` has no fixed
`AudioListener3D`: the Player's `Camera3D` must be the 3D listener, so
that positional sounds follow the player and rotate with the camera. It also verifies that
`item_pickup` points to `sfx_item_evidence_01.wav` (collection as evidence).

## Localization

`tests/localization_smoke.gd` validates S1-11:

- all three translations (`pt_BR`, `en`, `es`) load and match
  `translations/strings.csv` with columns `keys,en,pt_BR,es`;
- every key has non-empty text in all three languages and formatting placeholders
  (`%s`, `%d`) are consistent;
- `TranslationServer` switches locale and any unsupported locale falls back to
  `en`;
- every `text`/`interaction_prompt` in `.tscn` and every player-facing field in
  `.tres` is an existing key;
- a real scene resolves the title via `atr()`.

The test restores the locale so it does not contaminate the other suites. To add
a language or a string, follow `docs/guides/localizacao.md`.

## Preferences and Options

`SettingsManager` (autoload) stores linear volume per bus (`Master`, `Music`,
`SFX`, `UI`, `Ambience`), look sensitivity, Y-axis inversion, FOV, text
scale, reduce motion, narration subtitles, sound subtitles,
vibration, and keys and gamepad buttons in `user://settings.cfg`. Volumes are
multipliers over the volume defined in `default_bus_layout.tres`; 0%
actually mutes the bus. The camera queries sensitivity, inversion, FOV, and
reduce motion from the manager.

`scenes/ui/options_menu.tscn` is reused in the main menu and in pause. It
builds the controls at runtime, saves on close/exit, and restores defaults.
`settings_smoke.gd` saves and restores the original values so as not to contaminate
real sessions.

## Accessibility

`tests/accessibility_smoke.gd` covers the S1-10 and P2 accessibility baseline:

- text scale limits (100%–150%) and application without accumulating overrides;
- persistence of scale, reduce motion, narration subtitles, sound
  subtitles, vibration, and keys;
- keyboard and gamepad remapping in `InputMap`, with conflict swapping,
  restoration, and preservation of analog axes (including the A button, index zero);
- lore reader with narration: visible transcript with subtitles on, hidden
  for entries with audio when off, and always visible for text-only lore;
- capture in the options menu: the Gamepad column records the button and updates the label;
- sound subtitles: HUD panel, two-entry queue, key resolution, and
  disabled option ignoring the request;
- vibration: `haptic_pulse_count` increases with the option on and does not change when off
  (headless has no gamepad; the test checks the wiring, not the motor).

The test uses a synthetic `LoreEntry` with `ui_confirm.wav`, saves and restores the player
snapshot, and waits for the audio server to release playback before
finishing (avoids `WARNING`/`ERROR` on teardown in the gate).

## How to Add a Case

1. Prefer real project resources (`item_a.tres`, `sector_01_data.tres`) to
   test the contract the game uses.
2. Use `_check(condition, message)` to record a check; failures use
   `push_error` and fail the exit code.
3. In `--script` mode, the file is compiled before autoloads. Therefore:
   - access autoloads via `root.get_node("GameManager")` and `call()`;
   - do not statically reference scripts that use autoloads (e.g.,
     `LevelManager`) — load them with `load("res://...")` at runtime;
   - purely data class names (`ItemDefinition`, `LoreEntry`,
     `SectorData`) can be used normally.
4. Avoid calling functions that emit an expected `push_error`/`push_warning`. If
   you need to test rejection, expose a path without logging, such as
   `try_register_sector()`.
5. Run `tools/validate.sh` before finishing the change.

## Audio in Headless

The headless audio driver is Dummy. `SoundManager` keeps routing and assigned
streams, but does not start playback so as not to leave live playbacks at
teardown. `audio_smoke.gd` validates streams, loops, volumes, and routing; the
subjective mix balance requires manual listening in a windowed run.

## Exported Binary Validation

The `--release-smoke` mode is embedded in the game and only acts when the binary is started
with `-- --release-smoke`: the menu prints `RELEASE_SMOKE_MENU`, starts a new
game, and, when loading `sector_01`, prints `RELEASE_SMOKE_OK` and exits.
`tools/export_release.sh` uses this mode after export and fails if the binary
does not boot, does not reach the sector, or if the log references `godot_ai` /
`_mcp_game_helper`. In normal runs the argument does not exist and the game
flow does not change.
