# Horror Template

A production-minded **first-person atmospheric horror template** for **Godot 4.8**, built on a component architecture and a hierarchical state machine (LimboAI).

> **This is a development starter, not a finished game.** The demo uses graybox
> geometry and CC0 placeholder audio. The architecture, UI, accessibility,
> localization, tests and export pipeline are implemented and validated; the
> content is yours to replace.

**Languages:** English · [Português (BR)](README.pt-BR.md) · [Español](README.es.md)

---

## What you get

- **Component-based character**: camera, movement, interaction, items, flashlight, audio and input as isolated components.
- **Deterministic HSM** (LimboAI 1.8.1) driven by `CharacterBase` on a fixed pipeline point.
- **Game autoloads**: `EventBus`, `ItemManager`, `GameManager`, `SoundManager`, `SettingsManager`.
- **Data resources**: `CharacterDefinition`, `MovementData`, `SectorData`, `ItemDefinition`, `LoreEntry`.
- **Environment triggers**: `DeathTrigger`, `EndingTrigger`, `SectorGate`, `PickupItem`.
- **Full UI flow**: main menu, HUD, pause, lore reader, game over and endings.
- **Sector streaming** with `LevelManager`, asynchronous load and spawn points.
- **Accessibility**: text scale 100–150%, keyboard/gamepad remapping, reduced motion, lore subtitles, non-verbal sound captions and optional gamepad haptics.
- **Localization**: `pt_BR` (source/fallback), `en` and `es` through `translations/strings.csv`, switchable at runtime.
- **Two-sector demo**: 2 items, 2 lore entries, gate, death trigger and ending.
- **Headless test suite** and `tools/validate.sh` gate (fails on any `ERROR`/`WARNING`).
- **Linux/X11 export pipeline** with a clean staging that strips development tools.

## Requirements

- **Godot 4.8-stable** (Forward+, Jolt Physics).
- **Linux, Windows or macOS** to open and run the project.
- The **LimboAI 1.8.1** GDExtension is bundled in `addons/limboai`.
- Only the **Linux/X11 export preset** ships by default. Windows/macOS exports need their own presets and Godot export templates.

## Quick start

1. Download and extract the zip.
2. Open Godot 4.8, choose **Import**, select `project.godot` and click **Import & Edit**.
3. Press **F5** (or the Play button).

The first open imports assets and may take a moment. If the project asks for a
main scene, use `res://scenes/ui/main_menu.tscn`.

## Controls

| Action | Keyboard / Mouse | Gamepad |
|---|---|---|
| Move | `W` `A` `S` `D` | Left stick |
| Look | Mouse | Right stick |
| Run | `Shift` | Right trigger |
| Interact | `E` | `X` / Square |
| Flashlight | `F` | `Y` / Triangle |
| Status | `T` | `B` / Circle |
| Zoom | Right mouse | Right shoulder |
| Pause | `Esc` | `Start` |

All main actions can be remapped in **Options → Controls**. `E` and the gamepad
interact button also confirm the focused control in menus.

## Project layout

```
project.godot
export_presets.cfg          # Linux/X11 preset
addons/limboai/             # HSM and behavior trees (MIT)
assets/                     # Placeholder art and CC0 audio
docs/                       # Full guides and ADRs
resources/                  # Character, item, lore and sector data
scenes/                     # Player, levels, main game and UI
scripts/                    # Components, autoloads, UI and environment
tests/                      # Headless runner and smoke tests
tools/                      # Validation, export, performance and audio generators
```

The full development guide (in Portuguese) is available as
[`README-completo.pt-BR.md`](README-completo.pt-BR.md).

## Validation

```bash
# Full gate: import, boot, runner and smoke tests (fails on ERROR/WARNING)
GODOT_BIN=/path/to/godot tools/validate.sh

# Focused tests
GODOT_BIN=/path/to/godot tools/validate.sh
godot --headless --path . --script res://tests/content_smoke.gd
```

## Exporting

```bash
GODOT_BIN=/path/to/godot tools/export_release.sh
```

The script creates a clean staging, removes the development addon and validates
the exported binary. Output: `build/linux/`.

To ship Windows or macOS builds, add the corresponding preset in
**Project → Export**, install the Godot 4.8 export templates and export normally.
The project is engine-agnostic to the host OS; only the preset list is
Linux-only by default.

## Localization

`translations/strings.csv` is the single source of truth. The columns are the
locale codes; every `text` and interaction prompt in scenes uses a key. To add a
language or edit a string, follow `docs/guides/localizacao.md`, then reimport the
translation resources.

## Accessibility

- Text scale from 100% to 150%, persisted in `user://settings.cfg`.
- Keyboard and gamepad remapping for the main actions.
- Reduced motion disables camera bob and shake.
- Lore narration subtitles and non-verbal sound captions are separate options.
- Optional gamepad haptics; no vibration without a connected controller.

## License and credits

- **Code:** MIT — see [`LICENSE`](LICENSE).
- **Audio placeholders:** CC0 1.0 — see [`assets/audio/CREDITS.md`](assets/audio/CREDITS.md).
- **LimboAI:** MIT — see [`addons/limboai/LICENSE.md`](addons/limboai/LICENSE.md).
- **Godot Engine:** MIT.

Replace the placeholders with your own assets and keep the third-party notices
when distributing a derived game.

## Known limitations

- Graybox art, synthetic CC0 audio and demo narrative; not production content.
- No combat, enemies, HP, damage or respawn by design.
- Only the Linux/X11 export preset is configured.
- The signature moment and demo sectors are example content, meant to be
  replaced or removed when deriving your project.

## Feedback

Use the itch.io page comments or the repository issue tracker. Bug reports with
the Godot version, OS and the output of `tools/validate.sh` are the most useful.
