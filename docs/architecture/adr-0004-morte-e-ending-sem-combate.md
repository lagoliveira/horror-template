# ADR-0004: Death and ending without combat

## Status
Accepted

## Date
2026-11-26

## Context

### Problem Statement

The scope defines “inevitable death, no respawn and no retry”, but the README only lists the `GAME_OVER`/`ENDING` states in `GameManager`. There is no trigger, sequence, UI owner, or relationship with the lore/progression system. It is also unclear whether `CharacterStats`/`StaminaData` exist for death, damage, or only as residue.

### Constraints

- No combat, no enemies, no hitboxes/hurtboxes.
- No save, no respawn, no retry.
- Atmospheric horror: death must be narrative, not a dry “game over”.
- One protagonist, 3–4 sectors, 20–30 min.
- The only possible victory is reaching the ending (e.g., surviving or fulfilling the narrative objective).

### Requirements

- Death triggered by narrative/environmental events, not by a health bar.
- A single entry point for game over.
- A single entry point for ending.
- UI/sequence decoupled from `GameManager`.
- No damage, healing, or combat system.

## Decision

### 1. No health/damage system

- There will be no `health`, `damage`, `hitbox`, `hurtbox`, or `respawn`.
- `CharacterStats` and `StaminaData` **will not** be used for death. They were
  removed in S1-14 because they had no consumer in scope; see “Update” at the
  end of this section.
- Death is a narrative/environment event.

### 2. Triggers

Canonical types:

| Type | Usage | Entry |
|---|---|---|
| `DeathTrigger` (Area3D) | Volume that kills on entry | `GameManager.trigger_game_over(cause)` |
| `DeathInteractable` | Interaction that leads to death | `GameManager.trigger_game_over(cause)` |
| `NarrativeBeat` | Script/timer that leads to death | `GameManager.trigger_game_over(cause)` |
| `EndingTrigger` | Complete lore condition | `GameManager.trigger_ending(ending_id)` |

All go through `GameManager`; no scene script changes global state directly.

> Implementation: `DeathTrigger` and `EndingTrigger` inherit from `PlayerTriggerArea`, which centralizes layer/mask and the `body is Player` filter; each subclass only implements `_on_player_entered()`.

```gdscript
class_name DeathTrigger
extends Area3D

@export var cause: StringName = &"environment"

func _on_body_entered(body: Node3D) -> void:
	if body is Player:
		GameManager.trigger_game_over(cause)
```

### 3. States and transitions

```
BOOT → MENU → RUNNING → GAME_OVER
                     └→ ENDING
RUNNING ↔ PAUSED
```

- `trigger_game_over(cause)`:
  - is only valid in `RUNNING`;
  - changes to `GAME_OVER`;
  - disables player gameplay via `EventBus.game_state_changed` (`CharacterBase` reacts; see ADR-0002, section 6);
  - emits `EventBus.player_died(cause)` and `EventBus.game_state_changed`;
  - the death UI/sequence takes over from there.
- `trigger_ending(ending_id)`:
  - is only valid in `RUNNING`;
  - changes to `ENDING`;
  - disables gameplay through the same mechanism;
  - emits `EventBus.ending_requested(ending_id)` and `EventBus.game_state_changed`;
  - the ending UI/sequence takes over.

### 4. Input/UI modes

`GameManager` defines the mode:

| State | InputMode | Gameplay | UI |
|---|---|---|---|
| `RUNNING` | `GAMEPLAY` | active | HUD |
| `RUNNING` (lore reader) | `READING` | paused | lore reader |
| `PAUSED` | `MENU` | paused | pause menu |
| `GAME_OVER` | `CUTSCENE`/`UI` | disabled | death screen |
| `ENDING` | `CUTSCENE`/`UI` | disabled | ending screen |

> `READING` is an input mode inside `RUNNING`, not a global state; `GameManager` stays in `RUNNING` and pauses gameplay.

- In `GAME_OVER`/`ENDING`, there is no retry; the options are “exit” and, if it makes sense, “return to menu”.
- `SoundManager` reacts to the state to switch the track; it is not called directly by the trigger.

### 5. Sequences

- The death sequence is its own scene/UI (`scenes/ui/death_screen.tscn` or similar), with fade, audio, and text.
- The ending sequence is its own scene/UI (`scenes/ui/ending_screen.tscn`), with the final text and credits.
- `GameManager` does not hardcode text, audio, or animation; it only orchestrates state and transition.

### Architecture Diagram

```
Player → DeathTrigger (Area3D) → GameManager.trigger_game_over(cause)
                                      ├→ EventBus.player_died(cause)
                                      ├→ EventBus.game_state_changed
                                      └→ UI/DeathSequence

Lore → EndingTrigger → GameManager.trigger_ending(ending_id)
                                      ├→ EventBus.ending_requested(ending_id)
                                      ├→ EventBus.game_state_changed
                                      └→ UI/EndingSequence
```

### Key Interfaces

```gdscript
# GameManager
func trigger_game_over(cause: StringName) -> void
func trigger_ending(ending_id: StringName) -> void
func get_state() -> State
```

```gdscript
# EventBus
signal player_died(cause: StringName)
signal ending_requested(ending_id: StringName)
signal game_state_changed(previous: StringName, current: StringName)
```

## Alternatives Considered

### Alternative 1: Health/damage system

- **Description**: health bar, environmental damage, death at zero HP.
- **Pros**: familiar; easy to communicate.
- **Cons**: adds combat/status that the scope rejects; diverts focus from atmosphere.
- **Rejection Reason**: “no combat” is a pillar; death must be narrative.

### Alternative 2: Death by timer only

- **Description**: a global timer kills the player after N minutes.
- **Pros**: simple; guarantees the ending.
- **Cons**: ignores player pacing and choices; breaks the exploration fantasy.
- **Rejection Reason**: narrative/environmental triggers are more suitable for atmospheric horror.

### Alternative 3: Immediate game over, no sequence

- **Description**: on death, shows a dry menu.
- **Pros**: less content.
- **Cons**: breaks the tone; death is the thematic climax.
- **Rejection Reason**: the sequence is part of the experience, not an extra.

### Alternative 4: Respawn/retry

- **Description**: checkpoint and another attempt.
- **Pros**: less frustration.
- **Cons**: contradicts “inevitable death, no respawn and no retry”.
- **Rejection Reason**: explicit design decision of the scope.

## Consequences

### Positive

- Simple system aligned with scope.
- A single entry point for death/ending.
- UI/sequences decoupled from global state.
- `CharacterStats`/`StaminaData` are no longer ambiguous: they were removed in
  S1-14 because they had no consumer in scope.

### Negative

- Death depends on well-placed triggers; level design error can prevent the ending.
- No HP means no “near death” feedback; tension comes from atmosphere/audio.
- The death/ending sequence is additional content to produce.

### Risks

- **Risk**: trigger fails to fire and the player gets stuck.
  - **Mitigation**: per-sector integration test + debug command to force `trigger_game_over`.
- **Risk**: `trigger_game_over` called twice.
  - **Mitigation**: state guard (`if state != RUNNING: return`).
- **Risk**: player input remains active during the sequence.
  - **Mitigation**: `GameManager` changes `InputMode` and disables `Player`/`InputComponent`; integration test.

## Performance Implications

- **CPU**: negligible; sporadic state transitions.
- **Memory**: one UI scene per sequence; load on demand.
- **Load Time**: the death/ending scene can be a small `preload` or loaded at boot.
- **Network**: not applicable.

## Migration Plan

1. Define cause IDs (`&"environment"`, `&"void"`, `&"event"`, etc.) and ending IDs.
2. Create `DeathTrigger`, `DeathInteractable`, and `EndingTrigger`.
3. Create `scenes/ui/death_screen.tscn` and `ending_screen.tscn`.
4. Implement `GameManager.trigger_game_over`/`trigger_ending` with a state guard.
5. Remove health/damage references, if any exist.
6. ~~Decide the fate of `CharacterStats`/`StaminaData`.~~ Resolved in S1-14:
   removed along with the `stats`/`stamina` fields of `CharacterDefinition`.

## Validation Criteria

- Integration test: entering `DeathTrigger` changes `RUNNING → GAME_OVER` only once.
- Integration test: `EndingTrigger` changes `RUNNING → ENDING`.
- Integration test: player input does not move the character in `GAME_OVER`/`ENDING`.
- Playtest: death is understandable, has narrative weight, and does not feel like a bug.
- Review: no HP/damage system in the code.

## Related Decisions

- `docs/architecture/adr-0003-fronteiras-dos-autoloads.md`
- `docs/architecture/adr-0005-fluxo-de-cenas-e-setores.md`
- `README.md` — “Demo Scope” and “Autoloads” sections.

## S1-14 Update (2026-12-09)

`CharacterStats` and `StaminaData` were removed, along with the `stats` and
`stamina` fields of `CharacterDefinition`. There was no consumer in scope (no
combat, HP, damage, running, or breathing) and the template should not carry
dead contracts. A derived game that needs these systems should create its own
resources and give them an explicit consumer before adding them to the
character.
