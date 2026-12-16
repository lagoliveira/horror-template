# Feature 04 — Base Accessibility (S1-10)

> **Date:** 2026-12-10
> **Owner:** Accessibility Specialist + UI Programmer (execution in main agent)
> **Status:** Completed

## 1. Objective

Close the template's accessibility gap with a base usable in derivative games:
subtitles for lore with audio, text scaling, remapping of the main actions, and
motion reduction, all persisted and validated at 1080p and 720p.

## 2. Deliverables

| Artifact | Content |
|---|---|
| `scripts/ui/ui_scale.gd` | Font multiplier (100%–150%) with base-size metadata; applies to the current tree, to controls created later, and to the global fallback. |
| `scripts/autoload/settings_manager.gd` | New fields and persistence: `ui_text_scale`, `reduce_motion`, `subtitles_enabled`, `_key_bindings`, `_joypad_bindings`; application in `InputMap` and in the UI; `reset_key_bindings()`, `reset_joypad_bindings()`, `get_key_binding_label()`, and `get_joypad_binding_label()`. |
| `scenes/ui/options_menu.tscn` + `scripts/ui/options_menu.gd` | **Audio**, **Controls**, and **Accessibility** tabs; keyboard and gamepad columns per action; key/button capture with `Esc` to cancel; sliders/checks for the new settings; scrollable tabs with `follow_focus`. |
| `scripts/components/camera/camera_component.gd` | Queries `reduce_motion` per frame and zeroes bob, sway, roll, and shake. |
| `scenes/ui/lore_reader.tscn` + `scripts/ui/lore_reader.gd` | `NarrationPlayer` on the `UI` bus; transcript conditioned on subtitles only when the entry has audio; stream released on close. |
| `tests/accessibility_smoke.gd` | 48 checks: scale limits and application, persistence, keyboard/gamepad remapping, conflict/reset, zero index of button A, gamepad capture in the menu, and subtitles with narration. |
| `tools/validate.sh` + `tests/README.md` | New gate step and coverage documentation. |
| `README.md` + `docs/architecture/adr-0008-preferencias-e-opcoes.md` | Accessibility section documentation and amendment to the preferences decision. |

## 3. Decisions

- **Text scale via font overrides:** the base value is kept in metadata
  (`ui_scale_base_font_size`), so reapplying 100%–150% does not accumulate. It
  also adjusts `ThemeDB.fallback_font_size` for controls without their own
  override.
- **Only keyboard inputs and gamepad buttons are remappable:** analog axes
  (sticks and triggers) and the mouse remain fixed so as not to break the default
  accessible flow; `pause` and `zoom` stay out of the exposed list.
- **Conflict swaps the inputs:** mapping an action to the key/button of another
  remappable action swaps the two inputs on the same device, avoiding an action
  without a control.
- **The “no button” sentinel is -1:** in Godot button A has index 0, so `0`
  cannot represent absence; the test explicitly covers that case.
- **Reduce motion is comfort only:** bob, sway, roll, and shake are turned off;
  walk/run speed and difficulty do not change.
- **Subtitles control the lore body:** entries with `LoreEntry.audio` hide the
  transcript when subtitles are off; text-only entries remain always visible.
  Narration uses the `UI` bus.
- **Scrollable tabs:** each tab uses a `ScrollContainer` with `follow_focus`; at
  720p with text at 150% the content scrolls and the “Back” button remains
  visible.

## 4. Validation

### Gate

`tools/validate.sh` ends with exit `0` and no `ERROR`/`WARNING`, covering:

- `--editor --quit` and boot `--quit-after 3`;
- `tests/runner.gd` (107 checks);
- `audio_smoke`, `settings_smoke`, `accessibility_smoke` (48 checks),
  `ui_smoke`, and `content_smoke`.

`accessibility_smoke` saves and restores the player snapshot, so it does not
contaminate `user://settings.cfg`. The test waits for the audio server to release
narration playback before teardown, avoiding a leak in the gate.

### Performance

`tools/perf_check.sh --headless` and `--windowed` passed with margin:

| Metric | 1080p windowed | Limit |
|---|---|---|
| Frame p95 (sector 01) | 0.922 ms | ≤ 16.67 ms |
| Draw calls (sector 01) | 21 | ≤ 500 |
| Primitives (sector 01) | 300 | ≤ 1,000,000 |
| Static RAM (sector 01) | 96.79 MB | ≤ 300 MB |
| VRAM (sector 01) | 91.05 MB | ≤ 512 MB |
| Sector load | 227.9 ms | ≤ 1,000 ms |
| Shadowed lights (sector 01) | 3 | ≤ 3 |

The leak module over 20 sector changes ended at +6 objects and +0.13 MB, both
within the limit. No change introduced a perceptible frame cost.

### Export

`tools/export_release.sh` generated `build/linux/HorrorTemplate.x86_64` and
validated the binary with `-- --release-smoke` (menu + `sector_01`), with no
references to `godot_ai`/`_mcp_game_helper`.

### Visual test

The panel was rendered off-screen in 1920×1080 and 1280×720 viewports, with text
scale at 100% and 150%, across all three tabs. In every case the panel stayed
entirely within the viewport; at 720p/150% the tabs scroll and the “Restore
defaults”/“Back” buttons remain accessible. The game uses stretch
`canvas_items`/`expand`, so in a 720p window the logical 1080p UI is scaled down
along with it — the test in a native 720p viewport is the most restrictive
scenario.

## 5. Limitations and next steps

- Screen reader and screen-reader navigation are not part of this base; the
  template exposes focus and labels, but the derivative game should validate with
  NVDA/Orca if that audience is a target.
- Color contrast was not audited beyond the current theme; the dark horror palette
  may require a high-contrast mode in the derivative game.
- UI strings remain in Portuguese (S1-11 covers localization).
- Text scaling does not resize checkbox icons; text and labels follow 100%–150%,
  but icons remain at the theme size.
