# ADR-0006: Items and lore

## Status
Accepted

## Date
2026-11-26

## Context

### Problem Statement

The README had four owners for the same domain: `ItemManager` (“item effects + lore corpus”), `ItemComponent` (“items in hand”), `scripts/items/`, `scripts/lore/`, and the lore reader in `scenes/ui/`. There was no `ItemDefinition` or `LoreEntry`, and narrative progression — lore that unlocks other lore and unlocks endings — had no data model.

### Constraints

- No combat, no combat inventory, no crafting.
- One protagonist, 3–4 sectors, 20–30 min.
- Items are narrative/utility (flashlight, oil, keys, artifacts).
- Lore is textual and can have audio.
- No save; progress is per session.
- Future localization likely (lore texts).

### Requirements

- Item/lore data separated from logic and UI.
- `ItemManager` without UI responsibility.
- `ItemComponent` without inventory responsibility.
- Lore reader reads data, not files directly.
- Explicit lore progression and endings.
- Stable IDs for items and lore.

## Decision

### 1. Data resources

```gdscript
class_name ItemDefinition
extends Resource

@export var id: StringName
@export var display_name: String
@export_multiline var description: String
@export var icon: Texture2D
@export var world_scene: PackedScene
@export var lore_entries: Array[LoreEntry] = []
```

```gdscript
class_name LoreEntry
extends Resource

@export var id: StringName
@export var subject_id: StringName
@export var title: String
@export_multiline var body: String
@export var required_lore_ids: Array[StringName] = []
@export var ending_id: StringName
@export var audio: AudioStream
```

- IDs are `StringName` in snake_case (`&"oil_flask"`, `&"lore_01"`).
- `LoreEntry` can exist without an item (environmental lore), but every item can reference lore.
- `subject_id` groups entries for the same character, victim, or event.
- `required_lore_ids` defines the lore that must be unlocked for the entry to be considered complete.
- `ending_id` marks the entry as an ending trigger; empty means "no ending".
- There is no separate progression resource: subject, prerequisites, and ending are fields of `LoreEntry` itself.

### 2. Ownership

| Layer | Owner | Responsibility |
|---|---|---|
| Data | `ItemDefinition`, `LoreEntry` | Content, IDs, references |
| Service | `ItemManager` (autoload) | Registry, collection, lookup, and lore unlocking |
| Presentation in player | `ItemComponent` | Held item, animation, sound |
| World | `PickupItem` | Collection interaction in the scene |
| UI | `LoreReader` | Render `LoreEntry` |
| Progression | `GameManager` | Evaluate complete lore and request the ending |

- `ItemManager` **does not** open UI, does not touch UI audio, and does not change the scene.
- `ItemComponent` **does not** decide collection; it only presents the equipped item.
- `LoreReader` **does not** read files; it receives `LoreEntry` from `ItemManager`.
- `GameManager` **does not** store the corpus or duplicate the unlocked lore set; it only queries `ItemManager`.

### 3. Collection flow

```
PickupItem (Area3D/Interactable)
  ├── validates item_id
  ├── ItemManager.collect(item_id)
  │     ├── marks as collected
  │     ├── emits EventBus.item_collected(item_id)
  │     └── unlocks associated LoreEntry (EventBus.lore_unlocked)
  ├── ItemComponent.equip(item) (if it is a hand item)
  └── queue_free() of the item scene
```

- Collection is idempotent: a second `collect()` returns `false` and does not duplicate signals.
- Hand items are presented by `ItemComponent`; narrative inventory items only record state.
- There is no inventory grid in the scope.

### 4. Lore reader

- `LoreReader` is a UI scene (`scenes/ui/lore_reader.tscn`).
- Receives `LoreEntry` via `ItemManager.get_lore_entry(id)` or the `EventBus.lore_unlocked` signal.
- Opens in `InputMode.READING`; pauses gameplay (via `GameManager`) and restores it on close.
- Does not access `res://` directly; all text comes from the resource.

### 5. Lore progression and ending

- `ItemManager` is the single source of the session's unlocked lore set.
- `ItemManager.is_lore_complete(lore_id)` returns true when the entry is unlocked and all `required_lore_ids` are also unlocked.
- `ItemManager.get_ready_ending_ids()` returns the `ending_id` of unlocked and complete entries, without duplicates.
- `GameManager` listens for `EventBus.lore_unlocked` and, on each unlock, queries `get_ready_ending_ids()`; if an ending is ready, it calls `trigger_ending(ending_id)` (ADR-0004).
- Evaluation is idempotent: `unlock_lore()` only emits the first time and `trigger_ending()` only acts in `RUNNING`.
- The ending is not hardcoded in `ItemManager`; the state transition decision remains in `GameManager`.

```
LoreEntry (required_lore_ids, ending_id)
  └→ ItemManager.unlock_lore(id)
        ├→ EventBus.lore_unlocked(id)
        └→ GameManager._on_lore_unlocked
              ├→ ItemManager.get_ready_ending_ids()
              └→ GameManager.trigger_ending(ending_id)
```

### 6. Folders

- `scripts/items/` — `ItemDefinition`, `PickupItem`, effects.
- `scripts/lore/` — `LoreEntry` and lore helper scripts, if needed.
- `scenes/items/` — item scenes in the world.
- `scenes/ui/` — `LoreReader`, HUD, screens.
- `resources/items/`, `resources/lore/` — content `.tres` files.

### Architecture Diagram

```
PickupItem → ItemManager.collect(id)
                 ├→ EventBus.item_collected(id)
                 ├→ EventBus.lore_unlocked(lore_id)
                 └→ LoreReader (UI)

ItemDefinition → LoreEntry[]
                      ├→ required_lore_ids (prerequisites)
                      └→ ending_id
                            └→ GameManager._on_lore_unlocked
                                  ├→ ItemManager.is_lore_complete(id)
                                  ├→ ItemManager.get_ready_ending_ids()
                                  └→ GameManager.trigger_ending(ending_id)
```

### Key Interfaces

```gdscript
# ItemManager
func register_item(definition: ItemDefinition) -> void
func get_item(item_id: StringName) -> ItemDefinition
func collect(item_id: StringName) -> bool
func has_collected(item_id: StringName) -> bool
func register_lore(lore_entry: LoreEntry) -> void
func get_lore_entry(lore_id: StringName) -> LoreEntry
func unlock_lore(lore_id: StringName) -> bool
func has_lore(lore_id: StringName) -> bool
func is_lore_complete(lore_id: StringName) -> bool
func get_ready_ending_ids() -> Array[StringName]
```

```gdscript
# ItemComponent
func equip(item: ItemDefinition) -> void
func unequip() -> void
```

```gdscript
# GameManager
func trigger_ending(ending_id: StringName) -> void
# private: _on_lore_unlocked(lore_id) evaluates get_ready_ending_ids()
```

## Alternatives Considered

### Alternative 1: `ItemManager` owns items, lore, and reader

- **Description**: a single autoload stores everything and also opens the reader.
- **Pros**: one access point.
- **Cons**: mixes data, service, progression, and UI; hard to test and localize.
- **Rejection Reason**: violates SRP and duplicates `GameManager` responsibilities.

### Alternative 2: Items only as scenes

- **Description**: each item is a scene with a script and embedded texts.
- **Pros**: simple for a few items.
- **Cons**: duplicated data, hard to localize/validate IDs, poor for localization.
- **Rejection Reason**: `ItemDefinition`/`LoreEntry` are data-driven and testable.

### Alternative 3: Separate `LoreManager` autoload

- **Description**: a fifth autoload just for lore.
- **Pros**: clear boundary.
- **Cons**: one more singleton; the scope does not justify it.
- **Rejection Reason**: `ItemManager` + resources + `GameManager` cover the case.

### Alternative 4: Separate resource to group progression

- **Description**: keep a resource in addition to `LoreEntry` to group prerequisites and ending.
- **Pros**: separates text from progression rule.
- **Cons**: duplicates IDs and references; requires synchronizing two files for each entry; adds no value in the template scope.
- **Rejection Reason**: the useful fields fit in `LoreEntry`, keeping a single resource per entry.

### Alternative 5: Grid inventory

- **Description**: visual inventory with slots, weight, and combining.
- **Pros**: more “game”.
- **Cons**: out of scope; diverts from atmospheric horror and adds UI/state.
- **Rejection Reason**: items are narrative/utility; there is no combat or crafting.

## Consequences

### Positive

- Data, service, presentation, and progression separated.
- Stable, testable IDs.
- Lore is localizable and reusable.
- Prerequisites and ending trigger declared in the lore data itself.
- A single resource per entry, with no synchronization between lore and progression.

### Negative

- `GameManager` needs to query `ItemManager` on each lore unlock.
- References between `required_lore_ids` require data validation.
- `ItemManager` accumulates items and lore lookup; acceptable boundary, but should be watched.

### Risks

- **Risk**: duplicate ID or broken lore reference.
  - **Mitigation**: boot validation (unique IDs, existing `lore_entries`, existing `required_lore_ids`).
- **Risk**: collection duplicates signals.
  - **Mitigation**: idempotent `collect()` and `unlock_lore()` with tests.
- **Risk**: lore reader opens without pausing gameplay.
  - **Mitigation**: `GameManager` changes `InputMode`; integration test.
- **Risk**: ending fires before all prerequisites.
  - **Mitigation**: `is_lore_complete()` + `get_ready_ending_ids()` and progression test.

## Performance Implications

- **CPU**: negligible; ID lookups and scanning unlocked lore on sporadic events.
- **Memory**: lore resources can be numerous; load on demand per sector, not all at boot.
- **Load Time**: `preload` small definitions; `load_threaded_request` for heavy lore, if needed.
- **Network**: not applicable.

## Migration Plan

1. Create `ItemDefinition` and `LoreEntry`.
2. Create `resources/items/` and `resources/lore/` with the first `.tres` files.
3. Implement `ItemManager` with registry, idempotent collection, lore unlocking and completeness.
4. Implement `PickupItem` and `ItemComponent.equip/unequip`.
5. Implement `LoreReader` and `READING` mode.
6. Implement ending evaluation in `GameManager` via `get_ready_ending_ids()`.
7. Remove the idea of “lore corpus inside `ItemManager`” from the README (already fixed).

## Validation Criteria

- Data test: unique IDs; `required_lore_ids` references exist.
- Unit test: `collect()` and `unlock_lore()` are idempotent and emit the signal once.
- Unit test: `is_lore_complete()` respects prerequisite order.
- Integration test: pickup → lore reader → complete lore → ending.
- UI test: lore reader pauses/resumes gameplay correctly.
- Playtest: lore progression is understandable without excessive HUD.

## Related Decisions

- `docs/architecture/adr-0003-fronteiras-dos-autoloads.md`
- `docs/architecture/adr-0004-morte-e-ending-sem-combate.md`
- `docs/architecture/adr-0005-fluxo-de-cenas-e-setores.md`
- `README.md` — “Autoloads” and “Resource System” sections.

## S1-14 Update (2026-12-09)

The `ItemDefinition.effects` field was removed: it was a reserved array with no
consumer, and a derived game can create its own effect system with a dedicated
resource when there is a gameplay rule. `ItemDefinition` became descriptive
only (id, name, description, icon, visual scene, and lore).
