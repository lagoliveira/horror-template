# Project Stage Analysis — Horror Template

> **Date:** 2026-12-11
> **Stage:** `v1.0.0` release — complete, usable template
> **Reference milestone:** [Milestone 01 — Complete Horror Template](milestones/milestone-01-template-completo.md)
> **Reviews:** Creative Director, Technical Director, and Producer

---

## 1. Verdict

The project **has moved out of Production and Polish**. The demonstration loop,
architecture, headless suite, performance budget, and Linux export are complete
and validated. Milestone 01 was marked as completed and the first polish pass
received sign-off.

The **`v1.0.0`** baseline closes the minimal productization layer: versioning, CI,
documented contract, identity, reference brief, and derivation guide.

**Completeness as a reusable template: ~90%.** What remains (localization,
Windows/macOS presets, and dev tools) is post-v1.0 evolution, not an adoption
blocker.

---

## 2. Completeness by area

| Area | Completeness | Evidence | Gaps |
|---|---:|---|---|
| Code and architecture | ~95% | 84 GDScript scripts (~9,100 lines), 12 scenes, 5 autoloads, LimboAI HSM, data resources, 8 ADRs | — |
| Playable demo loop | ~85% | Menu → 2 sectors → 2 items/lore → gate → death/ending; HUD, pause, and restart | Graybox, 2 sectors; save/load out of scope by design |
| Tests and quality | ~85% | 266+ functional checks, `tools/validate.sh` gate green, 37 performance checks | Remote CI not yet executed; no formal coverage metric |
| Documentation | ~90% | README, 4 guides, release checklist, ADR-0007, reference brief, and reports | — |
| Reuse as a template | ~80% | Isolated export, MIT license, CC0 audio, accessibility, branding, derivation guide | No i18n, dev tools, or Windows/macOS presets |
| Production management | ~90% | Sprint 01, milestone, updated risks, git, and `v1.0.0` tag | Remote and branch protection pending |

### Objective evidence

- `tools/validate.sh`: 8 stages, exit `0`, no `ERROR`/`WARNING`.
- Suite: runner 99 + audio 89 + UI 35 + content 43 + settings/accessibility = **266+ checks**.
- Performance: 60 FPS @1080p, draw calls, triangles, RAM/VRAM, and load within the approved budget.
- Export: `build/linux/HorrorTemplate.x86_64`, validated with `--release-smoke`.
- Clean clone of tag `v1.0.0-rc.1`: `tools/validate.sh` and `tools/export_release.sh` green.
- `v1.0.0` release: gate and export rerun with branding and ADR-0007.
- `production/reports/polish-01-signoff.md`: **APPROVED**.

---

## 3. Identified gaps

### L-01 — Reproducibility and versioning (critical)
The project had no git repository, baseline tag, or CI. Regression depended on
manual local execution, and a clean clone was not validated automatically.

**Question:** will v1.0 be published to a remote repository (GitHub/GitLab) or
remain local only? If remote, which platform?

**Resolution:** S1-18 completed — `git init` on `main`, CI workflow, and tags
`v1.0.0-rc.1` and `v1.0.0`. Only configuring the remote and branch protection
remain.

### L-02 — Localization not scaffolded
There are 14 `tr()` calls in scripts, but `.tscn` texts (`ending_screen`,
`game_over_screen`, `hud`) remain hardcoded in pt-BR. There is no CSV/PO catalog,
no `en` locale, and no translation configuration in `project.godot`.

**Question:** does v1.0 need `pt_BR` + `en`, or does localization wait for v1.1?

**Resolution:** S1-11 completed — `translations/strings.csv` with columns
`keys,en,pt_BR,es`, keys applied in scenes/resources, runtime language selector
with fallback `en`, and `tests/localization_smoke.gd` in the gate. ADR-0009 and
`docs/guides/localizacao.md` document the pipeline.

### L-03 — Identity and adoption materials
Icon and name are still generic (default `icon.svg`, “Horror Template”). A
“copy → rename → clean demo → create the first sector” guide is missing, which
is the real template adoption path.

**Question:** what identity and name should the template have? Are there
license/brand restrictions?

**Resolution:** S1-16 completed — custom icon and splash, `config/name`,
`description`, and `version` updated; guide at `docs/guides/derivar-projeto.md`.

### L-04 — Portability
Only the Linux/X11 preset exists and is validated. There are no presets or
export smoke tests for Windows, macOS, or Web.

**Question:** do Windows/macOS enter v1.0, or does the target remain Linux?

**Resolution:** additional presets in v1.1, unless immediately needed.

### L-05 — Documented template contract
Missing ADR-0007 (UI/menu/pause flow) and a 1-page reference brief with the
pillars, anti-pillars, and the “signature moment” the demo intends to
demonstrate. This is not a game GDD: it is the experience north star for whoever
derives from the template.

**Question:** should the reference brief describe the demo as an “exploration
horror example without combat” or just list the systems?

**Resolution:** S1-19 completed — ADR-0007 accepted, ADR-0005 amended, and
`design/reference-brief.md` published.

### L-06 — Development tools
There is no F3 overlay, teleport, lore unlock, or sector reload (S1-12). This
does not block v1.0, but it increases the iteration cost for adopters.

**Resolution:** v1.1.

### L-07 — Outdated risk register
The `risk-register` is dated 2026-12-05 and all risks are still “Open”, including
those already mitigated (R-01, R-02, R-08).

**Resolution:** update together with the baseline tag.

### L-08 — Third sector (optional)
S1-17 demonstrates scale and variation, but is not a v1.0 requirement.

---

## 4. Director reviews

| Director | Verdict | Emphasis |
|---|---|---|
| **Producer** | Polish complete / Pre-Release (RC) | Formalize baseline: git/CI + tag, ADR-0007, branding, and derivation guide |
| **Technical Director** | Technical polish (Linux pre-release) | Reproducibility, portability, and i18n are the reuse risks |
| **Creative Director** | Functional Production / Initial Polish | Missing experience north star: pillars, anti-pillars, and signature moment |

### Reconciliation

- **Localization:** critical for external distribution; optional for internal use.
- **Design:** a game concept is not needed; what is needed is a reference brief of
  what the demo teaches.
- **Git/CI:** consensus — it is the item that most separates a “trustworthy
  template” from a “folder that works on the author's machine”.

---

## 5. v1.0 closeout

### Deliveries before the `v1.0.0` tag (~1 day, completed)

| Order | Task | Effort | Exit criterion |
|---|---|---:|---|
| 1 | **S1-18** — git, CI, and baseline tag | 4–6 h | **Completed:** initial commit, `v1.0.0-rc.1` tag, and gate + export workflow |
| 2 | **S1-19** — ADR-0007 + v1.0 notes/limits | 1–2 h | **Completed:** ADR-0007 accepted, ADR-0005 amended, and reference brief |
| 3 | **S1-16** — branding + derivation guide | 2–3 h | **Completed:** custom icon/splash and `docs/guides/derivar-projeto.md` |
| 4 | **Reference brief** | ~1 h | **Completed:** `design/reference-brief.md` with pillars and signature moment |

### Post-v1.0

| Task | Priority | Note |
|---|---|---|
| ~~S1-11 — localization (CSV, `en` + `pt_BR` + `es`)~~ | Completed | `strings.csv`, keys in `.tscn`/`.tres`, runtime selector, and ADR-0009 |
| S1-12 — dev tools (F3 overlay) | Medium | Debug builds only |
| Windows/macOS presets + smoke tests | Medium | Depends on target platforms |
| S1-17 — third sector | Low/optional | Does not block v1.0 |

---

## 6. v1.0 definition of done

- [x] Git repository with initial commit and `v1.0.0` tag.
- [x] `v1.0.0-rc.1` baseline with validation and export CI.
- [x] Remote CI green in a clean environment, with branch protection active.
- [x] ADR-0007 accepted and template limitations documented.
- [x] Derivation guide and minimal identity published.
- [x] Risk register updated with actual statuses.
- [x] `tools/validate.sh` and `tools/export_release.sh` green on the tag.

---

## 7. Recommended next action

v1.0 is closed and published (remote, CI green, and branch protection active).
S1-11 added `pt_BR`/`en`/`es` localization with a runtime selector, ADR-0009, and
a localization guide.

Next evolution: **S1-12** (dev tools) and Windows/macOS presets.
**S1-17** (third sector) remains optional.
