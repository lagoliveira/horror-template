# ADR-0009: Localization architecture

## Status
Accepted

## Date
2026-12-11

## Context

### Problem Statement

The v1.0 template was published with the interface and demo content
written directly in Brazilian Portuguese. There was no string catalog,
alternative locale, `TranslationServer` configuration, or documented path
for a derived team to translate the game. This blocked distribution of the
template to teams outside Brazil and left the i18n pipeline as technical debt.

### Constraints

- Godot 4.7.2, no external dependency or translation plugin.
- `pt_BR` remained the source language and fallback so as not to change the
  template's default behavior.
- The `tools/validate.sh` gate must not emit `ERROR`/`WARNING`.
- The headless environment locale may be `en_US`; tests need to pin the
  language to be deterministic.
- The Linux export needs to load translations without the editor.
- Localization cannot change gameplay, the 60 FPS budget, or the export pipeline
  beyond what is necessary.

### Requirements

- English, Brazilian Portuguese, and Spanish in the same release.
- Stable keys for UI, prompts, 3D signs, items, lore, sectors, and gamepad
  labels.
- Predictable fallback for any system locale.
- Runtime language switching, with persistence in `user://settings.cfg`.
- Automated coverage of keys and format marker parity.
- Documented pipeline for adding new languages and new strings.

## Decision

### 1. Format: CSV in the repository, versioned imported binary

`translations/strings.csv` is the source of truth. The first column is `keys` and
the others are locales:

```csv
keys,en,pt_BR,es
MENU_NEW_GAME,New Game,Novo Jogo,Nuevo Juego
```

Godot's `csv_translation` importer generates
`translations/strings.<locale>.translation` and `strings.csv.import`. The
`.translation` binaries **are versioned**: the export job does not open the editor
and needs them ready in the checkout. The `.import` is also versioned to keep
the UID and import options stable.

Advantages of CSV:

- A single spreadsheet reviewable by translators, with no proprietary tool.
- `keys` in ASCII, stable and independent of displayed text.
- Easy to validate by script (coverage, empty columns, markers).

### 2. Source language and fallback

- Source language: `en`.
- `locale/fallback="en"` under `[internationalization]` in `project.godot`.
- Loaded locales: `en`, `pt_BR`, `es`.
- Any unsupported locale resolves to `en` in `TranslationServer`.

`SettingsManager` maps the system locale to the closest supported variant
(`pt* → pt_BR`, `es* → es`, `en* → en`; others → `en`).

### 3. Keys in scenes and content; `tr()` on output

- Scenes (`.tscn`) store the **key** in `text` and `interaction_prompt`, not the
  translated text. Godot's `Label`/`Button`/`Label3D` resolve the key
  automatically when drawing (`auto_translate_mode` inherited, default `ALWAYS`).
- Player-facing resources (`ItemDefinition.display_name/description`,
  `LoreEntry.title/body`, `SectorData.display_name`,
  `CharacterDefinition.display_name/description`) also store keys.
- Scripts that assemble text at runtime call `tr()` explicitly
  (HUD, lore reader, death/ending screens, options, and gamepad labels).

Practical rule: **the data stores the key; whoever displays it translates**.
Thus the same resource can be translated without duplicating `.tres` per language.

### 4. Runtime language switching

`SettingsManager` gains:

- `language` (locale code; empty = automatic).
- `DEFAULT_LANGUAGE := "en"` and `SUPPORTED_LANGUAGES := ["en", "pt_BR", "es"]`.
- `set_language(code)` — validates, applies in `TranslationServer`, emits `changed`.
- `get_supported_languages()`.
- Persistence in `[ui] language` of `user://settings.cfg`.
- Preference reset returns to `en`.

The **Language** selector is at the top of the **Accessibility** tab of
`options_menu.tscn` with the options
“Automatic (system)”, “English”, “Português (Brasil)”, and “Español”. On change:

1. `SettingsManager.set_language()` applies the locale and emits `changed`.
2. The panel rebuilds tabs, selector, and code-created rows (`tr()`).
3. HUD and lore reader listen to `changed` and reapply dynamic texts.
4. Static scene labels are redrawn by Godot itself.

### 5. Content coverage

The spreadsheet covers:

- Menus, pause, game over, ending, and options.
- HUD, interaction prompts, status panel, and control hints.
- 3D signs (`EXIT`, `DO NOT STEP`).
- Items, lore, names and descriptions of default sectors and character.
- Action labels and gamepad buttons.

Proper file names, IDs (`item_a`, `sector_01`), and keys remain in
ASCII and are **not** translated.

### 6. Validation

`tests/localization_smoke.gd` (added to the gate) verifies:

- The three translations load and match the versioned CSV.
- Every key has non-empty text in all three languages.
- Formatting markers (`%s`, `%d`, `%.1f`) are identical across locales.
- `TranslationServer` switches locale and falls back to `en`.
- Every `text`/`interaction_prompt` in `.tscn` is an existing key.
- Every player-facing field in `.tres` is an existing key.
- A real scene resolves the key via `atr()`.

The existing tests pin/restore the locale so they do not depend on the machine.

## Alternatives

### Alternative 1: One scene/resource per language

- **Pros:** zero `tr()` at runtime.
- **Cons:** duplicates scenes, resources, and logic; any layout adjustment must
  be repeated per language.
- **Rejection Reason:** unmaintainable and contrary to a single data model.

### Alternative 2: GDScript dictionary per language

- **Pros:** simple to start, no importer.
- **Cons:** does not integrate with `TranslationServer`, has no automatic fallback,
  does not work with control `atr()`, and requires custom switching code.
- **Rejection Reason:** reinvents Godot's native system.

### Alternative 3: `.po`/gettext

- **Pros:** mature format for translators and CAT tools.
- **Cons:** more files, less direct import flow for a small template;
  CSV already covers the scope and is natively imported.
- **Rejection Reason:** higher process cost with no proportional gain in v1.0.

### Alternative 4: Detect the system language as default

- **Pros:** localized experience without configuration.
- **Cons:** would make tests and default behavior machine-dependent; the
  template would no longer open in Portuguese by default.
- **Rejection Reason:** fixed `pt_BR` preserved the v1.0 behavior; automatic mode
  is explicit in the selector.

## Consequences

### Positive

- Template distributable to English, Portuguese, and Spanish teams.
- Stable keys allow text review without touching scenes/resources.
- Deterministic fallback and runtime language switching.
- Automated coverage prevents orphan keys, empty translations, and diverging `%s`.
- CSV pipeline fits in the export without extra tooling.

### Negative / Trade-offs

- Scenes and resources are less readable (`MENU_NEW_GAME` instead of final text).
- The `.translation` binaries need to be regenerated and versioned when the CSV
  changes; forgetting to reimport creates a divergence detected by the test.
- Texts in `en` in the CSV are the source; copy changes require editing the spreadsheet.
- Quality translation still depends on human review; the test guarantees
  coverage, not fluency.

### Follow-ups

- New languages enter as a new CSV column, a new versioned `.translation`, and
  a new selector item + `SUPPORTED_LANGUAGES`.
- New strings should start as a key in the CSV and be referenced by a scene,
  resource, or `tr()`.
- The guide `docs/guides/localizacao.md` documents the editing and reimport flow.
- Texts with complex plural/gender may require format review in the future;
  v1.0 covers only simple interpolation.

## Relations

- **ADR-0003:** `SettingsManager` owns preferences; language is one more
  persisted preference, not a new autoload.
- **ADR-0007 / ADR-0008:** the selector goes into the options panel reused in
  the menu and pause; language switching emits `changed` like the other preferences.
- **ADR-0006:** items and lore store keys in the same player-facing fields.
- **S1-11:** implementation of this decision; `tests/localization_smoke.gd` in the gate.
