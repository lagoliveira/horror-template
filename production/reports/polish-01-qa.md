# QA and Hardening Report — Horror Template (PHASE 5 / team-polish)

> **Date:** 2026-12-09
> **Owner:** QA Lead / main agent
> **Scope:** full regression, audio/UI edge cases, soak, stress, performance,
> and exported binary validation.
> **Verdict:** **PASS** — gate, performance, and release green; one documented
> forced-shutdown limitation with no impact on the real player flow.

---

## 1. Execution matrix

| # | Track | Command | Result |
|---|---|---|---|
| 1 | Official gate | `tools/validate.sh` | **OK** — 6 steps, 0 `ERROR`/`WARNING` |
| 2 | Editor/import | `--headless --editor --quit` | **OK** |
| 3 | Boot | `--headless --quit-after 3` | **OK** |
| 4 | Unit/integration runner | `tests/runner.gd` | **OK** — 99 passed, 0 failed |
| 5 | Audio | `tests/audio_smoke.gd` | **OK** — 89 checks |
| 6 | UI | `tests/ui_smoke.gd` | **OK** — 35 checks |
| 7 | Content | `tests/content_smoke.gd` | **OK** — 43 checks |
| 8 | Headless performance | `tools/perf_check.sh --headless` | **OK** — 14 checks |
| 9 | Windowed performance | `tools/perf_check.sh --windowed` | **OK** — 23 checks |
| 10 | Headless soak | `--headless --quit-after 900` | **OK** — no error/warning |
| 11 | Real shutdown | graceful quit with audio driver | **OK** — no leaks in the log |
| 12 | Release export | `tools/export_release.sh` | **OK** — boot + `--release-smoke` |

**Total automated checks:** 99 + 89 + 35 + 43 = **266** functional checks, plus
37 performance checks.

---

## 2. Gate and regression

The first `tools/validate.sh` of this phase **failed** in `ui_smoke`:

```
ERROR: The object does not have any 'meta' values with the key 'highlight_mesh'.
   at: get_meta (core/object/object.cpp:1053)
   scripts/vfx/interaction_highlight.gd:64
```

**Cause:** in Godot 4.7, `get_meta(key, default)` still emits `ERROR` when the
key does not exist. The focus path with a target lacking the metadata (the smoke's
`FakeTarget` case) triggered the error, and the gate treats `ERROR` as failure.

**Fix:** check `has_meta()` before `get_meta()`, keeping support for gates'
`highlight_mesh` metadata. No visual or gameplay behavior change.

**Re-run:** full gate green, no `ERROR`/`WARNING`.

---

## 3. Covered edge cases

### 3.1 Audio

Added to `audio_smoke.gd` in this phase:

- Unknown UI and SFX IDs are ignored without changing the current stream.
- Repeating the active ambience does not restart the loop or change volume.
- Unknown ambience ID turns off the layer without error.
- All 4 buses have audible volume, are not muted, and send to `Master`.
- All 21 expected streams (UI, SFX, music, and ambience) exist and have duration.
- Music and ambience loop; one-shots have no forced loop.
- 4-voice SFX pool and ambience player pair.

### 3.2 UI / flow

`ui_smoke` covers, among others:

- Boot in menu, new game, pause via menu and via lore.
- Queue of two lore entries in the same frame.
- Pending ending on resume, restart from the ending.
- HUD, contextual prompt, and controls hint with gamepad buttons (B/Start/X).
- Game over and return to menu.

### 3.3 Content

`content_smoke` covers A/B collection, automatic ending, sector transition,
explicit ending, game over, and session restart.

---

## 4. Soak and stress

| Test | Load | Result |
|---|---|---|
| Headless boot soak | 900 frames | No `ERROR`/`WARNING`; exit 0 |
| Sector cycles | 20 transitions (`leak_cycles`) | `delta_objects=6` (≤10), `delta_mem=0.13 MB` (≤2 MB), 0 orphans |
| Frame p95 (windowed) | menu/sector 01/sector 02 | 0.53 / 0.83 / 1.13 ms (16.67 ms budget) |
| Draw calls | worst case | 46 (500 budget) |
| Primitives | worst case | 644 (1,000,000 budget) |
| VRAM | worst case | 88.46 MB (512 MB budget) |
| Static RAM | worst case | 94.99 MB (300 MB budget) |
| Shadowed lights | sector 01 / sector 02 | 3 / 2 (≤3 budget) |
| Sector load | startup | 204 ms (1,000 ms budget) |

The soak with a real audio driver confirmed that **normal close** releases
playbacks and streams without leaks.

---

## 5. Known limitation

`--quit-after` forces shutdown and bypasses `SoundManager`'s graceful quit hook.
With a real audio driver, this specific path reports:

```
WARNING: 4 ObjectDB instances were leaked at exit
ERROR: 2 resources still in use at exit
```

This **does not occur** in the player flow (menu → Quit or close window) nor in
the headless gate, which does not start playback. The limitation is documented in
the `sound_manager.gd` header and in the audio report. It was not treated as a
release bug because the exported binary uses the normal shutdown path.

---

## 6. Release export

`tools/export_release.sh` was rerun after all polishing:

- Clean staging without `addons/godot_ai`, `_mcp_game_helper`, `[editor_plugins]`,
  `tests/`, `tools/`, and `.godot/`.
- Binary: `build/linux/HorrorTemplate.x86_64`.
- Headless boot of the binary: no `ERROR`/`WARNING`.
- `-- --release-smoke`: menu + `sector_01` load validated.
- No reference to dev tools in the binary or logs.

---

## 7. Residual risks

| Risk | Prob. | Impact | Mitigation |
|---|---|---|---|
| Subjective audio balance | Medium | Low | CC0 placeholders; revisit with final assets. |
| Leak on forced quit | Low | Low | Documented; real path clean. |
| New sector without ambience | Low | Low | Register the ID in `DEFAULT_AMBIENCE_PATHS`/`SECTOR_AMBIENCE`. |
| Final art raising draw calls/VRAM | Medium | Medium | Budget and `tools/perf_check.sh` already available. |

---

## 8. Recommendation

**Approved for first polish sign-off.** The template keeps the playable loop, the
gate is clean, the performance budget has wide margin, and the release binary was
revalidated with this round's final content.
