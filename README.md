# Horror Template — Component-Based Architecture

Project template for **atmospheric first-person horror** games, built in **Godot 4.8-stable** (Forward Plus, Jolt Physics) on a **component-based** architecture + hierarchical state machine (LimboAI).

> **Status:** working template. The scripts, scenes, resources, and autoloads described below are implemented and validated in headless runtime. Narrative content, art, and audio are placeholders: copy the project and replace them with your game's content.

## Template Purpose

- **Generic by design:** no scenario, character, lore, or IP is fixed; content is configured through `Resource`s and scenes.
- **Components:** each character capability is an isolated `Component`, registered and injected by the `ComponentContainer`.
- **Deterministic HSM:** `LimboHSM` in `MANUAL` mode, updated at the exact point in the `CharacterBase` pipeline.
- **Horror without combat:** the template assumes first-person exploration, narrative death, and endings — no HP, damage, enemies, or respawn.
- **Data separate from logic:** items and lore are `Resource`s consumed by autoloads, with no embedded gameplay rule.

## How to Use

> For the complete path to copy, rename, and clean up the demo, follow
> [`docs/guides/derivar-projeto.md`](docs/guides/derivar-projeto.md).

1. Copy the project folder and adjust `config/name` in `project.godot`.
2. Replace `resources/character/player_definition.tres` with your game's protagonist.
3. Create sectors from `scenes/levels/sector_01.tscn` and register them in the `LevelManager` via `SectorData`.
4. Add content in `resources/items/` and `resources/lore/` and instance the triggers (`DeathTrigger`, `EndingTrigger`, `SectorGate`, `PickupItem`).
5. Replace the tracks and buses in `SoundManager` / `default_bus_layout.tres`.

### Step-by-step guides

- [`docs/guides/derivar-projeto.md`](docs/guides/derivar-projeto.md) — copy,
  rename, remove the demo, validate, and export.
- [`docs/guides/como-criar-setor.md`](docs/guides/como-criar-setor.md) — scene,
  `SectorData`, registration in the `LevelManager`, spawns, and doors.
- [`docs/guides/itens-lore-endings.md`](docs/guides/itens-lore-endings.md) —
  collectible items, lore chain, narrative death, and endings.
- [`docs/guides/localizacao.md`](docs/guides/localizacao.md) — string CSV,
  add a language, reimport binaries, and validate translations.
- [`docs/guides/direcao-audio-graybox.md`](docs/guides/direcao-audio-graybox.md)
  — sonic identity, layers, signature moment, mix, and accessibility.
- [`docs/guides/release-checklist.md`](docs/guides/release-checklist.md) —
  gate, performance, export, licenses, and release sign-off.
- [`design/reference-brief.md`](design/reference-brief.md) — pillars,
  anti-pillars, and what the demo must demonstrate.

## Licensing

- **Code:** MIT (`LICENSE`). Use, modify, and redistribute, including in
  commercial projects, while keeping the copyright notice.
- **Placeholder audio:** CC0 1.0 (public domain); details and credits in
  [`assets/audio/CREDITS.md`](assets/audio/CREDITS.md).
- **Replaced assets:** the license becomes that of the asset; record it in the
  derived game's credits before publishing.
- **Dependencies:** Godot Engine (MIT) and LimboAI (MIT); check the notices in
  their respective repositories when distributing.

## Headless Validation

```bash
# Full gate: import, boot, runner, and smoke tests; fails on ERROR/WARNING
tools/validate.sh

# Unit and integration test runner
godot --headless --path . --script res://tests/runner.gd

# Focused smoke tests for debugging
godot --headless --path . --script res://tests/ui_smoke.gd
godot --headless --path . --script res://tests/content_smoke.gd
godot --headless --path . --script res://tests/audio_smoke.gd
```

`tools/validate.sh` is the official gate: it runs `--editor --quit`, `--quit-after 3`, and
the suite, failing if any step returns a non-zero exit code or if the
log contains `ERROR`/`WARNING`. Tests exit with code `0` on success and `1`
on failure. Details and coverage in [`tests/README.md`](tests/README.md).

## Release Export (Linux)

```bash
tools/export_release.sh
```

The script assembles clean staging in `build/staging`, removes `addons/godot_ai`,
the `_mcp_game_helper` autoload, the `[editor_plugins]` section, `tests/`, `tools/`, and
the `.godot/` cache, and exports the `Linux/X11` preset from `export_presets.cfg`. The
output is `build/linux/HorrorTemplate.x86_64`, with logs in `build/logs/`. The
output directory also contains the LimboAI library
(`liblimboai.linux.template_release.x86_64.so`); distribute the executable and this
library together.

Before exporting, install the official Godot 4.8 templates. The script accepts
a `.tpz` and extracts only the Linux templates:

```bash
GODOT_TEMPLATES_TPZ=/caminho/Godot_v4.8-stable_export_templates.tpz \
  tools/export_release.sh
```

Or install manually in
`~/.local/share/godot/export_templates/4.8.stable/`:

```bash
mkdir -p ~/.local/share/godot/export_templates/4.8.stable
unzip -j Godot_v4.8-stable_export_templates.tpz \
  "templates/linux_release.x86_64" "templates/linux_debug.x86_64" \
  -d ~/.local/share/godot/export_templates/4.8.stable
```

The exported binary is validated automatically: it starts at the menu, starts a new
game, loads `sector_01`, and checks that the log does not reference `godot_ai` or
`_mcp_game_helper`. Validation uses the `-- --release-smoke` argument, handled
by the game itself and inert in normal runs.

For another Godot binary, use `GODOT_BIN=/path/to/godot`. To keep
staging and inspect the contents, use `KEEP_STAGING=1`.

## Template Distribution (source)

To publish the **source template** (not a binary) on itch.io or another channel:

```bash
tools/package_template.sh
```

The script assembles clean staging, removes `addons/godot_ai` and the MCP autoload,
preserves the internal guide as `README-completo.md`, places the public READMEs at the root (`README.md` in English, `README.pt-BR.md`, and `README.es.md`),
generates `build/dist/HorrorTemplate-<version>-source.zip`, the SHA-256, and validates the
extracted zip in a clean directory with `tools/validate.sh`.

- Page text: [`distribution/ITCH_PAGE.md`](distribution/ITCH_PAGE.md)
  (primary English, pt-BR, and Spanish).
- Publishing checklist: [`distribution/PUBLISHING.md`](distribution/PUBLISHING.md).
- Public READMEs: [`distribution/README.md`](distribution/README.md),
  [`distribution/README.pt-BR.md`](distribution/README.pt-BR.md), and
  [`distribution/README.es.md`](distribution/README.es.md).

## Repository and CI

The project is versioned in git with branch `main`, tags `v1.0.0-rc.1` and
`v1.0.0`, remote at `git@github.com:lagoliveira/horror-template.git`, and active branch
protection. `.gitignore` excludes `.godot/`, `build/`, logs, and temporary files.
The `addons/godot_ai/` addon is versioned so the development clone
works, but `tools/export_release.sh` removes it from staging — it never enters the
published binary.

The [`.github/workflows/ci.yml`](.github/workflows/ci.yml) workflow runs on push,
pull request, and manual dispatch:

1. **Headless gate:** downloads pinned Godot 4.8 and runs `tools/validate.sh`.
2. **Linux export:** downloads the official templates, runs `tools/export_release.sh`,
   and publishes the binary as an artifact.

To validate a clean clone locally, just run the gate with the available
Godot binary:

```bash
GODOT_BIN=/path/to/godot tools/validate.sh
```

## Accessibility and Preferences

`SettingsManager` persists player preferences in `user://settings.cfg`. The
`scenes/ui/options_menu.tscn` panel is reused in the main menu and pause menu and
organizes settings into three tabs: **Audio**, **Controls**, and **Accessibility**.
The "Restore defaults" button returns all values to their initial state.

- **Text scale (100%–150%):** `scripts/ui/ui_scale.gd` multiplies the base font
  sizes through theme overrides. The original size is stored in metadata, so
  reapplying scale does not accumulate. The global font fallback is also adjusted.
- **Key and gamepad remapping:** forward, back, left, right, run, interact, flashlight, and status have
  separate columns for keyboard and gamepad. Keys use the physical key code; controller
  buttons are mapped in the `InputMap`. Analog axes (sticks and triggers) and the mouse
  remain fixed, so the controller keeps working through analog inputs. If an input
  already belongs to another remappable action, the two swap; `Esc` cancels capture.
  Menu navigation (`ui_accept`/`ui_cancel`) and the `pause`/`zoom` actions
  remain fixed.
- **Reduce motion:** turns off camera bob, sway, and shake without changing
  gameplay or movement speed.
- **Narration subtitles:** `LoreEntry.audio` plays on the `UI` bus. With subtitles
  on, the lore body remains visible; with them off, the text of entries with
  audio is hidden (text-only lore always remains visible).
- **Persistence:** text scale, reduced motion, subtitles, keys, and gamepad buttons
  are saved when the panel closes and reapplied on boot.
- **Resolutions:** the layout was validated at 1080p and 720p, with text scale at
  100% and 150%. Tabs use vertical scrolling and follow keyboard focus when
  content does not fit.

## Localization

The template ships with **English as source and fallback**, plus Brazilian
Portuguese and Spanish as secondary UI locales. The architecture is in
[ADR-0009](docs/architecture/adr-0009-arquitetura-de-localizacao.md) and the
step-by-step guide is in [`docs/guides/localizacao.md`](docs/guides/localizacao.md).

- **Source:** `translations/strings.csv` with columns `keys,en,pt_BR,es`. Godot
  imports and generates `strings.<locale>.translation`; the binaries are versioned so
  the export does not depend on the editor.
- **Keys, not text:** scenes (`text`, `interaction_prompt`) and player-facing
  resources (`display_name`, `description`, `title`, `body`) store keys;
  scene labels are translated by Godot itself and dynamic scripts use
  `tr()`.
- **Runtime selector:** the **Accessibility** tab of the options panel has **Language**
  (Automatic, English, Português (BR), Español). The choice applies
  immediately to menus, HUD, lore, and options, and persists in `user://settings.cfg`.
- **Fallback:** any unsupported locale (including `pt_PT`) resolves to
  `en`; automatic mode maps `pt*`/`es*`/`en*` from the system.
- **Validation:** `tests/localization_smoke.gd` (in the gate) checks coverage across
  the three languages, `%s`/`%d` parity, fallback, keys in scenes/resources, and
  divergence between CSV and `.translation`.

## Placeholder Audio

The demo audio is synthesized locally and dedicated to the public domain
(CC0). `SoundManager` loads the WAVs from `assets/audio/` by default, so the
template boots with menu/gameplay/game over/ending tracks, UI SFX,
focus/collection/door/stingers, per-sector ambience, and footsteps with variations;
the Player's `AudioComponent` receives the footstep stream.

- **Buses** (`default_bus_layout.tres`): `Music` at -12 dB, `SFX` at -4 dB, `UI`
  at -8 dB, and `Ambience` at -18 dB, all sending to `Master` (0 dB + limiter).
- **Player volumes:** `SettingsManager` applies multipliers over these
  values; 0% mutes the bus and the setting persists in `user://settings.cfg`.
- **Looping tracks:** `menu_loop.wav` and `gameplay_loop.wav`, with
  `edit/loop_mode=2` (Forward) in `.import`. Music and ambience use loops;
  one-shots use QOA.
- **Credits and licenses:** `assets/audio/CREDITS.md`.
- **Regenerate:** `python3 tools/generate_audio_placeholders.py` and reimport in the
  editor. Headless validation checks streams, loops, volumes, and routing; final
  mix balance still requires manual listening.

## Architecture Decisions (ADRs)

Each ADR records a structural decision, the alternatives considered, and the consequences. This README is the overview; in case of divergence, the specific ADR wins. The documents live in `docs/architecture/`.

| ADR | Topic | Status | Date |
|---|---|---|---|
| [0001](docs/architecture/adr-0001-componentes-e-hsm.md) | Character components, HSM, and physics layers | Accepted | 2026-11-26 |
| [0002](docs/architecture/adr-0002-pipeline-de-input-e-atualizacao.md) | Input/update pipeline, movement ownership, and input map | Accepted | 2026-11-26 |
| [0003](docs/architecture/adr-0003-fronteiras-dos-autoloads.md) | Autoload boundaries and order | Accepted | 2026-11-26 |
| [0004](docs/architecture/adr-0004-morte-e-ending-sem-combate.md) | Death and ending without combat | Accepted | 2026-11-26 |
| [0005](docs/architecture/adr-0005-fluxo-de-cenas-e-setores.md) | Scene, sector, and session-state flow | Accepted | 2026-11-26 |
| [0006](docs/architecture/adr-0006-itens-e-lore.md) | Items and lore | Accepted | 2026-11-26 |
| [0007](docs/architecture/adr-0007-fluxo-de-ui-e-pausa.md) | UI, menu, and pause flow | Accepted | 2026-12-11 |
| [0008](docs/architecture/adr-0008-preferencias-e-opcoes.md) | Player preferences, options panel, and baseline accessibility | Accepted | 2026-12-09 |
| [0009](docs/architecture/adr-0009-arquitetura-de-localizacao.md) | Localization architecture (CSV, locales, and fallback) | Accepted | 2026-12-11 |
| [0010](docs/architecture/adr-0010-atualizacao-godot-4-8.md) | Engine update to Godot 4.8 | Accepted | 2026-12-12 |
| [0011](docs/architecture/adr-0011-momento-assinatura.md) | Signature moment and automatic ending hold | Accepted | 2026-12-12 |

### Decision Summary

1. **Components + HSM** — all character behavior is a `Component` (Node) registered by `ComponentContainer`; `CharacterBase` is the composition root and pipeline owner; `LimboHSM` runs in `MANUAL`.
2. **Input and movement** — `InputComponent` is the only input reader; `MovementComponent` is the only owner of `move_and_slide()`; states produce intent; gameplay only runs in `RUNNING`.
3. **Autoloads** — `EventBus` → `ItemManager` → `GameManager` → `SoundManager` → `SettingsManager`; `_mcp_game_helper` is a dev tool and stays out of the game.
4. **Death/ending** — no HP, damage, respawn, or retry; narrative/environmental triggers call `GameManager`, which orchestrates state and UI.
5. **Scenes/sectors** — `main_menu.tscn` is the initial scene; `game.tscn` is the gameplay composition root, with `LevelManager` loading sectors and keeping the player; each piece of session data has a single owner.
6. **Items and lore** — data in `ItemDefinition`/`LoreEntry`; `ItemManager` handles registration/collection/lookup and computes complete lore; `GameManager` evaluates the ending condition.
7. **UI and pause** — `game.tscn` gathers the screens in a `UILayer`; `GameManager` distinguishes pause from `menu` and from `lore`; options are a reused scene; an ending evaluated while paused stays pending until resume.
8. **Localization** — data stores keys; `translations/strings.csv` is the source (`en`, `pt_BR`, `es`); fallback `en`; language is a persisted preference applied at runtime by the `TranslationServer`.

### Points That Require Sign-off

- **ADR-0001**: physics layer numbering (1–6) and the `physics_layers` format (semantic names → bits).
- **ADR-0002**: accept the one-frame delay between camera yaw and movement direction.
- **ADR-0002**: accept the canonical input map (including `run`, `flashlight`, and `zoom`).
- **ADR-0004**: accept that death is always narrative and there is no retry.
- **ADR-0005**: accept `LevelManager` as owner of `visited_sectors`/`current_sector_id`.
- **ADR-0006**: accept that `GameManager` queries `ItemManager` at runtime to evaluate complete lore and endings.
- **ADR-0007**: accept `GameManager` as owner of the UI/pause state machine, with the pause reason as a `StringName` (`menu`/`lore`) and screens in a single `UILayer`.

### ADR Conventions

- Format: `adr-[NNNN]-[slug].md`, sequential numbering.
- Required sections: Status, Date, Context, Decision, Architecture Diagram, Key Interfaces, Alternatives Considered, Consequences, Performance Implications, Migration Plan, Validation Criteria, Related Decisions.
- Possible statuses: `Proposed`, `Accepted`, `Superseded`, `Rejected`.
- A decision is not rewritten: when it changes, a new ADR is created that supersedes the previous one, and the old one's Status is updated to `Superseded by ADR-XXXX`.

## Reference Scope (Demo)

| Item | Scope |
|---|---|
| Sectors | 2 connected in the demo; the derived game can add more |
| Duration | 5–10 min in the demo |
| Protagonist | 1 |
| Combat | None |
| Enemies | None; the threat is the environment and the void |
| Death | Inevitable, with no respawn and no retry |

> The scope above describes the template demo; pillars and anti-pillars are in
> [`design/reference-brief.md`](design/reference-brief.md). The template does not
> impose duration, sector count, or narrative on the derived game. Persistence:
> none (single session). The base localization already ships with the template
> (`en`, `pt_BR`, `es`) and can be extended by the derived game. The accessibility
> baseline (text, controls, motion, and subtitles) is implemented; fine-grained
> contrast and screen reader adjustments remain the derived game's responsibility.

---

## Demo Content (S1-04)

The project includes a minimal route that proves the full loop without final art:

| Element | Where | Function |
|---|---|---|
| `sector_01.tscn` | `scenes/levels/` | Closed room (walls, ceiling, pillars, and lighting) with the two items, the `SectorGate` to sector 02, a `DeathTrigger` in the floor gap, and the passage `SignatureMoment`. |
| `sector_02.tscn` | `scenes/levels/` | Exit room with an alternate `EndingTrigger` (`ending_escape`) and a gate back to sector 01. |
| `item_a.tres` / `item_b.tres` | `resources/items/` | "Access Card" and "Cassette Tape"; each registers a `LoreEntry`. |
| `lore_a.tres` / `lore_b.tres` | `resources/lore/` | `lore_b` requires `lore_a` and declares `ending_id = &"ending_truth"`. |
| `pickup_item.tscn` | `scenes/items/` | Reusable collectible item scene (Area3D + mesh + subtle light). |

Progression chain:

1. Collecting item A unlocks `lore_a` and pauses the game in the reader.
2. Collecting item B unlocks `lore_b`; since `lore_b` requires `lore_a` and declares `ending_truth`, the ending stays pending (ADR-0006).
3. When the reader closes, the `SignatureMoment` opens the passage panel, turns off the cold light, cuts the ambience, and plays a distant sound; the game stays in `RUNNING` for `ending_hold_seconds` (3.2 s) so the reaction is perceived before the automatic ending (ADR-0011).
4. The `EndingTrigger` in sector 02 demonstrates the explicit ending route (`ending_escape`, ADR-0004). The gate remains interactive throughout the route.
5. The `DeathTrigger` in sector 01 demonstrates narrative game over.
6. The gates demonstrate sector switching with Player repositioning, without recreating the game scene.

The route is covered by `tests/content_smoke.gd`; the 5–10 min duration depends on exploration and the narrative content the derived game adds.

---

## Directory Hierarchy

```
<your-project>/
├── project.godot
├── export_presets.cfg            # Linux/X11 preset (clean staging via tools/export_release.sh)
├── .gitignore                    # .godot/, build/, *.log, *.tmp
├── .github/workflows/ci.yml      # Headless gate + Linux export
├── icon.svg                      # Template's own icon
│
├── build/                        # Generated: release binary, logs, and temporary staging
│
├── addons/
│   ├── godot_ai/                 # Development tool (MCP; exclude from export)
│   └── limboai/                  # GDExtension: HSM and behavior trees
│
├── assets/
│   ├── audio/                    # Ambience, items, and UI (no AI/enemies)
│   ├── branding/                 # Splash and template brand
│   ├── fonts/
│   ├── models/
│   ├── textures/
│   └── ui/
│
├── design/
│   └── reference-brief.md        # Pillars, anti-pillars, and demo scope
│
├── docs/
│   ├── architecture/             # ADRs and architectural decisions
│   └── guides/                   # Derivation, sector, items/lore/endings, localization, and release
│
├── resources/                    # Data (.tres) and Resource scripts
│   ├── character/
│   │   ├── character_definition.gd
│   │   ├── movement_data.gd
│   │   └── player_definition.tres
│   ├── items/
│   │   ├── item_a.tres
│   │   └── item_b.tres
│   ├── levels/
│   │   ├── sector_01_data.tres
│   │   ├── sector_02_data.tres
│   │   └── sector_data.gd
│   └── lore/
│       ├── lore_a.tres
│       └── lore_b.tres
│
├── scenes/
│   ├── items/
│   │   └── pickup_item.tscn
│   ├── levels/
│   │   ├── sector_01.tscn
│   │   └── sector_02.tscn
│   ├── main/                     # game.tscn (composition root)
│   ├── player/                   # player.tscn
│   └── ui/                       # main_menu, hud, pause_menu, game_over, ending, lore_reader
│
├── scripts/
│   ├── autoload/                 # Game autoloads
│   ├── characters/
│   │   ├── character_base.gd
│   │   ├── character_context.gd
│   │   ├── input_state.gd
│   │   └── player/
│   │       └── player.gd
│   ├── components/
│   │   ├── component.gd
│   │   ├── component_container.gd
│   │   ├── audio/
│   │   │   └── audio_component.gd
│   │   ├── camera/
│   │   │   └── camera_component.gd
│   │   ├── item/
│   │   │   └── item_component.gd
│   │   ├── input/
│   │   │   └── input_component.gd
│   │   ├── interaction/
│   │   │   └── interaction_component.gd
│   │   ├── light/
│   │   │   └── light_component.gd
│   │   └── movement/
│   │       └── movement_component.gd
│   ├── state_machine/
│   │   ├── character_state_machine.gd
│   │   └── states/
│   │       ├── character_limbo_state.gd
│   │       ├── idle_state.gd
│   │       └── move_state.gd
│   ├── dev/                      # Debug, cheats, and utilities
│   ├── environment/              # Triggers, doors, and environment scripts (based on PlayerTriggerArea)
│   ├── items/                    # ItemDefinition, PickupItem, effects
│   ├── lore/                     # LoreEntry and lore resources
│   ├── main/                     # game.gd, level_manager.gd (composition root)
│   ├── physics/                  # physics_layers.gd (names → bits)
│   └── ui/                       # main_menu, hud, pause_menu, game_over, ending, lore_reader
│
├── tests/                        # Headless runner and smoke tests (S1-06)
├── tools/                        # validate.sh, export_release.sh, and generators
└── translations/                 # String CSV + imported .translation files (en, pt_BR, es)
```

---

## Architecture

### Pattern: Components + Hierarchical State Machine (LimboAI)

The project follows a **component-based** architecture where each feature is isolated in an independently testable `Component`, and a **state machine** (LimboAI `LimboHSM`) manages character behavior transitions.

**Golden rule:** states decide *intent*; components execute *capability*. `CharacterBase` is the composition root and the sole owner of the update pipeline. `ComponentContainer` only registers and injects dependencies; it does not schedule processing.

### Initialization Flow

```
CharacterBase._ready()
  ├── _validate_definition()        # Fails explicitly if CharacterDefinition is missing
  ├── _apply_definition_config()     # Applies physics_layers from CharacterDefinition
  ├── _initialize_context()          # Creates CharacterContext (RefCounted)
  ├── _initialize_components()       # ComponentContainer registers all child Components
  │   └── ComponentContainer.initialize()
  │       └── For each child Component:
  │           ├── validates unique component_id()
  │           ├── component.initialize(character, context, container)
  │           └── component.on_initialized()
  ├── _on_character_ready()          # Calls on_character_ready() on all components
  └── _initialize_state_machine()    # CharacterStateMachine.initialize(self) + set_active(true)
	  └── _setup_state_machine()     # Sets update_mode = MANUAL, adds transitions/guards
```

### Processing Flow (per frame)

Gameplay runs in `_physics_process` to keep physics and the HSM on the same tick. Camera look is applied in `_process` for visual smoothness.

```
CharacterBase._physics_process(delta)
  └── _run_gameplay_pipeline(delta)          # single, deterministic order
	  ├── 1. InputComponent.collect()         # only Input/event reader
	  ├── 2. CharacterStateMachine.update(delta)  # update_mode = MANUAL
	  ├── 3. MovementComponent.physics_step(delta) # sole owner of move_and_slide()
	  ├── 4. InteractionComponent.evaluate()  # focus + hold
	  └── 5. AudioComponent / LightComponent.update_from_context(delta)

CharacterBase._process(delta)
  └── CameraComponent.update_look(delta)      # consumes look_delta accumulated by InputComponent
```

Components that have no specific phase in the pipeline may implement `_physics_process_component(delta)`; `CharacterBase` runs them at the end of the physics pipeline, in registration order. Core components expose explicit methods (`collect`, `physics_step`, `evaluate`, `update_from_context`, `update_look`). The same applies to `_process_component(delta)` in the visual pipeline, if needed.

`CharacterStateMachine` does **not** override `_update()`: it is a `LimboHSM`, not a leaf state. `IdleState` and `MoveState` implement `_enter()`, `_exit()`, and `_update(delta)` and fire events (`&"to_move"`, `&"to_idle"`).

---

## Autoloads

> **Status:** implemented. The five game autoloads are registered in `project.godot` in this order, after `_mcp_game_helper` — a development tool from the Godot AI addon that is **not part of the game architecture** and must be excluded from export or removed in the release build.

The load order is:

| Order | Name | Path | Function |
|---|---|---|---|
| 1 | `EventBus` | `scripts/autoload/event_bus.gd` | Global signal bus; no state and no game logic |
| 2 | `ItemManager` | `scripts/autoload/item_manager.gd` | `ItemDefinition` registry, collection, effects, lookup, and lore unlocking |
| 3 | `GameManager` | `scripts/autoload/game_manager.gd` | Global state (`BOOT → MENU → RUNNING → PAUSED → GAME_OVER / ENDING`) and high-level transitions (menu ↔ game ↔ ending); sectors live in `LevelManager` (ADR-0005) |
| 4 | `SoundManager` | `scripts/autoload/sound_manager.gd` | UI sounds, context music, and bus routing |
| 5 | `SettingsManager` | `scripts/autoload/settings_manager.gd` | Persistent preferences: per-bus volumes, sensitivity, invert Y, FOV, text scale, reduced motion, subtitles, keys, and gamepad buttons |

Rules:
- `EventBus` loads first and does not depend on any other autoload.
- `ItemManager` loads before `GameManager`, since `GameManager` queries `ItemManager.get_ready_ending_ids()`/`has_lore()` when evaluating lore progression.
- No autoload references another in `_init()`; connections are made in `_ready()`.
- `SoundManager` reacts to `EventBus.game_state_changed` (emitted by `GameManager`) and to `EventBus` events; it does not duplicate the game state.
- `SettingsManager` does not reference other autoloads; the camera resolves reads per frame (ADR-0008).
- `ItemManager` does not own the UI or the lore reader; it only provides data.
- Details in `docs/architecture/adr-0003-fronteiras-dos-autoloads.md`.

---

## Component System

### Canonical Pattern

The component system is the only way to add behavior to a character. The rules below apply to every character `Component` and must be followed by any new code or document.

1. **Inheritance**: every character component extends `Component` (`scripts/components/component.gd`) and declares `class_name` in PascalCase.
2. **Identity**: every component implements `component_id() -> StringName` with a unique PascalCase ID (e.g., `&"Movement"`, `&"Camera"`). `ComponentContainer` rejects duplicate IDs.
3. **Scene composition**: components are child nodes of `ComponentContainer`. The container discovers the children, validates the IDs, registers them, and injects `character`, `context`, and `container`. The container does **not** automatically call `_process`/`_physics_process`.
4. **No dedicated exports on CharacterBase**: the character does not declare `movement_component`, `camera_component`, etc. Access is always `character.component(&"ID")` or `container.get_component(&"ID")`. Components may have their own exports (e.g., `CameraComponent` references `CameraRig`/`Camera3D`).
5. **Lifecycle**: `initialize(character, context, container)` → `on_initialized()` → `on_character_ready()` → `_physics_process_component(delta)` / `_process_component(delta)` (optional, called by the `CharacterBase` pipeline).
6. **Dependencies between components**: use `container.get_component(&"ID")`; never `get_node()` to locate another component.
7. **Optional components**: the presence of the node in the scene defines whether the verb exists. The consumer must handle `null` when the component is not present.
8. **Input ownership**: only `InputComponent` reads `Input`/`InputEvent` and writes `InputState` into the `CharacterContext`. No other component or state calls `Input.*`.
9. **Movement ownership**: only `MovementComponent` calls `character.move_and_slide()`. States write `context.move_intent`; they do not apply physics.
10. **Camera ownership**: `CameraComponent` is the only logic that changes `CameraRig`/`Camera3D`; `CameraRig` is a scene node, not a component.

### Base Class: `Component` (`scripts/components/component.gd`)

```gdscript
extends Component
class_name MeuComponente

func component_id() -> StringName:
	return &"MeuComponente"

func on_initialized() -> void:
	# Called after initialize()
	pass

func on_character_ready() -> void:
	# Called when the character is completely ready
	pass

func _physics_process_component(delta: float) -> void:
	# Optional: called by the CharacterBase physics pipeline
	pass

func _process_component(delta: float) -> void:
	# Optional: called by the visual pipeline, if needed
	pass
```

### Character Components

| Component | ID | File | Function |
|---|---|---|---|
| `CameraComponent` | `&"Camera"` | `scripts/components/camera/camera_component.gd` | First-person: yaw/pitch, zoom, and interaction target |
| `MovementComponent` | `&"Movement"` | `scripts/components/movement/movement_component.gd` | Ground physics movement (walk/run), gravity, direction relative to the camera |
| `InteractionComponent` | `&"Interaction"` | `scripts/components/interaction/interaction_component.gd` | Focus + hold for contextual interaction |
| `ItemComponent` | `&"Item"` | `scripts/components/item/item_component.gd` | Items in hand and the camera hand |
| `LightComponent` | `&"Light"` | `scripts/components/light/light_component.gd` | Flashlight: on/off, oil, and beam |
| `AudioComponent` | `&"Audio"` | `scripts/components/audio/audio_component.gd` | Footstep and breathing sounds tied to movement |
| `InputComponent` | `&"Input"` | `scripts/components/input/input_component.gd` | Reads all input (movement, look, interaction, pause) and publishes pause intent |


### Spatial Components (outside ComponentContainer)

There are no spatial combat components in the template (no combat,
no hitboxes, no hurtboxes). `CameraRig` and `Camera3D` are scene nodes
controlled by `CameraComponent`; they are not independent components.

---

## State Machine (LimboAI HSM)

### Structure

`CharacterStateMachine` (`scripts/state_machine/character_state_machine.gd`) extends `LimboHSM` and manages locomotion states:

```
CharacterStateMachine (LimboHSM)  # update_mode = MANUAL
├── IdleState   (LimboState)
└── MoveState   (LimboState)
```

### Lifecycle

```
CharacterBase._setup_state_machine()
  ├── _state_machine.update_mode = LimboHSM.UpdateMode.MANUAL
  ├── _state_machine.add_transition(idle, move, &"to_move")
  ├── _state_machine.add_transition(move, idle, &"to_idle")
  ├── _state_machine.initialize(self)
  └── _state_machine.set_active(true)
```

`CharacterBase._physics_process()` calls `_state_machine.update(delta)` at the defined point in the pipeline. The HSM is **not** updated automatically (`MANUAL` mode), which guarantees deterministic order with the components.

### Transitions

| From | To | Event | Trigger (evaluated in the state) |
|---|---|---|---|
| Idle | Move | `&"to_move"` | `context.input_state.move != Vector2.ZERO` |
| Move | Idle | `&"to_idle"` | `context.input_state.move == Vector2.ZERO` |

States fire events in `_update(delta)`; optional guards can be registered in `add_transition(..., guard)`. `CharacterStateMachine` does not override `_update()`.

---

## Script Hierarchy

### Class Inheritance

```
CharacterBody3D
└── CharacterBase (scripts/characters/character_base.gd)
	└── Player (scripts/characters/player/player.gd)

Node
└── Component (scripts/components/component.gd)
	├── CameraComponent
	├── MovementComponent
	├── InteractionComponent
	├── ItemComponent
	├── LightComponent
	├── AudioComponent
	└── InputComponent

Node
└── ComponentContainer (scripts/components/component_container.gd)

RefCounted
└── CharacterContext (scripts/characters/character_context.gd)

LimboHSM
└── CharacterStateMachine (scripts/state_machine/character_state_machine.gd)

LimboState
└── CharacterLimboState
	├── IdleState
	└── MoveState

Resource
├── CharacterDefinition (resources/character/character_definition.gd)
├── ItemDefinition (scripts/items/item_definition.gd)
├── LoreEntry (scripts/lore/lore_entry.gd)
├── MovementData (resources/character/movement_data.gd)
└── SectorData (resources/levels/sector_data.gd)

Node (Autoloads)
├── EventBus
├── GameManager
├── ItemManager
├── SettingsManager
└── SoundManager
```

> `CameraRig` (Node3D) and `Camera3D` are scene nodes controlled by `CameraComponent`; they are not components.

---

## Scene Hierarchy

### player.tscn

```
Player (CharacterBody3D) [player.gd]
├── Components (Node) [component_container.gd]
│   ├── CameraComponent (Node) [camera_component.gd]
│   ├── MovementComponent (Node) [movement_component.gd]
│   ├── InteractionComponent (Node) [interaction_component.gd]
│   ├── ItemComponent (Node) [item_component.gd]
│   ├── LightComponent (Node) [light_component.gd]
│   ├── AudioComponent (Node) [audio_component.gd]
│   └── InputComponent (Node) [input_component.gd]
├── CharacterStateMachine (LimboHSM) [character_state_machine.gd]
│   ├── IdleState (LimboState) [idle_state.gd]
│   └── MoveState (LimboState) [move_state.gd]
├── CameraRig (Node3D)
│   └── Camera3D
├── CollisionShape3D (CapsuleShape3D)
└── PlayerMesh (Node3D)
```

> The `CharacterDefinition` is assigned on the `Player` via `@export var definition: CharacterDefinition` (e.g., `resources/character/player_definition.tres`). The tree above omits the resource line for brevity.

## Resource System (Resources)

### CharacterDefinition (`resources/character/character_definition.gd`)

Resource that defines a character's identity and configuration:

| Property | Type | Category | Consumer |
|---|---|---|---|
| `character_id` | StringName | Identity | `CharacterContext`/`is_valid()` |
| `display_name` | String | Identity | Optional docs/UI |
| `description` | String (multiline) | Identity | Optional docs/UI |
| `movement` | MovementData | Data | `MovementComponent` |
| `physics_layers` | Dictionary | Configurability | `CharacterBase` (names → bits; ADR-0001, section 6) |

> Reserved fields without a consumer (`stats`, `stamina`, `input_profile`, and
> `camera_mode`) and the `CharacterStats`/`StaminaData` resources were removed in
> S1-14. New fields only enter with a defined consumer and justification.

### LoreEntry (`scripts/lore/lore_entry.gd`)

Narrative text resource that also carries lore progression, without a separate progression class:

| Property | Type | Function |
|---|---|---|
| `id` | StringName | Stable `snake_case` ID; required |
| `subject_id` | StringName | Groups entries for the same character, victim, or event |
| `title` / `body` | String | Text displayed by the `LoreReader` |
| `required_lore_ids` | Array[StringName] | Lore that must be unlocked for the entry to be complete |
| `ending_id` | StringName | Ending requested when the entry is complete; empty = none |
| `audio` | AudioStream | Optional narration |

`ItemManager.is_lore_complete()` computes completion, `get_ready_ending_ids()` lists ready endings, and `GameManager` reacts to `EventBus.lore_unlocked` to call `trigger_ending()`. `LoreReader` only renders `title`/`body`.

### Data Resources

- `resources/character/movement_data.gd` — Movement data
- `resources/levels/sector_data.gd` — Sector data (S1-14 removed `CharacterStats` and `StaminaData` for lack of a consumer)

The `.tres` data files live in the same directory as the `Resource` scripts (e.g., `resources/character/player_definition.tres`).

---

## Input Map

> Canonical definition in `docs/architecture/adr-0002-pipeline-de-input-e-atualizacao.md` (section 7). The map below is the quick reference; in case of divergence, the ADR wins.

| Action | Type | Keyboard/Mouse | Gamepad |
|---|---|---|---|
| `move_forward` | Action / JoyAxis | W | Axis 1, `-1` (left stick ↑) |
| `move_backward` | Action / JoyAxis | S | Axis 1, `+1` (left stick ↓) |
| `move_left` | Action / JoyAxis | A | Axis 0, `-1` (left stick ←) |
| `move_right` | Action / JoyAxis | D | Axis 0, `+1` (left stick →) |
| `look_left` | JoyAxis / Mouse motion | Mouse `-X` | Axis 2, `-1` |
| `look_right` | JoyAxis / Mouse motion | Mouse `+X` | Axis 2, `+1` |
| `look_up` | JoyAxis / Mouse motion | Mouse `-Y` | Axis 3, `-1` |
| `look_down` | JoyAxis / Mouse motion | Mouse `+Y` | Axis 3, `+1` |
| `run` | Action / JoyAxis | Shift | Axis 5, `+1` (right trigger) |
| `interact` | Action | E | Button 2 (X/Square) |
| `check_status` | Action | T | Button 1 (B/Circle) |
| `pause` | Action | Escape | Button 6 (Start) |
| `flashlight` | Action | F | Button 3 (Y/Triangle) |
| `zoom` | Action | Right Mouse | Button 10 (Right Shoulder) |

> Mouse look is not an `InputMap` action: it is handled by `InputEventMouseMotion` in `InputComponent`. Movement/look analog deadzone: `0.2`; triggers: `0.5`. `ui_accept`/`ui_cancel` remain native. The physical `interact` events are also mirrored to `ui_accept`, so E and the gamepad interaction button confirm the focused control in menus.

---

## Dependencies

### Addons

| Addon | Version | Function |
|---|---|---|
| [LimboAI](https://github.com/limbonaut/limboai) | v1.8.1 (GDExtension; requires Godot 4.6+) | Hierarchical state machine (HSM) and behavior trees |
| [Godot AI](https://github.com/hi-godot/godot-ai) | v4.4.2 | MCP plugin for the AI assistant in the editor; requires `uv`; **exclude from export** |

### Engine

- Godot 4.8-stable
- Jolt Physics (3D physics engine)
- Forward Plus (renderer)

### Tests

- `tests/runner.gd` holds the unit and integration cases; `tools/validate.sh` is the headless gate that fails on `ERROR`/`WARNING`.
- Focused smoke tests: `tests/ui_smoke.gd` (UI flow), `tests/content_smoke.gd` (loop content), `tests/settings_smoke.gd` (preferences), `tests/localization_smoke.gd` (translations), `tests/accessibility_smoke.gd` (accessibility), and `tests/audio_smoke.gd` (streams, buses, and routing).
- The release export is validated by the `--release-smoke` mode in the final binary.

---

## Naming Conventions

| Element | Convention | Example |
|---|---|---|
| GDScript files | snake_case | `character_base.gd` |
| Classes (`class_name`) | PascalCase | `CharacterBase`, `MovementComponent` |
| Component IDs | PascalCase StringName | `&"Movement"`, `&"Camera"` |
| State transitions | snake_case StringName | `&"to_move"`, `&"to_idle"` |
| Scenes | snake_case | `player.tscn`, `game.tscn` |
| Resources (`.tres`) | snake_case | `player_definition.tres` |
| Folders | snake_case | `state_machine/`, `scripts/` |

---

### Implemented

- Character components: camera, movement, interaction, item, light, audio, and input.
- Deterministic `CharacterBase` pipeline and LimboAI HSM in `MANUAL`.
- Game autoloads: `EventBus`, `ItemManager`, `GameManager`, `SoundManager`, `SettingsManager`.
- Data resources: `CharacterDefinition`, `MovementData`, `SectorData`, `ItemDefinition`, `LoreEntry`.
- Environment triggers: `DeathTrigger`, `EndingTrigger`, `SectorGate`, `PickupItem`.
- `main_menu.tscn` as the initial scene, with New Game, Options, and Quit; options panel reused in pause, with Audio, Controls, and Accessibility tabs.
- Baseline accessibility: 100%–150% text scale, keyboard and gamepad remapping for the eight main actions, reduced bob/shake, and subtitles for narrated lore.
- Localization: `en` (source/fallback), `pt_BR`, and `es` via `translations/strings.csv`; UI, prompts, signs, items, lore, sectors, and gamepad labels use keys; runtime language selector persisted in `user://settings.cfg`.
- UI flow in `game.tscn`: `HUD`, `LoreReader`, `PauseMenu`, `GameOverScreen`, and `EndingScreen`.
- `GameManager` with pause by reason (`menu`/`lore`), pending ending, and restart from pause/death/ending.
- Demo content in two sectors: 2 items, 2 lore entries, `SectorGate`, `DeathTrigger`, and `EndingTrigger`.
- Headless suite with runner, UI/content/audio smoke tests, and `tools/validate.sh` gate.
- Linux/X11 export pipeline with staging isolated from dev tools and validation of the exported binary.
- Complete InputMap with keyboard and gamepad; `interact` also confirms the focused control in menus.

### What Remains to Implement (content, not architecture)

- Derived game content: final art, audio, long-form narrative, final UI, and custom endings. The demo uses graybox and sample text.

### Pending

**Resolved in the ADR review:**

- [x] `CharacterContext` and `InputState` — ADR-0002.
- [x] `Interactable`, `ItemDefinition`, and `LoreEntry` — ADR-0006.
- [x] Collision layers (`physics_layers`) — ADR-0001, section 6.
- [x] Complete input map — ADR-0002, section 7.
- [x] Scene/sector flow and session-state ownership — ADR-0005.
- [x] Gameplay enable/disable mechanism — ADR-0002, section 6.

**Open:**

- [x] ADRs 0001–0009 accepted; review the decisions when deriving a game.
- [x] Run the CI pipeline on the remote repository — `main` green in the `Gate headless` and `Export Linux` jobs, with active branch protection.
- [x] Language/localization — `en`, `pt_BR`, and `es` implemented in S1-11; Linux/X11 is the only configured platform.
- [x] Define the performance budget — approved in polish 01 and covered by `tools/perf_check.sh`.
- [x] `project.godot`: `run/main_scene`, autoloads, `[input]`, and `default_bus_layout.tres` configured.
- [x] Code license (MIT) and asset credits defined — S1-09.
