# ADR-0003: Autoload boundaries

## Status
Accepted

## Date
2026-11-26

## Context

### Problem Statement

The README stated that four autoloads were registered in `project.godot`, but the actual file only registers `_mcp_game_helper` (a development tool). In addition, responsibilities overlapped: `GameManager` already had global state, but `SoundManager` also spoke of music “context”; `ItemManager` accumulated items and the lore corpus; `EventBus` had no signal catalog.

### Constraints

- Godot 4.7-stable.
- No code implemented yet.
- Small scope: 4 autoloads are enough; avoid proliferating singletons.
- `_mcp_game_helper` is a dev tool and must not be part of the game.
- Autoloads are hard to test; responsibilities should be minimal.

### Requirements

- A single owner for global state, signals, items, and audio.
- Deterministic load order.
- No circular dependency in `_init()`.
- `EventBus` stateless and logic-free.
- `GameManager` without audio, lore, or UI logic.
- `ItemManager` without UI logic.
- `SoundManager` without game state logic.

## Decision

### 1. List and order

| Order | Autoload | Responsibility |
|---|---|---|
| 1 | `EventBus` | Global signals; stateless, logic-free |
| 2 | `ItemManager` | Item registry, collection, effects, and lore lookup |
| 3 | `GameManager` | Global state and scene transitions |
| 4 | `SoundManager` | UI sounds, context music, and buses |

`EventBus` loads first because it depends on no one. `ItemManager` comes before `GameManager` because `GameManager` queries `ItemManager.get_ready_ending_ids()`/`has_lore()` when evaluating lore progression; the dependency is unidirectional and must be resolved at compile time. No autoload references another in `_init()`; connections are made in `_ready()`.

> **Update 2026-12-09 (S1-08):** ADR-0008 adds the fifth autoload
> `SettingsManager` (persistent preferences), loaded after `SoundManager`.
> It does not reference the other autoloads and does not store gameplay state.

### 2. `EventBus`

Only signal declarations. Holds no state, decides nothing, calls no other autoloads.

```gdscript
# EventBus
signal game_state_changed(previous: StringName, current: StringName)
signal player_spawned(player: Node)
signal interaction_focus_changed(target: Node)
signal item_collected(item_id: StringName)
signal lore_unlocked(lore_id: StringName)
signal player_died(cause: StringName)
signal ending_requested(ending_id: StringName)
signal pause_requested()
signal resume_requested()
signal status_requested()
signal ui_sound_requested(sound_id: StringName)
signal music_context_changed(context: StringName)
```

Conventions:
- Fact signals in the past tense: `*_changed`, `*_collected`, `*_died`.
- Intent signals in the imperative/past: `pause_requested`, `ending_requested`.
- Payloads use IDs (`StringName`) instead of nodes whenever possible.

### 3. `GameManager`

Owner of global state and high-level transitions (menu ↔ game ↔ ending). Sector loading belongs to `LevelManager` (ADR-0005). Does not touch audio, does not read lore, does not open UI directly.

```gdscript
const STATE_BOOT := &"BOOT"
const STATE_MENU := &"MENU"
const STATE_RUNNING := &"RUNNING"
const STATE_PAUSED := &"PAUSED"
const STATE_GAME_OVER := &"GAME_OVER"
const STATE_ENDING := &"ENDING"

func start_new_game() -> void
func go_to_menu() -> void
func pause_game() -> void
func resume_game() -> void
func trigger_game_over(cause: StringName) -> void
func trigger_ending(ending_id: StringName) -> void
func get_state() -> StringName
```

- Emits `EventBus.game_state_changed`.
- `start_new_game()`/`go_to_menu()` load `game.tscn`/`menu.tscn`; they do not instantiate the HUD, lore reader, or death/ending screens.
- `pause_game()`/`resume_game()` control `get_tree().paused` and the UI input mode.
- `trigger_game_over()`/`trigger_ending()` delegate the sequence to the appropriate UI/scene; they do not hardcode text.
- Lore/ending progression evaluation is in ADR-0006; `GameManager` only queries `ItemManager`.

### 4. `ItemManager`

Owner of item data, the set of collected items, unlocked lore, and lore lookup. Not the owner of UI or the lore reader.

```gdscript
func register_item(definition: ItemDefinition) -> void
func get_item(item_id: StringName) -> ItemDefinition
func collect(item_id: StringName) -> bool
func has_collected(item_id: StringName) -> bool
func get_lore_entry(lore_id: StringName) -> LoreEntry
func has_lore(lore_id: StringName) -> bool
func is_lore_complete(lore_id: StringName) -> bool
func get_ready_ending_ids() -> Array[StringName]
```

- `collect()` emits `EventBus.item_collected` and unlocks associated lore.
- The lore corpus is composed of `LoreEntry` resources; `ItemManager` does lookup, not rendering.
- `GameManager` may call `has_lore()`/`get_ready_ending_ids()` at runtime to evaluate progression; this **is not** an `_init()` dependency and does not transfer the corpus to `GameManager`.
- Details on items and lore in ADR-0006.

### 5. `SoundManager`

Owner of UI sounds, music, and bus routing. Does not duplicate game state.

```gdscript
func play_ui(sound_id: StringName) -> void
func set_music_context(context: StringName) -> void
func stop_music() -> void
```

- Subscribes to `EventBus.game_state_changed` (emitted by `GameManager`) and `EventBus.music_context_changed`.
- Maps context (`menu`, `gameplay`, `game_over`, `ending`) to tracks.
- Gameplay sounds (footsteps, breathing) belong to `AudioComponent`, not `SoundManager`.

### 6. `_mcp_game_helper`

- It is an autoload from the Godot AI addon, not part of the game architecture.
- It must be removed from the release `project.godot` or excluded by the addon's export filter.
- It must not be referenced by any game script.

### Architecture Diagram

```
Autoloads (load order)
  1. EventBus ──────────────── global signals (stateless)
  2. ItemManager ───────────── items, collection, lore lookup
  3. GameManager ───────────── global state + transitions
  4. SoundManager ──────────── UI sounds, music, buses

Allowed dependencies (always via EventBus):
  GameManager  ──emits──▶ EventBus ──▶ SoundManager / UI
  ItemManager  ──emits──▶ EventBus ──▶ UI / GameManager
  SoundManager ──subscribes──▶ EventBus

Forbidden: an autoload referencing another in _init().
_mcp_game_helper: dev tool, outside the game architecture.
```

### Key Interfaces

```gdscript
# EventBus (signals only)
signal game_state_changed(previous: StringName, current: StringName)
signal item_collected(item_id: StringName)
signal lore_unlocked(lore_id: StringName)
signal player_died(cause: StringName)
signal ending_requested(ending_id: StringName)
signal pause_requested()
signal resume_requested()
signal status_requested()
signal ui_sound_requested(sound_id: StringName)
signal music_context_changed(context: StringName)
```

```gdscript
# GameManager
func start_new_game() -> void
func go_to_menu() -> void
func pause_game() -> void
func resume_game() -> void
func trigger_game_over(cause: StringName) -> void
func trigger_ending(ending_id: StringName) -> void
func get_state() -> StringName
```

```gdscript
# ItemManager
func register_item(definition: ItemDefinition) -> void
func get_item(item_id: StringName) -> ItemDefinition
func collect(item_id: StringName) -> bool
func has_collected(item_id: StringName) -> bool
func get_lore_entry(lore_id: StringName) -> LoreEntry
func has_lore(lore_id: StringName) -> bool
func is_lore_complete(lore_id: StringName) -> bool
func get_ready_ending_ids() -> Array[StringName]
```

```gdscript
# SoundManager
func play_ui(sound_id: StringName) -> void
func set_music_context(context: StringName) -> void
func stop_music() -> void
```

## Alternatives Considered

### Alternative 1: A single `GameManager` for everything

- **Description**: `GameManager` would also play music, store lore, and control UI.
- **Pros**: fewer autoloads; simple access.
- **Cons**: violates SRP; hard to test; any audio/lore change touches global state.
- **Rejection Reason**: the scope is small, but responsibilities are distinct and will grow.

### Alternative 2: No `EventBus`, with direct references

- **Description**: components and UI call `GameManager`/`ItemManager` directly.
- **Pros**: less indirection; easy to trace.
- **Cons**: tight coupling; reloaded scenes keep references; hard to test.
- **Rejection Reason**: the project has UI, scenes, and decoupled systems; a minimal bus reduces coupling.

### Alternative 3: `ItemManager` also owns the lore corpus

- **Description**: `ItemManager` would store all `LoreEntry` and render the reader.
- **Pros**: a single access point.
- **Cons**: mixes data, service, and UI; makes localization and testing harder.
- **Rejection Reason**: lore is data (`Resource`), not the responsibility of an item autoload.

### Alternative 4: Add `LoreManager`

- **Description**: a fifth autoload just for lore.
- **Pros**: clear separation.
- **Cons**: one more singleton; the scope does not justify it.
- **Rejection Reason**: `ItemManager` + resources + `GameManager` cover the case; revisit if lore grows a lot.

## Consequences

### Positive

- Clear, testable boundaries.
- Deterministic load order.
- `_mcp_game_helper` explicitly outside the game architecture.
- `EventBus` with an initial signal catalog.

### Negative

- Four singletons are still global state; tests need isolation.
- `EventBus` can become a “signal dumping ground” without review.
- `ItemManager` accumulates items and lore lookup; it is an acceptable boundary, but should be watched.

### Risks

- **Risk**: signal connections from destroyed scenes being left dangling.
  - **Mitigation**: connect in `_ready()` and disconnect in `_exit_tree()` when the emitter is a scene.
- **Risk**: dev autoload leaking into the build.
  - **Mitigation**: export checklist + test that opens the release build and verifies `_mcp_game_helper` does not exist.
- **Risk**: `GameManager` and `SoundManager` diverging on the current state.
  - **Mitigation**: `SoundManager` only reacts to `game_state_changed`; it does not keep a copy of the state.

## Performance Implications

- **CPU**: negligible; sporadic signals and O(1) lookups.
- **Memory**: a few KB per autoload; `ItemManager` loads only registered definitions.
- **Load Time**: no relevant impact; avoid loading all `LoreEntry` at boot.
- **Network**: not applicable.

## Migration Plan

1. Register `EventBus`, `ItemManager`, `GameManager`, `SoundManager` in `project.godot [autoload]`, in that order.
2. Remove `_mcp_game_helper` from the release build (or from the project, if the addon is not used).
3. Create the autoload scripts with the APIs above.
4. Migrate direct references to `EventBus`/`GameManager` per the rules.
5. Document the signal catalog in the README or in its own doc.

## Validation Criteria

- Order test: `EventBus` is the first game autoload.
- Contract test: `GameManager` does not reference `SoundManager`; it queries `ItemManager` only for progression (lore).
- Contract test: `SoundManager` reacts to `game_state_changed` without keeping its own state.
- Export test: release build does not contain `_mcp_game_helper`.
- Review: no autoload references another in `_init()`.

## Related Decisions

- `docs/architecture/adr-0004-morte-e-ending-sem-combate.md`
- `docs/architecture/adr-0005-fluxo-de-cenas-e-setores.md`
- `docs/architecture/adr-0006-itens-e-lore.md`
- `README.md` — “Autoloads” section.
