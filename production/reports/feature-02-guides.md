# Feature 02 — Usage Guides and Release Checklist (S1-09)

> **Date:** 2026-12-09
> **Owner:** Writer + Producer (execution in main agent)
> **Status:** Completed

## 1. Objective

Reduce the template's adoption curve and complete the publishing process with
copyable documentation, a defined code license, and explicit asset credits.

## 2. Deliverables

| Artifact | Content |
|---|---|
| `docs/guides/como-criar-setor.md` | 3D scene, layers, light budget, spawns, `SectorData`, registration in `LevelManager`, `SectorGate`, tests, and common errors. |
| `docs/guides/itens-lore-endings.md` | `ItemDefinition`, `LoreEntry`, `PickupItem`, `DeathTrigger`, `EndingTrigger`, `required_lore_ids`/`ending_id` chain, trigger order, and tests. |
| `docs/guides/release-checklist.md` | Scope freeze, licenses/credits, gate, performance, content, export, packaged build validation, distribution, limitations, and sign-off. |
| `LICENSE` | MIT for the template code. |
| `README.md` | “Step-by-step guides” section, “Licensing” section, and updated directory tree. |

## 3. Decisions

- **Code license:** MIT, chosen by the user. Permissive, short, and compatible
  with commercial use in derivative games.
- **Audio:** kept under CC0, per `assets/audio/CREDITS.md`; the README
  distinguishes code (MIT), placeholder audio (CC0), and replaced assets.
- **No runtime changes:** S1-09 is documentation and licensing; no script, scene,
  or functional test was modified.
- **Guides derived from the real code:** the examples use the same paths,
  fields, and contracts of `SectorData`, `ItemDefinition`, `LoreEntry`,
  `ItemManager`, and `GameManager`.

## 4. Guide content

### Creating a sector

- Scene checklist (`Node3D`, `StaticBody3D` on the `world` layer, no
  `change_scene`).
- Maximum of 3 shadowed lights per sector.
- Complete example of `sector_03_data.tres`.
- Registration via the `LevelManager` `Sectors` array and via
  `try_register_sector()` in tests.
- Gate with `target_sector_id`/`target_spawn_id`, highlight, and return.

### Items, lore, and endings

- Flow `PickupItem → ItemManager → EventBus → GameManager`.
- Example of `LoreEntry` with `required_lore_ids` and `ending_id`.
- Example of `ItemDefinition` linking lore.
- Narrative death with `DeathTrigger` and physical ending with `EndingTrigger`.
- Explanation of the automatic ending by progression and of the `LoreReader`
  pause case (ending stays pending and fires on resume).

### Release

- Approved performance budget (16.67 ms, ≤500 draw calls, ≤1M triangles,
  ≤300 MB RAM, ≤512 MB VRAM, ≤1,000 ms load, ≤3 shadowed lights).
- Export with `.tpz`, expected artifacts, and clean staging.
- Running the binary outside the project folder.
- Known limitation of `--quit-after` with a real driver and a mix that requires
  listening.
- Sign-off table by area.

## 5. Validation

| Check | Result |
|---|---|
| `tools/validate.sh` | OK — 7 steps, no `ERROR`/`WARNING` |
| README links | Guides and `LICENSE` exist at the cited paths |
| `.tres` examples | Loaded at runtime headless and validated (`is_valid()`, fields, and lore link) |
| Performance gate | No runtime changes; last measurement remains valid |

## 6. Files

**New:**
- `docs/guides/como-criar-setor.md`
- `docs/guides/itens-lore-endings.md`
- `docs/guides/release-checklist.md`
- `LICENSE`
- `production/reports/feature-02-guides.md` (this file)

**Modified:**
- `README.md` (guides, licensing, directory tree, and pending items)
- `production/sprints/sprint-01.md` (S1-09 completed)

## 7. Recorded pending items

- Remote CI does not exist yet; the gate is local (`tools/validate.sh`).
- Only Linux/X11 is configured in the export.
- Localization and accessibility remain in the backlog (S1-10/S1-11). **Update:**
  base accessibility completed in S1-10; localization remains in S1-11.
- The `LICENSE` copyright uses “Horror Template contributors”; derivative games
  should replace it with the actual holder.
