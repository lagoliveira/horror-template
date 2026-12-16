# Risk Register — Horror Template

**Updated:** 2026-12-11
**Milestone:** [Complete Horror Template](../milestones/milestone-01-template-completo.md)

| ID | Risk | Probability | Impact | Mitigation | Owner | Status |
|---|---|---|---|---|---|---|
| R-01 | Missing flow UI leaves the game stuck after death/ending and prevents booting into the menu. | High | High | S1-01 delivered; boot, pause, death, ending, and restart covered by runner and smoke tests. | ui-programmer | Mitigated |
| R-02 | Export includes `_mcp_game_helper`/`addons/godot_ai` and breaks the release build. | Medium | High | Clean staging in `tools/export_release.sh`; binary validated with `--release-smoke`. | devops-engineer | Mitigated |
| R-03 | Absence of a git repository and remote CI prevents traceability and automated regression. | High | Medium | Git repository on `main` with tags `v1.0.0-rc.1`/`v1.0.0`; remote and branch protection active; `.github/workflows/ci.yml` workflow green in the gate and export jobs. | producer | Mitigated |
| R-04 | Inference warnings treated as errors break the headless suite. | Medium | Medium | Gate runs `--editor --quit` and treats `ERROR`/`WARNING` as failure; avoid `:=` from `Variant`. | godot-specialist | Mitigated |
| R-05 | Template scope turns into full game production. | Medium | High | Minimal 2-sector demo; acceptance criteria closed; final art out of scope. | producer | Open |
| R-06 | Audio assets with uncertain license. | Low | Medium | 21 locally generated CC0 WAVs; credits in `assets/audio/CREDITS.md`. | sound-designer | Mitigated |
| R-07 | Incompatibility between Godot 4.8 and LimboAI 1.8.1. | Low | High | Versions pinned; headless gate and Linux export green. | godot-specialist | Mitigated |
| R-08 | Multiple `lore_unlocked` in the same frame cause a soft-lock and lost ending. | High | High | Queue in `LoreReader` and pending ending in `GameManager`; case covered by a dedicated test. | gameplay-programmer | Mitigated |
| R-09 | Hardcoded texts and lack of a translation pipeline prevent external distribution of the template. | High | Medium | Single CSV (`keys,en,pt_BR,es`, fallback `en`), keys in scenes/resources, runtime selector, and `tests/localization_smoke.gd` in the gate; `.translation` binaries versioned. | localization-lead | Mitigated |
| R-10 | `.translation` binary diverges from the CSV due to a forgotten reimport. | Medium | Medium | `localization_smoke` compares every loaded message with the versioned CSV and fails the gate. | godot-specialist | Mitigated |
