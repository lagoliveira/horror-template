# Reference Brief — Horror Template Demo

> **Not a GDD.** Defines what the template demo demonstrates and the reference tone.
> Content (names, texts, art, audio, sectors, and endings) is **replaceable** by whoever derives the project.

## What the demo demonstrates
- **Loop (one line):** Explore → Interact/collect → Unlock lore → Open passage → Meet condition → Ending (or environmental death).
- **Minimum path:** 2 graybox sectors connected by `SectorGate`, 2 items, 2 lore entries, and 2 endings (automatic by complete condition and explicit `EndingTrigger`).
- **Threat without combat:** `DeathTrigger` proves narrative/environmental game over, with no HP, damage, or respawn (ADR-0004).
- **Product flow:** menu, HUD, lore reader, pause, game over, and ending with resume/restart (ADR-0007).
- **Base ready for derivation:** accessibility (text 100–150%, captions, reduce motion, keyboard/gamepad remapping) and runtime localization (`en`/`pt_BR`/`es`, ADR-0009) as proof of the template.

## Tone
Atmospheric first-person horror: isolation, ambiguity, and contained discomfort. The space suggests danger and history without excessive explanation. No irony, no action spectacle, no sense of power.

## Pillars (3)
1. **Tension through the environment.** Light, sound, silence, and layout carry the threat; the player advances by reading the space, not through confrontation. *Test:* if an idea requires an enemy, weapon, or stats, it does not go in.
2. **Integrated narrative discovery.** Items and lore reveal the past in fragments and change progression in the world itself (gates/conditions). *Test:* if the story depends on a cutscene or loose text outside the context, simplify.
3. **Clear narrative consequence.** Death and ending are legible triggers from the environment or the fulfilled condition, with closure and return/restart without combat punishment. *Test:* if the player does not understand why they died/ended, the signaling failed.

## Anti-pillars (3)
- **Combat or power fantasy:** no weapons, HP, damage, enemies, combat chase, or power scaling.
- **Loot/inventory/crafting as progression:** items are narrative evidence and condition keys, not an economy resource.
- **Cheap jumpscare or scare without buildup:** fear comes from anticipation, context, and coherence; no isolated scare replaces atmosphere.

## Signature moment
When collecting the second item, the environment responds: the ambience changes, the corridor light fails, and the passage opens with a distant sound. The player realizes their exploration has altered the place, without an objective popup.

## Contract for whoever derives
**Keep (template contract):**
- Systems and contracts: `SectorData`, `ItemDefinition`, `LoreEntry`, `GameManager`, `ItemManager`, `LevelManager`, `SettingsManager`.
- Decisions and flow: ADRs, death/ending without combat, UI/pause, headless gate, export pipeline.
- Base quality: data-driven content, accessibility, localization, and budget/perf (60 FPS @1080p).

**Replace (game identity):**
- Art, lighting, audio, texts, names, items, lore, sectors, endings, and duration.
- Brand/name/icon/splash, theme, progression rules, and any specific narrative reading.

## Demo success criteria
- A new player understands the objective and completes the loop in **5–10 minutes** without reading the README.
- The 2 sectors, 2 items, 2 lore, and 2 endings (automatic + explicit) work without getting stuck or losing progression.
- Death and ending are clear and offer restart or return to the menu.
- Experience is legible with **text at 150%**, captions enabled, and controller/gamepad.
- Maintains **60 FPS at 1080p** on the reference hardware.
