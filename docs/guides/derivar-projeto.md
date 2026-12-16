# How to derive a project from the template

This guide walks through the path to **copy the template and turn it into your game**:
rename it, remove the demo, replace the protagonist and content, validate, and export.
Follow it in order; each step assumes the previous one is complete.

> The template is a base for **horror exploration without combat**. The demo exists
> to prove the loop and the systems, not to be your game.

## 1. Copy and version

1. Copy the template folder (or use "Use this template" in the repository) to your
   project directory.
2. Initialize your own repository:

```bash
git init -b main
git add -A
git commit -m "Initial game base"
```

3. Install Godot **4.8** and confirm the gate before changing anything:

```bash
GODOT_BIN=/path/to/godot tools/validate.sh
```

The gate must pass on the intact template. If it fails before your changes,
fix the environment (export templates, dependencies) first.

## 2. Rename the identity

In `project.godot`, adjust:

```ini
[application]
config/name="Your Game Name"
config/description="Short description of your game."
config/version="0.1.0"
config/icon="res://icon.svg"
```

- Replace `icon.svg` and `assets/branding/boot_splash.svg` with your brand.
- Update the title in `README.md` and the license notice in `LICENSE`.
- If the executable name changes, adjust `export_path` in `export_presets.cfg` and
  `OUTPUT` in `tools/export_release.sh` (or use `OUTPUT_DIR`/`PRESET_NAME`).

## 3. Remove the demo content

Delete or replace, in this order:

| Content | Files |
|---|---|
| Sectors | `scenes/levels/sector_01.tscn`, `sector_02.tscn`, and `resources/levels/sector_0*_data.tres` |
| Items | `resources/items/item_a.tres`, `item_b.tres`, and instances in `scenes/levels/` |
| Lore | `resources/lore/lore_a.tres`, `lore_b.tres` |
| Triggers | `PickupItem`, `SectorGate`, `DeathTrigger`, `EndingTrigger` nodes in the sector scenes |
| Sample text | `display_name` of the `SectorData`, item/lore names, and endings |

After removing them, register your sectors in the `LevelManager` in
`scenes/main/game.tscn`:

```gdscript
sectors = Array[Resource]([ExtResource("your_sector_data")])
```

And set the initial sector in `scripts/main/game.gd`:

```gdscript
const INITIAL_SECTOR: StringName = &"your_sector"
```

> Do not leave orphan resources pointing to deleted scenes. The gate and the
> editor import flag broken references.

## 4. Replace the protagonist

1. Edit `resources/character/player_definition.tres` with your protagonist's
   `CharacterDefinition`.
2. Adjust `resources/character/movement_data.gd`/movement values if the game's tone
   calls for a different pace.
3. Adjust the camera in `scenes/player/player.tscn` (base FOV, height, bob).
4. If your game has a different set of actions, review `project.godot` and the
   remapping in `SettingsManager` (keyboard and gamepad).

## 5. Replace audio and mix

- Replace the WAVs in `assets/audio/` while keeping the names used by the
  `SoundManager`, or register new streams in the dictionary.
- Adjust base volumes in `default_bus_layout.tres` (`Music`, `SFX`, `UI`,
  `Ambience`).
- Update `assets/audio/CREDITS.md` with the actual license of the new assets.
- Run `tools/validate.sh`; the audio smoke test checks streams, loops, and buses.

## 6. Adjust UI and accessibility

- UI and content text live in `translations/strings.csv` (keys in
  `en`/`pt_BR`/`es`). For the derived game, edit the CSV, reimport, and follow
  [`localizacao.md`](localizacao.md). Avoid going back to hardcoding text in scenes or
  resources.
- The options panel is shared between the menu and pause; keep the tab structure,
  the **Language** selector, and the "Restore defaults" button.
- Preserve text scaling, remapping, and subtitles: they are the template's
  accessibility requirements.

## 7. Validate and export

```bash
tools/validate.sh
tools/perf_check.sh --headless
tools/export_release.sh
```

- The gate must end with exit `0` and no `ERROR`/`WARNING`.
- Measure performance after replacing art/lights; the budget is 60 FPS @1080p.
- The Linux export includes only the game: `addons/godot_ai`, `tests/`, `tools/`,
  and `build/` are left out of staging.

## 8. Derivation checklist

- [ ] `config/name`, `config/description`, `config/version`, and icon updated.
- [ ] Demo content removed/replaced.
- [ ] Initial sector and sectors registered in the `LevelManager`.
- [ ] Protagonist and movement adjusted.
- [ ] Audio and credits updated.
- [ ] Gate green and performance within budget.
- [ ] Export validated with `--release-smoke`.
- [ ] Derived game's license and credits defined.
