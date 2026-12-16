# ADR-0001: Character components and HSM

## Status
Accepted

## Date
2026-11-26

## Context

### Problem Statement

The README defines a components + HSM architecture, but mixes responsibilities: `MovementComponent` and `MoveState` seem to compete for movement, `InputComponent` and the states seem to compete for input reading, `CameraComponent` appears as a `Component` and as a `Node3D`, and the HSM lifecycle does not follow the LimboAI 1.8.1 API (`initialize` + `set_active`). No code has been implemented yet, so this is the best time to close the contract.

### Constraints

- Godot 4.7-stable, GDScript.
- LimboAI 1.8.1 as a GDExtension (not an editor plugin).
- No combat, no enemies, no hitboxes/hurtboxes.
- Small scope: 3–4 sectors, 20–30 min, one protagonist.
- Greenfield project: there is no game code to migrate.
- Components must be testable in isolation.

### Requirements

- Behavior added by composition, not by character inheritance.
- Event-based HSM, with explicit transitions and deterministic order.
- Optional components: the absence of a node removes the verb without breaking the character.
- No component should locate another with `get_node()`.
- The update pipeline must have a single owner.

## Decision

### 1. Base component

Every character behavior is a `Component`:

- `Component` extends `Node` and declares `class_name Component`.
- `component_id() -> StringName` returns a unique PascalCase ID.
- The lifecycle is: `initialize(character, context, container)` → `on_initialized()` → `on_character_ready()` → optional processing methods.
- Components do not use their own `_process`/`_physics_process` for gameplay; they are called by the `CharacterBase` pipeline.

### 2. Container

`ComponentContainer` extends `Node`, is a child of `CharacterBase`, and:

- discovers child nodes that are `Component`;
- validates duplicate or empty IDs (explicit error, not silent);
- registers by ID;
- injects `character`, `context`, and `container`;
- does **not** schedule processing. It is a registry, not a scheduler.

### 3. Composition root

`CharacterBase` is the sole owner of the pipeline:

- creates the `CharacterContext`;
- initializes the container;
- initializes the HSM;
- runs the gameplay pipeline in `_physics_process`;
- runs camera look in `_process`.

### 4. HSM

- `CharacterStateMachine` extends `LimboHSM`.
- `update_mode = LimboHSM.UpdateMode.MANUAL`.
- `initialize(self)` and `set_active(true)` are called explicitly.
- `CharacterBase._physics_process` calls `_state_machine.update(delta)`.
- `CharacterStateMachine` **does not** override `_update()`; `_update()` is implemented only in leaf states (`IdleState`, `MoveState`).
- States decide intent and fire events; components execute capability.

> Implementation: leaf states inherit from `CharacterLimboState`, which resolves the agent's `CharacterContext` in `_setup()`; `IdleState`/`MoveState` implement only `_enter`/`_update`.

### 5. Camera

- `CameraComponent` extends `Component` (Node) and is the only logic that modifies `CameraRig`/`Camera3D`.
- `CameraRig` (Node3D) and `Camera3D` are scene nodes, not components.
- `CameraComponent` references these nodes via exports; it does not use `get_node()` at runtime to locate other components.
- `EquipmentComponent` does not exist. The canonical item component is `ItemComponent`.

### 6. Physics layers

`CharacterDefinition.physics_layers` uses semantic names; `CharacterBase._apply_definition_config()` resolves them to bits via the canonical table below. No script should use loose layer numbers.

| Bit | Name | Usage | Typical mask |
|---|---|---|---|
| 1 | `world` | static geometry, floor, walls | — |
| 2 | `player` | protagonist `CharacterBody3D` | `world`, `interactable`, `trigger`, `item` |
| 3 | `interactable` | focus/interaction `Area3D` | `player` |
| 4 | `trigger` | death and sector transition volumes | `player` |
| 5 | `item` | world pickups | `player` |
| 6 | `npc` | reserved; unused in scope | `world`, `player` |

```gdscript
# CharacterDefinition
@export var physics_layers: Dictionary = {
	"layer": &"player",
	"mask": [&"world", &"interactable", &"trigger", &"item"],
}
```

- Names are registered in `project.godot` under `[layer_names]` (`3d_physics/layer_1` …).
- The name → bit mapping lives in `scripts/physics/physics_layers.gd` (constant), not duplicated in each scene.
- Layers 7–32 remain free for future use; do not reserve without an ADR.

### Architecture Diagram

```
CharacterBase (CharacterBody3D)
├── Components (ComponentContainer)
│   ├── InputComponent
│   ├── MovementComponent
│   ├── CameraComponent
│   ├── InteractionComponent
│   ├── ItemComponent
│   ├── LightComponent
│   └── AudioComponent
├── CharacterStateMachine (LimboHSM, update_mode = MANUAL)
│   ├── IdleState (LimboState)
│   └── MoveState (LimboState)
├── CameraRig (Node3D)
│   └── Camera3D
├── CollisionShape3D
└── PlayerMesh
```

### Key Interfaces

```gdscript
class_name Component
extends Node

func component_id() -> StringName:
	return &""

func initialize(character: Node, context: RefCounted, container: Node) -> void:
	pass

func on_initialized() -> void:
	pass

func on_character_ready() -> void:
	pass

func _physics_process_component(_delta: float) -> void:
	pass

func _process_component(_delta: float) -> void:
	pass
```

```gdscript
class_name CharacterContext
extends RefCounted

var input_state: InputState
var move_intent: Vector2 = Vector2.ZERO
var is_grounded: bool = false
var interaction_target: Node = null
```

```gdscript
# CharacterBase
func _setup_state_machine() -> void:
	var hsm := _state_machine
	hsm.update_mode = LimboHSM.UpdateMode.MANUAL
	hsm.add_transition(_idle_state, _move_state, &"to_move")
	hsm.add_transition(_move_state, _idle_state, &"to_idle")
	hsm.initialize(self)
	hsm.set_active(true)
```

## Alternatives Considered

### Alternative 1: Character class inheritance

- **Description**: classes like `Player` and `NPC` inheriting from `CharacterBase`, with overridden behavior.
- **Pros**: simple for a single character; fewer files.
- **Cons**: subclass explosion; hard to compose optional behaviors; poor testability.
- **Rejection Reason**: the project already needs optional components (flashlight, held item, audio) and the scope is too small to pay the inheritance cost.

### Alternative 2: Own FSM

- **Description**: implement a manual state machine in GDScript, without LimboAI.
- **Pros**: total control; no GDExtension dependency.
- **Cons**: reimplement events, guards, hierarchy, and debugging; more infrastructure code.
- **Rejection Reason**: LimboAI 1.8.1 is already installed and covers event-based HSM; maintaining it costs less than a custom FSM.

### Alternative 3: All components as `Node3D`

- **Description**: make `Component` extend `Node3D` so the camera has a transform.
- **Pros**: type uniformity; direct access to `global_transform`.
- **Cons**: all components carry an unnecessary transform; blurs the separation between logic and scene.
- **Rejection Reason**: `CameraComponent` does not need to be the spatial node; `CameraRig`/`Camera3D` already are. The component only controls them.

## Consequences

### Positive

- A single owner of the pipeline and HSM, with deterministic order.
- Components testable without a full scene.
- `CameraComponent` and `ItemComponent` without identity duplication.
- HSM compatible with the real LimboAI API.

### Negative

- More files and more indirection than a monolithic solution.
- `CharacterBase` concentrates the pipeline order; order changes require editing it.
- HSM in `MANUAL` mode requires `CharacterBase` to update it explicitly.

### Risks

- **Risk**: forgetting to call `set_active(true)` and the HSM never starting.
  - **Mitigation**: integration test verifying `get_active_state()` after `_ready()`.
- **Risk**: a missing optional component causing `null` in a consumer.
  - **Mitigation**: explicit `get_component()` contract returning `null` and per-component tests.
- **Risk**: someone overriding `_update()` in `CharacterStateMachine`.
  - **Mitigation**: code review + comment in the script + test that the HSM updates the active state.

## Performance Implications

- **CPU**: negligible; O(1) dictionary lookup and pipeline with a fixed number of components.
- **Memory**: one `Component` per behavior and one `CharacterContext` per character; negligible cost for one protagonist.
- **Load Time**: no relevant impact; scripts and scenes are small.
- **Network**: not applicable.

## Migration Plan

Greenfield project. Actions:

1. Remove `EquipmentComponent` from any reference and use `ItemComponent`.
2. Create `scripts/components/component.gd` and `component_container.gd`.
3. Create `scripts/characters/character_context.gd`.
4. Create `scripts/state_machine/character_state_machine.gd`, `idle_state.gd`, and `move_state.gd`.
5. Create `scripts/physics/physics_layers.gd` and register the names in `project.godot [layer_names]`.
6. Implement the pipeline in `CharacterBase` per ADR-0002.

## Validation Criteria

- Unit test: `ComponentContainer` rejects duplicate IDs and injects dependencies.
- Unit test: a missing optional component returns `null` and the consumer does not break.
- Integration test: `player.tscn` starts with `IdleState` active.
- Integration test: movement input transitions `Idle → Move` and back.
- Data test: every name in `physics_layers` exists in the canonical table and has a registered bit.
- Review: no `get_node()` used to locate a component; no loose layer number in a scene/script.

## Related Decisions

- `docs/architecture/adr-0002-pipeline-de-input-e-atualizacao.md`
- `docs/architecture/adr-0003-fronteiras-dos-autoloads.md`
- `README.md` — “Architecture” and “Component System” sections.
