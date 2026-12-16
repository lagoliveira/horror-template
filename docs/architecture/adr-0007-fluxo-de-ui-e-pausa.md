# ADR-0007: UI, menus, and pause flow

## Status
Accepted

## Date
2026-12-11

## Context

### Problem Statement

ADR-0005 defined `game.tscn` as the gameplay composition root, but the project
had no main menu, pause screen, game over, ending, or restart. The game got
stuck after death or the ending, and lore reading paused the tree without a
clear owner for the pause reason. The options panel (ADR-0008) also needed to be
reused in the menu and pause without duplicating scenes or logic.

### Constraints

- Godot 4.7.2, no external dependency.
- `GameManager` is the single owner of global state (ADR-0003).
- Gameplay only runs in `RUNNING` (ADR-0002).
- The tree may be paused; UI needs to keep processing.
- The `tools/validate.sh` gate must not emit `ERROR`/`WARNING`.
- The flow must work with keyboard and gamepad, with the mouse freed in menus.

### Requirements

- Boot in the main menu, with New Game, Options, and Quit.
- Pause, resume, restart, game over, ending, and return to menu without getting stuck.
- Distinguishable pause reason (`menu` vs `lore`).
- Ending evaluated during pause cannot be lost.
- Multiple `lore_unlocked` in the same frame cannot cause soft-lock.
- Options reused in menu and pause.
- No screen changes global state directly; all publish intents.

## Decision

### 1. Initial scene and composition roots

- `scenes/ui/main_menu.tscn` is the initial scene (`run/main_scene`).
- `scenes/main/game.tscn` remains the gameplay composition root.
- `GameManager` (autoload) performs the high-level transition between menu and game; scenes do not call `change_scene_to_file()` directly to switch context.

### 2. State machine

`GameManager` keeps the states `BOOT`, `MENU`, `RUNNING`, `PAUSED`,
`GAME_OVER`, and `ENDING` and emits `EventBus.game_state_changed(previous, current)`
on every transition.

| State | Gameplay | Tree paused | Mouse | Visible UI |
|---|---|---|---|---|
| `MENU` | no | no | visible | `MainMenu` |
| `RUNNING` | yes | no | captured | HUD |
| `PAUSED` (`menu`) | no | yes | visible | `PauseMenu` |
| `PAUSED` (`lore`) | no | yes | visible | `LoreReader` |
| `GAME_OVER` | no | no | visible | `GameOverScreen` |
| `ENDING` | no | no | visible | `EndingScreen` |

Valid transitions:

- `MENU → RUNNING` by `start_new_game()`.
- `RUNNING → PAUSED` by `pause_game(reason)`; default reason `menu`.
- `PAUSED → RUNNING` by `resume_game()`.
- `RUNNING → GAME_OVER` by `trigger_game_over(cause)`.
- `RUNNING → ENDING` by `trigger_ending(ending_id)`.
- Any game state → `MENU` by `go_to_menu()`.

Calls outside the valid state are idempotent no-ops, not errors. This protects
against duplicate signals (for example, two triggers in the same frame).

### 3. Pause by reason

`GameManager` records `_pause_reason` (`menu` or `lore`). The UI queries
`get_pause_reason()` to decide which overlay to show:

- `PauseMenu` only appears in `PAUSED` with reason `menu`.
- `LoreReader` only opens in `RUNNING` or in `PAUSED` with reason `lore`.
- The HUD remains mounted, but hidden outside `RUNNING` when appropriate.

Menu pause is requested by `EventBus.pause_requested`; lore pause is requested
directly by `LoreReader` with `GameManager.pause_game(PAUSE_LORE)`.

### 4. UI overlays

`game.tscn` contains a single `UILayer` (`CanvasLayer`) with:

```
UILayer
├── HUD
├── LoreReader
├── PauseMenu
├── GameOverScreen
└── EndingScreen
```

- Each screen is a separate scene in `scenes/ui/`.
- All use `process_mode = PROCESS_MODE_ALWAYS` to react while the tree is paused.
- `UILayer` is not paused; the gameplay below it is.
- `MainMenu` and `OptionsMenu` live outside `game.tscn`; the options panel is the same scene (`options_menu.tscn`) used in pause.

### 5. Flows

**New game:** `MainMenu → GameManager.start_new_game()` → resets `ItemManager`, clears pending ending, unpauses, enters `RUNNING`, and loads `game.tscn` (or just initializes it, if the scene is already current).

**Pause:** `ui_cancel`/`pause` → `EventBus.pause_requested` → `GameManager` pauses the tree, frees the mouse, and enters `PAUSED` (`menu`) → `PauseMenu` appears.

**Resume:** button or `ui_cancel` → `EventBus.resume_requested` → `GameManager.resume_game()` → unpauses, captures the mouse, and, if there is a pending ending, fires `trigger_ending()`.

**Death/ending:** trigger calls `GameManager.trigger_game_over()` or `trigger_ending()` → state changes, mouse is freed, corresponding screen appears → **Try Again/Restart** calls `start_new_game()`; **Main Menu** calls `go_to_menu()`.

**Lore:** `lore_unlocked` → `LoreReader` queues and opens the first entry, pausing with reason `lore`. When closing the last one, it resumes the game. If an ending was evaluated during the pause, `GameManager` stores it in `_pending_ending_id` and fires it in `resume_game()`.

### 6. Input and mouse

- Gameplay only reads input in `RUNNING` (ADR-0002).
- Menus use `ui_accept`/`ui_cancel` and clicking; `interact` is mirrored to `ui_accept` for gamepad confirmation.
- The mouse is freed in `MENU`, `PAUSED`, `GAME_OVER`, and `ENDING`, and captured in `RUNNING` (except in headless).
- `Esc` closes options before closing the pause; `Esc` in the menu does not quit the game.

### 7. Reusing the options panel

`options_menu.tscn` is instantiated in `MainMenu` and `PauseMenu`. It:

- Builds the controls at runtime (audio, controls, accessibility).
- Writes to `user://settings.cfg` on close and on “Restore Defaults”.
- Emits `closed` for the parent to decide what to do.
- Does not know `GameManager` and does not change global state.

## Alternatives

### Alternative 1: Each menu as an independent main scene

- **Pros:** total isolation between screens.
- **Cons:** loses player and session state on pause; reloading `game.tscn` to open options destroys the session.
- **Rejection Reason:** pause needs to keep the world alive and paused.

### Alternative 2: UI inside `GameManager`

- **Pros:** a single flow owner.
- **Cons:** the autoload would know scene nodes, themes, and layouts; violates ADR-0003 and makes UI hard to test in isolation.
- **Rejection Reason:** `GameManager` orchestrates state, it does not draw screens.

### Alternative 3: Pause the tree without recording the reason

- **Pros:** less state.
- **Cons:** `PauseMenu` and `LoreReader` would fight over the same overlay; closing lore would resume the game even with the pause menu open.
- **Rejection Reason:** the reason is necessary to compose overlays.

### Alternative 4: Fire ending immediately during the lore pause

- **Pros:** no pending state.
- **Cons:** the ending screen would appear behind the lore reader; the transition would be ambiguous and the player would lose the reading.
- **Rejection Reason:** the ending must wait for the lore UI to close.

### Alternative 5: One menu scene per context (boot/pause/death)

- **Pros:** each screen with its own layout.
- **Cons:** duplicated buttons, styles, and navigation logic.
- **Rejection Reason:** screens share the same pattern and theme; scene separation already solves layout without duplicating flow.

## Consequences

### Positive

- A single owner of global state, with idempotent, testable transitions.
- Menu pause and lore pause coexist without improper overlap.
- Ending and multiple unlocks are not lost.
- The options panel is reused without duplication.
- Flow validated headless by runner and smoke tests for UI/content.

### Negative / Trade-offs

- `GameManager` accumulates the state machine and transition composition; it is the most regression-sensitive point.
- UI depends on `PROCESS_MODE_ALWAYS`; a forgotten node may keep processing during pause.
- The pause reason is a `StringName` without a typed enum; typos only show up at runtime/test.
- The main menu is a separate scene, so session state does not survive going to the menu (by design, no save/load).

### Follow-ups

- New screens must be added to `UILayer` and react to `game_state_changed`, without calling `change_scene_to_file()` directly.
- New pause reasons require updating `get_pause_reason()` and the UI visibility matrix.
- ADR-0005 was amended: the initial scene is `main_menu.tscn`, not `game.tscn`.

## Relations

- **ADR-0002:** gameplay only runs in `RUNNING`; input is read by `InputComponent`.
- **ADR-0003:** `GameManager` is the owner of global state; UI is not an autoload.
- **ADR-0004:** death and ending without combat; `trigger_game_over`/`trigger_ending` are the single entry points.
- **ADR-0005:** composition of `game.tscn` and sector flow; amendment to the initial scene.
- **ADR-0008:** `SettingsManager` and the reused options panel.
