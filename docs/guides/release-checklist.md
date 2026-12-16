# Release checklist

Checklist for publishing a game derived from this template (or a new version of
the template itself). Follow it in order: each block depends on the previous one.

> Commands assume the project root. The official gate is `tools/validate.sh`; the
> performance job is `tools/perf_check.sh`; packaging is
> `tools/export_release.sh`.

## 1. Scope freeze

- [ ] Release scope is closed; no new features enter after this point.
- [ ] Known bugs triaged: blockers fixed, the rest documented.
- [ ] Placeholder content replaced (art, audio, lore, names).
- [ ] `config/name`, `config/version`, and `config/description` in `project.godot`
      reflect the version being published.

## 2. Licenses and credits

- [ ] `LICENSE` at the root defines the **code** license of the derived project.
- [ ] Asset credits updated; placeholder audio is CC0
      (`assets/audio/CREDITS.md`), but replaced assets need their license
      recorded.
- [ ] No third-party asset without redistribution permission.
- [ ] Dependency license notices included (Godot, LimboAI).
- [ ] Name, brand, and icon do not violate third-party rights.

## 3. Quality gate

```bash
tools/validate.sh
```

Pass criteria:

- [ ] Exit code `0`.
- [ ] No `ERROR` or `WARNING` in the log.
- [ ] `editor_import`, `boot`, `runner`, `audio_smoke`, `settings_smoke`,
      `localization_smoke`, `accessibility_smoke`, `ui_smoke`, and `content_smoke`
      are green.
- [ ] Runner count equal to or greater than the previous version (no silently
      removed tests).
- [ ] Manual localization: switch between Automatic/English/Português (BR)/Español
      in the panel, confirm menus/HUD/lore/options are translated, and confirm
      persistence after restarting.
- [ ] Manual accessibility: text at 150% in 720p without clipping, scrollable tabs,
      keyboard and gamepad remapping with conflict swapping, subtitles on/off, and
      reduced motion.
- [ ] `.github/workflows/ci.yml` workflow green on the release commit (`Gate headless`
      and `Export Linux` jobs).

## 4. Performance

```bash
tools/perf_check.sh --headless
tools/perf_check.sh --windowed
```

Approved budget:

| Metric | Limit |
|---|---|
| Frame | ≤ 16.67 ms (60 FPS) |
| Draw calls | ≤ 500 |
| Triangles | ≤ 1,000,000 |
| RAM | ≤ 300 MB |
| VRAM | ≤ 512 MB |
| Sector load | ≤ 1,000 ms |
| Shadow-casting lights per sector | ≤ 3 |

- [ ] Both jobs return `RESULT: OK`.
- [ ] No new leaks (`leak.*` within the limit).
- [ ] Manual test at 1080p and 720p, with vsync on
      (`display/window/vsync/vsync_mode=1`, `max_fps=0`).
- [ ] No noticeable stutter when changing sectors or opening menus.

## 5. Content and flow

Play the build from start to finish and confirm:

- [ ] Boot lands on the main menu; mouse visible and focus on **New Game**.
- [ ] New game, pause, resume, restart, game over, and ending work.
- [ ] Options open from the menu and from pause; volumes, sensitivity, invert Y, and FOV
      apply immediately and persist after closing and reopening the game.
- [ ] **Restore defaults** returns to the original values.
- [ ] All sectors load, doors connect origin/destination, and the Player appears
      at the correct spawn.
- [ ] Collectible items, lore, and endings fire as designed.
- [ ] Navigation with keyboard only and gamepad only, without a mouse.
- [ ] UI text, prompts, signs, items, and lore appear translated in the chosen
      language; no raw keys (`MENU_...`, `ITEM_...`) leak onto the screen.
- [ ] No text clipped or off-screen at 16:9.

## 6. Export

```bash
GODOT_TEMPLATES_TPZ=/path/to/Godot_v4.8-stable_export_templates.tpz \
  tools/export_release.sh
```

- [ ] Official Godot 4.8 templates installed (or `.tpz` provided).
- [ ] Script ends with `Export OK` and `Smoke: menu + sector_01 validated via --release-smoke`.
- [ ] `build/linux/HorrorTemplate.x86_64` exists and runs.
- [ ] `liblimboai.linux.template_release.x86_64.so` is next to the executable.
- [ ] Clean staging: no `addons/godot_ai`, `_mcp_game_helper`, `[editor_plugins]`,
      `tests/`, `tools/`, or `.godot/`.
- [ ] Boot log does not mention `godot_ai` or `_mcp_game_helper`.
- [ ] `-- --release-smoke` passes on the exported binary.

## 7. Packaged build validation

Run the binary outside the project folder (to prove the embedded `.pck` is
enough):

```bash
mkdir -p /tmp/horror-release-test
cp build/linux/HorrorTemplate.x86_64 \
   build/linux/liblimboai.linux.template_release.x86_64.so \
   /tmp/horror-release-test/
cd /tmp/horror-release-test
./HorrorTemplate.x86_64
```

- [ ] Opens with no missing-resource error.
- [ ] Audio plays (music, UI, footsteps) on a machine with a real driver.
- [ ] Closes through the **Quit** menu without hanging and without a leak message in the console.
- [ ] `user://settings.cfg` is created and reused across runs.

## 8. Packaging and distribution

- [ ] File name and version defined (e.g., `HorrorTemplate-1.0.0-linux.zip`).
- [ ] Zip contains executable + LimboAI library + `LICENSE` + credits.
- [ ] Checksum generated and published alongside the download.
- [ ] Run instructions in the distribution README (execute permission,
      system dependencies).
- [ ] Store/repository page with description, screenshots, and requirements.

## 9. Known limitations

Record in the release changelog when applicable:

- **`--quit-after` with a real audio driver** may report 4 `ObjectDB`
  instances and 2 live resources. It is an engine abrupt-shutdown limitation; the
  normal quit path (**Quit** menu) exits cleanly.
- **Final mix** requires manual listening; the tests validate streams, loops, buses,
  and routing, not artistic balance.
- **Demo content** is CC0 placeholder; review before publishing.

## 10. Sign-off

| Area | Owner | OK |
|---|---|---|
| Code and gate | Programming | [ ] |
| Performance | Programming/TA | [ ] |
| Content and narrative | Design/Narrative | [ ] |
| Audio | Audio | [ ] |
| UI and accessibility | UI/UX | [ ] |
| Licenses and credits | Production | [ ] |
| Build and distribution | Production/DevOps | [ ] |

Release date: `____-__-__`
Version: `______`
Commit/artifact hash: `________________`

> Record the git tag (`vX.Y.Z`), the commit hash, and, when applicable, the checksum
> of the published zip. They are the artifact identifier.
