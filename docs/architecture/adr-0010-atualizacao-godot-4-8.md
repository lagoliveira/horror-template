# ADR-0010: Engine update to Godot 4.8

## Status
Accepted

## Date
2026-12-12

## Context

### Problem Statement

The template was validated on Godot 4.7.2 and had the version pinned in
`project.godot`, gate/export scripts, the CI workflow, guides, and export
templates. Godot 4.8 stable was released and the development environment
started using it. Keeping the project on 4.7.2 would create two engine
lines: the game would open with automatic migration in the new editor and CI
would keep testing a different version from the one used by the team.

### Constraints

- Preserve gameplay, accessibility, localization, and the 60 FPS @1080p
  budget; the update is an engine update, not a design change.
- `tools/validate.sh` must finish with exit `0` and no `ERROR`/`WARNING`.
- `tools/export_release.sh` must generate and validate the Linux binary.
- LimboAI stays pinned to 1.8.1; `addons/godot_ai` must not be changed.
- The export must not include `tests/`, `tools/`, `addons/godot_ai`, or
  `_mcp_game_helper`.
- Production policy comments (FPS and vsync) must remain visible in
  `project.godot`.

### Requirements

- Declare `config/features` as `"4.8"`.
- Update the default `GODOT_BIN`, CI `GODOT_VERSION`, and template references
  to 4.8.
- Migrate scenes and resources without losing references, UIDs, or properties.
- Regenerate `.translation` binaries with the 4.8 importer and keep the CSV as
  the source of truth.
- Validate boot, headless tests, and export before updating `main`.

## Decision

### 1. Adopt 4.8 as minimum pinned version

- `project.godot`: `config/features=PackedStringArray("4.8", "Forward Plus")`.
- `tools/validate.sh` and `tools/export_release.sh`: default `GODOT_BIN` points
  to `/mnt/Xray256/Godot v4.8 stable/Godot v4.8 stable`.
- `.github/workflows/ci.yml`: `GODOT_VERSION: "4.8-stable"`.
- Official 4.8 templates installed in
  `~/.local/share/godot/export_templates/4.8.stable/`.
- `export_presets.cfg` does not change: the Linux/X11 preset does not pin an engine version.

### 2. Accept automatic migration of scenes and resources

The 4.8 editor added `uid` to `ext_resource` and `unique_id` to scene nodes.
These identifiers are the canonical 4.8 format and reduce the risk of
broken references in future file moves. The migration also removed properties
that became equal to defaults (for example the camera's `fov`/`near` and
`boot_splash/fullsize`).

We accepted the editor-generated diff instead of rewriting scenes by hand. The
result was validated by the gate and export; the files become stable across
future openings in 4.8.

### 3. `project.godot` normalization

4.8 rewrote the file in its current serialization format (multi-line input
events) and omitted keys equal to defaults. To preserve production
policy, `run/max_fps=0` and `window/vsync/vsync_mode=1` were explicitly
restored with the original comments. The values remain the engine defaults; the
difference is that they are now documented in the file.

### 4. LimboAI 1.8.1 remains

Release 1.8.x declares support for Godot 4.6 or higher. The versioned
GDExtension loaded in 4.8 without `ERROR`/`WARNING`, and the HSM, sector, and
pause tests remain green. There is no reason to change the version or recompile
the library in this round.

### 5. Adjustment restricted to the gamepad test harness

In 4.8, a synthetic `InputEventJoypadButton` with `device = -1` stopped
triggering `ui_accept` in headless mode. Tests `tests/runner.gd` and
`tests/ui_smoke.gd` started using `device = 0`, which corresponds to the first
real gamepad. The change is only in the harness: the input map, remapping, and
in-game behavior did not change.

### 6. Translations regenerated, same source

The 4.8 importer rewrote the versioned `.translation` files in a more
compact format. `translations/strings.csv` remains the source of truth and
`tests/localization_smoke.gd` confirms coverage, marker parity,
fallback, and absence of divergence between CSV and binaries.

## Alternatives

### Alternative 1: Stay on 4.7.2

- **Pros:** zero migration churn; environment and CI already known.
- **Cons:** the editor used by the team would open the project in upgrade mode;
  CI would test an engine different from development; the template would stay
  pinned to an older release with no stability gain.
- **Rejection Reason:** maintaining two versions costs more than the single
  migration diff, and gate/export already proved compatibility.

### Alternative 2: Rewrite scenes manually to keep the old format

- **Pros:** smaller commit diff and files visually closer to 4.7.
- **Cons:** the 4.8 editor would rewrite everything on the next edit; it would
  require removing UIDs and `unique_id` by hand, with risk of breaking references.
- **Rejection Reason:** goes against the engine's canonical format and creates
  recurring rework.

### Alternative 3: Also update LimboAI

- **Pros:** would align the GDExtension with the most recent engine.
- **Cons:** 1.8.1 already declares support for 4.6+ and passed the gate; there is no
  newer validated release for the template.
- **Rejection Reason:** an unnecessary update increases risk and the scope
  of this task.

## Consequences

### Positive

- Development, CI, and export use the same engine version.
- Scenes and resources now use 4.8 UIDs/`unique_id`, more resistant to
  file reorganization.
- Headless gate (107 checks + smoke tests) and Linux export green on 4.8.
- LimboAI 1.8.1 keeps working without recompilation.
- FPS/vsync policy remains explicit in `project.godot`.

### Negative / Trade-offs

- The migration commit has a large diff in scenes, `.import`, and `project.godot`.
- Contributors need Godot 4.8 and 4.8 templates.
- `project.godot` comments may be removed if the editor rewrites the file in a
  future configuration change; the policy is also documented in this ADR and the README.
- The `.translation` binaries must be regenerated whenever the CSV changes,
  now with the 4.8 importer.

### Follow-ups

- New development machines and CI must install 4.8 and 4.8 templates; the guide
  `docs/guides/release-checklist.md` already reflects this.
- Re-evaluate LimboAI only when there is a release that requires a newer engine
  or fixes a defect affecting the template.
- If the editor normalizes `project.godot` again, restore the policy comments
  and confirm `run/max_fps=0` and `window/vsync/vsync_mode=1`.

## Relations

- **ADR-0001:** the component architecture and HSM remain the same; only the
  engine version running them changes.
- **ADR-0007 / ADR-0008 / ADR-0009:** UI, preferences, and localization were
  revalidated on 4.8 without contract changes.
- **S1-20:** implementation of this decision (engine, CI, templates, docs, and tests).
