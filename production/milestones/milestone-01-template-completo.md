# Milestone 01 — Complete Horror Template

**Status:** Completed
**Start:** 2026-12-07
**Target:** 2026-12-18
**Baseline:** `v1.0.0` (2026-12-11)
**Current sprint:** [Sprint 01](../sprints/sprint-01.md)
**Technical sign-off:** [polish-01-signoff.md](../reports/polish-01-signoff.md)

## Objective

Turn the functional template into a **complete, self-explanatory, and exportable template**: with a closed UI flow, a demonstrable horror loop, placeholder audio, headless tests, and a clean release build.

## Exit Criteria

- [x] Boot into the main menu; new game, pause, death, ending, restart, and return to menu work without hanging.
- [x] Minimal HUD with crosshair, interaction prompt, and status panel.
- [x] Complete demonstration loop: explore → collect item → unlock lore → complete condition → ending; gate between sectors; narrative death.
- [x] Placeholder audio on every bus (Music, SFX, UI, Ambience) and character footsteps.
- [x] Dedicated headless suite + validation script with exit code 0 and no `ERROR`/`WARNING`.
- [x] Clean Linux export, without `addons/godot_ai`, `_mcp_game_helper`, `tests/`, or `tools/`.
- [x] Template usage documentation and release checklist.

## Scope

### In

- Flow UI (menu, pause, game over, ending).
- Fix to lore/ending progression under pause.
- HUD and interaction feedback.
- Two graybox demonstration sectors, items, lore, gates, and triggers.
- CC0 placeholder audio and basic mix.
- Headless tests and local validation.
- Linux export and isolation of development tools.

### Out

- Combat, enemies, damage, HP, respawn, and retry.
- Save/load and session persistence (the template is single-session by design).
- Multiplayer, store, telemetry, and live ops.
- Final art, long-form narrative, and complete localization.
- Second language, advanced accessibility, and full remapping (Should/Nice backlog).

## Definition of “Complete Template”

A developer must be able to copy the folder, open it in Godot, run the demo, understand the main loop, and replace content without reading every script. The template must **prove** what it documents: UI, items, lore, endings, sectors, death, audio, tests, and export.

## Main Risks

See [risk register](../risk-register/risk-register.md). Risks R-01 (missing UI), R-02 (export contaminated by dev tools), and R-05 (scope turning into a game) are the ones that most threaten this milestone.
