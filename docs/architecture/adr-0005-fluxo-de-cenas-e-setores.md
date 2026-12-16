# ADR-0005: Scene and sector flow

## Status
Accepted

> **Amendment 2026-12-11:** the initial scene became
> `scenes/ui/main_menu.tscn`; the composition of `game.tscn` and the sector flow
> described below remain. See ADR-0007.

## Date
2026-11-26

## Context

### Problem Statement

The scope asks for 3–4 connected sectors, but the README does not define `run/main_scene`, does not explain how the player persists between sectors, does not define loading/transition, and mentions an `environment.tscn` with no clear function. There is also no owner for session progression state (visited sectors, items, and lore).

### Constraints

- 3–4 sectors, 20–30 min, one protagonist.
- No save, no respawn, no retry.
- No combat; the threat is the environment and the void.
- Godot 4.7, Forward+, Jolt.
- Small scope: avoid open-world streaming.

### Requirements

- A clear composition root (`game.tscn`).
- Player persists between sectors.
- Sector loading/unloading without losing session state.
- Transitions with fade and spawn points.
- Death/ending interrupt the sector flow.
- No sector knows the next one directly; progression is data-driven.

## Decision

### 1. Composition root

`scenes/main/game.tscn` is the main scene (`run/main_scene`) and contains:

```
Game (Node) [game.gd]
├── WorldEnvironment
├── LevelContainer (Node3D)
├── PlayerSpawn (Node3D)
├── Player (instance of scenes/player/player.tscn)
└── UILayer (CanvasLayer)
```

- `Game`/`LevelManager` is the scene's composition root.
- `GameManager` (autoload) orchestrates global state and transitions; `LevelManager` handles sector loading.
- `Player` is instantiated once and repositioned at spawn points; it is not recreated for each sector.
- The 3D listener is the Player's `Camera3D` (`current = true`). There is no fixed `AudioListener3D` in the scene: a listener at the origin would pin all positional sound to the map and prevent panning from following the camera.

### 2. Sectors

- Each sector is a `PackedScene` in `scenes/levels/sector_01.tscn`, `sector_02.tscn`, etc.
- `SectorData` (Resource) describes the sector:

```gdscript
class_name SectorData
extends Resource

@export var id: StringName
@export var scene: PackedScene
@export var display_name: String
@export var music_context: StringName
@export var spawn_points: Dictionary = {}
@export var next_sectors: Array[StringName] = []
```

- `LevelManager` keeps a registry of `SectorData` (loaded from `resources/levels/` or from a `LevelDatabase`).
- `SectorGate` (Interactable) calls `LevelManager.request_sector_change(sector_id, spawn_id)`.
- No sector calls `change_scene_to_file` directly.

### 3. Loading and transition

```
SectorGate → LevelManager.request_sector_change(id, spawn)
  ├── fade out (UI)
  ├── ResourceLoader.load_threaded_request(sector.scene)
  ├── wait for load_threaded_get_status == LOADED
  ├── remove current sector from LevelContainer
  ├── instantiate new sector
  ├── reposition Player at spawn
  ├── fade in (UI)
  └── emits EventBus.sector_changed(id)
```

- Asynchronous loading to avoid hitching.
- Fade via `UILayer`/`TransitionOverlay`; does not block the main thread.
- If loading fails, keep the current sector and log an error; do not leave the game in a broken state.

### 4. Session state

Each piece of data has a single owner; no autoload duplicates another's state.

| Data | Owner | Note |
|---|---|---|
| `current_sector_id`, `current_spawn_id` | `LevelManager` | scene flow state |
| `visited_sectors: Array[StringName]` | `LevelManager` | sector history |
| collected items | `ItemManager` | ADR-0006 |
| unlocked lore | `ItemManager` | ADR-0006 |
| `found_testimonies` | `GameManager` | progression and ending condition |
| global state (`RUNNING`, `PAUSED`, …) | `GameManager` | ADR-0003 |

- `GameManager` **does not** store the current sector, items, or lore; when it needs data, it queries `ItemManager` (autoload). The sector is the exclusive responsibility of `LevelManager`; communication between the two is via `EventBus`.
- `LevelManager` **does not** decide death/ending or store narrative progression.
- `ItemManager` **does not** know sectors or global state.

There is no save on disk. On death or ending, the state is discarded; the game returns to the menu (or exits).

### 5. Death/ending

- `GameManager.trigger_game_over()`/`trigger_ending()` change global state; `CharacterBase` reacts via `EventBus.game_state_changed` and stops gameplay (ADR-0002).
- `LevelManager` subscribes to `EventBus.game_state_changed` and refuses `request_sector_change()` when the state is not `RUNNING`; it is not called directly by `GameManager`.
- `LevelManager` does not decide death/ending; it only loads sectors.
- The death/ending sequence may unload the current sector to free memory, if necessary.

### 6. `environment.tscn`

- There will be no generic `environment.tscn`. The global environment lives in `game.tscn` (`WorldEnvironment`) and the specific environment of each sector lives in the sector scene.
- If there is ever a reusable “base environment”, it should be a sector `PackedScene`, not a special case.

### Architecture Diagram

```
GameManager (autoload)
  ├── global state (BOOT/MENU/RUNNING/PAUSED/GAME_OVER/ENDING)
  ├── loads menu.tscn / game.tscn (high-level transition)
  └── emits EventBus.game_state_changed

Game (game.tscn)
  ├── LevelManager
  │     ├── registers SectorData
  │     ├── subscribes to game_state_changed (only changes sector in RUNNING)
  │     ├── loads/unloads sector
  │     └── repositions Player
  ├── Player (persistent)
  ├── UILayer (HUD, fade, reader, death, ending)
  └── WorldEnvironment
```

### Key Interfaces

```gdscript
# LevelManager
func register_sector(data: SectorData) -> void
func request_sector_change(sector_id: StringName, spawn_id: StringName) -> void
func get_current_sector_id() -> StringName
func _on_game_state_changed(_previous: StringName, current: StringName) -> void
```

```gdscript
# GameManager
func start_new_game() -> void
func go_to_menu() -> void
```

## Alternatives Considered

### Alternative 1: A single giant scene

- **Description**: all sectors in `game.tscn`.
- **Pros**: no loading; trivial transitions.
- **Cons**: huge scene, hard to edit, loads everything at boot, worse iteration.
- **Rejection Reason**: 3–4 sectors already justify separation; the cost of a giant scene is higher.

### Alternative 2: `change_scene_to_file` per sector

- **Description**: each sector is a main scene; the player is recreated.
- **Pros**: simple; total isolation.
- **Cons**: loses player state, HUD, and audio; transitions become expensive and visible.
- **Rejection Reason**: the player must persist and session state matters.

### Alternative 3: Open-world streaming

- **Description**: load/unload chunks as the player moves.
- **Pros**: continuous world.
- **Cons**: complexity disproportionate to the scope; with no combat, there is no need.
- **Rejection Reason**: 3–4 connected sectors do not require streaming.

### Alternative 4: Save/load on disk

- **Description**: persist progress between sessions.
- **Pros**: resume; less frustration.
- **Cons**: contradicts “no retry” and adds a save system.
- **Rejection Reason**: scope decision: single session.

## Consequences

### Positive

- Player and session state persist between sectors.
- Isolated, data-driven sectors.
- Controlled transitions with fade and spawn points.
- `game.tscn` has a clear composition root.

### Negative

- `LevelManager` adds complexity and needs tests.
- Asynchronous loading requires error/state handling.
- `Game`/`LevelManager` needs to coordinate with `GameManager` without duplicating state.

### Risks

- **Risk**: loading hitch.
  - **Mitigation**: `load_threaded_request` + fade; measure with profiler.
- **Risk**: missing/invalid spawn point.
  - **Mitigation**: validate `SectorData` on registration; fall back to the default spawn.
- **Risk**: old sector not unloaded and leaking memory.
  - **Mitigation**: `queue_free()` the previous sector and memory test.
- **Risk**: `LevelManager` does not react to the state change and keeps loading sectors during death/ending.
  - **Mitigation**: state guard in `request_sector_change()` + integration test that tries to change sector in `GAME_OVER`.

## Performance Implications

- **CPU**: asynchronous loading; cost concentrated in the transition.
- **Memory**: only one active sector at a time; unload the previous one.
- **Load Time**: depends on sector size; fade covers loading.
- **Network**: not applicable.

## Migration Plan

1. Create `scenes/main/game.tscn` and `scripts/main/game.gd`/`level_manager.gd`.
2. Define `SectorData` and the sector registry.
3. Create `scenes/levels/sector_01.tscn` (vertical slice) and `SectorGate`.
4. Set `run/main_scene` to `res://scenes/main/game.tscn`.
5. Implement fade/transition overlay in `UILayer`.
6. Remove `environment.tscn` from the README/tree.

## Validation Criteria

- Integration test: `game.tscn` starts, loads `sector_01`, and positions the player at the spawn.
- Integration test: `request_sector_change` changes sector without recreating the player.
- Memory test: previous sector is freed.
- Error test: invalid sector keeps the current one and logs an error.
- Playtest: transitions do not break the pace and show no hitch.

## Related Decisions

- `docs/architecture/adr-0003-fronteiras-dos-autoloads.md`
- `docs/architecture/adr-0004-morte-e-ending-sem-combate.md`
- `README.md` — “Demo Scope” and “Directory Hierarchy” sections.
