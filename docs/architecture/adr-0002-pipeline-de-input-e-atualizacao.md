# ADR-0002: Input pipeline, update, and movement ownership

## Status
Accepted

## Date
2026-11-26

## Context

### Problem Statement

The original README had three ambiguities that generate structural bugs:

1. `InputComponent` “reads all inputs”, but the states use `input_movement` and other components also read `Input` directly.
2. `MovementComponent` does “physical movement”, but `MoveState` is a locomotion state — it is not clear who calls `move_and_slide()`.
3. The README placed the HSM in `_process`, but LimboAI 1.8.1's `LimboHSM` uses `update_mode = PHYSICS` by default.

In addition, the input map had inverted values and was missing necessary actions.

### Constraints

- Godot 4.7-stable, GDScript.
- `CharacterBody3D` requires physics in `_physics_process`.
- LimboAI 1.8.1: `LimboHSM.update(delta)` is public; `update_mode` can be `IDLE`, `PHYSICS`, or `MANUAL`.
- First person: look needs to be smooth and responsive.
- No combat; the pipeline is small, but it must be deterministic.

### Requirements

- A single reader of `Input`/`InputEvent`.
- A single owner of `move_and_slide()`.
- Explicit, testable update order.
- States do not depend on device (keyboard, mouse, gamepad).
- Pause is an intent; it is not a direct call to `get_tree().paused`.

## Decision

### 1. Input

`InputComponent` is the **only** reader of `Input` and `InputEvent`:

- accumulates `InputEventMouseMotion` in `_unhandled_input`;
- samples movement/interaction actions in `collect_physics()`;
- writes an `InputState` to `CharacterContext`;
- never changes gameplay state, except `InputState` itself;
- publishes `pause_pressed` as an intent, not as an effective pause.

```gdscript
class_name InputState
extends RefCounted

var move: Vector2 = Vector2.ZERO
var look_delta: Vector2 = Vector2.ZERO
var run: bool = false
var interact_pressed: bool = false
var interact_held: bool = false
var pause_pressed: bool = false
var status_pressed: bool = false
var flashlight_pressed: bool = false
var zoom_held: bool = false
```

Consumption of intents (who reads what):

| Field | Consumer | Effect |
|---|---|---|
| `move` | `IdleState`/`MoveState` → `context.move_intent` | desired direction |
| `look_delta` | `CameraComponent` | yaw/pitch |
| `run` | `MovementComponent` | run speed |
| `interact_pressed`/`interact_held` | `InteractionComponent` | focus + hold |
| `pause_pressed` | `CharacterBase` → `EventBus.pause_requested()` | `GameManager` decides to pause/resume |
| `status_pressed` | `CharacterBase` → `EventBus.status_requested()` | objectives UI |
| `flashlight_pressed` | `LightComponent` | toggles flashlight |
| `zoom_held` | `CameraComponent` | FOV/zoom |

None of the consumers call `Input.*`; they all read the `InputState` from the context.

### 2. Context

`CharacterContext` carries the character's shared state:

```gdscript
class_name CharacterContext
extends RefCounted

var input_state: InputState = InputState.new()
var move_intent: Vector2 = Vector2.ZERO
var is_grounded: bool = false
var movement_velocity: Vector3 = Vector3.ZERO
var camera_yaw: float = 0.0
var interaction_target: Node = null
```

### 3. Pipeline

Gameplay runs in `_physics_process`; camera look runs in `_process` for visual smoothness.

```
CharacterBase._physics_process(delta)
  └── _run_gameplay_pipeline(delta)
      ├── 1. InputComponent.collect_physics()
      ├── 2. CharacterStateMachine.update(delta)   # update_mode = MANUAL
      ├── 3. MovementComponent.physics_step(delta) # single move_and_slide()
      ├── 4. InteractionComponent.evaluate()
      ├── 5. AudioComponent.update_from_context(delta)
      └── 6. LightComponent.update_from_context(delta)

CharacterBase._process(delta)
  └── CameraComponent.update_look(delta)           # consumes and resets look_delta
```

### 4. HSM

- `CharacterStateMachine.update_mode = LimboHSM.UpdateMode.MANUAL`.
- `CharacterBase._physics_process` calls `_state_machine.update(delta)`.
- `IdleState` and `MoveState` implement `_update(delta)` and emit `&"to_move"` / `&"to_idle"`.
- States read `context.input_state.move` and write `context.move_intent`; they do not call `Input.*` and do not call `move_and_slide()`.

### 5. Movement

- `MovementComponent.physics_step(delta)` is the sole owner of `character.move_and_slide()`.
- It reads `context.move_intent` (x = strafe, y = forward), converts to world direction using `context.camera_yaw` (updated by `CameraComponent`), applies gravity, acceleration/deceleration, and updates `context.movement_velocity` and `context.is_grounded`.
- `AudioComponent` and `CameraComponent` consume `context.movement_velocity`/`is_grounded`; they do not recalculate movement.
- **Accepted latency:** `context.camera_yaw` is written by `CameraComponent` in `_process` and read by `MovementComponent` in the next `_physics_process`. This introduces at most one frame of delay between look and movement direction, imperceptible at 60 Hz. The alternative (recalculating yaw inside the physics pipeline) would duplicate camera logic and was rejected.

### 6. Gameplay enabling

The pipeline does not decide when the game is active; it only reacts to the global state.

- `CharacterBase` subscribes to `EventBus.game_state_changed` in `_ready()`.
- `_gameplay_enabled` is `true` only when the state is `RUNNING`.
- When `_gameplay_enabled == false`, `CharacterBase`:
  - does not run `_run_gameplay_pipeline()`;
  - calls `MovementComponent.stop()` once on the transition to decelerate the body;
  - keeps `_process` active only for the fade/consumption of `look_delta`, if UI allows.
- `InputComponent` keeps reading events (for the menu), but publishes a zeroed `InputState` when `_gameplay_enabled == false`.
- `CharacterBase` propagates the state by calling `InputComponent.set_gameplay_enabled(enabled)` and `MovementComponent.stop()` on the transition.
- `GameManager` **does not** reference `Player` directly; the state change arrives via `EventBus`.

### Architecture Diagram

```
InputEvent (keyboard/mouse/gamepad)
  └── InputComponent                 # only reader
        ├── _unhandled_input()       # accumulates mouse into look_delta
        └── collect_physics()        # samples actions → context.input_state
                │
                ▼
        CharacterContext (RefCounted)
          input_state · move_intent · movement_velocity · is_grounded · camera_yaw
                │
      ┌─────────┴──────────┐
      ▼                    ▼
CharacterStateMachine   MovementComponent
(MANUAL, update())      (only move_and_slide())
      │                    │
      └── move_intent ─────┘
                │
                ▼
        CameraComponent.update_look()   # _process, consumes look_delta
```

### 7. Canonical input map

| Action | Keyboard/Mouse | Gamepad | Note |
|---|---|---|---|
| `move_forward` | W | Axis 1, value `-1` | Left stick up |
| `move_backward` | S | Axis 1, value `+1` | Left stick down |
| `move_left` | A | Axis 0, value `-1` | Left stick left |
| `move_right` | D | Axis 0, value `+1` | Left stick right |
| `look_left` | Mouse `-X` | Axis 2, value `-1` | Right stick left |
| `look_right` | Mouse `+X` | Axis 2, value `+1` | Right stick right |
| `look_up` | Mouse `-Y` | Axis 3, value `-1` | Right stick up |
| `look_down` | Mouse `+Y` | Axis 3, value `+1` | Right stick down |
| `run` | Shift | Axis 5, `+1` (right trigger) | Run |
| `interact` | E | Button 2 (X/Square) | Contextual interaction and confirmation in menus |
| `check_status` | T | Button 1 (B/Circle) | Opens status/objectives |
| `pause` | Escape | Button 6 (Start) | Pause intent |
| `flashlight` | F | Button 3 (Y/Triangle) | Toggles flashlight |
| `zoom` | Right Mouse | Button 10 (Right Shoulder) | Camera zoom |

- Movement/look analog deadzone: `0.2`; triggers: `0.5`.
- Mouse look is not an `InputMap` action; it is handled by `InputEventMouseMotion`.
- `ui_accept`/`ui_cancel` remain Godot's native UI actions.
- The physical `interact` events are mirrored to `ui_accept` in `project.godot`; thus E and the gamepad interact button activate the focused control in menus without adding screen-specific logic.

### Key Interfaces

```gdscript
# InputComponent
func set_gameplay_enabled(enabled: bool) -> void
func collect_physics() -> void
```

```gdscript
# MovementComponent
func physics_step(delta: float) -> void
func stop() -> void
```

```gdscript
# CameraComponent
func update_look(delta: float) -> void
```

```gdscript
# CharacterBase
var _gameplay_enabled: bool = false
func _on_game_state_changed(_previous: StringName, current: StringName) -> void
```

## Alternatives Considered

### Alternative 1: Each component reads `Input` directly

- **Description**: `MovementComponent` reads WASD, `CameraComponent` reads mouse, `InteractionComponent` reads `interact`.
- **Pros**: less indirection; each component is self-contained.
- **Cons**: multiple readers, divergent deadzones, impossible to simulate input in tests without touching the global `InputMap`.
- **Rejection Reason**: breaks testability and the ownership contract.

### Alternative 2: States read `Input` directly (LimboAI demo style)

- **Description**: `IdleState`/`MoveState` call `Input.get_vector()`.
- **Pros**: simple; the LimboAI demo does this.
- **Cons**: couples behavior to the device; ignores `InputComponent`; makes remapping harder.
- **Rejection Reason**: the project wants a single input reader and testable components.

### Alternative 3: Automatic HSM in `PHYSICS` + components with `_physics_process`

- **Description**: let `LimboHSM` update itself and each component use its own `_physics_process`.
- **Pros**: less code in `CharacterBase`; uses the addon default.
- **Cons**: order depends on the scene tree; risk of duplicated movement; hard to test the pipeline.
- **Rejection Reason**: implicit order is an architectural risk in a project that already had ownership ambiguity.

### Alternative 4: Movement in `_process`

- **Description**: `MovementComponent` calls `move_and_slide()` in `_process`.
- **Pros**: simpler to synchronize with the camera.
- **Cons**: wrong for `CharacterBody3D`; collision and gravity become unstable.
- **Rejection Reason**: physics must run in `_physics_process`.

## Consequences

### Positive

- A single input reader and a single movement owner.
- Deterministic, testable pipeline.
- Device-independent states.
- Input map fixed and documented.

### Negative

- Camera look is applied in `_process`, separate from gameplay; requires discipline to consume/reset `look_delta`.
- `CharacterBase` must call `_state_machine.update(delta)` manually.
- One tick of physics input latency is acceptable, but needs validation in playtest.
- `CharacterBase` now depends on `EventBus.game_state_changed`; if the signal does not arrive (e.g., player instantiated before `GameManager`), gameplay stays disabled by default.

### Risks

- **Risk**: `look_delta` accumulates if the camera does not consume it.
  - **Mitigation**: `CameraComponent.update_look()` consumes and zeroes it; unit test.
- **Risk**: someone calls `move_and_slide()` outside `MovementComponent`.
  - **Mitigation**: code review + static test (`grep`/lint) forbidding the call.
- **Risk**: HSM and movement get out of sync.
  - **Mitigation**: integration test verifying `move_intent` and `velocity` after one tick.
- **Risk**: the player does not receive the initial state and never enables gameplay.
  - **Mitigation**: `_ready()` queries `GameManager.get_state()` once and subscribes to the signal afterwards; integration test of `game.tscn`.
- **Risk**: the one-frame delay between yaw and movement appears as “sliding” on tight corners.
  - **Mitigation**: playtest with mouse and analog stick; if necessary, apply pending yaw at the start of the physics pipeline.

## Performance Implications

- **CPU**: negligible; one `InputState` per character, no allocations per frame.
- **Memory**: a few KB per character.
- **Load Time**: no impact.
- **Network**: not applicable.

## Migration Plan

1. Create `InputState` and `CharacterContext`.
2. Implement `InputComponent.collect_physics()` and the mouse accumulator.
3. Implement `MovementComponent.physics_step()` as the sole owner of `move_and_slide()`.
4. Adjust `CameraComponent.update_look()` to consume `look_delta`.
5. Set `CharacterStateMachine.update_mode = MANUAL` and call `update(delta)` in the pipeline.
6. Subscribe to `EventBus.game_state_changed` in `CharacterBase` and implement `_gameplay_enabled` + `MovementComponent.stop()`.
7. Register the complete input map in `project.godot`.

## Validation Criteria

- Unit test: `InputState` reflects actions simulated via `Input.action_press`.
- Unit test: `CameraComponent.update_look()` zeroes `look_delta`.
- Integration test: `MoveState` writes `move_intent` and `MovementComponent` applies velocity.
- Static test: no `Input.*` outside `InputComponent`.
- Static test: no `move_and_slide()` outside `MovementComponent`.
- Integration test: `GAME_OVER`/`ENDING` stop the pipeline and zero `InputState`.
- Integration test: `interact` (E and gamepad button) confirms the focused control in menus.
- Playtest: responsive look and stable movement at 60 Hz.

## Related Decisions

- `docs/architecture/adr-0001-componentes-e-hsm.md`
- `docs/architecture/adr-0003-fronteiras-dos-autoloads.md`
- `README.md` — “Architecture”, “Input Map”, and “State Machine” sections.
