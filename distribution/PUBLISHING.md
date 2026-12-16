# Publishing on itch.io — operational checklist

> **Scope:** distribute the **source template** (not an exported game) as a
> closed-validation build. The package opens in Godot 4.8 on Linux, Windows, or macOS.
> **Page:** the public text lives in [`ITCH_PAGE.md`](ITCH_PAGE.md), primarily in
> English with pt-BR and Spanish.
> **Zip README languages:** `README.md` (EN), `README.pt-BR.md`,
> `README.es.md`; the full internal guide stays in
> `README-completo.md`.

## 1. Generate the package

```bash
tools/package_template.sh
```

Outputs:

- `build/dist/HorrorTemplate-1.0.0-source.zip` (~33 MB);
- `build/dist/HorrorTemplate-1.0.0-source.zip.sha256`;
- `build/logs/package_clean_test.log`.

The script already performs clean staging (no `.git`, `.godot`, `build/`, `production/`,
`addons/godot_ai`), removes the MCP autoload, overlays the public READMEs, and runs
`tools/validate.sh` on the zip extracted into a clean directory. **Do not skip this step.**

To verify the checksum:

```bash
cd build/dist && sha256sum -c HorrorTemplate-1.0.0-source.zip.sha256
```

## 2. Create the project on itch.io

- **Type:** Tool / Game development (not "Game").
- **Title:** `Horror Template — Godot 4.8 First-Person Horror Starter`.
- **Pricing:** free or "pay what you want"; no fixed price during validation.
- **Suggested tags:** `godot`, `godot-engine`, `template`, `horror`, `first-person`, `game-development`.
- **Platforms:** check **Windows, Linux, and macOS** (the source project opens on
  all three), even though the included export preset is Linux/X11 only.
- **Initial visibility:** **Restricted / unlisted** (hidden link) or password-
  protected. Do not publish as a public page before tester feedback.

## 3. Upload

- Upload `HorrorTemplate-1.0.0-source.zip` as a **download**; uncheck "This file
  will be played in the browser".
- Fill in the version field with `1.0.0` and the changelog with one line: "Initial
  source template release; Godot 4.8; demo content is placeholder."
- Paste the description from `distribution/ITCH_PAGE.md` (the English section first;
  pt-BR and Spanish already follow below).
- Include 3–5 real screenshots of the build (menu, exploration, lore reader,
  accessibility options). There are no versioned screenshots yet; capture them from
  the game while it is running.

## 4. Test before releasing

1. Download the zip from the itch page itself (tests the published file, not the
   local one).
2. Extract it into a clean folder and open `project.godot` in Godot 4.8.
3. Press `F5` and walk through: menu → new game → collect the two items → read the lore →
   see the signature moment → ending.
4. Open **Options** and check Audio, Controls, and Accessibility (text scale,
   subtitles, haptics).
5. Run `GODOT_BIN=/path/to/godot tools/validate.sh` in the extracted project.
6. Compare the downloaded SHA-256 against the generated `.sha256`.

## 5. Tester feedback

- Validation is performed by **itch.io devs/players**; there is no internal
  playtest of 5–8 people as a gate for this delivery.
- Ask in the pinned comment or form for: Godot version, OS, what opened/failed,
  and the output of `tools/validate.sh`.
- What to observe at the signature moment: did they notice the change from behind?
  did they turn before the ending? were the door/light readable? did the audio
  disappear on a laptop/TV?
- Laptop/TV listening without a subwoofer was **confirmed by the person in charge** on
  2026-12-14; log any new findings in the listening report.

## 6. Only after feedback

- Fix blockers, update `config/version`, and regenerate the package.
- Promote the page to public once the flow is stable.
- Publish an exported build (Linux and, if there is demand, Windows/macOS) only
  when presets and templates are configured for each platform.
