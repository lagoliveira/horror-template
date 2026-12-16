# Feature 03 — Orphan Resources and Reserved Fields (S1-14)

> **Date:** 2026-12-09
> **Owner:** Godot Specialist + Game Designer (execution in main agent)
> **Status:** Completed

## 1. Objective

Eliminate dead contract from the template: decide the fate of `CharacterStats`,
`StaminaData`, and `ItemDefinition.effects`, along with other fields declared as
reserved without a consumer. S1-14 requires that no reserved field remain without
justification.

## 2. Decision

**Remove** the resources and fields without a consumer, instead of keeping them
as an extension promise. The template is atmospheric horror without combat, HP,
damage, running, or breathing; keeping the fields:

- does not change any behavior;
- lies about the available API (the README even pointed to nonexistent
  consumers);
- forces derivative games to inherit ambiguous data in saves and in the
  inspector.

A derivative game that needs these systems should create its own resources and
connect them to a real consumer before adding them to the character.

### Removed

| Item | Reason |
|---|---|
| `resources/character/character_stats.gd` (`CharacterStats`) | No combat/HP/damage in scope. |
| `resources/character/stamina_data.gd` (`StaminaData`) | No running/breathing in scope. |
| `CharacterDefinition.stats` | Referenced `CharacterStats`. |
| `CharacterDefinition.stamina` | Referenced `StaminaData`. |
| `CharacterDefinition.input_profile` | No consumer; `InputComponent` uses `InputMap` directly. |
| `CharacterDefinition.camera_mode` | No consumer; the scope is fixed first person. |
| `ItemDefinition.effects` | Reserved array without an effects system. |

### Kept

- `CharacterDefinition.movement` — consumed by `MovementComponent`.
- `CharacterDefinition.physics_layers` — consumed by `CharacterBase`.
- `CharacterDefinition.display_name`/`description` — descriptive metadata.
- `ItemDefinition.icon` and `LoreEntry.audio` — optional content data for UI
  and narration; they are not gameplay contract and do not block the current
  scope.

## 3. Changes

- `resources/character/character_definition.gd`: removed `stats`, `stamina`,
  `input_profile`, and `camera_mode`; `movement` remains in the “Dados” group.
- `scripts/items/item_definition.gd`: removed `effects`.
- `resources/character/character_stats.gd` and `stamina_data.gd` (and `.uid`)
  deleted.
- `tests/runner.gd`: new case `unit/conhecimento de recursos`, which inspects
  `get_property_list()` and fails if the orphan fields return.
- ADR-0002: removed the reference to `input_profile` in the rejected
  alternative's rationale.
- ADR-0004: updated consequence and migration plan; added S1-14 update note.
- ADR-0006: removed `effects` from the `ItemDefinition` example; added S1-14
  update note.
- `README.md`: updated resource tree, `CharacterDefinition` table, class
  hierarchy, and resource list.
- `docs/guides/itens-lore-endings.md`: mention of `effects` replaced by guidance
  to create a dedicated system.
- `production/sprints/sprint-01.md`: S1-14 recorded as completed.

## 4. Validation

| Check | Result |
|---|---|
| `tools/validate.sh` | OK — 7 steps, no `ERROR`/`WARNING` |
| `tests/runner.gd` | 107 passed, 0 failed (+8 checks) |
| `tests/content_smoke.gd` | OK — items/lore/endings without regression |
| `tools/export_release.sh` | OK — binary re-exported and smoke passed |
| Search for references | No script/scene/resource uses the removed fields |

## 5. Impact and migration

- **Derivative games:** if any local `.tres` defines `stats`, `stamina`,
  `input_profile`, `camera_mode`, or `effects`, Godot ignores the unknown
  property on load (with a warning in the editor). The base project had no
  `.tres` using those fields.
- **Saves:** no template save serializes `CharacterDefinition` or
  `ItemDefinition`; no migration is needed.
- **Compatibility:** template API change, recorded as part of S1-14; there are
  no previous public releases.

## 6. Pending items

- `LoreEntry.audio` still has no consumer in `LoreReader`; it is optional content
  and should be connected in S1-10 (subtitles/narration) or removed if the scope
  does not include voice. **Resolved in S1-10:** `LoreReader` plays the narration
  on the `UI` bus and uses the subtitles to control the transcript.
